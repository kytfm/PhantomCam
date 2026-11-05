// PhantomCamHelper — tiny root daemon (launchd)
// Owns /var/mobile/Library/PhantomCam/config.plist, serves a one-line-JSON
// protocol over 127.0.0.1:47777, and posts the darwin reload notification.
//
// Protocol:
//   {"cmd":"get"}                    -> {"ok":1,"cfg":{...}}
//   {"cmd":"set","cfg":{...}}        -> {"ok":1,"cfg":{...}}   (merge + save + notify)
//   {"cmd":"ping"}                   -> {"ok":1,"ver":"1.1.0"}

#import <Foundation/Foundation.h>
#import "PCConfig.h"
#import "PCShared.h"

#import <sys/socket.h>
#import <sys/stat.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <signal.h>
#import <unistd.h>
#import <pwd.h>
#import <string.h>

#define HELPER_VERSION "1.1.0"

static void pc_ensure_media_dir(void) {
    mkdir(PC_MEDIA_DIR, 0755);
    struct passwd *pw = getpwnam("mobile");
    if (pw) {
        chown(PC_MEDIA_DIR, pw->pw_uid, pw->pw_gid);
    }
    chmod(PC_MEDIA_DIR, 0755);
}

static NSDictionary *pc_read_config(void) {
    NSData *d = [NSData dataWithContentsOfFile:@PC_CONFIG_PATH];
    if (!d) return nil;
    id obj = [NSPropertyListSerialization propertyListWithData:d options:0 format:nil error:nil];
    if ([obj isKindOfClass:[NSDictionary class]]) return obj;
    return nil;
}

static BOOL pc_write_config(NSDictionary *dict) {
    pc_ensure_media_dir();
    NSError *err = nil;
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:dict
                                                           format:NSPropertyListBinaryFormat_v1_0
                                                          options:0
                                                            error:&err];
    if (!d || err) return NO;
    NSString *tmp = @PC_CONFIG_PATH @".tmp";
    NSString *bak = @PC_CONFIG_PATH @".bak";

    // keep one backup for safety
    unlink([bak fileSystemRepresentation]);
    [[NSFileManager defaultManager] copyItemAtPath:@PC_CONFIG_PATH toPath:bak error:nil];

    if (![d writeToFile:tmp options:NSDataWritingAtomic error:&err]) return NO;
    chmod([tmp fileSystemRepresentation], 0644);
    struct passwd *pw = getpwnam("mobile");
    if (pw) chown([tmp fileSystemRepresentation], pw->pw_uid, pw->pw_gid);
    return rename([tmp fileSystemRepresentation], PC_CONFIG_PATH) == 0;
}

static void pc_post_reload(void) {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         CFSTR(PC_DARWIN_RELOAD), NULL, NULL, YES);
}

static NSString *pc_handle_line(NSString *line) {
    NSData *d = [line dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *req = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
    if (![req isKindOfClass:[NSDictionary class]]) return @"{\"ok\":0,\"err\":\"bad json\"}";

    NSString *cmd = req[@"cmd"];
    if ([cmd isEqualToString:@"ping"]) {
        return [NSString stringWithFormat:@"{\"ok\":1,\"ver\":\"%s\"}", HELPER_VERSION];
    }

    if ([cmd isEqualToString:@"get"]) {
        NSDictionary *saved = pc_read_config();
        PCConfig *cfg = [PCConfig configWithDictionary:saved];
        return [NSString stringWithFormat:@"{\"ok\":1,\"cfg\":%@}", cfg.jsonLine ?: @"{}"];
    }

    if ([cmd isEqualToString:@"set"]) {
        id patch = req[@"cfg"];
        if (![patch isKindOfClass:[NSDictionary class]]) return @"{\"ok\":0,\"err\":\"no cfg\"}";
        PCConfig *cfg = [PCConfig configWithDictionary:pc_read_config()];
        [cfg mergeDictionary:patch];
        if (!pc_write_config(cfg.dict)) return @"{\"ok\":0,\"err\":\"write failed\"}";
        pc_post_reload();
        return [NSString stringWithFormat:@"{\"ok\":1,\"cfg\":%@}", cfg.jsonLine ?: @"{}"];
    }

    return @"{\"ok\":0,\"err\":\"unknown cmd\"}";
}

static void pc_serve_client(int cfd) {
    NSMutableData *buf = [NSMutableData data];
    char tmp[1024];
    while (buf.length < 4096) {
        ssize_t n = read(cfd, tmp, sizeof(tmp));
        if (n <= 0) break;
        [buf appendBytes:tmp length:(NSUInteger)n];
        if (memchr(buf.bytes, '\n', buf.length)) break;
    }

    NSString *line = [[NSString alloc] initWithData:buf encoding:NSUTF8StringEncoding];
    NSRange nl = [line rangeOfString:@"\n"];
    if (nl.location != NSNotFound) line = [line substringToIndex:nl.location];
    line = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    NSString *resp = line.length ? pc_handle_line(line) : @"{\"ok\":0,\"err\":\"empty\"}";
    NSData *out = [[resp stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
    write(cfd, out.bytes, out.length);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        signal(SIGPIPE, SIG_IGN);
        pc_ensure_media_dir();

        // create default config on first run
        if (!pc_read_config()) {
            PCConfig *def = [PCConfig defaultConfig];
            pc_write_config(def.dict);
        }

        int sfd = socket(AF_INET, SOCK_STREAM, 0);
        if (sfd < 0) return 1;
        int one = 1;
        setsockopt(sfd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));

        struct sockaddr_in addr;
        memset(&addr, 0, sizeof(addr));
        addr.sin_family = AF_INET;
        addr.sin_port = htons(PC_PORT);
        addr.sin_addr.s_addr = inet_addr("127.0.0.1"); // loopback only — not reachable from LAN

        if (bind(sfd, (struct sockaddr *)&addr, sizeof(addr)) < 0) return 2;
        if (listen(sfd, 16) < 0) return 3;

        for (;;) {
            int cfd = accept(sfd, NULL, NULL);
            if (cfd < 0) continue;
            struct timeval tv;
            tv.tv_sec = 1; tv.tv_usec = 0;
            setsockopt(cfd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
            setsockopt(cfd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
            pc_serve_client(cfd);
            close(cfd);
        }
    }
    return 0;
}
