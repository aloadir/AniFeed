#import "AFUI.h"

@interface AFSearchController () <UISearchBarDelegate>
@end
@implementation AFSearchController {
    UISearchBar *_bar; UILabel *_status; NSArray *_items, *_all; NSURLSessionTask *_task; NSInteger _run;
    NSString *_category, *_searched; UIBarButtonItem *_follow, *_filterButton;
}
- (instancetype)init { if ((self = [super initWithStyle:UITableViewStylePlain])) { self.title = @"Search"; _category = @"1_0"; } return self; }
- (void)viewDidLoad {
    [super viewDidLoad];
    _bar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 52)];
    _bar.placeholder = @"Anime name"; _bar.delegate = self; _bar.autocorrectionType = UITextAutocorrectionTypeNo;
    _bar.autocapitalizationType = UITextAutocapitalizationTypeNone; _bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    AFStyleSearchBar(_bar);
    self.tableView.tableHeaderView = _bar;
    self.tableView.tableFooterView = [UIView new];
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.tableView registerClass:[AFItemCell class] forCellReuseIdentifier:@"i"];
    _status = [UILabel new]; _status.numberOfLines = 0; _status.textAlignment = NSTextAlignmentCenter;
    _status.textColor = AFSoft(); _status.font = [UIFont systemFontOfSize:18];
    self.tableView.backgroundView = _status;
    _follow = [[UIBarButtonItem alloc] initWithTitle:@"Follow this search" style:UIBarButtonItemStylePlain target:self action:@selector(followSearch)];
    _follow.enabled = NO;
    _filterButton = [[UIBarButtonItem alloc] initWithTitle:@"Filter" style:UIBarButtonItemStylePlain target:self action:@selector(openFilter)];
    self.navigationItem.rightBarButtonItems = @[ _follow, _filterButton ];
    _filterButton.title = AFFilterTitle([[AFItemFilterController filterNamed:@"search"] count]);
    [self category:_category];
    [self status:@"Search for an anime. Then tap Play to watch, tap a title to follow it, or hold it to copy its magnet link."];
}
- (void)openFilter {
    [_bar resignFirstResponder];
    __weak AFSearchController *me = self;
    AFShowPanel(self, [[AFItemFilterController alloc] initWithName:@"search" changed:^{ [me apply]; }], _filterButton);
}
// Order and filter what Nyaa sent; nothing is searched again.
- (void)apply {
    AFItemFilter *f = [AFItemFilterController filterNamed:@"search"];
    _filterButton.title = AFFilterTitle([f count]);
    if (!_all.count) return;                    // nothing found yet: the message on screen stays
    _items = AFFilterItems(_all, f, [NSDate date]);
    [self status:_items.count ? nil : @"Your filters hide every result. Change them in Filter."];
    [self.tableView reloadData];
    [self.tableView setContentOffset:CGPointMake(0, -self.tableView.contentInset.top) animated:NO];
}
- (void)category:(NSString *)c {
    _category = c;
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:AFCategoryName(c) style:UIBarButtonItemStylePlain target:self action:@selector(pickCategory)];
}
- (void)pickCategory {
    [_bar resignFirstResponder];
    NSMutableArray *n = [NSMutableArray array];
    for (NSString *c in AFCategoryCodes()) [n addObject:AFCategoryName(c)];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Search in" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [n enumerateObjectsUsingBlock:^(NSString *name, NSUInteger i, BOOL *stop) {
        [a addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            [self category:AFCategoryCodes()[i]];
            if (self->_searched) [self search:self->_searched];
        }]];
    }];
    a.popoverPresentationController.barButtonItem = self.navigationItem.leftBarButtonItem;
    AFPresent(self, a);
}
- (void)status:(NSString *)s { _status.text = s; _status.hidden = !s; }
- (void)followSearch {
    [self.navigationController pushViewController:[[AFBuilderController alloc] initWithTitle:nil query:_searched category:_category filter:@"0"] animated:YES];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)b {
    [b resignFirstResponder];
    NSString *q = [AFWords(b.text ?: @"") componentsJoinedByString:@" "];
    if (q.length) [self search:q];
}
- (void)lookUp:(NSString *)text {
    [self view];                        // the tab may not have been opened yet
    _bar.text = text; [_bar resignFirstResponder];
    [self search:text];
}
- (void)search:(NSString *)q {
    [_task cancel];
    NSInteger run = ++_run;
    _searched = q; _items = nil; _all = nil; _follow.enabled = YES;
    [self.tableView reloadData]; [self status:@"Searching…"];
    _task = [[AFClient shared] fetchQuery:q category:_category filter:@"0" completion:^(NSArray *items, NSError *error) {
        if (run != self->_run) return;
        self->_all = items;
        [self status:error ? AFExplain(error) : items.count ? nil : @"Nothing found. Try fewer words, another spelling or another category."];
        [self apply];
    }];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _items.count; }
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s { return _all.count ? 34 : 0; }
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s {
    return _all.count ? AFCountHeader(AFCountText(_all.count, _items.count, _all.count >= 75), t.bounds.size.width) : nil;
}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p { return [AFItemCell heightFor:_items[p.row] width:t.bounds.size.width]; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    AFItemCell *c = [t dequeueReusableCellWithIdentifier:@"i" forIndexPath:p];
    AFItem *i = _items[p.row];
    [c show:i isNew:NO]; c.onPlay = ^{ AFPlay(i); }; c.onCopy = ^{ AFCopyMagnet(i); };
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    AFItem *i = _items[p.row];
    [self.navigationController pushViewController:[[AFBuilderController alloc] initWithTitle:i.title query:nil category:_category filter:@"0"] animated:YES];
}
- (void)viewWillTransitionToSize:(CGSize)s withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)c {
    [super viewWillTransitionToSize:s withTransitionCoordinator:c];
    [c animateAlongsideTransition:nil completion:^(id x) { [self.tableView reloadData]; }];
}
@end
