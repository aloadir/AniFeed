#import "AFPanels.h"

#pragma mark Subtitles

static NSInteger const kMinSize = 50, kMaxSize = 250, kMaxPosition = 90, kMaxDelay = 6000;

@interface AFSubtitlePanel ()
@property (nonatomic, strong) UILabel *sizeLabel, *positionLabel, *delayLabel;
@property (nonatomic, strong) NSTimer *holdTimer;
@property (nonatomic, strong) UITableViewCell *sizeCell, *positionCell, *delayCell;
@end

@implementation AFSubtitlePanel

- (instancetype)init {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) {
        _selected = -1;
        _size = 100;
    }
    return self;
}

- (UIButton *)button:(NSString *)title action:(SEL)action tag:(NSInteger)tag {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:17];
    b.backgroundColor = AFHead();
    b.layer.cornerRadius = 6;
    b.tag = tag;
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    // Holding a button repeats it, so that small steps do not need many taps.
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)];
    hold.minimumPressDuration = 0.4;
    [b addGestureRecognizer:hold];
    return b;
}

- (void)held:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) {
        [self.holdTimer invalidate];
        self.holdTimer = [NSTimer timerWithTimeInterval:0.09 target:self selector:@selector(repeatButton:) userInfo:g.view repeats:YES];
        [[NSRunLoop mainRunLoop] addTimer:self.holdTimer forMode:NSRunLoopCommonModes];
    } else if (g.state != UIGestureRecognizerStateChanged) {
        [self stopHolding];
    }
}

- (void)repeatButton:(NSTimer *)timer {
    [(UIButton *)timer.userInfo sendActionsForControlEvents:UIControlEventTouchUpInside];
}

- (void)stopHolding {
    [self.holdTimer invalidate];
    self.holdTimer = nil;
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self stopHolding];
}

- (UITableViewCell *)cellWithViews:(NSArray<UIView *> *)views label:(UILabel *)label {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    AFStyleCell(cell);
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    label.textColor = AFInk();
    label.textAlignment = NSTextAlignmentCenter;
    label.font = [UIFont systemFontOfSize:17];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:views];
    row.spacing = 8;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    for (UIView *v in views) if (v != label) [v.widthAnchor constraintEqualToConstant:52].active = YES;
    [cell.contentView addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:12],
        [row.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-12],
        [row.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:6],
        [row.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-6],
    ]];
    return cell;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.sizeLabel = [[UILabel alloc] init];
    self.positionLabel = [[UILabel alloc] init];
    self.delayLabel = [[UILabel alloc] init];
    self.sizeCell = [self cellWithViews:@[
        [self button:@"A−" action:@selector(sizeTapped:) tag:-10], self.sizeLabel,
        [self button:@"A+" action:@selector(sizeTapped:) tag:10]] label:self.sizeLabel];
    self.positionCell = [self cellWithViews:@[
        [self button:@"−" action:@selector(positionTapped:) tag:-1], self.positionLabel,
        [self button:@"+" action:@selector(positionTapped:) tag:1]] label:self.positionLabel];
    self.delayCell = [self cellWithViews:@[
        [self button:@"−1" action:@selector(delayTapped:) tag:-10],
        [self button:@"−0.1" action:@selector(delayTapped:) tag:-1], self.delayLabel,
        [self button:@"+0.1" action:@selector(delayTapped:) tag:1],
        [self button:@"+1" action:@selector(delayTapped:) tag:10]] label:self.delayLabel];
    [self showValues];
}

- (void)showValues {
    self.sizeLabel.text = [NSString stringWithFormat:@"%ld%%", (long)self.size];
    self.positionLabel.text = [NSString stringWithFormat:@"%ld%%", (long)self.position];
    self.delayLabel.text = [NSString stringWithFormat:@"%@%.1f s", self.delay > 0 ? @"+" : @"", self.delay / 10.0];
}

- (void)sizeTapped:(UIButton *)b {
    self.size = MAX(kMinSize, MIN(kMaxSize, self.size + b.tag));
    [self showValues];
    [self.delegate subtitlePanelDidChange:self];
}

- (void)positionTapped:(UIButton *)b {
    self.position = MAX(0, MIN(kMaxPosition, self.position + b.tag));
    [self showValues];
    [self.delegate subtitlePanelDidChange:self];
}

- (void)delayTapped:(UIButton *)b {
    self.delay = MAX(-kMaxDelay, MIN(kMaxDelay, self.delay + b.tag));
    [self showValues];
    [self.delegate subtitlePanelDidChange:self];
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 4; }

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    if (s == 0) return self.tracks.count + 1;
    return s == 3 ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    return @[@"Subtitles", @"Size", @"Position", @"Delay"][s];
}

- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    if (s == 0 && self.tracks.count == 0) return @"This video has no separate subtitles. If you see text in the picture, it is part of the image and cannot be changed.";
    if (s == 2) return @"+ moves the text up, − moves it down. 0% is the bottom of the screen.";
    if (s == 3) return @"+ shows the text later, − shows it earlier.";
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    if (p.section == 1) return self.sizeCell;
    if (p.section == 2) return self.positionCell;
    if (p.section == 3 && p.row == 0) return self.delayCell;
    UITableViewCell *cell = [t dequeueReusableCellWithIdentifier:@"c"]
        ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"];
    cell.accessoryType = UITableViewCellAccessoryNone;
    AFStyleCell(cell);
    cell.tintColor = AFTint();
    if (p.section == 3) {
        cell.textLabel.text = @"Reset delay";
        cell.textLabel.textColor = AFTint();
        return cell;
    }
    cell.textLabel.text = p.row == 0 ? @"Off" : self.tracks[p.row - 1];
    if (p.row - 1 == self.selected) cell.accessoryType = UITableViewCellAccessoryCheckmark;
    return cell;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if (p.section == 0) {
        self.selected = p.row - 1;
        [t reloadSections:[NSIndexSet indexSetWithIndex:0] withRowAnimation:UITableViewRowAnimationNone];
    } else if (p.section == 3 && p.row == 1) {
        self.delay = 0;
        [self showValues];
    } else return;
    [self.delegate subtitlePanelDidChange:self];
}

@end

#pragma mark One choice

@implementation AFChoicePanel

- (instancetype)init { return [super initWithStyle:UITableViewStyleGrouped]; }

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)self.titles.count; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return self.header; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s { return self.footer; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *cell = [t dequeueReusableCellWithIdentifier:@"c"]
        ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"];
    AFStyleCell(cell);
    cell.tintColor = AFTint();
    cell.textLabel.text = self.titles[(NSUInteger)p.row];
    cell.accessoryType = p.row == self.selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if (p.row == self.selected) return;
    self.selected = p.row;
    [t reloadData];
    if (self.picked) self.picked(p.row);
}

@end

#pragma mark Videos of a torrent

@implementation AFFileRow
@end

// Name over details, with a height that follows the length of the name.
@interface AFFileCell : UITableViewCell
@property (nonatomic, strong) UILabel *nameLabel, *infoLabel;
@end

@implementation AFFileCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    if (!(self = [super initWithStyle:style reuseIdentifier:identifier])) return nil;
    _nameLabel = [[UILabel alloc] init];
    _nameLabel.font = [UIFont systemFontOfSize:17];
    _nameLabel.numberOfLines = 0; // the episode number is often near the end of a long name
    _infoLabel = [[UILabel alloc] init];
    _infoLabel.font = [UIFont systemFontOfSize:14];
    _infoLabel.numberOfLines = 0;
    UIView *v = self.contentView;
    for (UILabel *l in @[_nameLabel, _infoLabel]) {
        l.translatesAutoresizingMaskIntoConstraints = NO;
        [v addSubview:l];
        [l.leadingAnchor constraintEqualToAnchor:v.leadingAnchor constant:16].active = YES;
        [l.trailingAnchor constraintEqualToAnchor:v.trailingAnchor constant:-12].active = YES;
    }
    [_nameLabel.topAnchor constraintEqualToAnchor:v.topAnchor constant:11].active = YES;
    [_infoLabel.topAnchor constraintEqualToAnchor:_nameLabel.bottomAnchor constant:4].active = YES;
    [_infoLabel.bottomAnchor constraintEqualToAnchor:v.bottomAnchor constant:-11].active = YES;
    return self;
}
@end

@implementation AFFilePicker

- (instancetype)init {
    if ((self = [super initWithStyle:UITableViewStylePlain])) _current = -1;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Choose a video";
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 72;
    self.tableView.tableFooterView = [[UIView alloc] init];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancelTapped)];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    for (NSUInteger i = 0; i < self.rows.count; i++) {
        if (self.rows[i].index != self.current) continue;
        [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:(NSInteger)i inSection:0]
            atScrollPosition:UITableViewScrollPositionNone animated:YES];
    }
}

- (void)cancelTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)self.rows.count; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    AFFileCell *cell = [t dequeueReusableCellWithIdentifier:@"file"]
        ?: [[AFFileCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"file"];
    AFFileRow *r = self.rows[(NSUInteger)p.row];
    AFStyleCell(cell);
    cell.tintColor = AFTint();
    cell.nameLabel.text = r.name;
    cell.infoLabel.text = r.detail;
    cell.nameLabel.textColor = r.playable ? AFInk() : AFSoft();
    cell.infoLabel.textColor = AFSoft();
    cell.contentView.alpha = r.playable ? 1 : 0.5;
    cell.selectionStyle = r.playable ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    cell.accessoryType = r.index == self.current ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}

- (NSIndexPath *)tableView:(UITableView *)t willSelectRowAtIndexPath:(NSIndexPath *)p {
    return self.rows[(NSUInteger)p.row].playable ? p : nil;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    int index = self.rows[(NSUInteger)p.row].index;
    void (^picked)(int) = self.picked;
    [self dismissViewControllerAnimated:YES completion:^{ if (picked) picked(index); }];
}

@end
