#import "PCIPC.h"
#import "PCShared.h"

#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <unistd.h>
#import <errno.h>
#import <string.h>

@implementation PCIPC

static int pc_connect_helper(void) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return -1;

    struct timeval tv;
    tv.tv_sec = 0; tv.tv_usec = 700 * 1000;
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons(PC_PORT);
    addr.sin_addr.s_addr = inet_addr("127.0.0.1");
    if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        close(fd);
        return -1;
    }
    return fd;
}

static NSString *pc_request(NSString *jsonLine) {
    int fd = pc_connect_helper();
    if (fd < 0) return nil;

    NSData *payload = [[jsonLine stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
    ssize_t sent = write(fd, payload.bytes, payload.length);
    if (sent != (ssize_t)payload.length) { close(fd); return nil; }

    NSMutableData *buf = [NSMutableData data];
    char tmp[2048];
    while (buf.length < 256 * 1024) {
        ssize_t n = read(fd, tmp, sizeof(tmp));
        if (n <= 0) break;
        [buf appendBytes:tmp length:(NSUInteger)n];
        if (memchr(buf.bytes, '\n', buf.length)) break;
    }
    close(fd);

    NSString *s = [[NSString alloc] initWithData:buf encoding:NSUTF8StringEncoding];
    NSRange nl = [s rangeOfString:@"\n"];
    if (nl.location != NSNotFound) s = [s substringToIndex:nl.location];
    return s;
}

static NSDictionary *pc_request_dict(NSString *jsonLine) {
    NSString *resp = pc_request(jsonLine);
    if (!resp || !resp.length) return nil;
    NSData *d = [resp dataUsingEncoding:NSUTF8StringEncoding];
    if (!d) return nil;
    NSDictionary *obj = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
    if (![obj isKindOfClass:[NSDictionary class]]) return nil;
    return obj;
}

+ (PCConfig *)getConfig {
    NSDictionary *r = pc_request_dict(@"{\"cmd\":\"get\"}");
    if (!r || ![r[@"ok"] boolValue]) return nil;
    id cfgObj = r[@"cfg"];
    if (![cfgObj isKindOfClass:[NSDictionary class]]) return nil;
    return [PCConfig configWithDictionary:cfgObj];
}

+ (PCConfig *)setConfig:(PCConfig *)cfg {
    if (!cfg) return nil;
    NSString *line = [NSString stringWithFormat:@"{\"cmd\":\"set\",\"cfg\":%@}", cfg.jsonLine ?: @"{}"];
    NSDictionary *r = pc_request_dict(line);
    if (!r || ![r[@"ok"] boolValue]) return nil;
    id cfgObj = r[@"cfg"];
    if (![cfgObj isKindOfClass:[NSDictionary class]]) return cfg;
    return [PCConfig configWithDictionary:cfgObj];
}

+ (BOOL)ping {
    NSDictionary *r = pc_request_dict(@"{\"cmd\":\"ping\"}");
    return r && [r[@"ok"] boolValue];
}

@end
