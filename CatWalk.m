// CatWalk.dylib — a little black cat that wanders around any app it's injected into.
// Inject with LiveContainer. Tap the cat to startle it.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

static const CGFloat kW = 90;
static const CGFloat kH = 64;

static CGFloat CWRand(CGFloat a, CGFloat b) {
    return a + (b - a) * (arc4random_uniform(10001) / 10000.0);
}

static CAShapeLayer *CWShape(UIBezierPath *path, UIColor *fill) {
    CAShapeLayer *l = [CAShapeLayer layer];
    l.path = path.CGPath;
    l.fillColor = fill.CGColor;
    l.contentsScale = UIScreen.mainScreen.scale;
    return l;
}

static UIBezierPath *CWTri(CGPoint a, CGPoint b, CGPoint c) {
    UIBezierPath *p = [UIBezierPath bezierPath];
    [p moveToPoint:a]; [p addLineToPoint:b]; [p addLineToPoint:c]; [p closePath];
    return p;
}

static CABasicAnimation *CWLoop(NSString *keyPath, id from, id to, CFTimeInterval halfCycle) {
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:keyPath];
    a.fromValue = from;
    a.toValue = to;
    a.duration = halfCycle;
    a.autoreverses = YES;
    a.repeatCount = HUGE_VALF;
    a.removedOnCompletion = NO;
    a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    return a;
}

#pragma mark - Cat

@interface CWCatView : UIView
- (void)startLife;
@end

@implementation CWCatView {
    CALayer *_rig;        // mirrored to face left/right
    CALayer *_bodyGroup;  // tilts back when sitting
    CALayer *_tail;
    CALayer *_head;
    CAShapeLayer *_eyeL, *_eyeR, *_pupilL, *_pupilR;
    CALayer *_legNF, *_legNB, *_legFF, *_legFB; // near/far, front/back
    NSUInteger _gen;      // bumps whenever the current plan is cancelled
    BOOL _sitting;
    BOOL _facingLeft;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        [self buildCat];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(wokeUp)
                                                     name:UIApplicationWillEnterForegroundNotification object:nil];
    }
    return self;
}

- (CALayer *)legAt:(CGPoint)p color:(UIColor *)c rim:(UIColor *)rim {
    CALayer *l = [CALayer layer];
    l.bounds = CGRectMake(0, 0, 7, 17);
    l.anchorPoint = CGPointMake(0.5, 0);
    l.position = p;
    l.backgroundColor = c.CGColor;
    l.cornerRadius = 3.5;
    l.borderColor = rim.CGColor;
    l.borderWidth = 0.7;
    return l;
}

- (void)buildCat {
    UIColor *fur    = [UIColor colorWithWhite:0.05 alpha:1];
    UIColor *furFar = [UIColor colorWithWhite:0.12 alpha:1];
    UIColor *rim    = [UIColor colorWithWhite:1 alpha:0.22]; // keeps her visible on dark screens
    UIColor *pink   = [UIColor colorWithRed:0.91 green:0.6 blue:0.66 alpha:1];
    UIColor *eye    = [UIColor colorWithRed:0.78 green:0.88 blue:0.31 alpha:1];

    _rig = [CALayer layer];
    _rig.frame = CGRectMake(0, 0, kW, kH);
    [self.layer addSublayer:_rig];

    // Soft ground shadow
    [_rig addSublayer:CWShape([UIBezierPath bezierPathWithOvalInRect:CGRectMake(18, 55, 56, 7)],
                              [UIColor colorWithWhite:0 alpha:0.22])];

    _bodyGroup = [CALayer layer];
    _bodyGroup.bounds = CGRectMake(0, 0, kW, kH);
    _bodyGroup.anchorPoint = CGPointMake(60.0 / kW, 48.0 / kH); // pivot near front paws
    _bodyGroup.position = CGPointMake(60, 48);
    [_rig addSublayer:_bodyGroup];

    // Tail (container so it can have a rim stroke under the fur stroke)
    _tail = [CALayer layer];
    _tail.bounds = CGRectMake(0, 0, 30, 32);
    _tail.anchorPoint = CGPointMake(1, 1);
    _tail.position = CGPointMake(24, 36);
    UIBezierPath *tp = [UIBezierPath bezierPath];
    [tp moveToPoint:CGPointMake(29, 31)];
    [tp addCurveToPoint:CGPointMake(5, 3) controlPoint1:CGPointMake(8, 32) controlPoint2:CGPointMake(-2, 14)];
    for (int i = 0; i < 2; i++) {
        CAShapeLayer *s = CWShape(tp, nil);
        s.fillColor = nil;
        s.strokeColor = (i == 0 ? rim : fur).CGColor;
        s.lineWidth = (i == 0 ? 6.6 : 5);
        s.lineCap = kCALineCapRound;
        [_tail addSublayer:s];
    }
    [_bodyGroup addSublayer:_tail];

    // Legs sit behind the body so only the lower parts show
    _legFB = [self legAt:CGPointMake(31, 42) color:furFar rim:rim];
    _legFF = [self legAt:CGPointMake(56, 42) color:furFar rim:rim];
    _legNB = [self legAt:CGPointMake(24, 42) color:fur rim:rim];
    _legNF = [self legAt:CGPointMake(63, 42) color:fur rim:rim];
    for (CALayer *l in @[_legFB, _legFF, _legNB, _legNF]) [_bodyGroup addSublayer:l];

    CAShapeLayer *body = CWShape([UIBezierPath bezierPathWithOvalInRect:CGRectMake(16, 24, 54, 26)], fur);
    body.strokeColor = rim.CGColor; body.lineWidth = 0.8;
    [_bodyGroup addSublayer:body];

    // Head
    _head = [CALayer layer];
    _head.bounds = CGRectMake(0, 0, 30, 30);
    _head.position = CGPointMake(71, 24);
    [_bodyGroup addSublayer:_head];

    for (UIBezierPath *ear in @[CWTri(CGPointMake(3, 12), CGPointMake(5, -7), CGPointMake(15, 4)),
                                CWTri(CGPointMake(15, 4), CGPointMake(26, -6), CGPointMake(28, 13))]) {
        CAShapeLayer *e = CWShape(ear, fur);
        e.strokeColor = rim.CGColor; e.lineWidth = 0.8; e.lineJoin = kCALineJoinRound;
        [_head addSublayer:e];
    }
    for (UIBezierPath *inner in @[CWTri(CGPointMake(6, 7), CGPointMake(6.5, -3), CGPointMake(12, 3)),
                                  CWTri(CGPointMake(18, 3), CGPointMake(24.5, -2), CGPointMake(25, 7))]) {
        CAShapeLayer *e = CWShape(inner, [pink colorWithAlphaComponent:0.75]);
        [_head addSublayer:e];
    }

    CAShapeLayer *face = CWShape([UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, 30, 30)], fur);
    face.strokeColor = rim.CGColor; face.lineWidth = 0.8;
    [_head addSublayer:face];

    CGFloat eyeX[2] = { 11, 20 };
    for (int i = 0; i < 2; i++) {
        CAShapeLayer *e = CWShape([UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, 7, 8)], eye);
        e.bounds = CGRectMake(0, 0, 7, 8);
        e.position = CGPointMake(eyeX[i] + 3.5, 14);
        CAShapeLayer *p = CWShape([UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, 1.8, 6)], UIColor.blackColor);
        p.bounds = CGRectMake(0, 0, 1.8, 6);
        p.position = CGPointMake(4.2, 4);
        [e addSublayer:p];
        [_head addSublayer:e];
        if (i == 0) { _eyeL = e; _pupilL = p; } else { _eyeR = e; _pupilR = p; }
    }

    [_head addSublayer:CWShape(CWTri(CGPointMake(26.5, 19), CGPointMake(29.5, 19), CGPointMake(28.2, 21.2)), pink)];

    UIBezierPath *wh = [UIBezierPath bezierPath];
    [wh moveToPoint:CGPointMake(25, 21)]; [wh addLineToPoint:CGPointMake(37, 18)];
    [wh moveToPoint:CGPointMake(25, 22)]; [wh addLineToPoint:CGPointMake(38, 23)];
    [wh moveToPoint:CGPointMake(25, 23)]; [wh addLineToPoint:CGPointMake(36, 27)];
    CAShapeLayer *whiskers = CWShape(wh, nil);
    whiskers.fillColor = nil;
    whiskers.strokeColor = [UIColor colorWithWhite:0.65 alpha:0.7].CGColor;
    whiskers.lineWidth = 0.6;
    [_head addSublayer:whiskers];
}

#pragma mark Helpers

- (void)after:(NSTimeInterval)t do:(void (^)(void))block {
    NSUInteger g = _gen;
    __weak CWCatView *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CWCatView *s = ws;
        if (!s || s->_gen != g) return;
        block();
    });
}

- (CGPoint)currentCenter {
    CALayer *p = self.layer.presentationLayer;
    return p ? p.position : self.center;
}

- (void)setFacingLeft:(BOOL)left {
    if (left == _facingLeft) return;
    _facingLeft = left;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _rig.transform = left ? CATransform3DMakeScale(-1, 1, 1) : CATransform3DIdentity;
    [CATransaction commit];
}

#pragma mark Animations

- (void)swayTail:(CFTimeInterval)half amount:(CGFloat)a {
    [_tail addAnimation:CWLoop(@"transform.rotation.z", @(-a), @(a), half) forKey:@"sway"];
}

- (void)startLegs:(CFTimeInterval)stride {
    for (CALayer *l in @[_legNF, _legFB])
        [l addAnimation:CWLoop(@"transform.rotation.z", @(-0.5), @(0.5), stride / 2) forKey:@"walk"];
    for (CALayer *l in @[_legFF, _legNB])
        [l addAnimation:CWLoop(@"transform.rotation.z", @(0.5), @(-0.5), stride / 2) forKey:@"walk"];
    [_bodyGroup addAnimation:CWLoop(@"transform.translation.y", @0, @(-1.8), stride / 4) forKey:@"bob"];
}

- (void)stopLegs {
    for (CALayer *l in @[_legNF, _legFB, _legFF, _legNB]) [l removeAnimationForKey:@"walk"];
    [_bodyGroup removeAnimationForKey:@"bob"];
}

- (void)blink {
    CAKeyframeAnimation *k = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale.y"];
    k.values = @[@1, @0.1, @1];
    k.duration = 0.18;
    [_eyeL addAnimation:k forKey:@"blink"];
    [_eyeR addAnimation:k forKey:@"blink"];
}

- (void)scheduleBlink {
    __weak CWCatView *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(CWRand(2.0, 5.5) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CWCatView *s = ws;
        if (!s) return;
        [s blink];
        [s scheduleBlink];
    });
}

- (void)lookAround {
    CAKeyframeAnimation *k = [CAKeyframeAnimation animationWithKeyPath:@"transform.rotation.z"];
    k.values = @[@0, @0.22, @0.22, @(-0.18), @(-0.18), @0];
    k.keyTimes = @[@0, @0.15, @0.45, @0.6, @0.85, @1];
    k.duration = 2.2;
    [_head addAnimation:k forKey:@"look"];
}

- (void)sit {
    if (_sitting) return;
    _sitting = YES;
    [CATransaction begin];
    [CATransaction setAnimationDuration:0.35];
    _bodyGroup.transform = CATransform3DMakeRotation(-0.2, 0, 0, 1);
    _legNB.transform = CATransform3DMakeScale(1, 0.3, 1);
    _legFB.transform = CATransform3DMakeScale(1, 0.3, 1);
    [CATransaction commit];
    [self swayTail:1.2 amount:0.12];
}

- (void)resetPoseAnimated:(BOOL)animated {
    _sitting = NO;
    [CATransaction begin];
    if (animated) [CATransaction setAnimationDuration:0.3]; else [CATransaction setDisableActions:YES];
    _bodyGroup.transform = CATransform3DIdentity;
    _legNB.transform = CATransform3DIdentity;
    _legFB.transform = CATransform3DIdentity;
    [CATransaction commit];
}

- (void)standThen:(void (^)(void))then {
    if (!_sitting) { then(); return; }
    [self resetPoseAnimated:YES];
    [self after:0.3 do:then];
}

#pragma mark Brain

- (void)startLife {
    [self swayTail:0.8 amount:0.22];
    [self scheduleBlink];
    [self after:0.8 do:^{ [self walkSomewhereRunning:NO]; }];
}

- (void)idleThenDecide {
    uint32_t r = arc4random_uniform(100);
    if (r < 35) {
        [self sit];
        [self after:CWRand(3, 7) do:^{
            [self standThen:^{ [self walkSomewhereRunning:NO]; }];
        }];
    } else if (r < 55) {
        [self lookAround];
        [self after:2.4 do:^{ [self walkSomewhereRunning:NO]; }];
    } else {
        [self after:CWRand(0.8, 2.5) do:^{ [self walkSomewhereRunning:NO]; }];
    }
}

- (void)walkSomewhereRunning:(BOOL)run {
    UIView *sv = self.superview;
    if (!sv) return;
    CGRect area = CGRectInset(UIEdgeInsetsInsetRect(sv.bounds, sv.safeAreaInsets), kW / 2 + 4, kH / 2 + 4);
    if (CGRectIsEmpty(area) || CGRectIsNull(area)) area = CGRectMake(CGRectGetMidX(sv.bounds), CGRectGetMidY(sv.bounds), 1, 1);
    CGPoint from = [self currentCenter];
    CGPoint to = from;
    CGFloat minDist = run ? 160 : 80;
    for (int i = 0; i < 10; i++) {
        to = CGPointMake(CWRand(CGRectGetMinX(area), CGRectGetMaxX(area)),
                         CWRand(CGRectGetMinY(area), CGRectGetMaxY(area)));
        if (hypot(to.x - from.x, to.y - from.y) > minDist) break;
    }
    [self moveTo:to running:run];
}

- (void)moveTo:(CGPoint)to running:(BOOL)run {
    _gen++;
    CGPoint from = [self currentCenter];
    [self.layer removeAllAnimations];
    self.center = from;
    if (fabs(to.x - from.x) > 2) [self setFacingLeft:(to.x < from.x)];

    CGFloat speed = run ? 240 : 58;
    NSTimeInterval d = MAX(0.2, hypot(to.x - from.x, to.y - from.y) / speed);
    [self startLegs:(run ? 0.18 : 0.45)];
    [self swayTail:(run ? 0.12 : 0.45) amount:(run ? 0.12 : 0.18)];

    NSUInteger g = _gen;
    [UIView animateWithDuration:d delay:0
                        options:UIViewAnimationOptionCurveLinear | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ self.center = to; }
                     completion:^(BOOL finished) {
        if (self->_gen != g) return;
        [self stopLegs];
        [self swayTail:0.8 amount:0.22];
        [self idleThenDecide];
    }];
}

- (void)startle {
    _gen++;
    CGPoint here = [self currentCenter];
    [self.layer removeAllAnimations];
    self.center = here;
    [self stopLegs];
    [self resetPoseAnimated:NO];

    CAKeyframeAnimation *hop = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.y"];
    hop.values = @[@0, @(-16), @0];
    hop.keyTimes = @[@0, @0.45, @1];
    hop.timingFunctions = @[[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut],
                            [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn]];
    hop.duration = 0.32;
    [_rig addAnimation:hop forKey:@"hop"];

    CAKeyframeAnimation *wide = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
    wide.values = @[@1, @1.3, @1.3, @1];
    wide.duration = 0.7;
    [_eyeL addAnimation:wide forKey:@"wide"];
    [_eyeR addAnimation:wide forKey:@"wide"];

    CAKeyframeAnimation *dilate = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale.x"];
    dilate.values = @[@1, @2.6, @2.6, @1];
    dilate.duration = 1.2;
    [_pupilL addAnimation:dilate forKey:@"dilate"];
    [_pupilR addAnimation:dilate forKey:@"dilate"];

    [self after:0.32 do:^{ [self walkSomewhereRunning:YES]; }];
}

- (void)wokeUp {
    _gen++;
    [self stopLegs];
    [self swayTail:0.8 amount:0.22];
    [self idleThenDecide];
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self startle];
}

@end

#pragma mark - Overlay window

@interface CWWindow : UIWindow
@property (nonatomic, weak) UIView *catView;
@end

@implementation CWWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *cat = self.catView;
    if (!cat || !cat.superview) return nil;
    // The model layer is already at the walk destination; test where she actually is on screen.
    CALayer *pres = cat.layer.presentationLayer ?: cat.layer;
    CGPoint p = [self convertPoint:point toView:cat.superview];
    return CGRectContainsPoint(CGRectInset(pres.frame, -6, -6), p) ? cat : nil;
}
- (BOOL)canBecomeKeyWindow { return NO; }
@end

@interface CWRootViewController : UIViewController
@end

@implementation CWRootViewController
- (void)loadView {
    UIView *v = [[UIView alloc] init];
    v.backgroundColor = UIColor.clearColor;
    self.view = v;
}

// Let the host app keep control of the status bar and rotation.
- (UIViewController *)appVC {
    for (UIWindow *w in self.view.window.windowScene.windows) {
        if (w == self.view.window || w.hidden || !w.isKeyWindow) continue;
        UIViewController *vc = w.rootViewController;
        while (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) vc = vc.presentedViewController;
        return vc;
    }
    return nil;
}
- (UIStatusBarStyle)preferredStatusBarStyle {
    UIViewController *vc = [self appVC], *c;
    while ((c = vc.childViewControllerForStatusBarStyle)) vc = c;
    return vc ? vc.preferredStatusBarStyle : UIStatusBarStyleDefault;
}
- (BOOL)prefersStatusBarHidden {
    UIViewController *vc = [self appVC], *c;
    while ((c = vc.childViewControllerForStatusBarHidden)) vc = c;
    return vc ? vc.prefersStatusBarHidden : NO;
}
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    UIViewController *vc = [self appVC];
    return vc ? vc.supportedInterfaceOrientations : UIInterfaceOrientationMaskAll;
}
- (BOOL)shouldAutorotate {
    UIViewController *vc = [self appVC];
    return vc ? vc.shouldAutorotate : YES;
}
@end

#pragma mark - Entry point

static CWWindow *gWindow;

static void CWInstall(UIWindowScene *scene) {
    CWWindow *w = [[CWWindow alloc] initWithWindowScene:scene];
    w.frame = scene.coordinateSpace.bounds;
    w.windowLevel = UIWindowLevelAlert + 1;
    w.backgroundColor = UIColor.clearColor;
    CWRootViewController *vc = [CWRootViewController new];
    w.rootViewController = vc;
    w.hidden = NO;
    [vc.view layoutIfNeeded];

    CWCatView *cat = [[CWCatView alloc] initWithFrame:CGRectMake(0, 0, kW, kH)];
    CGRect b = vc.view.bounds;
    cat.center = CGPointMake(CGRectGetMidX(b), CGRectGetMaxY(b) - vc.view.safeAreaInsets.bottom - kH);
    [vc.view addSubview:cat];
    w.catView = cat;
    gWindow = w;
    [cat startLife];
}

static void CWTryInstall(void) {
    if (gWindow) return;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if ([s isKindOfClass:UIWindowScene.class] && s.activationState == UISceneActivationStateForegroundActive) {
            CWInstall((UIWindowScene *)s);
            return;
        }
    }
}

__attribute__((constructor)) static void CWInit(void) {
    if (![NSBundle.mainBundle.bundlePath hasSuffix:@".app"]) return; // skip extensions/daemons
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
        [nc addObserverForName:UISceneDidActivateNotification object:nil queue:NSOperationQueue.mainQueue
                    usingBlock:^(NSNotification *n) { CWTryInstall(); }];
        [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                    usingBlock:^(NSNotification *n) { CWTryInstall(); }];
        CWTryInstall();
    });
}
