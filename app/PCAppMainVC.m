#import "PCAppMainVC.h"
#import "PCAppAppDelegate.h"
#import "PCConfig.h"
#import "PCIPC.h"
#import "PCShared.h"

#import <Photos/Photos.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#define NEON [UIColor colorWithRed:0.36 green:0.85 blue:1.0 alpha:1.0]
#define BG   [UIColor colorWithRed:0.043 green:0.047 blue:0.075 alpha:1.0]
#define CARD [UIColor colorWithRed:0.09 green:0.10 blue:0.15 alpha:1.0]
#define ROWC [UIColor colorWithWhite:0.14 alpha:1.0]

static CGFloat PCClamp(CGFloat v, CGFloat lo, CGFloat hi) { return v < lo ? lo : (v > hi ? hi : v); }

@interface PCAppMainVC ()
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIView *statusCard;
@property (nonatomic, strong) UILabel *statusTitle;
@property (nonatomic, strong) UILabel *statusDetail;
@property (nonatomic, strong) UISwitch *bigSwitch;
@property (nonatomic, strong) UISegmentedControl *seg;
@property (nonatomic, strong) UIButton *pickVideoBtn;
@property (nonatomic, strong) UIButton *pickPhotoBtn;
@property (nonatomic, strong) UILabel *videoFileLabel;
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
@property (nonatomic, strong) UILabel *helperLabel;
@property (nonatomic, copy) NSString *pickType;
// transient
@property (nonatomic, assign) CGFloat currentBrightness;
@end

@implementation PCAppMainVC

+ (instancetype)shared {
    id<UIApplicationDelegate> del = [UIApplication sharedApplication].delegate;
    return [del respondsToSelector:@selector(window)] && del.window.rootViewController &&
           [del.window.rootViewController isKindOfClass:[PCAppMainVC class]]
        ? (PCAppMainVC *)del.window.rootViewController : nil;
}

- (void)loadView {
    [super loadView];
    self.view.backgroundColor = BG;

    CGFloat W = self.view.bounds.size.width;
    CGFloat pad = 18.0;
    CGFloat cardW = W - 2 * pad;

    self.scroll = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    self.scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.scroll.alwaysBounceVertical = YES;
    self.scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.view addSubview:self.scroll];

    self.titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(pad, 20, W - 2 * pad, 44)];
    self.titleLabel.text = @"PhantomCam";
    self.titleLabel.font = [UIFont systemFontOfSize:34 weight:UIFontWeightHeavy];
    self.titleLabel.textColor = NEON;
    [self.scroll addSubview:self.titleLabel];

    self.subtitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(pad, 62, W - 2 * pad, 20)];
    self.subtitleLabel.text = @"Virtual camera · iOS 17 · Dopamine · v1.1";
    self.subtitleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    self.subtitleLabel.textColor = [UIColor colorWithWhite:0.6 alpha:1];
    [self.scroll addSubview:self.subtitleLabel];

    CGFloat y = 96;

    // ---- status card
    self.statusCard = [[UIView alloc] initWithFrame:CGRectMake(pad, y, cardW, 92)];
    self.statusCard.backgroundColor = CARD;
    self.statusCard.layer.cornerRadius = 18;
    [self.scroll addSubview:self.statusCard];

    self.statusTitle = [[UILabel alloc] initWithFrame:CGRectMake(18, 16, 200, 24)];
    self.statusTitle.text = @"Feed is OFF";
    self.statusTitle.font = [UIFont systemFontOfSize:19 weight:UIFontWeightBold];
    self.statusTitle.textColor = [UIColor whiteColor];
    [self.statusCard addSubview:self.statusTitle];

    self.statusDetail = [[UILabel alloc] initWithFrame:CGRectMake(18, 44, 220, 32)];
    self.statusDetail.font = [UIFont systemFontOfSize:12];
    self.statusDetail.textColor = [UIColor colorWithWhite:0.65 alpha:1];
    self.statusDetail.numberOfLines = 2;
    [self.statusCard addSubview:self.statusDetail];

    self.bigSwitch = [[UISwitch alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    self.bigSwitch.onTintColor = NEON;
    self.bigSwitch.transform = CGAffineTransformMakeScale(1.15, 1.15);
    self.bigSwitch.center = CGPointMake(W - 2 * pad - 40, 46);
    [self.bigSwitch addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [self.statusCard addSubview:self.bigSwitch];

    y = self.statusCard.frame.origin.y + 92 + 16;

    // ---- source card
    UIView *srcCard = [self cardAtY:y height:334];
    [self label:@"Feed source" bold:YES atX:18 y:14 inView:srcCard];

    self.seg = [[UISegmentedControl alloc] initWithItems:@[@"Video", @"Photo", @"Stream"]];
    self.seg.frame = CGRectMake(18, 44, srcCard.frame.size.width - 36, 34);
    self.seg.selectedSegmentTintColor = NEON;
    [self.seg setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor whiteColor]} forState:UIControlStateNormal];
    [self.seg setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor blackColor]} forState:UIControlStateSelected];
    [self.seg addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [srcCard addSubview:self.seg];

    self.pickVideoBtn = [self button:@"⬆  Choose video from Photos…" y:94 inView:srcCard];
    self.pickPhotoBtn = [self button:@"⬆  Choose photo from Photos…" y:140 inView:srcCard];

    self.videoFileLabel = [self label:@"No file selected" bold:NO atX:18 y:186 inView:srcCard];
    self.videoFileLabel.font = [UIFont systemFontOfSize:11];
    self.videoFileLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1];

    self.urlField = [[UITextField alloc] initWithFrame:CGRectMake(18, 182, srcCard.frame.size.width - 36, 38)];
    self.urlField.placeholder = @"http://192.168.x.x:47789/stream";
    self.urlField.backgroundColor = ROWC;
    self.urlField.textColor = [UIColor whiteColor];
    self.urlField.keyboardType = UIKeyboardTypeURL;
    self.urlField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.urlField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.urlField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
    self.urlField.leftViewMode = UITextFieldViewModeAlways;
    self.urlField.layer.cornerRadius = 10;
    [srcCard addSubview:self.urlField];

    self.applyURLBtn = [self button:@"Connect PC stream" y:232 inView:srcCard];

    y = srcCard.frame.origin.y + 334 + 16;

    // ---- framing card
    UIView *frmCard = [self cardAtY:y height:236];
    [self label:@"Framing — position, zoom, mirror" bold:YES atX:18 y:14 inView:frmCard];

    CGFloat ax = 18, ay = 48;
    self.upBtn = [self miniButton:@"↑" frame:CGRectMake(ax + 42, ay, 42, 34) inView:frmCard];
    self.leftBtn = [self miniButton:@"←" frame:CGRectMake(ax, ay + 38, 42, 34) inView:frmCard];
    self.centerBtn = [self miniButton:@"⌂" frame:CGRectMake(ax + 42, ay + 38, 42, 34) inView:frmCard];
    self.rightBtn = [self miniButton:@"→" frame:CGRectMake(ax + 84, ay + 38, 42, 34) inView:frmCard];
    self.downBtn = [self miniButton:@"↓" frame:CGRectMake(ax + 42, ay + 76, 42, 34) inView:frmCard];

    CGFloat zx = ax + 150;
    UILabel *zl = [self label:@"Zoom" bold:NO atX:zx y:ay inView:frmCard];
    zl.font = [UIFont systemFontOfSize:12];
    self.zoomSlider = [[UISlider alloc] initWithFrame:CGRectMake(zx, ay + 24, frmCard.frame.size.width - zx - 18, 30)];
    self.zoomSlider.minimumValue = 1.0; self.zoomSlider.maximumValue = 3.0;
    self.zoomSlider.minimumTrackTintColor = NEON;
    [self.zoomSlider addTarget:self action:@selector(zoomChanged) forControlEvents:UIControlEventValueChanged];
    [frmCard addSubview:self.zoomSlider];

    self.zoomLabel = [self label:@"1.00x" bold:NO atX:zx y:ay + 56 inView:frmCard];
    self.zoomLabel.font = [UIFont systemFontOfSize:11];
    self.zoomLabel.textColor = [UIColor colorWithWhite:0.7 alpha:1];

    UILabel *ml = [self label:@"Mirror ⇄" bold:NO atX:zx y:ay + 92 inView:frmCard];
    ml.font = [UIFont systemFontOfSize:12];
    self.mirrorSw = [[UISwitch alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    self.mirrorSw.onTintColor = NEON;
    self.mirrorSw.center = CGPointMake(frmCard.frame.size.width - 44, ay + 100);
    [self.mirrorSw addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [frmCard addSubview:self.mirrorSw];

    UILabel *hintA = [[UILabel alloc] initWithFrame:CGRectMake(ax, ay + 120, frmCard.frame.size.width - 36, 40)];
    hintA.text = @"Arrows nudge the image · ⌂ centers it";
    hintA.font = [UIFont systemFontOfSize:10];
    hintA.textColor = [UIColor colorWithWhite:0.5 alpha:1];
    [frmCard addSubview:hintA];

    y = frmCard.frame.origin.y + 236 + 16;

    // ---- filters card
    UIView *fltCard = [self cardAtY:y height:210];
    [self label:@"Filters" bold:YES atX:18 y:14 inView:fltCard];

    CGFloat fy = 48;
    UILabel *bl = [self label:@"Brightness" bold:NO atX:18 y:fy inView:fltCard];
    bl.font = [UIFont systemFontOfSize:12];
    self.bMinusBtn = [self miniButton:@"−" frame:CGRectMake(fltCard.frame.size.width - 122, fy - 4, 34, 30) inView:fltCard];
    self.brightLabel = [self label:@"0" bold:NO atX:fltCard.frame.size.width - 84 y:fy inView:fltCard];
    self.brightLabel.font = [UIFont systemFontOfSize:12];
    self.brightLabel.textAlignment = NSTextAlignmentCenter;
    self.bPlusBtn = [self miniButton:@"+" frame:CGRectMake(fltCard.frame.size.width - 52, fy - 4, 34, 30) inView:fltCard];

    self.contrastSlider = [self sliderIn:fltCard name:@"Contrast" min:0.6 max:1.4 y:&fy sel:@selector(filterChanged) labelKey:nil];
    self.satSlider = [self sliderIn:fltCard name:@"Color" min:0.0 max:2.0 y:&fy sel:@selector(filterChanged) labelKey:nil];

    y = fltCard.frame.origin.y + 210 + 16;

    // ---- motion & realism card
    UIView *motCard = [self cardAtY:y height:270];
    [self label:@"Motion & camera realism" bold:YES atX:18 y:14 inView:motCard];

    CGFloat my = 46;
    UILabel *shl = [self label:@"Hand-held shake" bold:NO atX:18 y:my inView:motCard];
    shl.font = [UIFont systemFontOfSize:12];
    self.shakeSw = [[UISwitch alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    self.shakeSw.onTintColor = NEON;
    self.shakeSw.center = CGPointMake(motCard.frame.size.width - 44, my + 12);
    [self.shakeSw addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [motCard addSubview:self.shakeSw];

    self.slider = [self sliderIn:motCard name:@"Shake strength" min:0 max:1 y:&my sel:@selector(sliderChanged) labelKey:@"intensityLabel"];
    self.realismSlider = [self sliderIn:motCard name:@"Sensor grain (PRNU-like)" min:0 max:1 y:&my sel:@selector(realismChanged) labelKey:@"realismLabel"];

    UILabel *hl = [self label:@"Smart HDR look" bold:NO atX:18 y:my inView:motCard];
    hl.font = [UIFont systemFontOfSize:12];
    self.hdrSw = [[UISwitch alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    self.hdrSw.onTintColor = NEON;
    self.hdrSw.center = CGPointMake(motCard.frame.size.width - 44, my + 12);
    [self.hdrSw addTarget:self action:@selector(anyChanged) forControlEvents:UIControlEventValueChanged];
    [motCard addSubview:self.hdrSw];

    UILabel *hintR = [[UILabel alloc] initWithFrame:CGRectMake(18, my + 34, motCard.frame.size.width - 36, 44)];
    hintR.text = @"Grain adds per-frame sensor noise, a fixed PRNU-like pattern and faint color noise so the feed looks captured, not digital.";
    hintR.font = [UIFont systemFontOfSize:10];
    hintR.textColor = [UIColor colorWithWhite:0.5 alpha:1];
    hintR.numberOfLines = 0;
    [motCard addSubview:hintR];

    y = motCard.frame.origin.y + 270 + 16;

    // ---- cameras card
    UIView *camCard = [self cardAtY:y height:120];
    [self label:@"Cameras to replace" bold:YES atX:18 y:14 inView:camCard];

    UILabel *fLbl = [self label:@"Front camera" bold:NO atX:18 y:52 inView:camCard];
    fLbl.font = [UIFont systemFontOfSize:14];
    UISwitch *fsw = [[UISwitch alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    fsw.onTintColor = NEON;
    fsw.center = CGPointMake(camCard.frame.size.width - 40, 60);
    [camCard addSubview:fsw];

    UILabel *bLbl = [self label:@"Back camera" bold:NO atX:18 y:82 inView:camCard];
    bLbl.font = [UIFont systemFontOfSize:14];
    UISwitch *bsw = [[UISwitch alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
    bsw.onTintColor = NEON;
    bsw.center = CGPointMake(camCard.frame.size.width - 40, 90);
    [camCard addSubview:bsw];
    y = camCard.frame.origin.y + 120 + 16;

    // ---- help card
    UIView *helpCard = [self cardAtY:y height:186];
    [self label:@"How to use" bold:YES atX:18 y:14 inView:helpCard];
    UILabel *help = [[UILabel alloc] initWithFrame:CGRectMake(18, 42, helpCard.frame.size.width - 36, 140)];
    help.text = @"• Pick a video or photo, then flip the switch ON\n• Open any app — a round bubble on the right edge is always there: tap it for quick settings\n• Drag the bubble vertically, tap Vol ↑ then ↓ to toggle the menu too\n• Arrows move the image, slider zooms, − / + set brightness\n• Grain + HDR make the feed look like real iPhone camera output";
    help.font = [UIFont systemFontOfSize:12];
    help.textColor = [UIColor colorWithWhite:0.7 alpha:1];
    help.numberOfLines = 0;
    [helpCard addSubview:help];
    y = helpCard.frame.origin.y + 186 + 16;

    self.helperLabel = [[UILabel alloc] initWithFrame:CGRectMake(pad, y, W - 2 * pad, 30)];
    self.helperLabel.textAlignment = NSTextAlignmentCenter;
    self.helperLabel.font = [UIFont systemFontOfSize:11];
    self.helperLabel.textColor = [UIColor colorWithWhite:0.45 alpha:1];
    self.helperLabel.text = @"checking helper…";
    [self.scroll addSubview:self.helperLabel];

    self.scroll.contentSize = CGSizeMake(W, y + 60);

    // actions
    [self.pickVideoBtn addTarget:self action:@selector(pickVideoTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.pickPhotoBtn addTarget:self action:@selector(pickPhotoTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.applyURLBtn addTarget:self action:@selector(applyURLTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.upBtn addTarget:self action:@selector(nudgeUp) forControlEvents:UIControlEventTouchUpInside];
    [self.downBtn addTarget:self action:@selector(nudgeDown) forControlEvents:UIControlEventTouchUpInside];
    [self.leftBtn addTarget:self action:@selector(nudgeLeft) forControlEvents:UIControlEventTouchUpInside];
    [self.rightBtn addTarget:self action:@selector(nudgeRight) forControlEvents:UIControlEventTouchUpInside];
    [self.centerBtn addTarget:self action:@selector(centerTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.bMinusBtn addTarget:self action:@selector(brightnessMinus) forControlEvents:UIControlEventTouchUpInside];
    [self.bPlusBtn addTarget:self action:@selector(brightnessPlus) forControlEvents:UIControlEventTouchUpInside];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshUI) name:UIApplicationDidBecomeActiveNotification object:nil];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self ensureMediaDir];
    [self refreshUI];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIView *)cardAtY:(CGFloat)y height:(CGFloat)h {
    CGFloat W = [UIScreen mainScreen].bounds.size.width;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(18, y, W - 36, h)];
    card.backgroundColor = CARD;
    card.layer.cornerRadius = 18;
    [self.scroll addSubview:card];
    return card;
}

- (UILabel *)label:(NSString *)text bold:(BOOL)bold atX:(CGFloat)x y:(CGFloat)y inView:(UIView *)parent {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(x, y, parent.frame.size.width - x - 18, 24)];
    l.text = text;
    l.font = bold ? [UIFont systemFontOfSize:16 weight:UIFontWeightBold] : [UIFont systemFontOfSize:13];
    l.textColor = [UIColor whiteColor];
    [parent addSubview:l];
    return l;
}

- (UIButton *)button:(NSString *)title y:(CGFloat)y inView:(UIView *)parent {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = CGRectMake(18, y, parent.frame.size.width - 36, 40);
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    [b setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
    b.backgroundColor = NEON;
    b.layer.cornerRadius = 12;
    [parent addSubview:b];
    return b;
}

- (UIButton *)miniButton:(NSString *)title frame:(CGRect)f inView:(UIView *)parent {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = f;
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.backgroundColor = ROWC;
    b.layer.cornerRadius = 10;
    [parent addSubview:b];
    return b;
}

- (UISlider *)sliderIn:(UIView *)card name:(NSString *)name min:(CGFloat)minv max:(CGFloat)maxv
               y:(CGFloat *)y sel:(SEL)sel labelKey:(NSString *)labelKey {
    CGFloat cw = card.frame.size.width;
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(18, *y, 160, 16)];
    l.text = name;
    l.font = [UIFont systemFontOfSize:12];
    l.textColor = [UIColor whiteColor];
    [card addSubview:l];

    UISlider *s = [[UISlider alloc] initWithFrame:CGRectMake(18, *y + 18, cw - 90, 30)];
    s.minimumValue = minv; s.maximumValue = maxv;
    s.minimumTrackTintColor = NEON;
    [s addTarget:self action:sel forControlEvents:UIControlEventValueChanged];
    [card addSubview:s];

    if (labelKey.length) {
        UILabel *v = [[UILabel alloc] initWithFrame:CGRectMake(cw - 66, *y + 18, 48, 24)];
        v.font = [UIFont systemFontOfSize:11];
        v.textColor = [UIColor colorWithWhite:0.7 alpha:1];
        v.textAlignment = NSTextAlignmentRight;
        [card addSubview:v];
        [self setValue:v forKey:labelKey];
    }
    *y += 56;
    return s;
}

#pragma mark - config

- (void)ensureMediaDir {
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:@PC_MEDIA_DIR]) {
        [fm createDirectoryAtPath:@PC_MEDIA_DIR withIntermediateDirectories:YES attributes:nil error:nil];
    }
}

- (void)refreshUI {
    dispatch_async(dispatch_get_global_queue(2, 0), ^{
        PCConfig *cfg = [PCIPC getConfig];
        BOOL helperOk = cfg != nil;
        if (!cfg) cfg = [PCConfig configWithDictionary:[self readConfigDirect]];
        dispatch_async(dispatch_get_main_queue(), ^{
            [self applyConfigToUI:cfg helperOk:helperOk];
        });
    });
}

- (NSDictionary *)readConfigDirect {
    NSData *d = [NSData dataWithContentsOfFile:@PC_CONFIG_PATH];
    if (!d) return nil;
    id obj = [NSPropertyListSerialization propertyListWithData:d options:0 format:nil error:nil];
    return [obj isKindOfClass:[NSDictionary class]] ? obj : nil;
}

- (void)applyConfigToUI:(PCConfig *)cfg helperOk:(BOOL)ok {
    self.bigSwitch.on = cfg.enabled;
    self.statusTitle.text = cfg.enabled ? @"Feed is ON" : @"Feed is OFF";
    self.statusTitle.textColor = cfg.enabled ? NEON : [UIColor whiteColor];
    self.statusDetail.text = [NSString stringWithFormat:@"Source: %@\nZoom %.2fx · Mirror %@ · Grain %.0f%%",
        cfg.mode, cfg.zoom, cfg.mirror ? @"ON" : @"off", cfg.realism * 100.0];

    if ([cfg.mode isEqualToString:PCModePhoto]) self.seg.selectedSegmentIndex = 1;
    else if ([cfg.mode isEqualToString:PCModeStream]) self.seg.selectedSegmentIndex = 2;
    else self.seg.selectedSegmentIndex = 0;

    self.urlField.text = cfg.streamURL;
    self.slider.value = cfg.intensity;
    self.intensityLabel.text = [NSString stringWithFormat:@"%.0f%%", cfg.intensity * 100.0];
    self.realismSlider.value = cfg.realism;
    self.realismLabel.text = [NSString stringWithFormat:@"%.0f%%", cfg.realism * 100.0];
    self.zoomSlider.value = cfg.zoom;
    self.zoomLabel.text = [NSString stringWithFormat:@"%.2fx", cfg.zoom];
    self.contrastSlider.value = cfg.contrast;
    self.satSlider.value = cfg.saturation;
    self.mirrorSw.on = cfg.mirror;
    self.shakeSw.on = cfg.shake;
    self.hdrSw.on = cfg.hdrLook;
    self.currentBrightness = cfg.brightness;
    [self refreshBrightnessLabel];

    NSString *v = cfg.videoPath;
    BOOL has = v && [[NSFileManager defaultManager] fileExistsAtPath:v];
    self.videoFileLabel.text = has
        ? [NSString stringWithFormat:@"Current clip: %@", [v lastPathComponent]]
        : @"No video selected yet";

    [self updateVisibility];

    if (ok) {
        self.helperLabel.text = @"● Helper daemon running (config sync active)";
        self.helperLabel.textColor = [UIColor colorWithRed:0.4 green:0.9 blue:0.5 alpha:1];
    } else {
        self.helperLabel.text = @"⚠ Helper not reachable — settings may not sync to apps";
        self.helperLabel.textColor = [UIColor colorWithRed:0.95 green:0.7 blue:0.3 alpha:1];
    }
}

- (void)updateVisibility {
    NSInteger idx = self.seg.selectedSegmentIndex;
    self.pickVideoBtn.hidden = (idx != 0);
    self.pickPhotoBtn.hidden = (idx != 1);
    self.videoFileLabel.hidden = (idx != 0);
    self.urlField.hidden = (idx != 2);
    self.applyURLBtn.hidden = (idx != 2);
}

- (void)pushConfig:(void (^)(PCConfig *))mutate {
    dispatch_async(dispatch_get_global_queue(2, 0), ^{
        PCConfig *cfg = [PCIPC getConfig];
        if (!cfg) {
            cfg = [PCConfig configWithDictionary:[self readConfigDirect] ?: [PCConfig defaultConfig].dict];
            mutate(cfg);
            [self writeConfigDirect:cfg.dict];
            CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFSTR(PC_DARWIN_RELOAD), NULL, NULL, YES);
            return;
        }
        mutate(cfg);
        [PCIPC setConfig:cfg];
    });
}

- (void)writeConfigDirect:(NSDictionary *)dict {
    NSError *err = nil;
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:dict format:NSPropertyListBinaryFormat_v1_0 options:0 error:&err];
    if (d) [d writeToFile:@PC_CONFIG_PATH options:NSDataWritingAtomic error:&err];
}

- (void)anyChanged {
    BOOL enabled = self.bigSwitch.on;
    NSString *mode = PCModeVideo;
    if (self.seg.selectedSegmentIndex == 1) mode = PCModePhoto;
    if (self.seg.selectedSegmentIndex == 2) mode = PCModeStream;
    BOOL mirror = self.mirrorSw.on, shake = self.shakeSw.on, hdr = self.hdrSw.on;

    [self updateVisibility];
    self.statusTitle.text = enabled ? @"Feed is ON" : @"Feed is OFF";
    self.statusTitle.textColor = enabled ? NEON : [UIColor whiteColor];

    [self pushConfig:^(PCConfig *cfg) {
        cfg.enabled = enabled;
        cfg.mode = mode;
        cfg.mirror = mirror;
        cfg.shake = shake;
        cfg.hdrLook = hdr;
    }];
}

- (void)nudge:(double)dx dy:(double)dy {
    static CGFloat ox = 0, oy = 0;
    ox = PCClamp(ox + dx, -0.12, 0.12);
    oy = PCClamp(oy + dy, -0.12, 0.12);
    [self pushConfig:^(PCConfig *cfg) {
        cfg.offsetX = ox;
        cfg.offsetY = oy;
    }];
}

- (void)nudgeUp    { [self nudge:0 dy: 0.02]; }
- (void)nudgeDown  { [self nudge:0 dy:-0.02]; }
- (void)nudgeLeft  { [self nudge:-0.02 dy:0]; }
- (void)nudgeRight { [self nudge: 0.02 dy:0]; }

- (void)centerTapped {
    [self pushConfig:^(PCConfig *cfg) { cfg.offsetX = 0; cfg.offsetY = 0; }];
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
    self.brightLabel.text = [NSString stringWithFormat:@"%+.0f", self.currentBrightness * 20.0];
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

- (void)applyURLTapped {
    [self.urlField resignFirstResponder];
    NSString *url = [self.urlField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!url.length) return;
    if (![url.lowercaseString hasPrefix:@"http"]) url = [@"http://" stringByAppendingString:url];
    self.seg.selectedSegmentIndex = 2;
    self.bigSwitch.on = YES;
    [self anyChanged];
    [self pushConfig:^(PCConfig *cfg) {
        cfg.streamURL = url;
        cfg.mode = PCModeStream;
        cfg.enabled = YES;
    }];
}

#pragma mark - picking

- (void)pickVideoTapped { [self beginPickWithType:@"video"]; }
- (void)pickPhotoTapped { [self beginPickWithType:@"photo"]; }

- (void)beginPickWithType:(NSString *)type {
    dispatch_async(dispatch_get_main_queue(), ^{
        PHPickerConfiguration *conf = [[PHPickerConfiguration alloc] init];
        conf.selectionLimit = 1;
        if ([type isEqualToString:@"photo"]) {
            conf.filter = [PHPickerFilter imagesFilter];
        } else {
            conf.filter = [PHPickerFilter videosFilter];
        }
        PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:conf];
        picker.delegate = self;
        self.pickType = [type copy] ?: @"video";
        [self presentViewController:picker animated:YES completion:nil];
    });
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results API_AVAILABLE(ios(14)) {
    PHPickerResult *result = [results firstObject];
    if (!result) {
        [picker dismissViewControllerAnimated:YES completion:nil];
        return;
    }

    BOOL wantVideo = [self.pickType isEqualToString:@"video"];
    NSItemProvider *provider = result.itemProvider;

    [picker dismissViewControllerAnimated:YES completion:nil];

    void (^failBlock)(void) = ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Couldn't load file"
                                                                           message:@"Please try another item."
                                                                    preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:alert animated:YES completion:nil];
        });
    };

    if (wantVideo) {
        [provider loadFileRepresentationForTypeIdentifier:UTTypeMovie.identifier
                                       completionHandler:^(NSURL *url, NSError *error) {
            if (!url) { failBlock(); return; }
            NSString *ext = url.pathExtension ?: @"mp4";
            if (!ext.length) ext = @"mp4";
            NSString *dest = [NSString stringWithFormat:@"%@/clip.%@", @PC_MEDIA_DIR, ext];
            NSFileManager *fm = [NSFileManager defaultManager];
            [fm removeItemAtPath:dest error:nil];
            if (![fm copyItemAtPath:url.path toPath:dest error:nil]) { failBlock(); return; }
            [self afterPickedFile:dest mode:PCModeVideo];
        }];
    } else {
        [provider loadFileRepresentationForTypeIdentifier:UTTypeImage.identifier
                                       completionHandler:^(NSURL *url, NSError *error) {
            if (!url) { failBlock(); return; }
            NSString *ext = url.pathExtension ?: @"jpg";
            if (!ext.length) ext = @"jpg";
            NSString *dest = [NSString stringWithFormat:@"%@/photo.%@", @PC_MEDIA_DIR, ext];
            NSFileManager *fm = [NSFileManager defaultManager];
            [fm removeItemAtPath:dest error:nil];
            if (![fm copyItemAtPath:url.path toPath:dest error:nil]) { failBlock(); return; }
            [self afterPickedFile:dest mode:PCModePhoto];
        }];
    }
}

- (void)afterPickedFile:(NSString *)dest mode:(NSString *)mode {
    dispatch_async(dispatch_get_main_queue(), ^{
        if ([mode isEqualToString:PCModeVideo]) self.seg.selectedSegmentIndex = 0;
        else self.seg.selectedSegmentIndex = 1;
        self.bigSwitch.on = YES;
        [self anyChanged];
        [self pushConfig:^(PCConfig *cfg) {
            if ([mode isEqualToString:PCModeVideo]) cfg.videoPath = dest;
            else cfg.photoPath = dest;
            cfg.mode = mode;
            cfg.enabled = YES;
        }];
        [self refreshUI];
    });
}

@end
