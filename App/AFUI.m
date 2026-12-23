#import "AFUI.h"
#import "AFStream.h"

static UIColor *RGB(int h) { return [UIColor colorWithRed:((h >> 16) & 255) / 255.0 green:((h >> 8) & 255) / 255.0 blue:(h & 255) / 255.0 alpha:1]; }

#pragma mark - Colors

NSString *const AFThemeChanged = @"AFThemeChanged";
static NSInteger gTheme = -1;
AFTheme AFCurrentTheme(void) {
    if (gTheme < 0) { NSInteger t = [[NSUserDefaults standardUserDefaults] integerForKey:@"theme"]; gTheme = t >= 0 && t <= 2 ? t : 0; }
    return gTheme;
}
void AFSetTheme(AFTheme t) {
    gTheme = t;
    [[NSUserDefaults standardUserDefaults] setInteger:t forKey:@"theme"];
    [[NSNotificationCenter defaultCenter] postNotificationName:AFThemeChanged object:nil];
}
static UIColor *Pick(int light, int gray, int black) { AFTheme t = AFCurrentTheme(); return RGB(t == AFThemeLight ? light : t == AFThemeGray ? gray : black); }
//                                           light     gray      black
UIColor *AFTint(void)      { return Pick(0x3949AB, 0xA5AFFF, 0x9DA8FF); }
UIColor *AFFill(void)      { return Pick(0x3949AB, 0x5562D6, 0x4C5ACF); }
UIColor *AFInk(void)       { return Pick(0x1C1C28, 0xF0F0F4, 0xE8E8EC); }
UIColor *AFSoft(void)      { return Pick(0x62626E, 0xB0B0BC, 0x9E9EAA); }
UIColor *AFGreen(void)     { return Pick(0x18743A, 0x6BD48C, 0x5CCB7F); }
UIColor *AFRed(void)       { return Pick(0xB3322A, 0xFF9A90, 0xFF8A80); }
UIColor *AFOrange(void)    { return Pick(0xA85400, 0xFFBC6E, 0xFFB35C); }
UIColor *AFBack(void)      { return Pick(0xFFFFFF, 0x222226, 0x000000); }
UIColor *AFGroupBack(void) { return Pick(0xEFEFF4, 0x1B1B1F, 0x000000); }
UIColor *AFCard(void)      { return Pick(0xFFFFFF, 0x2A2A30, 0x131316); }
UIColor *AFLine(void)      { return Pick(0xC8C7CC, 0x45454E, 0x303036); }
UIColor *AFBar(void)       { return Pick(0xF7F7F8, 0x2A2A30, 0x0D0D10); }
UIColor *AFHead(void)      { return Pick(0xEDF0FA, 0x34343C, 0x1A1A1F); }
UIColor *AFNewRow(void)    { return Pick(0xEEF0FB, 0x34375A, 0x1B1E3A); }
UIColor *AFField(void)     { return Pick(0xFFFFFF, 0x3A3A42, 0x232328); }
UIKeyboardAppearance AFKeyboard(void) { return AFCurrentTheme() == AFThemeLight ? UIKeyboardAppearanceDefault : UIKeyboardAppearanceDark; }

static UIImage *Plate(UIColor *c, CGFloat side, CGFloat radius) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), NO, 0);
    [c setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side) cornerRadius:radius] fill];
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    CGFloat e = floor(side / 2) - 1;
    return [i resizableImageWithCapInsets:UIEdgeInsetsMake(e, e, e, e)];
}
// For bars created from here on; the screens are rebuilt after a change.
void AFStyleBars(void) {
    BOOL dark = AFCurrentTheme() != AFThemeLight;
    // Only the app's own bars; the video player draws its own.
    UINavigationBar *n = [UINavigationBar appearanceWhenContainedInInstancesOfClasses:@[ [UINavigationController class] ]];
    n.translucent = NO;
    n.barTintColor = AFBar(); n.tintColor = AFTint(); n.titleTextAttributes = @{ NSForegroundColorAttributeName: AFInk() };
    UITabBar *t = [UITabBar appearance];
    t.translucent = NO; t.barStyle = dark ? UIBarStyleBlack : UIBarStyleDefault; t.barTintColor = AFBar(); t.tintColor = AFTint();
}
UIBarStyle AFBarStyle(void) { return AFCurrentTheme() == AFThemeLight ? UIBarStyleDefault : UIBarStyleBlack; }
void AFStyleTable(UITableView *t) {
    t.backgroundColor = t.style == UITableViewStyleGrouped ? AFGroupBack() : AFBack();
    t.separatorColor = AFLine();
    t.indicatorStyle = AFCurrentTheme() == AFThemeLight ? UIScrollViewIndicatorStyleDefault : UIScrollViewIndicatorStyleWhite;
}
void AFStyleCell(UITableViewCell *c) {
    c.backgroundColor = AFCard();
    c.textLabel.textColor = AFInk(); c.detailTextLabel.textColor = AFSoft();
    if (AFCurrentTheme() != AFThemeLight) { UIView *v = [UIView new]; v.backgroundColor = AFLine(); c.selectedBackgroundView = v; }
}
static UITextField *FindField(UIView *v) {
    if ([v isKindOfClass:[UITextField class]]) return (UITextField *)v;
    for (UIView *s in v.subviews) { UITextField *f = FindField(s); if (f) return f; }
    return nil;
}
void AFStyleSearchBar(UISearchBar *b) {
    b.keyboardAppearance = AFKeyboard(); b.tintColor = AFTint();
    if (AFCurrentTheme() == AFThemeLight) return;
    [b setBackgroundImage:Plate(AFBar(), 8, 0) forBarPosition:UIBarPositionAny barMetrics:UIBarMetricsDefault];
    [b setSearchFieldBackgroundImage:Plate(AFField(), 30, 6) forState:UIControlStateNormal];
    b.searchTextPositionAdjustment = UIOffsetMake(8, 0);
    UITextField *f = FindField(b);
    f.textColor = AFInk();
    if (b.placeholder) f.attributedPlaceholder = [[NSAttributedString alloc] initWithString:b.placeholder attributes:@{ NSForegroundColorAttributeName: AFSoft() }];
}
// iOS 9 draws these light in every theme, so they keep the dark blue that is readable on white.
void AFPresent(UIViewController *vc, UIAlertController *a) {
    a.view.tintColor = RGB(0x3949AB);
    [vc presentViewController:a animated:YES completion:nil];
}

@implementation AFTableController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.cellLayoutMarginsFollowReadableWidth = NO;
    AFStyleTable(self.tableView);
}
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; self.refreshControl.tintColor = AFSoft(); }
- (void)color:(UIView *)v { if ([v isKindOfClass:[UITableViewHeaderFooterView class]]) [(UITableViewHeaderFooterView *)v textLabel].textColor = AFSoft(); }
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s { [self color:v]; }
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s { [self color:v]; }
@end

@interface AFToastButton : UIButton
@property (nonatomic, copy) void (^tap)(void);
@end
@implementation AFToastButton
- (void)fire { void (^t)(void) = self.tap; [self.superview removeFromSuperview]; if (t) t(); }
@end

#pragma mark - Texts

NSString *AFDateText(NSDate *d) {
    if (!d || d.timeIntervalSince1970 < 1) return @"no date";
    static NSDateFormatter *f;
    if (!f) { f = [NSDateFormatter new]; f.dateStyle = NSDateFormatterMediumStyle; f.timeStyle = NSDateFormatterShortStyle; f.doesRelativeDateFormatting = YES; }
    f.timeZone = AFFixedZone([NSTimeZone localTimeZone], d);
    return [f stringFromDate:d];
}
NSArray *AFCategoryCodes(void) { return @[ @"1_0", @"1_2", @"1_3", @"1_4", @"0_0" ]; }
NSString *AFCategoryName(NSString *c) {
    NSDictionary *d = @{ @"1_0": @"All anime", @"1_2": @"Anime, English-translated", @"1_3": @"Anime, other languages", @"1_4": @"Anime, raw", @"0_0": @"Everything" };
    return d[c] ?: @"All anime";
}
NSArray *AFFilterCodes(void) { return @[ @"0", @"1", @"2" ]; }
NSString *AFFilterName(NSString *c) {
    NSDictionary *d = @{ @"0": @"All uploads", @"1": @"No remakes", @"2": @"Trusted only" };
    return d[c] ?: @"All uploads";
}

static __weak UIView *gToast;
void AFToastAction(NSString *text, NSString *button, void (^tap)(void)) {
    UIView *w = [UIApplication sharedApplication].keyWindow.rootViewController.view;
    [gToast removeFromSuperview];
    UIView *v = [UIView new];
    v.backgroundColor = AFCurrentTheme() == AFThemeLight ? [UIColor colorWithWhite:0.1 alpha:0.94] : RGB(0x4A4A54);
    v.layer.cornerRadius = 10; v.layer.masksToBounds = YES;
    UILabel *l = [UILabel new];
    l.text = text; l.textColor = [UIColor whiteColor]; l.font = [UIFont boldSystemFontOfSize:16]; l.numberOfLines = 3;
    l.textAlignment = button ? NSTextAlignmentLeft : NSTextAlignmentCenter;
    CGFloat most = MIN(w.bounds.size.width - 80, 680), bw = 0;
    AFToastButton *b = nil;
    if (button) {
        b = [AFToastButton buttonWithType:UIButtonTypeSystem];
        b.tap = tap;
        [b setTitle:button forState:UIControlStateNormal]; [b setTitleColor:RGB(0xC3CAFF) forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont boldSystemFontOfSize:16]; b.titleLabel.numberOfLines = 2; b.titleLabel.textAlignment = NSTextAlignmentCenter;
        bw = MIN(ceil([button sizeWithAttributes:@{ NSFontAttributeName: b.titleLabel.font }].width) + 32, 270);
        [b addTarget:b action:@selector(fire) forControlEvents:UIControlEventTouchUpInside];
    }
    CGSize s = [l sizeThatFits:CGSizeMake(most - 40 - bw, 80)];
    CGFloat h = MAX(s.height + 26, button ? 56 : 46), tw = ceil(s.width) + 40 + bw;
    v.frame = CGRectIntegral(CGRectMake((w.bounds.size.width - tw) / 2, w.bounds.size.height - 70 - h, tw, h));
    l.frame = CGRectMake(20, 0, ceil(s.width), h);
    b.frame = CGRectMake(tw - bw, 0, bw, h);
    v.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin;
    [v addSubview:l]; if (b) [v addSubview:b];
    [w addSubview:v]; gToast = v;
    __weak UIView *weak = v;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((button ? 6 : 1.8) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [UIView animateWithDuration:0.3 animations:^{ weak.alpha = 0; } completion:^(BOOL f) { [weak removeFromSuperview]; }];
    });
}
void AFToast(NSString *text) { AFToastAction(text, nil, nil); }
UITabBarController *AFTabs(void) { return (UITabBarController *)[[UIApplication sharedApplication].delegate window].rootViewController; }
void AFSelectTab(NSInteger tab) { AFTabs().selectedIndex = tab; }
void AFSearchNyaa(NSString *text) {
    if (!text.length) return;
    UINavigationController *n = AFTabs().viewControllers[AFTabSearch];
    [n popToRootViewControllerAnimated:NO];
    AFSelectTab(AFTabSearch);
    AFSearchController *s = (AFSearchController *)n.viewControllers.firstObject;
    if ([s isKindOfClass:[AFSearchController class]]) [s lookUp:text];
}
void AFCopyName(NSString *name, NSString *label) {
    [UIPasteboard generalPasteboard].string = name;
    NSString *q = AFNyaaName(name);
    AFToastAction([label stringByAppendingString:name], q.length ? [NSString stringWithFormat:@"Search Nyaa:\n%@", q] : nil, ^{ AFSearchNyaa(q); });
}
void AFCopyMagnet(AFItem *item) {
    NSString *m = [item magnet];
    if (m) [UIPasteboard generalPasteboard].string = m;
    AFToast(m ? @"Magnet link copied" : @"This entry has no magnet link");
}
void AFPlay(AFItem *item) {
    NSString *m = [item magnet], *bad = [item incompatibility];
    if (!m) { AFToast(@"This entry has no magnet link"); return; }
    if (!bad) { [[AFStream shared] open:m title:item.title]; return; }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"The iPad 2 can't play %@", bad]
        message:@"The title says this video is in that format. Look for an H.264 (x264) version in 1080p or less." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Try anyway" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [[AFStream shared] open:m title:item.title]; }]];
    AFPresent(AFTabs(), a);
}
void AFSheet(UIViewController *vc, UIView *anchor, NSString *title, NSArray *names, void (^pick)(NSInteger)) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [names enumerateObjectsUsingBlock:^(NSString *n, NSUInteger i, BOOL *stop) {
        [a addAction:[UIAlertAction actionWithTitle:n style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { pick(i); }]];
    }];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    UIView *v = anchor ?: vc.view;
    a.popoverPresentationController.sourceView = v;
    a.popoverPresentationController.sourceRect = v.bounds;
    AFPresent(vc, a);
}
void AFAlert(UIViewController *vc, NSString *title, NSString *text) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:text preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    AFPresent(vc, a);
}

#pragma mark - Result row

static const CGFloat kPad = 16, kButton = 92;

@implementation AFItemCell { UILabel *_title, *_meta; UIButton *_play; }
+ (UIFont *)titleFont { return [UIFont systemFontOfSize:16]; }
+ (CGFloat)titleHeight:(AFItem *)i width:(CGFloat)w {
    CGFloat h = [i.title boundingRectWithSize:CGSizeMake(w - kPad * 3 - kButton, 200) options:NSStringDrawingUsesLineFragmentOrigin
                                   attributes:@{ NSFontAttributeName: [self titleFont] } context:nil].size.height;
    return MIN(ceil(h), ceil([self titleFont].lineHeight * 3));
}
+ (CGFloat)heightFor:(AFItem *)i width:(CGFloat)w { return MAX(68, 12 + [self titleHeight:i width:w] + 5 + 19 + 12); }

- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r {
    if ((self = [super initWithStyle:s reuseIdentifier:r])) {
        AFStyleCell(self);
        _title = [UILabel new]; _title.font = [AFItemCell titleFont]; _title.textColor = AFInk(); _title.numberOfLines = 3;
        _meta = [UILabel new];
        _play = [UIButton buttonWithType:UIButtonTypeSystem];
        [_play setTitle:@"Play" forState:UIControlStateNormal];
        _play.titleLabel.font = [UIFont boldSystemFontOfSize:16];
        _play.layer.borderWidth = 1; _play.layer.cornerRadius = 8;
        [_play addTarget:self action:@selector(tapPlay) forControlEvents:UIControlEventTouchUpInside];
        for (UIView *v in @[ _title, _meta, _play ]) [self.contentView addSubview:v];
        [self addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)]];
    }
    return self;
}
- (void)tapPlay { if (self.onPlay) self.onPlay(); }
- (void)held:(UILongPressGestureRecognizer *)g { if (g.state == UIGestureRecognizerStateBegan && self.onCopy) self.onCopy(); }
- (void)show:(AFItem *)i isNew:(BOOL)isNew {
    _title.text = i.title;
    NSMutableAttributedString *m = [NSMutableAttributedString new];
    void (^put)(NSString *, UIColor *, BOOL) = ^(NSString *t, UIColor *c, BOOL bold) {
        [m appendAttributedString:[[NSAttributedString alloc] initWithString:t attributes:
            @{ NSForegroundColorAttributeName: c, NSFontAttributeName: bold ? [UIFont boldSystemFontOfSize:14] : [UIFont systemFontOfSize:14] }]];
    };
    if (isNew) put(@"NEW    ", AFTint(), YES);
    put([NSString stringWithFormat:@"%@    ", i.sizeText.length ? i.sizeText : @"?"], AFInk(), YES);
    put([NSString stringWithFormat:@"%ld seeders", (long)i.seeders], i.seeders ? AFGreen() : AFRed(), YES);
    put([NSString stringWithFormat:@"    %ld leechers    ", (long)i.leechers], AFRed(), NO);
    put(AFDateText(i.date), AFSoft(), NO);
    NSString *bad = [i incompatibility];
    if (bad) put([NSString stringWithFormat:@"    %@", bad], AFOrange(), YES);
    [_play setTitleColor:bad ? AFSoft() : AFTint() forState:UIControlStateNormal];       // gray: the iPad 2 probably can't play it
    _play.layer.borderColor = bad ? AFLine().CGColor : AFTint().CGColor;
    _meta.attributedText = m;
    self.backgroundColor = isNew ? AFNewRow() : AFCurrentTheme() == AFThemeLight ? [UIColor whiteColor] : AFCard();
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width, h = self.contentView.bounds.size.height;
    CGFloat tw = w - kPad * 3 - kButton;
    CGSize t = [_title sizeThatFits:CGSizeMake(tw, 200)];
    _title.frame = CGRectMake(kPad, 12, tw, ceil(t.height));
    _meta.frame = CGRectMake(kPad, h - 12 - 19, tw, 19);
    _play.frame = CGRectMake(w - kPad - kButton, floor((h - 44) / 2), kButton, 44);
}
@end

#pragma mark - Title pieces

@implementation AFPiecesView { NSMutableArray *_buttons; }
- (void)setPieces:(NSArray *)p {
    _pieces = p;
    for (UIView *v in _buttons) [v removeFromSuperview];
    _buttons = [NSMutableArray array];
    [p enumerateObjectsUsingBlock:^(AFPiece *x, NSUInteger i, BOOL *stop) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.titleLabel.font = [UIFont systemFontOfSize:17]; b.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        b.contentEdgeInsets = UIEdgeInsetsMake(0, 14, 0, 14);
        b.layer.cornerRadius = 8; b.layer.borderWidth = 1; b.tag = i;
        [b setTitle:x.text forState:UIControlStateNormal];
        [b addTarget:self action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:b]; [self->_buttons addObject:b];
    }];
    [self reload];
}
- (void)tap:(UIButton *)b { if (self.onTap) self.onTap(self.pieces[b.tag]); }
- (void)reload {
    [_buttons enumerateObjectsUsingBlock:^(UIButton *b, NSUInteger i, BOOL *stop) {
        BOOL on = [(AFPiece *)self.pieces[i] selected];
        b.backgroundColor = on ? AFFill() : AFField();
        b.layer.borderColor = on ? AFFill().CGColor : AFCurrentTheme() == AFThemeLight ? RGB(0xB4B4C0).CGColor : RGB(0x5C5C68).CGColor;
        [b setTitleColor:on ? [UIColor whiteColor] : AFSoft() forState:UIControlStateNormal];
        b.accessibilityTraits = UIAccessibilityTraitButton | (on ? UIAccessibilityTraitSelected : 0);
    }];
}
- (CGFloat)flow:(CGFloat)w apply:(BOOL)apply {
    CGFloat x = 0, y = 0;
    for (UIButton *b in _buttons) {
        CGFloat bw = MIN(MAX(44, ceil([b sizeThatFits:CGSizeMake(w, 44)].width)), w);
        if (x > 0 && x + bw > w) { x = 0; y += 44 + 10; }
        if (apply) b.frame = CGRectMake(x, y, bw, 44);
        x += bw + 10;
    }
    return _buttons.count ? y + 44 : 0;
}
- (CGFloat)heightForWidth:(CGFloat)w { return [self flow:w apply:NO]; }
- (void)layoutSubviews { [super layoutSubviews]; [self flow:self.bounds.size.width apply:YES]; }
@end
