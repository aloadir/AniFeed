#import "AFUI.h"

@implementation AFResultsController {
    AFSeries *_s; NSArray *_shown; NSMutableSet *_new; UISegmentedControl *_sort; UILabel *_status; BOOL _showHidden, _busy; NSInteger _hidden, _total; BOOL _full;
    UIBarButtonItem *_filterButton;
}
- (instancetype)initWithSeries:(AFSeries *)s {
    if ((self = [super initWithStyle:UITableViewStylePlain])) { _s = s; _new = [NSMutableSet set]; self.hidesBottomBarWhenPushed = NO; }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self.tableView registerClass:[AFItemCell class] forCellReuseIdentifier:@"i"];
    NSMutableArray *orders = [NSMutableArray array];
    for (NSInteger i = 0; i < AFOrderCount; i++) [orders addObject:AFOrderName(i)];
    _sort = [[UISegmentedControl alloc] initWithItems:orders];              // same choice as in the filter panel
    [_sort addTarget:self action:@selector(sorted) forControlEvents:UIControlEventValueChanged];
    UIView *h = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 60)];
    _sort.frame = CGRectMake(16, 12, h.bounds.size.width - 32, 36); _sort.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [h addSubview:_sort];
    self.tableView.tableHeaderView = h;
    _status = [UILabel new]; _status.numberOfLines = 0; _status.textAlignment = NSTextAlignmentCenter;
    _status.textColor = AFSoft(); _status.font = [UIFont systemFontOfSize:18];
    self.tableView.backgroundView = _status;
    _filterButton = [[UIBarButtonItem alloc] initWithTitle:@"Filter" style:UIBarButtonItemStylePlain target:self action:@selector(openFilter)];
    self.navigationItem.rightBarButtonItems = @[ [[UIBarButtonItem alloc] initWithTitle:@"Edit search" style:UIBarButtonItemStylePlain target:self action:@selector(edit)], _filterButton ];
    self.refreshControl = [UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    if (!_s.lastChecked || fabs([_s.lastChecked timeIntervalSinceNow]) > 5 * 60) [self refresh];
}
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; self.title = _s.name; [self reload]; }
- (void)viewWillDisappear:(BOOL)a {
    [super viewWillDisappear:a];
    if (self.isMovingFromParentViewController && _s.newCount) [[AFStore shared] markSeen:_s items:[[AFStore shared] itemsFor:_s]];
}
- (void)openFilter {
    __weak AFResultsController *me = self;
    AFShowPanel(self, [[AFItemFilterController alloc] initWithName:@"series" changed:^{ [me reload]; }], _filterButton);
}
- (void)sorted {
    [AFItemFilterController filterNamed:@"series"].order = _sort.selectedSegmentIndex;
    [[NSUserDefaults standardUserDefaults] setInteger:_sort.selectedSegmentIndex forKey:@"seriesOrder"];
    [self reload];
}
- (void)edit { [self.navigationController pushViewController:[[AFBuilderController alloc] initWithSeries:_s] animated:YES]; }
- (void)refresh {
    _busy = YES;
    [[AFStore shared] refresh:_s completion:^(NSArray *items, NSError *error) {
        self->_busy = NO;
        [self.refreshControl endRefreshing];
        [self reload];
        if (error && self->_shown.count && self.view.window) AFToast(AFExplain(error));
    }];
}
- (void)reload {
    NSArray *all = [[AFStore shared] itemsFor:_s], *vis = _showHidden ? all : [_s visible:all];
    _hidden = all.count - [_s visible:all].count;
    [_new removeAllObjects];
    if (_s.newCount) for (AFItem *i in AFNewItems(all, _s.seen, _s.baseline)) [_new addObject:i.infoHash];
    AFItemFilter *f = [AFItemFilterController filterNamed:@"series"];
    _sort.selectedSegmentIndex = f.order;
    _filterButton.title = AFFilterTitle([f count]);
    _total = vis.count; _full = all.count >= 75;
    vis = AFFilterItems(vis, f, [NSDate date]);
    _shown = vis;
    _status.hidden = vis.count > 0;
    _status.text = _busy ? @"Checking Nyaa…" : _total ? @"Your filters hide every result. Change them in Filter." : _s.lastError ? _s.lastError : _hidden ? @"Every result is in a format you chose to hide."
        : @"No results yet. Pull down to check again, or tap Edit search.";
    [self.tableView reloadData];
    [self footer];
}
- (void)footer {
    if (!_hidden) { self.tableView.tableFooterView = [UIView new]; return; }
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = CGRectMake(0, 0, self.view.bounds.size.width, 60); b.titleLabel.font = [UIFont systemFontOfSize:16];
    [b setTitle:_showHidden ? @"Hide HEVC, 10-bit, AV1 and 4K again" : [NSString stringWithFormat:@"%ld hidden (HEVC, 10-bit, AV1 or 4K). Show them", (long)_hidden] forState:UIControlStateNormal];
    [b setTitleColor:AFTint() forState:UIControlStateNormal];
    [b addTarget:self action:@selector(toggleHidden) forControlEvents:UIControlEventTouchUpInside];
    self.tableView.tableFooterView = b;
}
- (void)toggleHidden { _showHidden = !_showHidden; [self reload]; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _shown.count; }
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s { return _total ? 34 : 0; }
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s {
    return _total ? AFCountHeader(AFCountText(_total, _shown.count, _full), t.bounds.size.width) : nil;
}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p { return [AFItemCell heightFor:_shown[p.row] width:t.bounds.size.width]; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    AFItemCell *c = [t dequeueReusableCellWithIdentifier:@"i" forIndexPath:p];
    AFItem *i = _shown[p.row];
    [c show:i isNew:[_new containsObject:i.infoHash]]; c.onPlay = ^{ AFPlay(i); }; c.onCopy = ^{ AFCopyMagnet(i); };
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    AFItem *i = _shown[p.row];
    NSURL *magnet = [NSURL URLWithString:[i magnet] ?: @""];
    BOOL app = magnet && [[UIApplication sharedApplication] canOpenURL:magnet];
    NSMutableArray *n = [NSMutableArray arrayWithObjects:@"Play", @"Copy magnet link", @"Copy .torrent address", @"Open its Nyaa page in Safari", @"Follow another search from this title", nil];
    if (app) [n addObject:@"Open magnet in another app"];
    AFSheet(self, [t cellForRowAtIndexPath:p], i.title, n, ^(NSInteger k) {
        if (k == 0) AFPlay(i);
        else if (k == 1) AFCopyMagnet(i);
        else if (k == 2) { [UIPasteboard generalPasteboard].string = i.torrentURL ?: @""; AFToast(@"Address copied"); }
        else if (k == 3) { NSURL *u = [NSURL URLWithString:i.pageURL ?: @""]; if (u) [[UIApplication sharedApplication] openURL:u]; }
        else if (k == 4) [self.navigationController pushViewController:[[AFBuilderController alloc] initWithTitle:i.title query:nil category:self->_s.category filter:self->_s.filter] animated:YES];
        else [[UIApplication sharedApplication] openURL:magnet];
    });
}
- (void)viewWillTransitionToSize:(CGSize)s withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)c {
    [super viewWillTransitionToSize:s withTransitionCoordinator:c];
    [c animateAlongsideTransition:nil completion:^(id x) { [self reload]; }];
}
@end
