#import "PCAppAppDelegate.h"
#import "PCAppMainVC.h"
#import "PCShared.h"

@implementation PCAppAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = [PCAppMainVC new];
    [self.window makeKeyAndVisible];
    return YES;
}

// phantomcam://pick?type=video|photo — opened from the in-app floating panel
- (BOOL)application:(UIApplication *)app openURL:(NSURL *)url options:(NSDictionary<UIApplicationOpenURLOptionsKey,id> *)options {
    if (![url.scheme.lowercaseString isEqualToString:@PC_URL_SCHEME]) return NO;
    if ([url.host.lowercaseString isEqualToString:@"pick"] || [url.absoluteString containsString:@"pick"]) {
        NSString *type = nil;
        for (NSURLQueryItem *q in [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO].queryItems) {
            if ([q.name.lowercaseString isEqualToString:@"type"]) type = q.value.lowercaseString;
        }
        [[PCAppMainVC shared] beginPickWithType:type];
        return YES;
    }
    return NO;
}

@end
