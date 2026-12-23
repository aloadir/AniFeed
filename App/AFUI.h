#import <UIKit/UIKit.h>
#import "AFStore.h"
#import "AFClient.h"
#import "AFMalStore.h"
#ifdef __cplusplus
extern "C" {
#endif

// The tabs, in the order they appear.
enum { AFTabSeries, AFTabSearch, AFTabMal, AFTabStream, AFTabHistory, AFTabSettings };
UITabBarController *AFTabs(void);
void AFSelectTab(NSInteger tab);

typedef NS_ENUM(NSInteger, AFTheme) { AFThemeLight, AFThemeGray, AFThemeBlack };
extern NSString *const AFThemeChanged;
AFTheme AFCurrentTheme(void);
void AFSetTheme(AFTheme t);                          // saves it and rebuilds the screens
UIColor *AFTint(void), *AFInk(void), *AFSoft(void), *AFGreen(void), *AFRed(void), *AFOrange(void);
UIColor *AFFill(void);                               // behind white text: buttons, badges, chosen pieces
UIColor *AFBack(void), *AFGroupBack(void), *AFCard(void), *AFLine(void), *AFBar(void), *AFHead(void), *AFNewRow(void), *AFField(void);
void AFStyleBars(void), AFStyleTable(UITableView *t), AFStyleCell(UITableViewCell *c), AFStyleSearchBar(UISearchBar *b);
void AFPresent(UIViewController *vc, UIAlertController *a);
UIKeyboardAppearance AFKeyboard(void);
UIBarStyle AFBarStyle(void);
NSString *AFDateText(NSDate *d);
NSString *AFCategoryName(NSString *code), *AFFilterName(NSString *code);
NSArray *AFCategoryCodes(void), *AFFilterCodes(void);
void AFToast(NSString *text);
void AFToastAction(NSString *text, NSString *button, void (^tap)(void));   // stays longer, with a button
void AFSearchNyaa(NSString *text);                   // opens the Search tab and searches
void AFCopyName(NSString *name, NSString *label);    // copies, then offers a Nyaa search
void AFCopyMagnet(AFItem *item);
void AFPlay(AFItem *item);                           // on the Stream tab; warns about formats the iPad 2 can't play
// Action sheet anchored to a view (iPad needs an anchor).
void AFSheet(UIViewController *vc, UIView *anchor, NSString *title, NSArray *names, void (^pick)(NSInteger i));
void AFAlert(UIViewController *vc, NSString *title, NSString *text);

@interface AFItemCell : UITableViewCell
@property (nonatomic, copy) void (^onPlay)(void), (^onCopy)(void);     // the button; holding the row
- (void)show:(AFItem *)item isNew:(BOOL)isNew;
+ (CGFloat)heightFor:(AFItem *)item width:(CGFloat)w;
@end

@interface AFPiecesView : UIView
@property (nonatomic, strong) NSArray *pieces;
@property (nonatomic, copy) void (^onTap)(AFPiece *p);
- (void)reload;
- (CGFloat)heightForWidth:(CGFloat)w;
@end

// Table screen in the current colors.
@interface AFTableController : UITableViewController
@end
@interface AFSeriesController : AFTableController
@end
@interface AFSearchController : AFTableController
- (void)lookUp:(NSString *)text;
@end
@interface AFResultsController : AFTableController
- (instancetype)initWithSeries:(AFSeries *)s;
@end
@interface AFBuilderController : AFTableController
- (instancetype)initWithTitle:(NSString *)title query:(NSString *)query category:(NSString *)c filter:(NSString *)f;
- (instancetype)initWithSeries:(AFSeries *)s;
@end
@interface AFMalController : UIViewController
@end
@interface AFStreamController : UIViewController
@end
@interface AFHistoryController : AFTableController
@end
@interface AFLogController : UIViewController
@end
@interface AFMalFilterController : AFTableController
- (instancetype)initWithFilter:(AFMalFilter *)f genres:(NSArray *)genres changed:(void (^)(void))changed;
@end
// Order, 0 seeders and time. One for the Search tab, one for all series pages.
@interface AFItemFilterController : AFTableController
+ (AFItemFilter *)filterNamed:(NSString *)name;      // "search" or "series"
- (instancetype)initWithName:(NSString *)name changed:(void (^)(void))changed;
@end
void AFShowPanel(UIViewController *vc, UIViewController *panel, UIBarButtonItem *from);
NSString *AFFilterTitle(NSInteger count);
UIView *AFCountHeader(NSString *text, CGFloat width);
// Asks for the MyAnimeList client ID; calls back only if it was saved.
void AFAskClientID(UIViewController *vc, void (^saved)(void));
@interface AFSettingsController : AFTableController
@end
#ifdef __cplusplus
}
#endif
