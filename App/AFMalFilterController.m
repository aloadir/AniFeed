#import "AFUI.h"

@implementation AFMalFilterController { AFMalFilter *_f; NSArray *_genres, *_types; void (^_changed)(void); UISwitch *_kids, *_adult; }
- (instancetype)initWithFilter:(AFMalFilter *)f genres:(NSArray *)genres changed:(void (^)(void))changed {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) {
        self.title = @"Filter"; _f = f; _changed = [changed copy];
        _types = @[ @"TV", @"ONA", @"OVA", @"Movie", @"Special" ];
        // Genres chosen in another season stay in the list, so they can be switched off.
        NSMutableArray *all = [NSMutableArray array]; NSMutableSet *have = [NSMutableSet set];
        for (NSDictionary *g in genres) [have addObject:g[@"id"]];
        for (NSString *g in f.genres) if (![have containsObject:g]) [all addObject:@{ @"id": g, @"name": f.genres[g] }];
        [all addObjectsFromArray:genres ?: @[]];
        _genres = all;
    }
    return self;
}
- (UISwitch *)toggle:(BOOL)on {
    UISwitch *s = [UISwitch new]; s.on = on; s.onTintColor = AFFill();
    [s addTarget:self action:@selector(flipped) forControlEvents:UIControlEventValueChanged];
    return s;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    _kids = [self toggle:_f.kids]; _adult = [self toggle:_f.adult];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Clear all" style:UIBarButtonItemStylePlain target:self action:@selector(clear)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(done)];
}
- (void)done { [self.navigationController.presentingViewController dismissViewControllerAnimated:YES completion:nil]; }
- (void)flipped { _f.kids = _kids.on; _f.adult = _adult.on; _changed(); }
- (void)clear {
    [_f.types removeAllObjects]; [_f.genres removeAllObjects]; _f.sort = AFMalSortSite; _f.kids = _f.adult = NO;
    [_kids setOn:NO animated:YES]; [_adult setOn:NO animated:YES];
    [self.tableView reloadData]; _changed();
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 4; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? 3 : s == 1 ? (NSInteger)_types.count : s == 2 ? 2 : (NSInteger)_genres.count; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return @[ @"Sort by", @"Type", @"Show", @"Genre" ][s]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    return s == 0 ? @"Tap the chosen one again to go back to MyAnimeList's own order."
        : s == 1 ? @"With none chosen, every type is shown."
        : s == 3 ? (_genres.count ? @"Shows anime that have every genre you choose." : @"Genres appear once a season has loaded.") : nil;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"f"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"f"];
    AFStyleCell(c);
    c.tintColor = AFTint(); c.accessoryView = nil; c.selectionStyle = UITableViewCellSelectionStyleDefault;
    BOOL on = NO;
    if (p.section == 0) { c.textLabel.text = @[ @"Score, highest first", @"Start date, earliest first", @"Name, A to Z" ][p.row]; on = _f.sort == p.row + 1; }
    else if (p.section == 1) { c.textLabel.text = _types[p.row]; on = [_f.types containsObject:_types[p.row]]; }
    else if (p.section == 2) {
        c.textLabel.text = p.row ? @"R18+" : @"Kids"; c.selectionStyle = UITableViewCellSelectionStyleNone;
        c.accessoryView = p.row ? _adult : _kids;
    } else { c.textLabel.text = _genres[p.row][@"name"]; on = _f.genres[_genres[p.row][@"id"]] != nil; }
    c.accessoryType = on ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if (p.section == 2) return;
    if (p.section == 0) _f.sort = _f.sort == p.row + 1 ? AFMalSortSite : p.row + 1;
    else if (p.section == 1) {
        NSString *x = _types[p.row];
        if ([_f.types containsObject:x]) [_f.types removeObject:x]; else [_f.types addObject:x];
    } else {
        NSDictionary *g = _genres[p.row];
        if (_f.genres[g[@"id"]]) [_f.genres removeObjectForKey:g[@"id"]]; else _f.genres[g[@"id"]] = g[@"name"];
    }
    // Only the check marks change, so the list keeps its place.
    for (NSIndexPath *v in t.indexPathsForVisibleRows) {
        UITableViewCell *c = [t cellForRowAtIndexPath:v];
        BOOL on = v.section == 0 ? _f.sort == v.row + 1 : v.section == 1 ? [_f.types containsObject:_types[v.row]] : v.section == 3 ? _f.genres[_genres[v.row][@"id"]] != nil : NO;
        c.accessoryType = on ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    }
    _changed();
}
@end
