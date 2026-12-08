#import "FFMenu.h"
#import "FFConfig.h"
#import "FFSettings.h"
#import "FFESP.h"
#import "FFAim.h"
#import "FFPatches.h"
#import "FFAC.h"
#import "FFLog.h"

static CGFloat ff_clampf_local(CGFloat v, CGFloat lo, CGFloat hi);

// tag của các control ↔ tên key trong FFSettings (một bảng dùng chung)
static NSMutableArray<NSString *> *gKeys = nil;
static NSInteger FFKeyTag(NSString *key) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ gKeys = [NSMutableArray array]; });
    @synchronized (gKeys) {
        NSUInteger i = [gKeys indexOfObject:key];
        if (i == NSNotFound) { [gKeys addObject:key]; i = gKeys.count - 1; }
        return 1000 + (NSInteger)i;
    }
}
static NSString *FFTagKey(NSInteger tag) {
    NSInteger i = tag - 1000;
    @synchronized (gKeys) {
        return (gKeys && i >= 0 && i < (NSInteger)gKeys.count) ? gKeys[i] : nil;
    }
}

@interface FFMenu ()
@property (nonatomic, strong) UIWindow *win;
@property (nonatomic, strong) UIView *root;
@property (nonatomic, strong) FFESPView *esp;
@property (nonatomic, strong) UIButton *btn;
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) NSTimer *guard;
@property (nonatomic, assign) BOOL panelOpen;
@end

@implementation FFMenu

+ (instancetype)shared {
    static FFMenu *m;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ m = [[FFMenu alloc] init]; });
    return m;
}

#pragma mark - window

- (UIWindowScene *)activeScene {
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]] &&
            (s.activationState == UISceneActivationStateForegroundActive ||
             s.activationState == UISceneActivationStateForegroundInactive))
            return (UIWindowScene *)s;
    }
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]]) return (UIWindowScene *)s;
    }
    return nil;
}

- (void)attach {
    if (self.win) return;

    UIWindow *w = nil;
    if (@available(iOS 13.0, *)) {
        UIWindowScene *scene = [self activeScene];
        if (scene) w = [[UIWindow alloc] initWithWindowScene:scene];
    }
    if (!w) w = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];

    w.frame = [UIScreen mainScreen].bounds;
    w.windowLevel = UIWindowLevelAlert + 100;
    w.backgroundColor = [UIColor clearColor];
    w.rootViewController = [UIViewController new];
    w.rootViewController.view.backgroundColor = [UIColor clearColor];
    w.hidden = NO;
    self.win = w;

    self.root = [[UIView alloc] initWithFrame:w.bounds];
    self.root.backgroundColor = [UIColor clearColor];
    self.root.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [w.rootViewController.view addSubview:self.root];

    // ESP phủ toàn màn hình, không nhận chạm
    self.esp = [[FFESPView alloc] initWithFrame:self.root.bounds];
    self.esp.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.root addSubview:self.esp];
    [self.esp start];

    [self buildButton];
    [self buildPanel];

    [[FFAim shared] start];

    // giám sát: quay màn hình / tắt công tắc tổng
    __weak typeof(self) weakSelf = self;
    self.guard = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
        __strong typeof(weakSelf) self2 = weakSelf;
        if (!self2) return;
        FFSettings *s = [FFSettings shared];
        if (!s.enabled) { self2.win.hidden = YES; return; }
        if (s.streamGuard && [FFAC screenIsCaptured]) { self2.win.hidden = YES; return; }
        self2.win.hidden = NO;
    }];

    FFLOG(@"menu: gắn xong vào %@", [NSBundle mainBundle].bundleIdentifier);
}

- (void)detach {
    [self.guard invalidate]; self.guard = nil;
    [self.esp stop];
    [[FFAim shared] stop];
    [FFPatches revertAll];
    self.win.hidden = YES;
    self.win = nil;
    FFLOG(@"menu: gỡ");
}

#pragma mark - nút nổi

- (void)buildButton {
    FFSettings *s = [FFSettings shared];
    CGFloat side = 46;
    CGSize scr = self.root.bounds.size;
    CGFloat x = s.btnX * scr.width;
    CGFloat y = s.btnY * scr.height;

    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(x, y, side, side);
    b.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
    b.layer.cornerRadius = side / 2;
    b.layer.borderWidth = 1.0;
    b.layer.borderColor = [FF_COLOR_ACCENT colorWithAlphaComponent:0.85].CGColor;
    b.titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightBold];
    [b setTitle:@"⚙" forState:UIControlStateNormal];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [b addTarget:self action:@selector(tapBtn) forControlEvents:UIControlEventTouchUpInside];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragBtn:)];
    [b addGestureRecognizer:pan];

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(longPress:)];
    lp.minimumPressDuration = 0.8;
    [b addGestureRecognizer:lp];

    [self.root addSubview:b];
    self.btn = b;
}

- (void)dragBtn:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:self.root];
    CGRect f = self.btn.frame;
    f.origin.x += t.x;
    f.origin.y += t.y;
    CGSize scr = self.root.bounds.size;
    f.origin.x = ff_clampf_local(f.origin.x, 4, scr.width - f.size.width - 4);
    f.origin.y = ff_clampf_local(f.origin.y, 40, scr.height - f.size.height - 4);
    self.btn.frame = f;
    [g setTranslation:CGPointZero inView:self.root];

    if (g.state == UIGestureRecognizerStateEnded) {
        FFSettings *s = [FFSettings shared];
        s.btnX = f.origin.x / scr.width;
        s.btnY = f.origin.y / scr.height;
        [s save];
    }
}

static CGFloat ff_clampf_local(CGFloat v, CGFloat lo, CGFloat hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

- (void)longPress:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    // giữ lâu = ẩn khẩn cấp 10 giây (dùng khi có người nhìn máy)
    self.win.hidden = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        FFSettings *s = [FFSettings shared];
        if (s.enabled) self.win.hidden = NO;
    });
    FFLOG(@"menu: ẩn khẩn cấp 10s");
}

- (void)tapBtn {
    [self showPanel:!self.panelOpen];
}

#pragma mark - bảng điều khiển

- (UILabel *)label:(NSString *)text size:(CGFloat)size bold:(BOOL)bold {
    UILabel *l = [UILabel new];
    l.text = text;
    l.textColor = [UIColor colorWithWhite:0.96 alpha:1];
    l.font = bold ? [UIFont systemFontOfSize:size weight:UIFontWeightSemibold]
                  : [UIFont systemFontOfSize:size];
    return l;
}

- (UIView *)sectionTitle:(NSString *)text {
    UIView *v = [UIView new];
    v.frame = CGRectMake(0, 0, 0, 26);
    UILabel *l = [self label:text size:12 bold:YES];
    l.textColor = FF_COLOR_ACCENT;
    l.frame = CGRectMake(12, 6, 260, 16);
    [v addSubview:l];
    return v;
}

- (UIView *)switchRow:(NSString *)title key:(NSString *)key {
    UIView *row = [UIView new];
    row.frame = CGRectMake(0, 0, 0, 40);
    UILabel *l = [self label:title size:14 bold:NO];
    l.frame = CGRectMake(12, 10, 200, 20);
    [row addSubview:l];

    UISwitch *sw = [UISwitch new];
    sw.onTintColor = FF_COLOR_ACCENT;
    sw.transform = CGAffineTransformMakeScale(0.78, 0.78);
    sw.frame = CGRectMake(236, 6, 51, 31);
    sw.on = [[[FFSettings shared] valueForKey:key] boolValue];
    sw.tag = FFKeyTag(key);
    [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    [row addSubview:sw];
    return row;
}

- (UIView *)sliderRow:(NSString *)title key:(NSString *)key min:(float)mn max:(float)mx {
    UIView *row = [UIView new];
    row.frame = CGRectMake(0, 0, 0, 58);

    UILabel *l = [self label:title size:13 bold:NO];
    l.frame = CGRectMake(12, 4, 210, 18);
    [row addSubview:l];

    float cur = [[[FFSettings shared] valueForKey:key] floatValue];
    UILabel *val = [self label:[NSString stringWithFormat:@"%.0f", cur] size:12 bold:YES];
    val.textColor = FF_COLOR_ACCENT;
    val.textAlignment = NSTextAlignmentRight;
    val.frame = CGRectMake(230, 4, 60, 18);
    val.tag = FFKeyTag([key stringByAppendingString:@".val"]);
    [row addSubview:val];

    UISlider *sl = [UISlider new];
    sl.frame = CGRectMake(12, 26, 278, 26);
    sl.minimumValue = mn;
    sl.maximumValue = mx;
    sl.value = cur;
    sl.minimumTrackTintColor = FF_COLOR_ACCENT;
    sl.tag = FFKeyTag(key);
    [sl addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
    [row addSubview:sl];
    return row;
}

- (UIView *)segRow:(NSString *)title key:(NSString *)key items:(NSArray<NSString *> *)items {
    UIView *row = [UIView new];
    row.frame = CGRectMake(0, 0, 0, 62);
    UILabel *l = [self label:title size:13 bold:NO];
    l.frame = CGRectMake(12, 4, 200, 18);
    [row addSubview:l];

    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:items];
    seg.frame = CGRectMake(12, 26, 278, 30);
    seg.selectedSegmentIndex = [[[FFSettings shared] valueForKey:key] integerValue];
    seg.tag = FFKeyTag(key);
    if (@available(iOS 13.0, *)) seg.selectedSegmentTintColor = FF_COLOR_ACCENT;
    [seg addTarget:self action:@selector(segChanged:) forControlEvents:UIControlEventValueChanged];
    [row addSubview:seg];
    return row;
}

- (void)switchChanged:(UISwitch *)sw {
    NSString *key = FFTagKey(sw.tag);
    if (!key) return;
    [[FFSettings shared] setValue:@(sw.on) forKey:key];
    [self applyNow];
}

- (void)sliderChanged:(UISlider *)sl {
    NSString *key = FFTagKey(sl.tag);
    if (!key) return;
    [[FFSettings shared] setValue:@(sl.value) forKey:key];
    UILabel *v = [self.panel viewWithTag:FFKeyTag([key stringByAppendingString:@".val"]]);
    v.text = [NSString stringWithFormat:@"%.0f", sl.value];
    [self applyNow];
}

- (void)segChanged:(UISegmentedControl *)sg {
    NSString *key = FFTagKey(sg.tag);
    if (!key) return;
    [[FFSettings shared] setValue:@(sg.selectedSegmentIndex) forKey:key];
    [self applyNow];
}

- (void)applyNow {
    FFSettings *s = [FFSettings shared];
    [s save];
    [FFPatches syncWithSettings:s];
}

- (void)buildPanel {
    CGFloat w = 302, h = 470;
    CGSize scr = self.root.bounds.size;
    UIView *p = [[UIView alloc] initWithFrame:CGRectMake((scr.width - w) / 2, (scr.height - h) / 2, w, h)];
    p.backgroundColor = [UIColor colorWithWhite:0.06 alpha:0.96];
    p.layer.cornerRadius = 16;
    p.layer.borderWidth = 1;
    p.layer.borderColor = [FF_COLOR_ACCENT colorWithAlphaComponent:0.5].CGColor;
    p.hidden = YES;

    // tiêu đề + nút đóng
    UILabel *title = [self label:[NSString stringWithFormat:@"AUDIO SESSION  v%@", FF_VERSION] size:14 bold:YES];
    title.frame = CGRectMake(14, 12, 220, 20);
    [p addSubview:title];

    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    close.frame = CGRectMake(w - 44, 8, 34, 30);
    [close setTitle:@"✕" forState:UIControlStateNormal];
    [close setTitleColor:[UIColor colorWithWhite:0.8 alpha:1] forState:UIControlStateNormal];
    [close addTarget:self action:@selector(tapBtn) forControlEvents:UIControlEventTouchUpInside];
    [p addSubview:close];

    UIScrollView *sv = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 40, w, h - 92)];
    sv.showsVerticalScrollIndicator = YES;
    [p addSubview:sv];
    self.scroll = sv;

    NSMutableArray<UIView *> *rows = [NSMutableArray array];
    [rows addObject:[self sectionTitle:@"ESP"]];
    [rows addObject:[self switchRow:@"Bật ESP" key:@"espEnabled"]];
    [rows addObject:[self switchRow:@"Khung (box)" key:@"espBox"]];
    [rows addObject:[self switchRow:@"Tên" key:@"espName"]];
    [rows addObject:[self switchRow:@"Máu" key:@"espHealth"]];
    [rows addObject:[self switchRow:@"Khoảng cách" key:@"espDistance"]];
    [rows addObject:[self switchRow:@"Đường nối" key:@"espLine"]];
    [rows addObject:[self switchRow:@"Skeleton" key:@"espSkeleton"]];
    [rows addObject:[self switchRow:@"Bỏ qua đồng đội" key:@"espSkipTeam"]];
    [rows addObject:[self switchRow:@"Bỏ qua người đã hạ" key:@"espSkipKnocked"]];
    [rows addObject:[self sliderRow:@"Giới hạn khoảng cách (0 = hết)" key:@"espMaxDist" min:0 max:400]];

    [rows addObject:[self sectionTitle:@"AIM"]];
    [rows addObject:[self switchRow:@"Bật aimbot" key:@"aimEnabled"]];
    [rows addObject:[self sliderRow:@"Vùng bắt (FOV px)" key:@"aimFov" min:30 max:600]];
    [rows addObject:[self sliderRow:@"Độ mượt (cao = chậm)" key:@"aimSmooth" min:1 max:20]];
    [rows addObject:[self segRow:@"Điểm ngắm" key:@"aimBone" items:@[ @"Đầu", @"Ngực", @"Thân" ]]];
    [rows addObject:[self switchRow:@"Chỉ khoá mục tiêu trong màn hình" key:@"aimVisibleCheck"]];

    [rows addObject:[self sectionTitle:@"MISC"]];
    [rows addObject:[self switchRow:@"Ẩn khi quay màn hình" key:@"streamGuard"]];
    [rows addObject:[self switchRow:@"No recoil (cần offset)" key:@"patchNoRecoil"]];
    [rows addObject:[self switchRow:@"Speed (cần offset)" key:@"patchSpeed"]];
    [rows addObject:[self sliderRow:@"Hệ số speed" key:@"speedMul" min:1.0 max:2.0]];

    CGFloat y = 4;
    for (UIView *r in rows) {
        CGRect f = r.frame;
        f.origin.x = 0;
        f.origin.y = y;
        f.size.width = w;
        r.frame = f;
        [sv addSubview:r];
        y += f.size.height;
    }
    sv.contentSize = CGSizeMake(w, y + 8);

    // footer
    CGFloat fy = h - 46;
    UIButton *save = [UIButton buttonWithType:UIButtonTypeSystem];
    save.frame = CGRectMake(w / 2 + 4, fy, (w / 2) - 16, 34);
    [save setTitle:@"Lưu & áp dụng" forState:UIControlStateNormal];
    save.backgroundColor = [FF_COLOR_ACCENT colorWithAlphaComponent:0.22];
    save.layer.cornerRadius = 8;
    [save setTitleColor:FF_COLOR_ACCENT forState:UIControlStateNormal];
    [save addTarget:self action:@selector(applyNow) forControlEvents:UIControlEventTouchUpInside];
    [p addSubview:save];

    UIButton *reset = [UIButton buttonWithType:UIButtonTypeSystem];
    reset.frame = CGRectMake(12, fy, (w / 2) - 16, 34);
    [reset setTitle:@"Mặc định" forState:UIControlStateNormal];
    reset.backgroundColor = [UIColor colorWithWhite:1 alpha:0.07];
    reset.layer.cornerRadius = 8;
    [reset setTitleColor:[UIColor colorWithWhite:0.85 alpha:1] forState:UIControlStateNormal];
    [reset addTarget:self action:@selector(resetAll) forControlEvents:UIControlEventTouchUpInside];
    [p addSubview:reset];

    [self.root addSubview:p];
    self.panel = p;

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragPanel:)];
    [title addGestureRecognizer:pan];
    title.userInteractionEnabled = YES;
}

- (void)dragPanel:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:self.root];
    CGRect f = self.panel.frame;
    f.origin.x += t.x;
    f.origin.y += t.y;
    self.panel.frame = f;
    [g setTranslation:CGPointZero inView:self.root];
}

- (void)resetAll {
    FFSettings *s = [FFSettings shared];
    [s resetDefaults];
    [s save];
    [FFPatches syncWithSettings:s];
    [self showPanel:NO];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        // dựng lại panel để các control đọc giá trị mới
        [self.panel removeFromSuperview];
        self.panel = nil;
        [self buildPanel];
        [self showPanel:YES];
    });
    FFLOG(@"menu: khôi phục mặc định");
}

- (void)showPanel:(BOOL)show {
    self.panelOpen = show;
    self.panel.hidden = !show;
    [FFSettings shared].menuVisible = show;
}

@end
