#import "FFESP.h"
#import "FFConfig.h"
#import "FFSettings.h"
#import "FFGame.h"
#import "FFLog.h"

@interface FFESPView () {
    CADisplayLink *_link;
    NSTimer *_refreshTimer;
    NSArray<FFPlayer *> *_snapshot;
    dispatch_queue_t _q;
}
@end

@implementation FFESPView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = NO;
        self.opaque = NO;
        self.clearsContextBeforeDrawing = YES;
        _q = dispatch_queue_create("as.esp.refresh", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)start {
    if (_link) return;
    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
    _link.preferredFramesPerSecond = 60;
    [_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];

    _refreshTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 / 20.0 target:self
                                                  selector:@selector(refresh:) userInfo:nil repeats:YES];
    FFLOG(@"ESP: bắt đầu vẽ");
}

- (void)stop {
    [_link invalidate]; _link = nil;
    [_refreshTimer invalidate]; _refreshTimer = nil;
    _snapshot = nil;
    [self setNeedsDisplay];
    FFLOG(@"ESP: dừng");
}

// timer chạy trên main runloop → đọc dữ liệu game ngay trên main thread.
// il2cpp_runtime_invoke không an toàn khi gọi từ thread lạ, nên đừng đổi chỗ này.
- (void)refresh:(NSTimer *)t {
    if (![FFSettings shared].espEnabled) { _snapshot = @[]; return; }
    FFGame *g = [FFGame shared];
    if (!g.ready) return;
    [g refresh];
    _snapshot = [g players];
}

- (void)tick:(CADisplayLink *)l {
    [self setNeedsDisplay];
}

#pragma mark - vẽ

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;

    FFSettings *s = [FFSettings shared];
    if (!s.enabled) return;

    // vòng FOV của aimbot
    if (s.aimEnabled) {
        CGPoint c = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
        UIBezierPath *p = [UIBezierPath bezierPathWithArcCenter:c radius:s.aimFov
                                                       startAngle:0 endAngle:M_PI * 2 clockwise:YES];
        [FF_COLOR_ACCENT setStroke];
        p.lineWidth = 1.0;
        CGFloat d[2] = {4, 6};
        [p setLineDash:d count:2 phase:0];
        [p stroke];
        [p setLineDash:NULL count:0 phase:0];
    }

    if (!s.espEnabled) return;
    NSArray<FFPlayer *> *list = _snapshot;
    if (!list.count) return;

    FFPlayer *local = nil;
    for (FFPlayer *p in list) if (p.isLocal) { local = p; break; }

    NSDictionary *attrs = @{ NSFontAttributeName: [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightBold],
                             NSForegroundColorAttributeName: UIColor.whiteColor };
    NSDictionary *shadow = @{ NSFontAttributeName: [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightBold],
                              NSForegroundColorAttributeName: [UIColor colorWithWhite:0 alpha:0.85] };

    for (FFPlayer *p in list) {
        if (p.isLocal || !p.onScreen) continue;
        if (p.isDead && s.espSkipKnocked) continue;
        if (s.espMaxDist > 1.0f && p.distance > s.espMaxDist) continue;

        BOOL sameTeam = (local && p.team == local.team);
        if (sameTeam && s.espSkipTeam) continue;

        UIColor *col = sameTeam ? FF_COLOR_TEAM : FF_COLOR_ENEMY;

        CGFloat x1 = p.screenHead.x, y1 = p.screenHead.y;
        CGFloat x2 = p.screenFeet.x, y2 = p.screenFeet.y;
        CGFloat h = fabs(y2 - y1);
        if (h < 4.0f) {                       // quá xa → chỉ chấm
            [col setFill];
            UIBezierPath *dot = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(x1 - 2, y1 - 2, 4, 4)];
            [dot fill];
            continue;
        }
        CGFloat w = MAX(6.0f, h * 0.42f);
        CGFloat left = (x1 + x2) * 0.5f - w * 0.5f;
        CGFloat top = MIN(y1, y2);

        if (s.espBox) {
            UIBezierPath *box = [UIBezierPath bezierPathWithRect:CGRectMake(left, top, w, h)];
            box.lineWidth = 1.2;
            [col setStroke];
            [box stroke];
            // 4 góc cho dễ nhìn
            CGFloat k = MIN(w, h) * 0.22f;
            UIBezierPath *corners = [UIBezierPath bezierPath];
            // góc trên-trái
            [corners moveToPoint:CGPointMake(left, top + k)];      [corners addLineToPoint:CGPointMake(left, top)];
            [corners addLineToPoint:CGPointMake(left + k, top)];
            // trên-phải
            [corners moveToPoint:CGPointMake(left + w - k, top)];  [corners addLineToPoint:CGPointMake(left + w, top)];
            [corners addLineToPoint:CGPointMake(left + w, top + k)];
            // dưới-trái
            [corners moveToPoint:CGPointMake(left, top + h - k)];  [corners addLineToPoint:CGPointMake(left, top + h)];
            [corners addLineToPoint:CGPointMake(left + k, top + h)];
            // dưới-phải
            [corners moveToPoint:CGPointMake(left + w - k, top + h)]; [corners addLineToPoint:CGPointMake(left + w, top + h)];
            [corners addLineToPoint:CGPointMake(left + w, top + h - k)];
            corners.lineWidth = 2.0;
            [corners stroke];
        }

        if (s.espHealth) {
            CGFloat bw = 3.0f, bx = left - 6.0f;
            CGFloat hp = MAX(0.0f, MIN(1.0f, p.health / 100.0f));
            UIBezierPath *bg = [UIBezierPath bezierPathWithRect:CGRectMake(bx, top, bw, h)];
            [[UIColor colorWithWhite:0 alpha:0.55] setFill]; [bg fill];
            UIBezierPath *fg = [UIBezierPath bezierPathWithRect:CGRectMake(bx, top + h * (1 - hp), bw, h * hp)];
            [[UIColor colorWithRed:(1 - hp) green:hp blue:0.25 alpha:0.95] setFill]; [fg fill];
        }

        if (s.espSkeleton) {
            UIBezierPath *sk = [UIBezierPath bezierPath];
            CGPoint headC = CGPointMake((x1 + x2) * 0.5f, top + h * 0.10f);
            CGPoint neck  = CGPointMake((x1 + x2) * 0.5f, top + h * 0.22f);
            CGPoint hip   = CGPointMake((x1 + x2) * 0.5f, top + h * 0.62f);
            [sk moveToPoint:headC]; [sk addLineToPoint:neck]; [sk addLineToPoint:hip];
            [sk moveToPoint:neck]; [sk addLineToPoint:CGPointMake(left, top + h * 0.38f)];
            [sk moveToPoint:neck]; [sk addLineToPoint:CGPointMake(left + w, top + h * 0.38f)];
            [sk moveToPoint:hip]; [sk addLineToPoint:CGPointMake(left + w * 0.22f, top + h)];
            [sk moveToPoint:hip]; [sk addLineToPoint:CGPointMake(left + w * 0.78f, top + h)];
            sk.lineWidth = 1.0;
            [[col colorWithAlphaComponent:0.8] setStroke];
            [sk stroke];
        }

        NSString *label = nil;
        if (s.espName && s.espDistance)
            label = [NSString stringWithFormat:@"%@ [%.0fm]", p.name.length ? p.name : @"?", p.distance];
        else if (s.espName)
            label = p.name.length ? p.name : @"?";
        else if (s.espDistance)
            label = [NSString stringWithFormat:@"%.0fm", p.distance];

        if (label) {
            CGSize ts = [label sizeWithAttributes:attrs];
            CGPoint tp = CGPointMake((x1 + x2) * 0.5f - ts.width * 0.5f, top - ts.height - 2);
            [label drawAtPoint:CGPointMake(tp.x + 1, tp.y + 1) withAttributes:shadow];
            [label drawAtPoint:tp withAttributes:attrs];
        }

        if (s.espLine && local && local.onScreen) {
            UIBezierPath *ln = [UIBezierPath bezierPath];
            [ln moveToPoint:CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMaxY(self.bounds))];
            [ln addLineToPoint:CGPointMake(p.screenFeet.x, p.screenFeet.y)];
            ln.lineWidth = 0.8;
            [[col colorWithAlphaComponent:0.5] setStroke];
            [ln stroke];
        }
    }
}

@end
