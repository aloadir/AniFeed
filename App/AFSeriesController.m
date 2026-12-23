#import "AFUI.h"

@interface AFSeriesCell : UITableViewCell
@property (nonatomic, strong) UILabel *name, *query, *latest, *badge;
@end
@implementation AFSeriesCell
- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r {
    if ((self = [super initWithStyle:s reuseIdentifier:r])) {
        AFStyleCell(self);
        self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        UILabel *(^mk)(UIFont *, UIColor *) = ^(UIFont *f, UIColor *c) {
            UILabel *l = [UILabel new]; l.font = f; l.textColor = c; [self.contentView addSubview:l]; return l; };
        _name = mk([UIFont boldSystemFontOfSize:18], AFInk());
        _query = mk([UIFont systemFontOfSize:14], AFSoft());
        _latest = mk([UIFont systemFontOfSize:14], AFSoft());
        _badge = mk([UIFont boldSystemFontOfSize:15], [UIColor whiteColor]);
        _badge.textAlignment = NSTextAlignmentCenter; _badge.layer.cornerRadius = 14; _badge.layer.masksToBounds = YES;
    }
    return self;
}
- (void)show:(AFSeries *)s {
    _name.text = s.name;
    _query.text = [NSString stringWithFormat:@"Search: %@", [s fullQuery]];
    _latest.textColor = s.lastError ? AFRed() : AFSoft();
    _latest.text = s.lastError ? [@"Last check failed: " stringByAppendingString:s.lastError]
        : s.latestTitle ? [NSString stringWithFormat:@"%@: %@", AFDateText(s.latestDate), s.latestTitle]
        : s.lastChecked ? @"No results yet" : @"Not checked yet";
    _badge.hidden = s.newCount == 0;
    _badge.text = [NSString stringWithFormat:@"%ld new", (long)s.newCount];
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _badge.backgroundColor = AFFill();
    CGFloat w = self.contentView.bounds.size.width, b = _badge.hidden ? 0 : ceil([_badge sizeThatFits:CGSizeMake(200, 28)].width) + 24;
    CGFloat tw = w - 16 - 8 - (b ? b + 12 : 0);
    _name.frame = CGRectMake(16, 11, tw, 23); _query.frame = CGRectMake(16, 36, tw, 19); _latest.frame = CGRectMake(16, 57, tw, 19);
    _badge.frame = CGRectMake(w - 8 - b, 30, b, 28);
}
// Selecting or editing a row clears label backgrounds; keep the badge visible.
- (void)setSelected:(BOOL)s animated:(BOOL)a { [super setSelected:s animated:a]; _badge.backgroundColor = AFFill(); }
- (void)setHighlighted:(BOOL)s animated:(BOOL)a { [super setHighlighted:s animated:a]; _badge.backgroundColor = AFFill(); }
@end

@implementation AFSeriesController { UILabel *_empty; BOOL _own; }
- (instancetype)init {
    if ((self = [super initWithStyle:UITableViewStylePlain])) {
        self.title = @"Series";
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(changed) name:AFStoreChanged object:nil];
        [self badge];
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.rowHeight = 88;
    self.tableView.tableFooterView = [UIView new];
    [self.tableView registerClass:[AFSeriesCell class] forCellReuseIdentifier:@"s"];
    self.navigationItem.leftBarButtonItem = self.editButtonItem;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(find)];
    self.refreshControl = [UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(pull) forControlEvents:UIControlEventValueChanged];
    _empty = [UILabel new];
    _empty.numberOfLines = 0; _empty.textAlignment = NSTextAlignmentCenter; _empty.textColor = AFSoft(); _empty.font = [UIFont systemFontOfSize:18];
    _empty.text = @"No series yet.\n\nTap + to search for an anime, then tap a title to follow it.";
    [self changed];
}
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self changed]; }
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)badge {
    NSInteger n = [[AFStore shared] totalNew];
    self.navigationController.tabBarItem.badgeValue = n ? [NSString stringWithFormat:@"%ld", (long)n] : nil;
}
- (void)changed {
    [self badge];
    if (!self.isViewLoaded) return;
    self.tableView.backgroundView = [AFStore shared].series.count ? nil : _empty;
    if (_own) return;
    // Don't disturb a row being swiped or dragged, unless rows were added or removed elsewhere.
    if (!self.tableView.editing || [self.tableView numberOfRowsInSection:0] != (NSInteger)[AFStore shared].series.count) [self.tableView reloadData];
}
- (void)setEditing:(BOOL)e animated:(BOOL)a { [super setEditing:e animated:a]; if (!e) [self changed]; }
- (void)find { self.tabBarController.selectedIndex = 1; }
- (void)pull {
    [[AFStore shared] refreshAll:^(NSInteger failed) {
        [self.refreshControl endRefreshing];
        if (failed) AFToast(failed == 1 ? @"1 series couldn't be checked" : [NSString stringWithFormat:@"%ld series couldn't be checked", (long)failed]);
    }];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return [AFStore shared].series.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    AFSeriesCell *c = [t dequeueReusableCellWithIdentifier:@"s" forIndexPath:p];
    [c show:[AFStore shared].series[p.row]];
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [self.navigationController pushViewController:[[AFResultsController alloc] initWithSeries:[AFStore shared].series[p.row]] animated:YES];
}
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)e forRowAtIndexPath:(NSIndexPath *)p {
    if (e != UITableViewCellEditingStyleDelete) return;
    _own = YES;
    [[AFStore shared] remove:[AFStore shared].series[p.row]];
    [t deleteRowsAtIndexPaths:@[ p ] withRowAnimation:UITableViewRowAnimationFade];
    _own = NO;
}
- (NSString *)tableView:(UITableView *)t titleForDeleteConfirmationButtonForRowAtIndexPath:(NSIndexPath *)p { return @"Stop following"; }
- (BOOL)tableView:(UITableView *)t canMoveRowAtIndexPath:(NSIndexPath *)p { return YES; }
- (void)tableView:(UITableView *)t moveRowAtIndexPath:(NSIndexPath *)a toIndexPath:(NSIndexPath *)b {
    _own = YES; [[AFStore shared] moveFrom:a.row to:b.row]; _own = NO;
}
@end
