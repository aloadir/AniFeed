#import "AFUI.h"

NSString *AFFilterTitle(NSInteger n) { return n ? [NSString stringWithFormat:@"Filter (%ld on)", (long)n] : @"Filter"; }
void AFShowPanel(UIViewController *vc, UIViewController *panel, UIBarButtonItem *from) {
    if (vc.presentedViewController) return;
    UINavigationController *n = [[UINavigationController alloc] initWithRootViewController:panel];
    n.navigationBar.barStyle = AFBarStyle();
    n.modalPresentationStyle = UIModalPresentationPopover;
    n.preferredContentSize = CGSizeMake(380, 620);
    n.popoverPresentationController.barButtonItem = from;
    n.popoverPresentationController.backgroundColor = AFBar();
    [vc presentViewController:n animated:YES completion:nil];
}
UIView *AFCountHeader(NSString *text, CGFloat width) {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 34)];
    v.backgroundColor = AFHead();
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, 0, width - 32, 34)];
    l.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    l.text = text; l.font = [UIFont systemFontOfSize:14]; l.textColor = AFSoft();
    l.adjustsFontSizeToFitWidth = YES; l.minimumScaleFactor = 0.8;
    [v addSubview:l];
    return v;
}

@implementation AFItemFilterController { AFItemFilter *_f; NSString *_name; void (^_changed)(void); UISwitch *_dead; }
// The order and the 0 seeders switch are remembered; the time interval lasts until the app closes.
+ (AFItemFilter *)filterNamed:(NSString *)name {
    static NSMutableDictionary *all;
    if (!all) all = [NSMutableDictionary dictionary];
    AFItemFilter *f = all[name];
    if (!f) {
        NSUserDefaults *u = [NSUserDefaults standardUserDefaults];
        f = [AFItemFilter new];
        NSInteger o = [u integerForKey:[name stringByAppendingString:@"Order"]];
        f.order = o >= 0 && o < AFOrderCount ? o : AFOrderNewest;
        f.hideDead = [u boolForKey:[name stringByAppendingString:@"HideDead"]];
        all[name] = f;
    }
    return f;
}
- (instancetype)initWithName:(NSString *)name changed:(void (^)(void))changed {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) {
        self.title = @"Filter"; _name = name; _f = [AFItemFilterController filterNamed:name]; _changed = [changed copy];
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    _dead = [UISwitch new]; _dead.on = _f.hideDead; _dead.onTintColor = AFFill();
    [_dead addTarget:self action:@selector(flipped) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Clear all" style:UIBarButtonItemStylePlain target:self action:@selector(clear)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(done)];
}
- (void)done { [self.navigationController.presentingViewController dismissViewControllerAnimated:YES completion:nil]; }
- (void)save {
    NSUserDefaults *u = [NSUserDefaults standardUserDefaults];
    [u setInteger:_f.order forKey:[_name stringByAppendingString:@"Order"]];
    [u setBool:_f.hideDead forKey:[_name stringByAppendingString:@"HideDead"]];
    _changed();
}
- (void)flipped { _f.hideDead = _dead.on; [self save]; }
- (void)clear {
    _f.order = AFOrderNewest; _f.span = 0; _f.hideDead = NO;
    [_dead setOn:NO animated:YES]; [self marks]; [self save];
}
- (BOOL)on:(NSIndexPath *)p { return p.section == 0 ? _f.order == p.row : p.section == 2 ? _f.span == p.row : NO; }
- (void)marks {
    for (NSIndexPath *p in self.tableView.indexPathsForVisibleRows)
        [self.tableView cellForRowAtIndexPath:p].accessoryType = [self on:p] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? AFOrderCount : s == 1 ? 1 : AFSpanCount; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return @[ @"Order", @"Seeders", @"Uploaded" ][s]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    return s == 2 ? @"These options work on the results Nyaa sends, which are the 75 newest at most." : nil;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"f"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"f"];
    AFStyleCell(c);
    c.tintColor = AFTint();
    c.textLabel.text = p.section == 0 ? AFOrderName(p.row) : p.section == 1 ? @"Hide 0 seeders" : AFSpanName(p.row);
    c.accessoryView = p.section == 1 ? _dead : nil;
    c.selectionStyle = p.section == 1 ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleDefault;
    c.accessoryType = [self on:p] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if (p.section == 1) return;
    if (p.section == 0) _f.order = p.row; else _f.span = p.row;
    [self marks]; [self save];
}
@end
