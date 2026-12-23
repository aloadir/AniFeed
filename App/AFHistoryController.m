#import "AFUI.h"
#import "AFHistory.h"
#import "AFStream.h"

static const CGFloat kPad = 16;

@interface AFWatchCell : UITableViewCell
@property (nonatomic, copy) void (^onHold)(void);
@end
@implementation AFWatchCell { UILabel *_name, *_video, *_meta; UIView *_track, *_done; CGFloat _part; }
+ (UIFont *)font { return [UIFont systemFontOfSize:16]; }
+ (CGFloat)text:(NSString *)t font:(UIFont *)f width:(CGFloat)w lines:(CGFloat)n {
    CGFloat h = [t boundingRectWithSize:CGSizeMake(w, 200) options:NSStringDrawingUsesLineFragmentOrigin attributes:@{ NSFontAttributeName: f } context:nil].size.height;
    return MIN(ceil(h), ceil(f.lineHeight * n));
}
+ (NSString *)video:(AFWatch *)w { return w.videos > 1 && w.fileName.length ? w.fileName : nil; }      // which one, in a torrent with several
+ (CGFloat)heightFor:(AFWatch *)w width:(CGFloat)width {
    return 12 + [self text:w.title font:[self font] width:width - kPad * 2 lines:3] + ([self video:w] ? 23 : 0) + 5 + 19 + 9 + 4 + 12;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r {
    if ((self = [super initWithStyle:s reuseIdentifier:r])) {
        AFStyleCell(self);
        _name = [UILabel new]; _name.font = [AFWatchCell font]; _name.textColor = AFInk(); _name.numberOfLines = 3;
        _video = [UILabel new]; _video.font = [UIFont systemFontOfSize:14]; _video.textColor = AFSoft(); _video.lineBreakMode = NSLineBreakByTruncatingMiddle;
        _meta = [UILabel new];
        _track = [UIView new]; _done = [UIView new]; _track.layer.cornerRadius = 2; _done.layer.cornerRadius = 2;
        for (UIView *v in @[ _name, _video, _meta, _track, _done ]) [self.contentView addSubview:v];
        [self addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)]];
    }
    return self;
}
- (void)held:(UILongPressGestureRecognizer *)g { if (g.state == UIGestureRecognizerStateBegan && self.onHold) self.onHold(); }
- (void)show:(AFWatch *)w open:(BOOL)open {
    _name.text = w.title.length ? w.title : [@"Unknown title " stringByAppendingString:[w.infoHash substringToIndex:8]];
    _video.text = [AFWatchCell video:w];
    NSString *spot = [w spotText:w.file];
    _part = [w watched:w.file] ? 1 : [w lengthOf:w.file] > 0 ? [w resumeAt:w.file] / [w lengthOf:w.file] : 0;
    NSMutableAttributedString *m = [NSMutableAttributedString new];
    void (^put)(NSString *, UIColor *, BOOL) = ^(NSString *t, UIColor *c, BOOL bold) {
        [m appendAttributedString:[[NSAttributedString alloc] initWithString:t attributes:
            @{ NSForegroundColorAttributeName: c, NSFontAttributeName: bold ? [UIFont boldSystemFontOfSize:14] : [UIFont systemFontOfSize:14] }]];
    };
    if (open) put(@"OPEN NOW    ", AFTint(), YES);
    put([spot ?: @"Not started" stringByAppendingString:@"    "], [w watched:w.file] ? AFGreen() : spot ? AFInk() : AFSoft(), spot != nil);
    put([@"Opened " stringByAppendingString:AFDateText(w.date)], AFSoft(), NO);
    _meta.attributedText = m;
    self.backgroundColor = open ? AFNewRow() : AFCurrentTheme() == AFThemeLight ? [UIColor whiteColor] : AFCard();
    [self colors]; [self setNeedsLayout];
}
// Touching a row clears the colors of the views inside it.
- (void)colors { _track.backgroundColor = AFLine(); _done.backgroundColor = _part >= 1 ? AFGreen() : AFTint(); }
- (void)setSelected:(BOOL)s animated:(BOOL)a { [super setSelected:s animated:a]; [self colors]; }
- (void)setHighlighted:(BOOL)s animated:(BOOL)a { [super setHighlighted:s animated:a]; [self colors]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width - kPad * 2, y = 12, h = [AFWatchCell text:_name.text ?: @"" font:_name.font width:w lines:3];
    _name.frame = CGRectMake(kPad, y, w, h); y += h;
    _video.frame = CGRectMake(kPad, y + 4, w, _video.text ? 19 : 0); y += _video.text ? 23 : 0;
    _meta.frame = CGRectMake(kPad, y + 5, w, 19); y += 24 + 9;
    _track.frame = CGRectMake(kPad, y, w, 4); _done.frame = CGRectMake(kPad, y, ceil(w * _part), 4);
}
@end

@implementation AFHistoryController { UILabel *_empty; UIBarButtonItem *_clear; NSArray *_list; BOOL _own; }
- (instancetype)init { if ((self = [super initWithStyle:UITableViewStylePlain])) self.title = @"History"; return self; }
- (void)viewDidLoad {
    [super viewDidLoad];
    [self.tableView registerClass:[AFWatchCell class] forCellReuseIdentifier:@"w"];
    self.tableView.tableFooterView = [UIView new];
    _clear = [[UIBarButtonItem alloc] initWithTitle:@"Clear" style:UIBarButtonItemStylePlain target:self action:@selector(clear)];
    self.navigationItem.rightBarButtonItem = _clear;
    _empty = [UILabel new];
    _empty.numberOfLines = 0; _empty.textAlignment = NSTextAlignmentCenter; _empty.textColor = AFSoft(); _empty.font = [UIFont systemFontOfSize:18];
    _empty.text = @"Nothing here yet.\n\nThe videos you open appear here, with the point where you stopped.";
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(changed) name:AFHistoryChanged object:nil];
    [self reload];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self reload]; }
- (void)changed { if (!_own && self.view.window && !self.tableView.editing) [self reload]; }
- (void)reload {
    _list = [[[AFHistory shared] list] copy];
    self.tableView.backgroundView = _list.count ? nil : _empty; _clear.enabled = _list.count > 0;
    [self.tableView reloadData];
}
- (void)clear {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Clear the history?" message:@"The links and the points where you stopped are removed. The video that is open now is not affected."
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Clear" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { [[AFHistory shared] clear]; [self reload]; }]];
    AFPresent(self, a);
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _list.count; }
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p { return [AFWatchCell heightFor:_list[p.row] width:t.bounds.size.width]; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    AFWatchCell *c = [t dequeueReusableCellWithIdentifier:@"w" forIndexPath:p];
    AFWatch *w = _list[p.row];
    AFStream *s = [AFStream shared];
    [c show:w open:s.state != AFStreamIdle && [s.infoHash isEqualToString:w.infoHash]];
    c.onHold = ^{ [UIPasteboard generalPasteboard].string = w.magnet; AFToast(@"Magnet link copied"); };
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    AFWatch *w = _list[p.row];
    [[AFStream shared] open:w.magnet title:w.title];
}
- (NSString *)tableView:(UITableView *)t titleForDeleteConfirmationButtonForRowAtIndexPath:(NSIndexPath *)p { return @"Remove"; }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)e forRowAtIndexPath:(NSIndexPath *)p {
    if (e != UITableViewCellEditingStyleDelete) return;
    _own = YES;
    [[AFHistory shared] remove:_list[p.row]];
    _list = [[[AFHistory shared] list] copy];
    [t deleteRowsAtIndexPaths:@[ p ] withRowAnimation:UITableViewRowAnimationFade];
    self.tableView.backgroundView = _list.count ? nil : _empty; _clear.enabled = _list.count > 0;
    _own = NO;
}
- (void)viewWillTransitionToSize:(CGSize)s withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)c {
    [super viewWillTransitionToSize:s withTransitionCoordinator:c];
    [c animateAlongsideTransition:nil completion:^(id x) { [self.tableView reloadData]; }];
}
@end
