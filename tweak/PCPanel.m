#import "PCPanel.h"
#import "PCBubble.h"
#import "PCConfig.h"
#import "PCIPC.h"
#import "PCShared.h"

#import <UIKit/UIKit.h>

#define PC_NEON [UIColor colorWithRed:0.36 green:0.85 blue:1.0 alpha:1.0]
#define PC_CARD [UIColor colorWithRed:0.07 green:0.08 blue:0.12 alpha:1.0]
#define PC_ROW  [UIColor colorWithWhite:0.13 alpha:1.0]

@class PCPanelVC;

@interface PCPanelVC : UIViewController <UITextFieldDelegate, UIScrollViewDelegate>
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UISwitch *sw;
@property (nonatomic, strong) UISegmentedControl *seg;
@property (nonatomic, strong) UIButton *pickVideoBtn;
@property (nonatomic, strong) UIButton *pickPhotoBtn;
@property (nonatomic, strong) UITextField *urlField;
@property (nonatomic, strong) UIButton *applyURLBtn;
// framing
@property (nonatomic, strong) UIButton *upBtn, *downBtn, *leftBtn, *rightBtn, *centerBtn;
@property (nonatomic, strong) UISlider *zoomSlider;
@property (nonatomic, strong) UILabel *zoomLabel;
@property (nonatomic, strong) UISwitch *mirrorSw;
// filters
@property (nonatomic, strong) UIButton *bMinusBtn, *bPlusBtn;
@property (nonatomic, strong) UILabel *brightLabel;
@property (nonatomic, strong) UISlider *contrastSlider;
@property (nonatomic, strong) UISlider *satSlider;
// motion & realism
@property (nonatomic, strong) UISwitch *shakeSw;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, strong) UILabel *intensityLabel;
@property (nonatomic, strong) UISlider *realismSlider;
@property (nonatomic, strong) UILabel *realismLabel;
@property (nonatomic, strong) UISwitch *hdrSw;
// transient UI state
@property (nonatomic, assign) BOOL frontCover;
@property (nonatomic, assign) BOOL backCover;
@property (nonatomic, assign) CGPoint offsets;
@property (nonatomic, assign) CGFloat currentBrightness;
- (void)loadFromConfig;
- (void)syncStatus;
@end

@interface PCPanel ()
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) PCPanelVC *vc;
@end

@implementation PCPanel

+ (instancetype)shared {
    static PCPanel *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[self alloc] init]; });
    return s;
}

- (UIWindowScene *)activeScene {
    @try {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                return (UIWindowScene *)scene;
            }
        }
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) return (UIWindowScene *)scene;
        }
    } @catch (NSException *e) {}
    return nil;
}

- (void)ensureWindow {
    if (self.window) return;
    UIWindowScene *scene = [self activeScene];
    if (!scene) return;

    @try {
        self.window = [[UIWindow alloc] initWithWindowScene:scene];
        self.window.frame = scene.coordinateSpace.bounds;
        self.window.windowLevel = UIWindowLevelAlert + 100.0;
        self.window.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
        self.window.rootViewController = self.vc = [PCPanelVC new];
        [self.window makeKeyAndVisible];
    } @catch (NSException *e) {
        self.window = nil;
    }
}

- (void)toggle { self.isVisible ? [self hide] : [self show]; }

- (void)show {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self ensureWindow];
        self.window.hidden = NO;
        [self.vc viewWillAppear:YES];
        [self refreshState];
        [[PCBubble shared] setHidden:YES];
    });
}

- (void)hide {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.window.hidden = YES;
        [self.vc.view endEditing:YES];
        [[PCBubble shared] setHidden:NO];
    });
}

- (BOOL)isVisible {
    return self.window && !self.window.isHidden;
}

- (void)refreshState {
    dispatch_async(dispatch_get_main_queue(), ^{
        if ([self isVisible]) [self.vc loadFromConfig];
    });
}

@end

#pragma mark - panel view controller

@implementation PCPanelVC

static CGFloat PCClamp(CGFloat v, CGFloat lo, CGFloat hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

- (void)loadView {
    UIView *root = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 340, 520)];
    root.backgroundColor = [UIColor clearColor];
    self.view = root;

    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 340, 520)];
    card.backgroundColor = PC_CARD;
    card.layer.cornerRadius = 24.0;
    card.layer.borderWidth = 1.0;
    card.layer.borderColor = [PC_NEON colorWithAlphaComponent:0.35].CGColor;
    card.layer.shadowColor = [UIColor blackColor].CGColor;
    card.layer.shadowOpacity = 0.5;
    card.layer.shadowRadius = 18.0;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:card];

    UILabel *title = [[UILabel alloc] init];
    title.text = @"PhantomCam";
    title.font = [UIFont systemFontOfSize:22 weight:UIFontWeightBold];
    title.textColor = PC_NEON;
    title.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:title];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.text = @"Loading…";
    self.statusLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    self.statusLabel.textColor = [UIColor colorWithWhite:0.7 alpha:1.0];
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:self.statusLabel];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [closeBtn setTitle:@"✕" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
    [closeBtn addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    closeBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:closeBtn];

    self.scroll = [[UIScrollView alloc] init];
    self.scroll.showsVerticalScrollIndicator = YES;
    self.scroll.alwaysBounceVertical = YES;
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:self.scroll];

    [NSLayoutConstraint activateConstraints:@[
        [card.widthAnchor constraintEqualToConstant:340],
        [card.heightAnchor constraintEqualToConstant:520],
        [card.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:root.centerYAnchor],
        [title.topAnchor constraintEqualToAnchor:card.topAnchor constant:16],
        [title.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:20],
        [self.statusLabel.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [self.statusLabel.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:2],
        [closeBtn.centerYAnchor constraintEqualToAnchor:title.centerYAnchor],
        [closeBtn.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18],
        [self.scroll.topAnchor constraintEqualToAnchor:self.statusLabel.bottomAnchor constant:10],
        [self.scroll.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:10],
        [self.scroll.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-10],
        [self.scroll.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12],
    ]];

    [self buildContent];
}

- (UIButton *)button:(NSString *)title neon:(BOOL)neon {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    if (neon) {
        [b setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
        b.backgroundColor = PC_NEON;
    } else {
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        b.backgroundColor = PC_ROW;
    }
    b.layer.cornerRadius = 10.0;
    return b;
}

- (UILabel *)sectionLabel:(NSString *)text {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    l.textColor = [PC_NEON colorWithAlphaComponent:0.9];
    return l;
}

- (void)buildContent {
    CGFloat W = 300.0;
    CGFloat y = 0;

    // ---- live toggle + source
    UILabel *onLbl = [[UILabel alloc] initWithFrame:CGRectMake(0, y + 8, 150, 24)];
    onLbl.text = @"Enable feed";
    onLbl.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    onLbl.textColor = [UIColor whiteColor];
    [self.scroll addSubview:onLbl];

    self.sw = [[UISwitch alloc] initWithFrame:CGRectMake(W - 51, y + 6, 51, 31)];
    self.sw.onTintColor = PC_NEON;
    [self.sw addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.sw];
    y += 46;

    self.seg = [[UISegmentedControl alloc] initWithItems:@[@"Video", @"Photo", @"Stream"]];
    self.seg.frame = CGRectMake(0, y, W, 32);
    self.seg.selectedSegmentTintColor = PC_NEON;
    self.seg.backgroundColor = [UIColor colorWithWhite:0.2 alpha:1.0];
    [self.seg setTitleTextAttributes:@{NSForegroundColorAttributeName : [UIColor whiteColor]} forState:UIControlStateNormal];
    [self.seg setTitleTextAttributes:@{NSForegroundColorAttributeName : [UIColor blackColor]} forState:UIControlStateSelected];
    [self.seg addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.seg];
    y += 44;

    self.pickVideoBtn = [self button:@"⬆  Choose video from Photos" neon:YES];
    self.pickVideoBtn.frame = CGRectMake(0, y, W, 36);
    [self.pickVideoBtn addTarget:self action:@selector(pickVideoTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.pickVideoBtn];
    y += 44;

    self.pickPhotoBtn = [self button:@"⬆  Choose photo from Photos" neon:YES];
    self.pickPhotoBtn.frame = CGRectMake(0, y, W, 36);
    [self.pickPhotoBtn addTarget:self action:@selector(pickPhotoTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.pickPhotoBtn];
    y += 44;

    self.urlField = [[UITextField alloc] initWithFrame:CGRectMake(0, y, W, 34)];
    self.urlField.placeholder = @"http://192.168.x.x:47789/stream";
    self.urlField.textColor = [UIColor whiteColor];
    self.urlField.font = [UIFont systemFontOfSize:12];
    self.urlField.backgroundColor = PC_ROW;
    self.urlField.keyboardType = UIKeyboardTypeURL;
    self.urlField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.urlField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.urlField.delegate = self;
    self.urlField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
    self.urlField.leftViewMode = UITextFieldViewModeAlways;
    self.urlField.layer.cornerRadius = 10.0;
    [self.scroll addSubview:self.urlField];
    y += 42;

    self.applyURLBtn = [self button:@"Connect PC stream" neon:YES];
    self.applyURLBtn.frame = CGRectMake(0, y, W, 36);
    [self.applyURLBtn addTarget:self action:@selector(applyURLTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.applyURLBtn];
    y += 52;

    // ---- FRAMING
    UILabel *frameLbl = [self sectionLabel:@"FRAMING"];
    frameLbl.frame = CGRectMake(0, y, W, 16);
    [self.scroll addSubview:frameLbl];
    y += 22;

    // arrow pad (left) + zoom slider (right)
    CGFloat ax = 8, ay = y;
    self.upBtn = [self button:@"↑" neon:NO];
    self.upBtn.frame = CGRectMake(ax + 38, ay, 40, 34);
    [self.upBtn addTarget:self action:@selector(nudgeUp) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.upBtn];

    self.leftBtn = [self button:@"←" neon:NO];
    self.leftBtn.frame = CGRectMake(ax, ay + 38, 40, 34);
    [self.leftBtn addTarget:self action:@selector(nudgeLeft) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.leftBtn];

    self.centerBtn = [self button:@"⌂" neon:NO];
    self.centerBtn.frame = CGRectMake(ax + 38, ay + 38, 40, 34);
    self.centerBtn.titleLabel.font = [UIFont systemFontOfSize:15];
    [self.centerBtn addTarget:self action:@selector(centerTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.centerBtn];

    self.rightBtn = [self button:@"→" neon:NO];
    self.rightBtn.frame = CGRectMake(ax + 76, ay + 38, 40, 34);
    [self.rightBtn addTarget:self action:@selector(nudgeRight) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.rightBtn];

    self.downBtn = [self button:@"↓" neon:NO];
    self.downBtn.frame = CGRectMake(ax + 38, ay + 76, 40, 34);
    [self.downBtn addTarget:self action:@selector(nudgeDown) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.downBtn];

    CGFloat zx = 190;
    UILabel *zoomLbl = [[UILabel alloc] initWithFrame:CGRectMake(zx - 140, ay + 2, 130, 16)];
    zoomLbl.text = @"Zoom";
    zoomLbl.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    zoomLbl.textColor = [UIColor whiteColor];
    [self.scroll addSubview:zoomLbl];

    self.zoomSlider = [[UISlider alloc] initWithFrame:CGRectMake(zx - 140, ay + 22, 120, 30)];
    self.zoomSlider.minimumValue = 1.0;
    self.zoomSlider.maximumValue = 3.0;
    self.zoomSlider.minimumTrackTintColor = PC_NEON;
    [self.zoomSlider addTarget:self action:@selector(zoomChanged) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.zoomSlider];

    self.zoomLabel = [[UILabel alloc] initWithFrame:CGRectMake(zx - 140, ay + 52, 120, 16)];
    self.zoomLabel.font = [UIFont systemFontOfSize:11];
    self.zoomLabel.textColor = [UIColor colorWithWhite:0.7 alpha:1];
    self.zoomLabel.textAlignment = NSTextAlignmentCenter;
    [self.scroll addSubview:self.zoomLabel];

    UILabel *mirLbl = [[UILabel alloc] initWithFrame:CGRectMake(zx - 140, ay + 84, 80, 24)];
    mirLbl.text = @"Mirror ⇄";
    mirLbl.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    mirLbl.textColor = [UIColor whiteColor];
    [self.scroll addSubview:mirLbl];

    self.mirrorSw = [[UISwitch alloc] initWithFrame:CGRectMake(zx - 30, ay + 82, 51, 31)];
    self.mirrorSw.onTintColor = PC_NEON;
    self.mirrorSw.transform = CGAffineTransformMakeScale(0.85, 0.85);
    [self.mirrorSw addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.mirrorSw];

    y += 122;

    // ---- FILTERS
    UILabel *filtLbl = [self sectionLabel:@"FILTERS"];
    filtLbl.frame = CGRectMake(0, y, W, 16);
    [self.scroll addSubview:filtLbl];
    y += 22;

    UILabel *brLbl = [[UILabel alloc] initWithFrame:CGRectMake(0, y, 70, 24)];
    brLbl.text = @"Bright";
    brLbl.font = [UIFont systemFontOfSize:12];
    brLbl.textColor = [UIColor whiteColor];
    [self.scroll addSubview:brLbl];

    self.bMinusBtn = [self button:@"−" neon:NO];
    self.bMinusBtn.frame = CGRectMake(W - 116, y - 3, 34, 30);
    [self.bMinusBtn addTarget:self action:@selector(brightnessMinus) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.bMinusBtn];

    self.brightLabel = [[UILabel alloc] initWithFrame:CGRectMake(W - 80, y, 40, 24)];
    self.brightLabel.font = [UIFont systemFontOfSize:12];
    self.brightLabel.textColor = [UIColor whiteColor];
    self.brightLabel.textAlignment = NSTextAlignmentCenter;
    [self.scroll addSubview:self.brightLabel];

    self.bPlusBtn = [self button:@"+" neon:NO];
    self.bPlusBtn.frame = CGRectMake(W - 38, y - 3, 34, 30);
    [self.bPlusBtn addTarget:self action:@selector(brightnessPlus) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:self.bPlusBtn];
    y += 36;

    self.contrastSlider = [self addSliderNamed:@"Contrast" min:0.6 max:1.4 y:&y sel:@selector(filterChanged) labelKey:nil];
    self.satSlider = [self addSliderNamed:@"Color" min:0.0 max:2.0 y:&y sel:@selector(filterChanged) labelKey:nil];
    y += 4;

    // ---- MOTION & REALISM
    UILabel *motLbl = [self sectionLabel:@"MOTION & CAMERA REALISM"];
    motLbl.frame = CGRectMake(0, y, W, 16);
    [self.scroll addSubview:motLbl];
    y += 22;

    UILabel *shLbl = [[UILabel alloc] initWithFrame:CGRectMake(0, y + 3, 200, 24)];
    shLbl.text = @"Hand-held shake";
    shLbl.font = [UIFont systemFontOfSize:12];
    shLbl.textColor = [UIColor whiteColor];
    [self.scroll addSubview:shLbl];

    self.shakeSw = [[UISwitch alloc] initWithFrame:CGRectMake(W - 51, y, 51, 31)];
    self.shakeSw.onTintColor = PC_NEON;
    self.shakeSw.transform = CGAffineTransformMakeScale(0.85, 0.85);
    [self.shakeSw addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.shakeSw];
    y += 36;

    self.slider = [self addSliderNamed:@"Shake strength" min:0 max:1 y:&y sel:@selector(sliderChanged) labelKey:@"intensityLabel"];
    self.realismSlider = [self addSliderNamed:@"Sensor grain" min:0 max:1 y:&y sel:@selector(realismChanged) labelKey:@"realismLabel"];

    UILabel *hdrLbl = [[UILabel alloc] initWithFrame:CGRectMake(0, y + 3, 200, 24)];
    hdrLbl.text = @"Smart HDR look";
    hdrLbl.font = [UIFont systemFontOfSize:12];
    hdrLbl.textColor = [UIColor whiteColor];
    [self.scroll addSubview:hdrLbl];

    self.hdrSw = [[UISwitch alloc] initWithFrame:CGRectMake(W - 51, y, 51, 31)];
    self.hdrSw.onTintColor = PC_NEON;
    self.hdrSw.transform = CGAffineTransformMakeScale(0.85, 0.85);
    [self.hdrSw addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.hdrSw];
    y += 44;

    UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(0, y, W, 26)];
    hint.text = @"Vol ↑ ↓ toggles this menu · arrows nudge the image\nChanges apply live in every app";
    hint.font = [UIFont systemFontOfSize:10];
    hint.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
    hint.numberOfLines = 2;
    hint.textAlignment = NSTextAlignmentCenter;
    [self.scroll addSubview:hint];
    y += 34;

    self.scroll.contentSize = CGSizeMake(W, y);
}

// Builds a labeled slider row; returns the slider. If labelKey is non-nil the
// value label is attached to that property via KVC.
- (UISlider *)addSliderNamed:(NSString *)name min:(CGFloat)minv max:(CGFloat)maxv
                          y:(CGFloat *)y sel:(SEL)sel labelKey:(NSString *)labelKey {
    CGFloat W = 300.0;
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, *y, 160, 16)];
    l.text = name;
    l.font = [UIFont systemFontOfSize:12];
    l.textColor = [UIColor whiteColor];
    [self.scroll addSubview:l];

    UISlider *s = [[UISlider alloc] initWithFrame:CGRectMake(0, *y + 16, W - 44, 30)];
    s.minimumValue = minv;
    s.maximumValue = maxv;
    s.minimumTrackTintColor = PC_NEON;
    [s addTarget:self action:sel forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:s];

    if (labelKey.length) {
        UILabel *v = [[UILabel alloc] initWithFrame:CGRectMake(W - 40, *y + 16, 40, 24)];
        v.font = [UIFont systemFontOfSize:11];
        v.textColor = [UIColor colorWithWhite:0.7 alpha:1];
        v.textAlignment = NSTextAlignmentRight;
        [self.scroll addSubview:v];
        [self setValue:v forKey:labelKey];
    }
    *y += 52;
    return s;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self loadFromConfig];
}

- (void)loadFromConfig {
    dispatch_async(dispatch_get_global_queue(2, 0), ^{
        PCConfig *cfg = [PCIPC getConfig];
        if (!cfg) cfg = [PCConfig defaultConfig];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.sw.on = cfg.enabled;
            self.frontCover = cfg.coverFront;
            self.backCover = cfg.coverBack;
            self.shakeSw.on = cfg.shake;
            self.mirrorSw.on = cfg.mirror;
            self.hdrSw.on = cfg.hdrLook;
            self.slider.value = cfg.intensity;
            self.intensityLabel.text = [NSString stringWithFormat:@"%.0f%%", cfg.intensity * 100.0];
            self.realismSlider.value = cfg.realism;
            self.realismLabel.text = [NSString stringWithFormat:@"%.0f%%", cfg.realism * 100.0];
            self.zoomSlider.value = cfg.zoom;
            self.zoomLabel.text = [NSString stringWithFormat:@"%.2fx", cfg.zoom];
            self.contrastSlider.value = cfg.contrast;
            self.satSlider.value = cfg.saturation;
            self.urlField.text = cfg.streamURL;
            self.offsets = CGPointMake(cfg.offsetX, cfg.offsetY);
            [self refreshBrightnessLabel];
            if ([cfg.mode isEqualToString:PCModePhoto]) self.seg.selectedSegmentIndex = 1;
            else if ([cfg.mode isEqualToString:PCModeStream]) self.seg.selectedSegmentIndex = 2;
            else self.seg.selectedSegmentIndex = 0;
            [self syncStatus];
        });
    });
}

- (void)syncStatus {
    NSString *feed = @"Off";
    if (self.sw.on) {
        switch (self.seg.selectedSegmentIndex) {
            case 0: feed = @"Video loop"; break;
            case 1: feed = @"Photo"; break;
            case 2: feed = @"PC stream"; break;
        }
    }
    self.statusLabel.text = [NSString stringWithFormat:@"Feed: %@", feed];
}

- (void)pushConfig:(void (^)(PCConfig *))mutate {
    dispatch_async(dispatch_get_global_queue(2, 0), ^{
        PCConfig *cfg = [PCIPC getConfig] ?: [PCConfig defaultConfig];
        mutate(cfg);
        [PCIPC setConfig:cfg];
    });
}

- (void)anyChanged {
    [self syncStatus];
    BOOL enabled = self.sw.on;
    NSString *mode = PCModeVideo;
    if (self.seg.selectedSegmentIndex == 1) mode = PCModePhoto;
    if (self.seg.selectedSegmentIndex == 2) mode = PCModeStream;
    BOOL front = self.frontCover, back = self.backCover;
    BOOL mirror = self.mirrorSw.on, shake = self.shakeSw.on, hdr = self.hdrSw.on;
    [self pushConfig:^(PCConfig *cfg) {
        cfg.enabled = enabled;
        cfg.mode = mode;
        cfg.coverFront = front;
        cfg.coverBack = back;
        cfg.mirror = mirror;
        cfg.shake = shake;
        cfg.hdrLook = hdr;
    }];
}

- (void)nudge:(double)dx dy:(double)dy {
    CGPoint o = self.offsets;
    o.x = PCClamp(o.x + dx, -0.12, 0.12);
    o.y = PCClamp(o.y + dy, -0.12, 0.12);
    self.offsets = o;
    [self pushConfig:^(PCConfig *cfg) {
        cfg.offsetX = o.x;
        cfg.offsetY = o.y;
    }];
}

- (void)nudgeUp    { [self nudge:0 dy: 0.02]; }
- (void)nudgeDown  { [self nudge:0 dy:-0.02]; }
- (void)nudgeLeft  { [self nudge:-0.02 dy:0]; }
- (void)nudgeRight { [self nudge: 0.02 dy:0]; }

- (void)centerTapped {
    self.offsets = CGPointZero;
    [self pushConfig:^(PCConfig *cfg) {
        cfg.offsetX = 0;
        cfg.offsetY = 0;
    }];
}

- (void)zoomChanged {
    CGFloat v = self.zoomSlider.value;
    self.zoomLabel.text = [NSString stringWithFormat:@"%.2fx", v];
    static NSTimeInterval last = 0;
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;
    if (now - last < 0.2) return;
    last = now;
    [self pushConfig:^(PCConfig *cfg) { cfg.zoom = v; }];
}

- (void)refreshBrightnessLabel {
    self.brightLabel.text = [NSString stringWithFormat:@"%+.0f", self.currentBrightness * 20.0]; // show as ±steps
}

- (void)brightnessStep:(CGFloat)d {
    self.currentBrightness = PCClamp(self.currentBrightness + d, -0.3, 0.3);
    [self refreshBrightnessLabel];
    [self pushConfig:^(PCConfig *cfg) { cfg.brightness = self.currentBrightness; }];
}

- (void)brightnessMinus { [self brightnessStep:-0.05]; }
- (void)brightnessPlus  { [self brightnessStep: 0.05]; }

- (void)filterChanged {
    CGFloat contrast = self.contrastSlider.value;
    CGFloat sat = self.satSlider.value;
    static NSTimeInterval last = 0;
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;
    if (now - last < 0.2) return;
    last = now;
    [self pushConfig:^(PCConfig *cfg) {
        cfg.contrast = contrast;
        cfg.saturation = sat;
    }];
}

- (void)sliderChanged {
    CGFloat v = self.slider.value;
    self.intensityLabel.text = [NSString stringWithFormat:@"%.0f%%", v * 100.0];
    static NSTimeInterval lastPush = 0;
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;
    if (now - lastPush < 0.25) return;
    lastPush = now;
    [self pushConfig:^(PCConfig *cfg) { cfg.intensity = v; }];
}

- (void)realismChanged {
    CGFloat v = self.realismSlider.value;
    self.realismLabel.text = [NSString stringWithFormat:@"%.0f%%", v * 100.0];
    static NSTimeInterval lastPush = 0;
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;
    if (now - lastPush < 0.25) return;
    lastPush = now;
    [self pushConfig:^(PCConfig *cfg) { cfg.realism = v; }];
}

- (void)closeTapped {
    [self.view endEditing:YES];
    [[PCPanel shared] hide];
}

- (void)pickVideoTapped { [self openAppWithURL:@"phantomcam://pick?type=video"]; }
- (void)pickPhotoTapped { [self openAppWithURL:@"phantomcam://pick?type=photo"]; }

- (void)openAppWithURL:(NSString *)urlString {
    [self.view endEditing:YES];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    });
}

- (void)applyURLTapped {
    [self.view endEditing:YES];
    NSString *url = [self.urlField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!url.length) return;
    if (![url.lowercaseString hasPrefix:@"http"]) url = [@"http://" stringByAppendingString:url];
    self.seg.selectedSegmentIndex = 2;
    [self syncStatus];
    [self pushConfig:^(PCConfig *cfg) {
        cfg.streamURL = url;
        cfg.mode = PCModeStream;
        cfg.enabled = YES;
    }];
    self.sw.on = YES;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

@end
