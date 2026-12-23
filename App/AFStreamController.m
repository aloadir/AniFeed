#import "AFUI.h"
#import "AFStream.h"

@interface AFStreamController () <UITextFieldDelegate>
@end
@implementation AFStreamController {
    UITextField *_field; UIButton *_start, *_play, *_videos, *_stop;
    UILabel *_title, *_state, *_detail, *_hint; UIProgressView *_bar;
}
- (instancetype)init { if ((self = [super init])) self.title = @"Stream"; return self; }

static UIColor *Shade(CGFloat r, CGFloat g, CGFloat b) { return [UIColor colorWithRed:r / 255 green:g / 255 blue:b / 255 alpha:1]; }
- (UIButton *)button:(NSString *)t color:(UIColor *)c action:(SEL)a {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:t forState:UIControlStateNormal];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal]; [b setTitleColor:[UIColor colorWithWhite:1 alpha:0.8] forState:UIControlStateDisabled];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:18]; b.titleLabel.adjustsFontSizeToFitWidth = YES;
    b.backgroundColor = c; b.layer.cornerRadius = 8;
    [b.heightAnchor constraintEqualToConstant:50].active = YES;
    [b addTarget:self action:a forControlEvents:UIControlEventTouchUpInside];
    return b;
}
- (UILabel *)label:(UIFont *)f color:(UIColor *)c lines:(NSInteger)n { UILabel *l = [UILabel new]; l.font = f; l.textColor = c; l.numberOfLines = n; return l; }
- (UIStackView *)row:(NSArray *)views equal:(BOOL)equal {
    UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:views];
    s.spacing = 12; s.distribution = equal ? UIStackViewDistributionFillEqually : UIStackViewDistributionFill;
    return s;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = AFBack();
    self.edgesForExtendedLayout = UIRectEdgeNone;
    _field = [UITextField new];
    _field.backgroundColor = AFCurrentTheme() == AFThemeLight ? AFGroupBack() : AFField();
    _field.textColor = AFInk(); _field.font = [UIFont systemFontOfSize:17]; _field.layer.cornerRadius = 8;
    _field.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"Magnet link" attributes:@{ NSForegroundColorAttributeName: AFSoft() }];
    _field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 14, 10)]; _field.leftViewMode = UITextFieldViewModeAlways;
    _field.clearButtonMode = UITextFieldViewModeWhileEditing;
    _field.autocorrectionType = UITextAutocorrectionTypeNo; _field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _field.keyboardType = UIKeyboardTypeURL; _field.returnKeyType = UIReturnKeyGo; _field.keyboardAppearance = AFKeyboard(); _field.delegate = self;
    [_field.heightAnchor constraintEqualToConstant:50].active = YES;
    UIButton *paste = [self button:@"Paste" color:Shade(86, 92, 112) action:@selector(paste)];
    [paste.widthAnchor constraintEqualToConstant:100].active = YES;
    _start = [self button:@"Start" color:AFFill() action:@selector(start)];
    _play = [self button:@"Play" color:Shade(29, 118, 77) action:@selector(play)];
    _videos = [self button:@"Videos" color:Shade(86, 92, 112) action:@selector(videos)];
    _stop = [self button:@"Stop & delete" color:Shade(160, 52, 48) action:@selector(stop)];
    _title = [self label:[UIFont boldSystemFontOfSize:20] color:AFInk() lines:3];
    _state = [self label:[UIFont systemFontOfSize:18] color:AFOrange() lines:4];
    _detail = [self label:[UIFont systemFontOfSize:16] color:AFSoft() lines:4];
    _bar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    _bar.progressTintColor = AFTint(); _bar.trackTintColor = AFLine();
    _hint = [self label:[UIFont systemFontOfSize:18] color:AFSoft() lines:0];
    _hint.textAlignment = NSTextAlignmentCenter;
    _hint.text = @"Nothing is open.\n\nTap Play on a result in Series or Search, or paste a magnet link above and tap Start.";

    UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[ [self row:@[ _field, paste ] equal:NO], [self row:@[ _start, _play, _videos, _stop ] equal:YES], _title, _state, _bar, _detail ]];
    s.axis = UILayoutConstraintAxisVertical; s.spacing = 16;
    s.translatesAutoresizingMaskIntoConstraints = NO; _hint.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:s]; [self.view addSubview:_hint];
    [NSLayoutConstraint activateConstraints:@[
        [s.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:24],
        [s.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:32],
        [s.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-32],
        [_hint.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:220],
        [_hint.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_hint.widthAnchor constraintLessThanOrEqualToConstant:560],
        [_hint.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor constant:-80],
    ]];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(show) name:AFStreamChanged object:nil];
    [self show];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self show]; }
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; [[AFStream shared] screenReturned]; }      // "Done" was tapped in the player
- (BOOL)textFieldShouldReturn:(UITextField *)f { [self start]; return YES; }
- (void)paste { _field.text = [UIPasteboard generalPasteboard].string ?: [UIPasteboard generalPasteboard].URL.absoluteString ?: @""; }
- (void)start { [_field resignFirstResponder]; [[AFStream shared] open:_field.text ?: @"" title:nil]; }
- (void)play { [[AFStream shared] play]; }
- (void)videos { [[AFStream shared] chooseVideo]; }
- (void)stop { [[AFStream shared] stop]; }
- (void)enable:(UIButton *)b if:(BOOL)on { b.enabled = on; b.alpha = on ? 1 : 0.4; }
- (void)show {
    if (!self.view.window && self.tabBarController.selectedIndex != AFTabStream) return;     // it is drawn again when it appears
    AFStream *s = [AFStream shared];
    BOOL idle = s.state == AFStreamIdle;
    _hint.hidden = !idle;
    for (UIView *v in @[ _title, _state, _bar, _detail ]) if (v.hidden != idle) v.hidden = idle;
    _title.text = s.title; _state.text = s.stateText; _detail.text = s.detailText; _bar.progress = s.progress;
    _state.textColor = s.state == AFStreamFailed ? AFRed() : s.state == AFStreamReady ? AFGreen() : AFOrange();
    [self enable:_play if:s.state == AFStreamReady]; [self enable:_videos if:s.severalVideos]; [self enable:_stop if:!idle];
}
@end
