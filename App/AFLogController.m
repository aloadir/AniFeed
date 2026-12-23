#import "AFUI.h"
#import "AFLog.h"

@implementation AFLogController { UITextView *_text; UISegmentedControl *_which; }
- (instancetype)init { if ((self = [super init])) self.title = @"Log"; return self; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = AFBack();
    self.edgesForExtendedLayout = UIRectEdgeNone;
    self.automaticallyAdjustsScrollViewInsets = NO;
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    _which = [[UISegmentedControl alloc] initWithItems:@[ @"This session", @"Session before" ]];
    _which.frame = CGRectMake(16, 12, w - 32, 36); _which.autoresizingMask = UIViewAutoresizingFlexibleWidth; _which.selectedSegmentIndex = 0;
    [_which addTarget:self action:@selector(switched) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:_which];
    _text = [[UITextView alloc] initWithFrame:CGRectMake(0, 60, w, h - 60)];
    _text.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _text.editable = NO; _text.alwaysBounceVertical = YES; _text.textContainerInset = UIEdgeInsetsMake(10, 12, 16, 12);
    _text.backgroundColor = AFBack(); _text.textColor = AFInk(); _text.font = [UIFont fontWithName:@"Menlo" size:13];
    _text.indicatorStyle = AFCurrentTheme() == AFThemeLight ? UIScrollViewIndicatorStyleDefault : UIScrollViewIndicatorStyleWhite;
    [self.view addSubview:_text];
    self.navigationItem.rightBarButtonItems = @[ [[UIBarButtonItem alloc] initWithTitle:@"Copy" style:UIBarButtonItemStylePlain target:self action:@selector(copyLog)],
                                                 [[UIBarButtonItem alloc] initWithTitle:@"Clear" style:UIBarButtonItemStylePlain target:self action:@selector(clearLog)] ];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(added) name:AFLogChanged object:nil];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self switched]; }
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; [self toEnd]; }
- (void)toEnd { [_text scrollRangeToVisible:NSMakeRange(_text.text.length, 0)]; }
- (NSString *)log { return AFLogText(_which.selectedSegmentIndex == 1); }
- (void)switched { [self show:YES]; }
- (void)added { if (self.view.window && _which.selectedSegmentIndex == 0) [self show:_text.contentOffset.y + _text.bounds.size.height > _text.contentSize.height - 40]; }
- (void)show:(BOOL)toEnd {
    NSString *l = [self log];
    CGPoint at = _text.contentOffset;
    _text.text = l.length ? l : _which.selectedSegmentIndex ? @"The session before this one left no log." : @"Nothing yet. The log starts when you open a video.";
    if (toEnd) [self toEnd]; else [_text setContentOffset:at animated:NO];
}
- (void)copyLog {
    [UIPasteboard generalPasteboard].string = [NSString stringWithFormat:@"AniFeed %@, iOS %@\n%@", [NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"], [UIDevice currentDevice].systemVersion, [self log]];
    AFToast(@"Log copied");
}
- (void)clearLog { AFLogClear(); [self switched]; }
@end
