#import "AFUI.h"
#import "AFStream.h"

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
static UIImage *Icon(int kind) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
    [[UIColor blackColor] set];
    UIBezierPath *b = [UIBezierPath bezierPath]; b.lineWidth = 2; b.lineCapStyle = kCGLineCapRound;
    if (kind == 0) for (int i = 0; i < 3; i++) {                       // list
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 5 + i * 8, 3, 3)] fill];
        [b moveToPoint:CGPointMake(10, 6.5 + i * 8)]; [b addLineToPoint:CGPointMake(25, 6.5 + i * 8)];
    } else if (kind == 1) {                                             // magnifier
        [b appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(4, 4, 14, 14)]];
        [b moveToPoint:CGPointMake(16.5, 16.5)]; [b addLineToPoint:CGPointMake(24, 24)];
    } else if (kind == 2) {                                             // grid
        for (int i = 0; i < 4; i++)
            [b appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4 + (i % 2) * 11, 3 + (i / 2) * 12, 8, 9) cornerRadius:1.5]];
    } else if (kind == 3) {                                             // screen with a play sign
        [b appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 5, 22, 18) cornerRadius:3]];
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(11, 9.5)]; [p addLineToPoint:CGPointMake(19, 14)]; [p addLineToPoint:CGPointMake(11, 18.5)]; [p closePath]; [p fill];
    } else if (kind == 4) {                                             // clock
        [b appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 3, 22, 22)]];
        [b moveToPoint:CGPointMake(14, 8)]; [b addLineToPoint:CGPointMake(14, 14.5)]; [b addLineToPoint:CGPointMake(18.5, 17)];
    } else for (int i = 0; i < 3; i++) {                                // sliders
        CGFloat y = 6 + i * 8, x = i == 1 ? 8 : 18;
        [b moveToPoint:CGPointMake(3, y)]; [b addLineToPoint:CGPointMake(25, y)];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - 3, y - 3, 6, 6)] fill];
    }
    [b stroke];
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
    return i;
}
- (void)build:(NSUInteger)tab {
    AFStyleBars();
    self.window.tintColor = AFTint(); self.window.backgroundColor = AFBack();
    NSMutableArray *a = [NSMutableArray array];
    int k = 0;
    for (UIViewController *v in @[ [AFSeriesController new], [AFSearchController new], [AFMalController new],
                                 [AFStreamController new], [AFHistoryController new], [AFSettingsController new] ]) {
        UINavigationController *n = [[UINavigationController alloc] initWithRootViewController:v];
        n.navigationBar.barStyle = AFBarStyle();   // decides the status bar color
        n.tabBarItem = [[UITabBarItem alloc] initWithTitle:v.title image:Icon(k) tag:k]; k++;
        [a addObject:n];
    }
    UITabBarController *t = [UITabBarController new];
    t.viewControllers = a; t.selectedIndex = tab;
    self.window.rootViewController = t;
    NSInteger n = [[AFStore shared] totalNew];
    [(UIViewController *)a[0] tabBarItem].badgeValue = n ? [NSString stringWithFormat:@"%ld", (long)n] : nil;
}
- (void)themeChanged { [self build:AFTabSettings]; }
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)o {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(themeChanged) name:AFThemeChanged object:nil];
    [self build:AFTabSeries];
    [self.window makeKeyAndVisible];
    [AFStream shared];                          // clears videos left behind by the last session
    return YES;
}
- (void)applicationDidEnterBackground:(UIApplication *)app { [[AFStream shared] appDidLeave]; }
- (void)applicationWillEnterForeground:(UIApplication *)app { [[AFStream shared] appWillReturn]; }
- (void)applicationWillTerminate:(UIApplication *)app { [[AFStream shared] appWillEnd]; }
- (void)applicationDidBecomeActive:(UIApplication *)app { [[AFStore shared] refreshIfOld]; }
@end

int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class])); }
}
