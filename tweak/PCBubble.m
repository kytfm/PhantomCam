#import "PCBubble.h"
#import "PCPanel.h"

#import <UIKit/UIKit.h>

#define PC_NEON_COLOR [UIColor colorWithRed:0.36 green:0.85 blue:1.0 alpha:1.0]

@interface PCPassThroughView : UIView @end
@implementation PCPassThroughView
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    if (hit == self) return nil;   // touches outside the bubble fall through to the app
    return hit;
}
@end

@interface PCBubble ()
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) UIView *disc;
@property (nonatomic, assign) CGFloat yPosition;
@property (nonatomic, assign) BOOL installed;
@end

@implementation PCBubble

+ (instancetype)shared {
    static PCBubble *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[self alloc] init]; });
    return s;
}

- (UIWindowScene *)findScene {
    __block UIWindowScene *found = nil;
    @try {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                found = (UIWindowScene *)scene;
                break;
            }
        }
        if (!found) {
            for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
                if ([scene isKindOfClass:[UIWindowScene class]]) { found = (UIWindowScene *)scene; break; }
            }
        }
    } @catch (NSException *e) {}
    return found;
}

- (void)installWhenReady {
    if (self.installed) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.installed) return;
        UIWindowScene *scene = [self findScene];
        if (!scene) {
            __weak typeof(self) wself = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ [wself installWhenReady]; });
            return;
        }
        [self installInScene:scene];
    });
}

- (void)installInScene:(UIWindowScene *)scene {
    @try {
        CGFloat side = 52.0;
        CGFloat screenH = scene.coordinateSpace.bounds.size.height;
        CGFloat screenW = scene.coordinateSpace.bounds.size.width;
        if (self.yPosition == 0) self.yPosition = screenH * 0.42;

        PCPassThroughView *root = [[PCPassThroughView alloc] initWithFrame:scene.coordinateSpace.bounds];
        root.backgroundColor = [UIColor clearColor];

        UIView *disc = [[UIView alloc] initWithFrame:CGRectMake(0, 0, side, side)];
        disc.backgroundColor = [UIColor colorWithWhite:0.06 alpha:0.92];
        disc.layer.cornerRadius = side / 2.0;
        disc.layer.borderWidth = 1.5;
        disc.layer.borderColor = [PC_NEON_COLOR colorWithAlphaComponent:0.85].CGColor;
        disc.layer.shadowColor = [UIColor blackColor].CGColor;
        disc.layer.shadowOpacity = 0.45;
        disc.layer.shadowOffset = CGSizeMake(0, 2);
        disc.layer.shadowRadius = 6;
        disc.alpha = 0.9;

        UIImage *glyph = [UIImage systemImageNamed:@"camera.fill"];
        if (glyph) {
            UIImageView *iv = [[UIImageView alloc] initWithImage:[glyph imageWithTintColor:PC_NEON_COLOR]];
            iv.frame = CGRectMake(side / 2 - 13, side / 2 - 11, 26, 22);
            [disc addSubview:iv];
        } else {
            UILabel *l = [[UILabel alloc] initWithFrame:disc.bounds];
            l.text = @"PC";
            l.textAlignment = NSTextAlignmentCenter;
            l.textColor = PC_NEON_COLOR;
            l.font = [UIFont boldSystemFontOfSize:15];
            [disc addSubview:l];
        }

        // inner dot indicator
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(side - 16, side - 16, 6, 6)];
        dot.backgroundColor = [UIColor colorWithRed:0.4 green:0.95 blue:0.5 alpha:1.0];
        dot.layer.cornerRadius = 3;
        [disc addSubview:dot];

        [root addSubview:disc];
        disc.center = CGPointMake(screenW - side / 2 - 8, self.yPosition);

        self.window = [[UIWindow alloc] initWithWindowScene:scene];
        self.window.frame = scene.coordinateSpace.bounds;
        self.window.windowLevel = UIWindowLevelStatusBar + 1.0;
        self.window.rootViewController = [[UIViewController alloc] init];
        self.window.rootViewController.view = root;
        self.window.backgroundColor = [UIColor clearColor];
        self.window.hidden = NO;

        // gestures
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped)];
        [disc addGestureRecognizer:tap];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panned:)];
        [disc addGestureRecognizer:pan];

        self.disc = disc;
        self.installed = YES;
    } @catch (NSException *e) {
        self.installed = NO;
    }
}

- (void)tapped {
    [[PCPanel shared] toggle];
}

- (void)panned:(UIPanGestureRecognizer *)gr {
    @try {
        static BOOL moved = NO;
        if (gr.state == UIGestureRecognizerStateBegan) moved = NO;
        if (gr.state == UIGestureRecognizerStateChanged) {
            CGPoint t = [gr translationInView:gr.view];
            if (fabs(t.x) > 12 || fabs(t.y) > 12) moved = YES;
            CGPoint c = self.disc.center;
            CGFloat screenW = self.window.bounds.size.width;
            CGFloat screenH = self.window.bounds.size.height;
            c.y += t.y;
            if (c.y < 70) c.y = 70;
            if (c.y > screenH - 70) c.y = screenH - 70;
            c.x = screenW - 34;   // keep on the right edge
            self.disc.center = c;
            self.yPosition = c.y;
            [gr setTranslation:CGPointZero inView:gr.view];
        }
        if (gr.state == UIGestureRecognizerStateEnded) {
            // small drags still count as tap (tap recognizer handles it)
        }
    } @catch (NSException *e) {}
}

- (void)setHidden:(BOOL)hidden {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.window.hidden = hidden;
    });
}

@end
