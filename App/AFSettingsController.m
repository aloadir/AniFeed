#import "AFUI.h"

enum { SecTheme, SecCheck, SecMal, SecStream, SecConnection, SecAbout, SecCount };

@implementation AFSettingsController { UISwitch *_auto; NSString *_report; BOOL _busy; }
- (instancetype)init { if ((self = [super initWithStyle:UITableViewStyleGrouped])) self.title = @"Settings"; return self; }
- (void)viewDidLoad {
    [super viewDidLoad];
    NSUserDefaults *u = [NSUserDefaults standardUserDefaults];
    _auto = [UISwitch new]; _auto.onTintColor = AFFill();
    _auto.on = ![u objectForKey:@"autoRefresh"] || [u boolForKey:@"autoRefresh"];
    [_auto addTarget:self action:@selector(flip) forControlEvents:UIControlEventValueChanged];
}
- (void)flip { [[NSUserDefaults standardUserDefaults] setBool:_auto.on forKey:@"autoRefresh"]; }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self.tableView reloadData]; }
- (void)begin:(NSString *)t { _busy = YES; _report = t; [self.tableView reloadData]; }
- (void)finish:(NSMutableArray *)l start:(NSDate *)start error:(NSError *)e {
    if (e) {
        NSError *under = e.userInfo[NSUnderlyingErrorKey];
        [l addObject:[NSString stringWithFormat:@"Error code: %@ %ld%@", e.domain, (long)e.code, under ? [NSString stringWithFormat:@" / %@ %ld", under.domain, (long)under.code] : @""]];
    }
    NSDate *now = [NSDate date];
    [l addObject:[NSString stringWithFormat:@"Time taken: %.1f s", [now timeIntervalSinceDate:start]]];
    [l addObject:[NSString stringWithFormat:@"AniFeed %@, iOS %@, iPad date %@, zone %@ (UTC %+.1f)", [NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"],
        [UIDevice currentDevice].systemVersion, [NSDateFormatter localizedStringFromDate:now dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle],
        [NSTimeZone localTimeZone].name, [[NSTimeZone localTimeZone] secondsFromGMT] / 3600.0]];
    _report = [l componentsJoinedByString:@"\n"]; _busy = NO;
    [self.tableView reloadData];
}
- (void)testNyaa {
    if (_busy) return;
    [self begin:@"Connecting to nyaa.si…"];
    AFClient *c = [AFClient shared];
    c.lastType = nil; c.lastStatus = 0; c.lastBytes = 0;
    NSDate *start = [NSDate date];
    [c fetchQuery:@"1080p" category:@"1_0" filter:@"0" completion:^(NSArray *items, NSError *e) {
        NSMutableArray *l = [NSMutableArray array];
        [l addObject:items ? @"It works: the app can read Nyaa's feed." : [@"It failed: " stringByAppendingString:AFExplain(e)]];
        [l addObject:[@"Certificate: " stringByAppendingString:[c certificateNoteFor:@"nyaa.si"]]];
        [l addObject:c.lastStatus ? [NSString stringWithFormat:@"Answer: HTTP %ld, %@, %lu bytes", (long)c.lastStatus, c.lastType ?: @"no type", (unsigned long)c.lastBytes] : @"Answer: none"];
        if (items) [l addObject:[NSString stringWithFormat:@"Entries read: %lu, newest %@", (unsigned long)items.count, AFDateText([items.firstObject date])]];
        [self finish:l start:start error:e];
    }];
}
- (void)testMal {
    if (_busy) return;
    AFMalStore *m = [AFMalStore shared];
    if (!m.clientID) { AFAlert(self, @"No client ID yet", @"Enter your MyAnimeList client ID above first."); return; }
    [self begin:@"Connecting to MyAnimeList…"];
    NSDate *start = [NSDate date];
    NSArray *tabs = AFSeasonTabs(start, AFFixedZone([NSTimeZone localTimeZone], start));
    AFSeason *s = tabs[1];
    [m load:s completion:^(NSArray *anime, NSError *e) {
        NSMutableArray *l = [NSMutableArray array];
        [l addObject:anime.count ? @"It works: the app can read MyAnimeList." : [@"It failed: " stringByAppendingString:e ? AFExplain(e) : @"the list came back empty."]];
        [l addObject:[@"Certificate: " stringByAppendingString:[[AFClient shared] certificateNoteFor:@"api.myanimelist.net"]]];
        [l addObject:m.lastStatus ? [NSString stringWithFormat:@"Answer: HTTP %ld, %lu bytes", (long)m.lastStatus, (unsigned long)m.lastBytes] : @"Answer: none"];
        if (!anime.count) { [self finish:l start:start error:e]; return; }
        NSInteger en = 0, dated = 0, hidden = 0; NSString *cover = nil;
        for (AFAnime *a in anime) { if (a.english) en++; if (a.start) dated++; if (a.hidden) hidden++; if (!cover) cover = a.cover; }
        NSMutableArray *g = [NSMutableArray array];
        for (NSDictionary *d in AFMalSections(anime, s, tabs, nil)) [g addObject:[NSString stringWithFormat:@"%@ %lu", d[@"title"], (unsigned long)[d[@"items"] count]]];
        [l addObject:[NSString stringWithFormat:@"%@: %lu entries, %ld with an English name, %ld with a date, %ld hidden", [s name], (unsigned long)anime.count, (long)en, (long)dated, (long)hidden]];
        [l addObject:[@"Sections: " stringByAppendingString:[g componentsJoinedByString:@", "]]];
        NSURL *u = [NSURL URLWithString:cover ?: @""];
        if (!u.host) { [l addObject:@"Cover: none listed"]; [self finish:l start:start error:nil]; return; }
        [[AFClient shared] get:u headers:nil completion:^(NSData *data, NSInteger status, NSString *type, NSError *ce) {
            BOOL ok = status == 200 && [UIImage imageWithData:data ?: [NSData data]] != nil;
            dispatch_async(dispatch_get_main_queue(), ^{
                [l addObject:[NSString stringWithFormat:@"Cover: %@, %@, HTTP %ld, %@, certificate %@", ok ? @"loaded" : @"failed", u.host, (long)status, type ?: @"no type", [[AFClient shared] certificateNoteFor:u.host]]];
                [self finish:l start:start error:ce];
            });
        }];
    }];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return SecCount; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == SecTheme ? 3 : s == SecConnection ? (_report ? (_busy ? 3 : 4) : 2) : 1; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return @[ @"Appearance", @"Checking for episodes", @"MyAnimeList", @"Stream", @"Connection", @"About" ][s]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    return @[ @"Small iOS pop-ups, such as the category menu, stay light in every mode.",
              @"Checks every series when you open the app, at most once every 15 minutes. Pull down on the list to check at any time.",
              @"Create one at myanimelist.net/apiconfig. The season lists and covers come from MyAnimeList.",
              @"What the Stream tab did, in this session and the one before. It helps to find out why a video stopped or didn't open.",
              @"If something doesn't load, run the test and copy the report. The report never includes your client ID.", @"" ][s];
}
- (NSDictionary *)reportFont { return @{ NSFontAttributeName: [UIFont systemFontOfSize:15] }; }
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p {
    if (p.section == SecConnection && p.row == 2) return ceil([_report boundingRectWithSize:CGSizeMake(t.bounds.size.width - 48, 2000)
        options:NSStringDrawingUsesLineFragmentOrigin attributes:[self reportFont] context:nil].size.height) + 32;
    return 50;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    AFStyleCell(c);
    if (p.section == SecTheme) {
        c.textLabel.text = @[ @"Light", @"Dark gray", @"Black" ][p.row]; c.tintColor = AFTint();
        c.accessoryType = p.row == AFCurrentTheme() ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    }
    else if (p.section == SecCheck) { c.textLabel.text = @"Check when the app opens"; c.accessoryView = _auto; c.selectionStyle = UITableViewCellSelectionStyleNone; }
    else if (p.section == SecMal) {
        NSString *k = [AFMalStore shared].clientID;
        c.textLabel.text = @"Client ID"; c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        c.detailTextLabel.text = !k ? @"Not set" : k.length > 8 ? [@"Ends in " stringByAppendingString:[k substringFromIndex:k.length - 4]] : @"Set";
    }
    else if (p.section == SecStream) { c.textLabel.text = @"Log"; c.accessoryType = UITableViewCellAccessoryDisclosureIndicator; }
    else if (p.section == SecAbout) { c.textLabel.text = @"AniFeed"; c.detailTextLabel.text = [@"Version " stringByAppendingString:[NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"] ?: @"?"]; c.selectionStyle = UITableViewCellSelectionStyleNone; }
    else if (p.row == 2) {
        c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        AFStyleCell(c);
        c.textLabel.text = _report; c.textLabel.numberOfLines = 0; c.textLabel.font = [self reportFont][NSFontAttributeName];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
    } else {
        c.textLabel.text = @[ @"Test the connection to Nyaa", @"Test the connection to MyAnimeList", @"", @"Copy report" ][p.row];
        c.textLabel.textColor = _busy ? AFSoft() : AFTint();
    }
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if (p.section == SecTheme) {
        // Afterwards, because this rebuilds the screen that is handling the tap.
        if (p.row != AFCurrentTheme()) dispatch_async(dispatch_get_main_queue(), ^{ AFSetTheme(p.row); });
        return;
    }
    if (p.section == SecMal) { AFAskClientID(self, ^{ [self.tableView reloadData]; }); return; }
    if (p.section == SecStream) { [self.navigationController pushViewController:[AFLogController new] animated:YES]; return; }
    if (p.section != SecConnection) return;
    if (p.row == 0) [self testNyaa];
    else if (p.row == 1) [self testMal];
    else if (p.row == 3) { [UIPasteboard generalPasteboard].string = _report; AFToast(@"Report copied"); }
}
@end
