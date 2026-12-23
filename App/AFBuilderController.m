#import "AFUI.h"

typedef NS_ENUM(NSInteger, Sec) { SecPieces, SecSearch, SecOptions, SecPreview };

@interface AFBuilderController () <UITextFieldDelegate>
@end
@implementation AFBuilderController {
    AFSeries *_editing; NSString *_title, *_category, *_filter, *_generated;
    AFPiecesView *_piecesView; UITableViewCell *_piecesCell, *_queryCell, *_excludeCell, *_nameCell, *_hideCell;
    UITextField *_query, *_exclude, *_name; UISwitch *_hide; BOOL _nameTouched;
    NSArray *_preview; NSString *_previewKey, *_previewStatus; NSURLSessionTask *_task; NSInteger _run;
}
- (void)setup:(NSString *)title query:(NSString *)q category:(NSString *)c filter:(NSString *)f {
    _title = title.length ? title : nil; _category = c ?: @"1_0"; _filter = f ?: @"0";
    _query = [self field:@"Words to search for"]; _exclude = [self field:@"For example: HEVC batch"]; _name = [self field:@"Name in your list"];
    _name.autocapitalizationType = UITextAutocapitalizationTypeWords;
    _hide = [UISwitch new]; _hide.onTintColor = AFFill();
    if (_title) {
        _piecesView = [AFPiecesView new];
        NSArray *p = AFPiecesFromTitle(_title);
        if (q) for (AFPiece *x in p) x.selected = AFQueryHasTerm(q, x.term);
        _piecesView.pieces = p;
        __weak AFBuilderController *me = self;
        _piecesView.onTap = ^(AFPiece *x) { [me tapped:x]; };
        _generated = AFQueryFromPieces(p);
        _query.text = q ?: _generated;
        _name.text = AFNameFromPieces(p);
    } else { _query.text = q; _name.text = q; }
}
- (instancetype)initWithTitle:(NSString *)title query:(NSString *)q category:(NSString *)c filter:(NSString *)f {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) { self.title = @"Follow a series"; [self setup:title query:q category:c filter:f]; }
    return self;
}
- (instancetype)initWithSeries:(AFSeries *)s {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) {
        self.title = @"Edit search"; _editing = s; _nameTouched = YES;
        [self setup:s.sourceTitle query:s.query category:s.category filter:s.filter];
        _name.text = s.name; _exclude.text = s.exclude; _hide.on = s.hideIncompatible;
    }
    return self;
}
- (UITextField *)field:(NSString *)hint {
    UITextField *f = [UITextField new];
    f.attributedPlaceholder = [[NSAttributedString alloc] initWithString:hint attributes:@{ NSForegroundColorAttributeName: AFSoft() }];
    f.keyboardAppearance = AFKeyboard(); f.font = [UIFont systemFontOfSize:17]; f.textColor = AFInk(); f.clearButtonMode = UITextFieldViewModeWhileEditing;
    f.autocorrectionType = UITextAutocorrectionTypeNo; f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    f.returnKeyType = UIReturnKeyDone; f.delegate = self;
    [f addTarget:self action:@selector(typed:) forControlEvents:UIControlEventEditingChanged];
    return f;
}
- (UITableViewCell *)cell:(NSString *)label control:(UIView *)v {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    AFStyleCell(c);
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    if ([v isKindOfClass:[UISwitch class]]) { c.textLabel.text = label; c.accessoryView = v; return c; }
    CGSize b = c.contentView.bounds.size;
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, 0, 120, b.height)];
    l.text = label; l.font = [UIFont systemFontOfSize:17]; l.textColor = AFSoft(); l.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    v.frame = CGRectMake(140, 0, b.width - 152, b.height); v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [c.contentView addSubview:l]; [c.contentView addSubview:v];
    return c;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self.tableView registerClass:[AFItemCell class] forCellReuseIdentifier:@"i"];
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:_editing ? @"Save" : @"Follow" style:UIBarButtonItemStyleDone target:self action:@selector(save)];
    if (_piecesView) {
        _piecesCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        AFStyleCell(_piecesCell);
        _piecesCell.selectionStyle = UITableViewCellSelectionStyleNone;
        CGSize b = _piecesCell.contentView.bounds.size;
        _piecesView.frame = CGRectMake(16, 14, b.width - 32, b.height - 28);
        _piecesView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [_piecesCell.contentView addSubview:_piecesView];
    }
    _queryCell = [self cell:@"Search" control:_query]; _excludeCell = [self cell:@"Leave out" control:_exclude];
    _nameCell = [self cell:@"Name" control:_name]; _hideCell = [self cell:@"Hide HEVC, 10-bit, AV1 and 4K" control:_hide];
    [_hide addTarget:self action:@selector(hideChanged) forControlEvents:UIControlEventValueChanged];
    [self load];
}
- (void)viewWillDisappear:(BOOL)a {
    [super viewWillDisappear:a];
    if (self.isMovingFromParentViewController) { [NSObject cancelPreviousPerformRequestsWithTarget:self]; [_task cancel]; }
}

#pragma mark Changes

- (void)tapped:(AFPiece *)p {
    BOOL untouched = [_query.text isEqualToString:_generated];
    p.selected = !p.selected;
    _generated = AFQueryFromPieces(_piecesView.pieces);
    if (untouched) _query.text = _generated;
    else _query.text = p.selected ? [AFWords([NSString stringWithFormat:@"%@ %@", _query.text ?: @"", p.term]) componentsJoinedByString:@" "]
                                  : AFQueryRemovingTerm(_query.text, p.term);
    [self syncPieces];
    if (!_nameTouched) _name.text = AFNameFromPieces(_piecesView.pieces);
    [self soon];
}
// A piece is on exactly when its words are in the search text.
- (void)syncPieces {
    for (AFPiece *p in _piecesView.pieces) p.selected = AFQueryHasTerm(_query.text, p.term);
    [_piecesView reload];
}
- (void)typed:(UITextField *)f {
    if (f == _name) { _nameTouched = YES; return; }
    if (f == _query) { [self syncPieces]; if (!_nameTouched && !_title) _name.text = _query.text; }
    [self soon];
}
- (BOOL)textFieldShouldReturn:(UITextField *)f { [f resignFirstResponder]; return YES; }
- (void)hideChanged { [self showPreview]; }
- (void)soon {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(load) object:nil];
    [self performSelector:@selector(load) withObject:nil afterDelay:1.0];
}
- (NSString *)full { return AFFullQuery(_query.text, _exclude.text); }
- (NSString *)key { return [NSString stringWithFormat:@"%@|%@|%@", [self full], _category, _filter]; }
- (void)load {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(load) object:nil];
    NSString *key = [self key];
    if ([key isEqualToString:_previewKey] && _preview) return;
    [_task cancel];
    NSInteger run = ++_run;
    _preview = nil; _previewKey = nil;
    if (!AFWords(_query.text ?: @"").count) { _previewStatus = @"Choose at least one piece, or type something to search for."; [self showPreview]; return; }
    _previewStatus = @"Checking Nyaa…"; [self showPreview];
    _task = [[AFClient shared] fetchQuery:[self full] category:_category filter:_filter completion:^(NSArray *items, NSError *error) {
        if (run != self->_run) return;
        self->_preview = items; self->_previewKey = items ? key : nil;
        self->_previewStatus = error ? AFExplain(error) : nil;
        [self showPreview];
    }];
}
- (NSArray *)rows {
    if (!_hide.on) return _preview ?: @[];
    NSMutableArray *a = [NSMutableArray array];
    for (AFItem *i in _preview) if (![i incompatibility]) [a addObject:i];
    return a;
}
- (void)showPreview {
    if (!self.isViewLoaded) return;
    if (!self.view.window) { [self.tableView reloadData]; return; }
    [UIView performWithoutAnimation:^{
        [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:[self indexOf:SecPreview]] withRowAnimation:UITableViewRowAnimationNone];
    }];
}
- (void)save {
    [self.view endEditing:YES];
    if (!AFWords(_query.text ?: @"").count) { AFAlert(self, @"Nothing to search for", @"Choose at least one piece of the title, or type a search."); return; }
    NSString *key = [self key];
    for (AFSeries *o in [AFStore shared].series) {
        if (o != _editing && [[NSString stringWithFormat:@"%@|%@|%@", [o fullQuery], o.category, o.filter] caseInsensitiveCompare:key] == NSOrderedSame) {
            AFAlert(self, @"Already in your list", [NSString stringWithFormat:@"“%@” uses this same search.", o.name]); return;
        }
    }
    AFSeries *s = _editing ?: [AFSeries new];
    BOOL same = _editing && [[NSString stringWithFormat:@"%@|%@|%@", [s fullQuery], s.category, s.filter] isEqualToString:key];
    s.query = [AFWords(_query.text) componentsJoinedByString:@" "]; s.exclude = _exclude.text ?: @"";
    s.category = _category; s.filter = _filter; s.hideIncompatible = _hide.on; s.sourceTitle = _title;
    NSString *n = [AFWords(_name.text ?: @"") componentsJoinedByString:@" "];
    s.name = n.length ? n : s.query;
    NSArray *items = [key isEqualToString:_previewKey] ? _preview : nil;
    if (!_editing) [[AFStore shared] add:s items:items];
    else if (same) [[AFStore shared] touched:s];
    else [[AFStore shared] updated:s items:items];
    if (!items && !same) [[AFStore shared] refresh:s completion:nil];
    UITabBarController *tabs = self.tabBarController; UINavigationController *nav = self.navigationController;
    BOOL editing = _editing != nil;
    if (editing) [nav popViewControllerAnimated:YES];
    else {
        [nav popToRootViewControllerAnimated:NO];
        [(UINavigationController *)tabs.viewControllers[AFTabSeries] popToRootViewControllerAnimated:NO];
        tabs.selectedIndex = AFTabSeries;
        AFToast([NSString stringWithFormat:@"Following %@", s.name]);
    }
}

#pragma mark Table

- (Sec)sec:(NSInteger)i { return _piecesView ? i : i + 1; }
- (NSInteger)indexOf:(Sec)s { return _piecesView ? s : s - 1; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return _piecesView ? 4 : 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    switch ([self sec:s]) { case SecPieces: return 1; case SecSearch: return 2; case SecOptions: return 4; default: return MIN((NSInteger)[self rows].count, 15); }
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    switch ([self sec:s]) {
        case SecPieces: return @"Tap the parts of the title to search for";
        case SecSearch: return @"Search text";
        case SecOptions: return @"In your list";
        default: {
            NSInteger n = [self rows].count, all = _preview.count;
            if (!_preview) return @"Preview";
            NSString *c = all >= 75 ? @"75 or more" : [NSString stringWithFormat:@"%ld", (long)all];
            return n == all ? [NSString stringWithFormat:@"Preview: %@ found", c] : [NSString stringWithFormat:@"Preview: %@ found, %ld hidden", c, (long)(all - n)];
        }
    }
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    switch ([self sec:s]) {
        case SecPieces: return @"Leave out the episode number, or the search will only find that one episode.";
        case SecSearch: return @"Nyaa matches the start of each word, so S02 also finds S02E05.";
        case SecOptions: return @"The iPad 2 has no hardware support for HEVC, 10-bit, AV1 or 4K video. Hiding goes by the title, so it misses files that don't say.";
        default: return _previewStatus ?: (_preview && !_preview.count) ? @"Nothing found. Turn off a piece or try another category." : nil;
    }
}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p {
    Sec s = [self sec:p.section];
    if (s == SecPieces) return [_piecesView heightForWidth:t.bounds.size.width - 32] + 28;
    if (s == SecPreview) return [AFItemCell heightFor:[self rows][p.row] width:t.bounds.size.width];
    return 50;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    switch ([self sec:p.section]) {
        case SecPieces: return _piecesCell;
        case SecSearch: return p.row ? _excludeCell : _queryCell;
        case SecOptions: {
            if (p.row == 0) return _nameCell;
            if (p.row == 3) return _hideCell;
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
            AFStyleCell(c);
            c.textLabel.text = p.row == 1 ? @"Category" : @"Uploads";
            c.detailTextLabel.text = p.row == 1 ? AFCategoryName(_category) : AFFilterName(_filter);
            c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            return c;
        }
        default: {
            AFItemCell *c = [t dequeueReusableCellWithIdentifier:@"i" forIndexPath:p];
            AFItem *i = [self rows][p.row];
            [c show:i isNew:NO]; c.onPlay = ^{ AFPlay(i); }; c.onCopy = ^{ AFCopyMagnet(i); }; c.selectionStyle = UITableViewCellSelectionStyleNone;
            return c;
        }
    }
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if ([self sec:p.section] != SecOptions || (p.row != 1 && p.row != 2)) return;
    [self.view endEditing:YES];
    BOOL cat = p.row == 1;
    NSArray *codes = cat ? AFCategoryCodes() : AFFilterCodes();
    NSMutableArray *names = [NSMutableArray array];
    for (NSString *c in codes) [names addObject:cat ? AFCategoryName(c) : AFFilterName(c)];
    AFSheet(self, [t cellForRowAtIndexPath:p], nil, names, ^(NSInteger i) {
        if (cat) self->_category = codes[i]; else self->_filter = codes[i];
        [t reloadRowsAtIndexPaths:@[ p ] withRowAnimation:UITableViewRowAnimationNone];
        [self load];
    });
}
- (void)viewWillTransitionToSize:(CGSize)s withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)c {
    [super viewWillTransitionToSize:s withTransitionCoordinator:c];
    [c animateAlongsideTransition:nil completion:^(id x) { [self.tableView reloadData]; }];
}
@end
