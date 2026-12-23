#import "AFUI.h"

void AFAskClientID(UIViewController *vc, void (^saved)(void)) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"MyAnimeList client ID" message:@"Paste the client ID from your MyAnimeList account (Account Settings, API). It stays on this iPad." preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = @"Client ID"; f.text = [AFMalStore shared].clientID; f.clearButtonMode = UITextFieldViewModeAlways;
        f.autocorrectionType = UITextAutocorrectionTypeNo; f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    __weak UIAlertController *w = a;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        [AFMalStore shared].clientID = [AFWords(w.textFields.firstObject.text ?: @"") componentsJoinedByString:@""];
        if (saved) saved();
    }]];
    AFPresent(vc, a);
}

static const CGFloat kGap = 14, kSide = 16, kText = 82;      // room for three lines of name and one of date

@interface AFAnimeCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *cover;
@property (nonatomic, strong) UILabel *name, *date, *missing;
@property (nonatomic, copy) NSString *url;
@end
@implementation AFAnimeCell
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.contentView.backgroundColor = AFBack();
        _cover = [UIImageView new]; _cover.backgroundColor = AFHead(); _cover.clipsToBounds = YES;
        UILabel *(^mk)(UIFont *, UIColor *) = ^(UIFont *font, UIColor *c) {
            UILabel *l = [UILabel new]; l.font = font; l.textColor = c; l.backgroundColor = AFBack(); return l; };
        _name = mk([UIFont boldSystemFontOfSize:14], AFInk()); _name.numberOfLines = 3;
        _date = mk([UIFont systemFontOfSize:14], AFSoft());
        _missing = mk([UIFont systemFontOfSize:14], AFSoft());
        _missing.text = @"No cover"; _missing.textAlignment = NSTextAlignmentCenter; _missing.backgroundColor = [UIColor clearColor];
        for (UIView *v in @[ _cover, _missing, _name, _date ]) [self.contentView addSubview:v];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width, h = self.contentView.bounds.size.height - kText;
    _cover.frame = CGRectMake(0, 0, w, h); _missing.frame = _cover.frame;
    CGFloat n = MIN(ceil([_name sizeThatFits:CGSizeMake(w, 60)].height), 52);
    _name.frame = CGRectMake(0, h + 6, w, n);
    _date.frame = CGRectMake(0, h + 6 + n + 2, w, 18);
}
- (void)setHighlighted:(BOOL)h { [super setHighlighted:h]; self.contentView.alpha = h ? 0.55 : 1; }
@end

@interface AFSectionHeader : UICollectionReusableView
@property (nonatomic, strong) UILabel *label;
@end
@implementation AFSectionHeader
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.backgroundColor = AFHead();
        _label = [[UILabel alloc] initWithFrame:CGRectInset(self.bounds, kSide, 0)];
        _label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _label.font = [UIFont boldSystemFontOfSize:16]; _label.textColor = AFInk();
        [self addSubview:_label];
    }
    return self;
}
@end

@interface AFMalController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UISearchBarDelegate>
@end
@implementation AFMalController {
    NSArray *_tabs, *_sections; NSString *_tabKey, *_shownKey; NSInteger _index;
    UISegmentedControl *_seg; UICollectionView *_grid; UIRefreshControl *_pull; UILabel *_status; UIButton *_add; CGSize _coverSize; NSDate *_loaded;
    UISearchBar *_bar; UIBarButtonItem *_filterButton; AFMalFilter *_filter; NSArray *_anime, *_found; NSString *_searched;
}
- (instancetype)init { if ((self = [super init])) self.title = @"MyAnimeList"; return self; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = AFBack();
    self.automaticallyAdjustsScrollViewInsets = NO;
    self.edgesForExtendedLayout = UIRectEdgeNone;
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    _seg = [[UISegmentedControl alloc] initWithFrame:CGRectMake(kSide, 10, w - kSide * 2, 36)];
    _seg.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_seg setTitleTextAttributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:15] } forState:UIControlStateNormal];
    [_seg addTarget:self action:@selector(picked) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:_seg];

    _bar = [[UISearchBar alloc] initWithFrame:CGRectMake(8, 50, w - 16, 44)];
    _bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _bar.placeholder = @"Find in this season"; _bar.delegate = self; _bar.searchBarStyle = UISearchBarStyleMinimal;
    _bar.autocorrectionType = UITextAutocorrectionTypeNo; _bar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    AFStyleSearchBar(_bar);
    if (AFCurrentTheme() != AFThemeLight) [_bar setBackgroundImage:[UIImage new] forBarPosition:UIBarPositionAny barMetrics:UIBarMetricsDefault];
    [self.view addSubview:_bar];
    _filterButton = [[UIBarButtonItem alloc] initWithTitle:@"Filter" style:UIBarButtonItemStylePlain target:self action:@selector(openFilter)];
    self.navigationItem.rightBarButtonItem = _filterButton;
    _filter = SharedFilter(); _filter.text = nil;
    [self filterTitle];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(returned) name:UIApplicationDidBecomeActiveNotification object:nil];

    UICollectionViewFlowLayout *l = [UICollectionViewFlowLayout new];
    l.minimumInteritemSpacing = kGap; l.minimumLineSpacing = kGap; l.sectionInset = UIEdgeInsetsMake(14, kSide, 18, kSide);
    l.sectionHeadersPinToVisibleBounds = YES;
    _grid = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 98, w, h - 98) collectionViewLayout:l];
    _grid.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _grid.backgroundColor = AFBack(); _grid.alwaysBounceVertical = YES; _grid.dataSource = self; _grid.delegate = self;
    [_grid registerClass:[AFAnimeCell class] forCellWithReuseIdentifier:@"a"];
    [_grid registerClass:[AFSectionHeader class] forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"h"];
    [_grid addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)]];
    [self.view addSubview:_grid];
    _pull = [UIRefreshControl new]; _pull.tintColor = AFSoft();
    _grid.indicatorStyle = AFCurrentTheme() == AFThemeLight ? UIScrollViewIndicatorStyleDefault : UIScrollViewIndicatorStyleWhite;
    _grid.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [_pull addTarget:self action:@selector(fetch) forControlEvents:UIControlEventValueChanged];
    [_grid addSubview:_pull];

    _status = [[UILabel alloc] initWithFrame:CGRectMake(40, 170, w - 80, 150)];
    _status.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _status.numberOfLines = 0; _status.textAlignment = NSTextAlignmentCenter; _status.textColor = AFSoft(); _status.font = [UIFont systemFontOfSize:18];
    [self.view addSubview:_status];
    _add = [UIButton buttonWithType:UIButtonTypeSystem];
    _add.frame = CGRectMake((w - 220) / 2, 330, 220, 48);
    _add.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [_add setTitle:@"Enter client ID" forState:UIControlStateNormal]; [_add setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _add.titleLabel.font = [UIFont boldSystemFontOfSize:17]; _add.backgroundColor = AFFill(); _add.layer.cornerRadius = 8;
    [_add addTarget:self action:@selector(ask) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_add];
    [self status:nil];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self checkDate]; }
- (void)returned { if (self.view.window) [self checkDate]; }          // back from another app, perhaps days later
- (void)checkDate {
    // The seasons follow the date; start on the site's default page whenever they move on.
    NSDate *now = [NSDate date];
    NSArray *tabs = AFSeasonTabs(now, AFFixedZone([NSTimeZone localTimeZone], now));
    NSString *key = [(AFSeason *)tabs[1] key];
    if (![key isEqualToString:_tabKey]) {
        _tabs = tabs; _tabKey = key; _index = 1; _shownKey = nil;
        [self leaveSearch];
        [_seg removeAllSegments];
        [tabs enumerateObjectsUsingBlock:^(AFSeason *s, NSUInteger i, BOOL *stop) { [self->_seg insertSegmentWithTitle:[s name] atIndex:i animated:NO]; }];
        _seg.selectedSegmentIndex = 1;
    }
    [self show];
}
- (void)didReceiveMemoryWarning { [super didReceiveMemoryWarning]; [[AFCovers shared] freeMemory]; }
- (void)ask { AFAskClientID(self, ^{ self->_shownKey = nil; [self show]; }); }
- (void)picked { [_bar resignFirstResponder]; [self leaveSearch]; _index = _seg.selectedSegmentIndex; [self show]; }
- (void)status:(NSString *)s {
    _status.text = s; _status.hidden = !s;
    _add.hidden = !s || [AFMalStore shared].clientID != nil;
}
- (void)setAnime:(NSArray *)anime { _anime = anime; [self apply]; }
// Rebuild the grid from the season's list, or from the results of a search of the whole site.
- (void)apply {
    _sections = _found ? AFMalFound(_found, _filter) : _anime ? AFMalSections(_anime, _tabs[_index], _tabs, _filter) : nil;
    [_grid reloadData];
}
- (void)applyFromTop {
    [self apply];
    [_grid setContentOffset:CGPointZero animated:NO];
    if ([AFMalStore shared].clientID && (_found || _anime.count)) [self status:_sections.count ? nil : [self emptyText]];
}
- (NSString *)emptyText {
    if (_found) return _found.count ? @"Your filters hide everything MyAnimeList found." : [NSString stringWithFormat:@"MyAnimeList found nothing for “%@”.", _searched];
    if (_filter.text.length) return [NSString stringWithFormat:@"Nothing matches in %@.\n\nTap Search on the keyboard to look through all of MyAnimeList.", [(AFSeason *)_tabs[_index] name]];
    return _anime.count && _filter.count ? @"No anime here matches your filters." : @"MyAnimeList has nothing listed here yet.";
}

#pragma mark Search

- (void)leaveSearch { [[AFMalStore shared] cancelSearch]; _found = nil; _searched = nil; }
- (void)searchBar:(UISearchBar *)b textDidChange:(NSString *)text {
    [self leaveSearch];
    _filter.text = text;
    if (_anime) [self applyFromTop]; else [self show];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)b {
    [b resignFirstResponder];
    NSString *q = [AFWords(b.text ?: @"") componentsJoinedByString:@" "];
    if (![AFMalStore shared].clientID) { [self show]; return; }
    if (q.length < 3) { AFToast(@"Type at least 3 letters to search all of MyAnimeList."); return; }
    [self leaveSearch];
    _searched = q;
    _sections = nil; [_grid reloadData];
    [self status:@"Searching all of MyAnimeList…"];
    [[AFMalStore shared] search:q completion:^(NSArray *anime, NSError *error) {
        if (error) {                                    // go back to the season, still narrowed by the text
            self->_searched = nil;
            [self applyFromTop];
            if (!self->_anime.count) [self status:AFExplain(error)]; else AFToast(AFExplain(error));
            return;
        }
        self->_found = anime ?: @[];
        [self applyFromTop];
    }];
}

#pragma mark Filter

// Sort, Kids and R18+ are remembered; type and genre last until the app closes.
static AFMalFilter *SharedFilter(void) {
    static AFMalFilter *f;
    if (!f) {
        NSUserDefaults *u = [NSUserDefaults standardUserDefaults];
        f = [AFMalFilter new]; f.types = [NSMutableSet set]; f.genres = [NSMutableDictionary dictionary];
        f.kids = [u boolForKey:@"malKids"]; f.adult = [u boolForKey:@"malAdult"];
        NSInteger s = [u integerForKey:@"malSort"]; f.sort = s >= 0 && s <= AFMalSortName ? s : AFMalSortSite;
    }
    return f;
}
- (void)filterTitle { _filterButton.title = AFFilterTitle([_filter count]); }
- (void)openFilter {
    [_bar resignFirstResponder];
    if (self.presentedViewController) return;
    AFMalFilterController *v = [[AFMalFilterController alloc] initWithFilter:_filter genres:AFMalGenres(_found ?: _anime) changed:^{
        NSUserDefaults *u = [NSUserDefaults standardUserDefaults];
        [u setBool:self->_filter.kids forKey:@"malKids"]; [u setBool:self->_filter.adult forKey:@"malAdult"]; [u setInteger:self->_filter.sort forKey:@"malSort"];
        [self filterTitle];
        if (!self->_searched || self->_found) [self applyFromTop];       // not while a search is under way
    }];
    AFShowPanel(self, v, _filterButton);
}

- (void)show {
    AFSeason *s = _tabs[_index];
    [_pull endRefreshing];
    if ([AFMalStore shared].clientID == nil) {
        _shownKey = nil; [self setAnime:nil];
        [self status:@"To load the season lists, AniFeed needs a client ID from your MyAnimeList account."];
        return;
    }
    BOOL (^old)(NSDate *) = ^BOOL(NSDate *d) { return !d || fabs([d timeIntervalSinceNow]) > 12 * 3600; };
    if (_searched || ([_shownKey isEqualToString:[s key]] && _anime && !old(_loaded))) return;
    _shownKey = [s key];
    NSDate *date = nil;
    NSArray *saved = [[AFMalStore shared] savedFor:s date:&date];
    _loaded = date;
    [self setAnime:saved];
    [_grid setContentOffset:CGPointZero animated:NO];
    [self status:_sections.count ? nil : saved.count ? [self emptyText] : @"Loading…"];
    if (!saved.count || old(date)) [self fetch];
}
- (void)fetch {
    if ([AFMalStore shared].clientID == nil) { [_pull endRefreshing]; [self show]; return; }
    AFSeason *s = _tabs[_index];
    [[AFMalStore shared] load:s completion:^(NSArray *anime, NSError *error) {
        [self->_pull endRefreshing];
        if (![[s key] isEqualToString:self->_shownKey]) return;
        if (anime) {
            self->_loaded = [NSDate date];
            self->_anime = anime;
            if (self->_searched) return;                                  // a search is on screen; the list is ready behind it
            [self apply];
            [self status:self->_sections.count ? nil : [self emptyText]];
        } else if (self->_anime.count || self->_searched) AFToast(AFExplain(error));      // the saved list stays
        else { [self setAnime:nil]; [self status:[AFExplain(error) stringByAppendingString:@"\n\nPull down to try again."]]; }
    }];
}

#pragma mark Copying

- (AFAnime *)at:(NSIndexPath *)p { return _sections[p.section][@"items"][p.item]; }
- (void)collectionView:(UICollectionView *)c didSelectItemAtIndexPath:(NSIndexPath *)p {
    [c deselectItemAtIndexPath:p animated:NO];
    AFAnime *a = [self at:p];
    AFCopyName(a.title, @"Copied: ");
}
- (void)held:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    NSIndexPath *p = [_grid indexPathForItemAtPoint:[g locationInView:_grid]];
    if (!p) return;
    AFAnime *a = [self at:p];
    if (!a.english) { AFToast(@"MyAnimeList lists no English name. Tap to copy the Japanese one."); return; }
    AFCopyName(a.english, @"Copied English name: ");
}

#pragma mark Grid

- (CGSize)itemSize {
    CGFloat w = _grid.bounds.size.width - kSide * 2;
    NSInteger n = MAX(2, (NSInteger)((w + kGap) / (150 + kGap)));
    CGFloat iw = floor((w - kGap * (n - 1)) / n);
    _coverSize = CGSizeMake(iw, floor(iw * 1.42));
    return CGSizeMake(iw, _coverSize.height + kText);
}
- (CGSize)collectionView:(UICollectionView *)c layout:(UICollectionViewLayout *)l sizeForItemAtIndexPath:(NSIndexPath *)p { return [self itemSize]; }
- (CGSize)collectionView:(UICollectionView *)c layout:(UICollectionViewLayout *)l referenceSizeForHeaderInSection:(NSInteger)s { return CGSizeMake(c.bounds.size.width, 34); }
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)c { return _sections.count; }
- (NSInteger)collectionView:(UICollectionView *)c numberOfItemsInSection:(NSInteger)s { return [_sections[s][@"items"] count]; }
- (UICollectionReusableView *)collectionView:(UICollectionView *)c viewForSupplementaryElementOfKind:(NSString *)k atIndexPath:(NSIndexPath *)p {
    AFSectionHeader *h = [c dequeueReusableSupplementaryViewOfKind:k withReuseIdentifier:@"h" forIndexPath:p];
    h.label.text = [NSString stringWithFormat:@"%@: %lu", _sections[p.section][@"title"], (unsigned long)[_sections[p.section][@"items"] count]];
    return h;
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)c cellForItemAtIndexPath:(NSIndexPath *)p {
    AFAnimeCell *x = [c dequeueReusableCellWithReuseIdentifier:@"a" forIndexPath:p];
    AFAnime *a = [self at:p];
    x.name.text = a.title; x.date.text = [a dateText]; x.url = a.cover;
    if (_coverSize.width < 1) [self itemSize];
    CGSize size = _coverSize;
    UIImage *i = [[AFCovers shared] ready:a.cover size:size];
    x.cover.image = i; x.missing.hidden = a.cover.length > 0;
    if (!i && a.cover.length) {
        __weak AFAnimeCell *w = x; NSString *url = a.cover;
        [[AFCovers shared] load:url size:size completion:^(UIImage *image) {
            if (![w.url isEqualToString:url]) return;
            w.cover.image = image; w.missing.hidden = image != nil;
        }];
    }
    [x setNeedsLayout];
    return x;
}
- (void)collectionView:(UICollectionView *)c didEndDisplayingCell:(UICollectionViewCell *)x forItemAtIndexPath:(NSIndexPath *)p {
    // Skip covers that were scrolled past. Checked a moment later, because a reload reuses cells that are still on screen.
    NSString *url = [(AFAnimeCell *)x url];
    dispatch_async(dispatch_get_main_queue(), ^{
        for (AFAnimeCell *v in self->_grid.visibleCells) if ([v.url isEqualToString:url]) return;
        [[AFCovers shared] cancel:url];
    });
}
- (void)viewWillTransitionToSize:(CGSize)s withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)t {
    [super viewWillTransitionToSize:s withTransitionCoordinator:t];
    [t animateAlongsideTransition:^(id x) { [self->_grid.collectionViewLayout invalidateLayout]; }
                       completion:^(id x) { [self itemSize]; [self->_grid reloadData]; }];
}
@end
