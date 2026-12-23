#import "AFPlayer.h"
#import "AFLog.h"
#import "AFPanels.h"
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>

NSString *AFText(std::string const &s) {
    return [[NSString alloc] initWithBytes:s.data() length:s.size() encoding:NSUTF8StringEncoding]
        ?: [[NSString alloc] initWithBytes:s.data() length:s.size() encoding:NSISOLatin1StringEncoding] ?: @"";
}

static NSString *const kSizeKey = @"subtitleSize";         // percent
static NSString *const kPositionKey = @"subtitlePosition"; // percent of the screen height
static NSString *const kSoundKey = @"soundTrack";          // last choice
static NSString *const kLanguageKey = @"subtitleLanguage"; // last choice, "" = off

@interface AFPlayer () <AFSubtitlePanelDelegate, UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIViewController *presenter;
@property (nonatomic, strong) AVPlayerViewController *playerVC;
@property (nonatomic, readwrite) BOOL shown;
@property (nonatomic) NSInteger waiting;   // seconds without appearing on screen
@property (nonatomic, strong) AVPlayerItem *item;
@property (nonatomic) BOOL stalled;
@property (nonatomic) BOOL itemReady;      // iOS repeats "ready" for MKV; only the first one counts
@property (nonatomic) BOOL positionKnown;  // the item is where it should be, so its time can be trusted
@property (nonatomic) BOOL playWhenReady;
@property (nonatomic, strong) UIView *playerButtons;
@property (nonatomic, strong) UIButton *soundButton;
@property (nonatomic) NSInteger retries;
@property (nonatomic) CMTime lastTime;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIButton *subtitleButton;
@property (nonatomic, strong) NSTimer *subtitleTimer;
@property (nonatomic, copy) NSString *subtitleText;
@property (nonatomic) NSInteger subtitleTrack;    // -1 = off
@property (nonatomic) NSInteger subtitleSize;     // percent
@property (nonatomic) NSInteger subtitlePosition; // percent, 0 = bottom
@property (nonatomic, strong) NSLayoutConstraint *subtitleHeight;
@property (nonatomic) NSInteger subtitleDelay;    // tenths of a second
@property (nonatomic) BOOL subtitleChosen;        // a track was picked for this video
@end

@implementation AFPlayer

- (instancetype)init {
    if ((self = [super init])) [self forgetVideo];
    return self;
}

// Nothing from the previous video (position, subtitle, delay) applies to the next one.
- (void)forgetVideo {
    self.subtitleChosen = NO;
    self.subtitleTrack = -1;
    self.subtitleDelay = 0;
    self.retries = 0;
    self.lastTime = kCMTimeZero;
}

- (BOOL)isOpen { return self.playerVC != nil; }
- (double)stoppedAt { return CMTimeGetSeconds(self.lastTime); }

- (void)openFrom:(UIViewController *)vc at:(double)seconds {
    if (self.playerVC || !_core || vc.presentedViewController) return;
    if (!self.subtitleChosen) { // first time for this video: the same sound as last time, if it has it
        NSString *last = [[NSUserDefaults standardUserDefaults] stringForKey:kSoundKey];
        NSUInteger found = last.length ? [[self soundTitles] indexOfObject:last] : NSNotFound;
        if (found != NSNotFound) _core->selectAudio((int)found);
    }
    std::string url = _core->url();
    if (url.empty()) return;
    self.lastTime = CMTimeMakeWithSeconds(seconds, 600);
    self.retries = 0;
    self.playWhenReady = YES;
    self.shown = NO;
    self.waiting = 0;
    self.presenter = vc;
    AFLogAdd(seconds > 3 ? [NSString stringWithFormat:@"opening the player at %.0f s", seconds] : @"opening the player");
    self.playerVC = [[AVPlayerViewController alloc] init];
    [self loadItem:[NSURL URLWithString:AFText(url)]];
    __weak AFPlayer *weakSelf = self;
    [vc presentViewController:self.playerVC animated:YES completion:^{
        weakSelf.shown = YES;
        weakSelf.playerVC.view.tintColor = [UIColor colorWithRed:0 green:0.478 blue:1 alpha:1]; // iOS's own blue, not the theme's
        [weakSelf addSubtitleViews];
    }];
}

- (BOOL)position:(double *)p length:(double *)l {
    if (!self.item || !self.positionKnown) return NO;
    *p = CMTimeGetSeconds(self.item.currentTime);
    *l = CMTimeGetSeconds(self.item.duration);
    return isfinite(*p) && isfinite(*l) && *l > 0;
}

- (void)tick {
    // Closed, or never appeared: don't leave the sound playing without a picture.
    if (self.playerVC && !self.playerVC.presentingViewController && (self.shown || ++self.waiting > 3)) { [self close]; return; }
    if (!self.item || !self.positionKnown) return;
    CMTime t = self.item.currentTime;
    CMTime left = CMTimeSubtract(self.item.duration, t);
    BOOL atEnd = CMTIME_IS_NUMERIC(left) && CMTimeGetSeconds(left) < 3;
    if (atEnd) self.lastTime = kCMTimeZero;
    else if (CMTIME_IS_NUMERIC(t)) self.lastTime = t; // to continue from here next time or after a failure
}

#pragma mark - Subtitles

- (NSString *)titleWithLanguage:(NSString *)language name:(NSString *)name {
    if (language.length == 0) return name;
    NSString *title = [[NSLocale localeWithLocaleIdentifier:@"en"] displayNameForKey:NSLocaleIdentifier value:language] ?: language;
    if (name.length && [name caseInsensitiveCompare:title] != NSOrderedSame) return [NSString stringWithFormat:@"%@ (%@)", title, name];
    return title;
}

// The sound tracks of an MP4, which iOS itself can switch.
- (AVMediaSelectionGroup *)soundGroup {
    if (!self.itemReady || (_core && !_core->audioTracks().empty())) return nil;
    return [self.item.asset mediaSelectionGroupForMediaCharacteristic:AVMediaCharacteristicAudible];
}

- (NSArray<NSString *> *)soundTitles {
    NSMutableArray *titles = [NSMutableArray array];
    for (ts::AudioInfo const &a : _core->audioTracks()) { // MKV
        NSString *title = [self titleWithLanguage:AFText(a.language) name:AFText(a.name)];
        if (title.length == 0) title = [NSString stringWithFormat:@"Track %d", (int)titles.count + 1];
        [titles addObject:[NSString stringWithFormat:@"%@ · %@", title, AFText(a.codec)]];
    }
    if (titles.count) return titles;
    for (AVMediaSelectionOption *o in [self soundGroup].options) { // MP4
        NSString *language = o.extendedLanguageTag;
        if ([language isEqualToString:@"und"]) language = nil;
        NSString *title = language.length ? [self titleWithLanguage:language name:@""] : @"";
        title = title.length ? [NSString stringWithFormat:@"%d · %@", (int)titles.count + 1, title]
            : [NSString stringWithFormat:@"Track %d", (int)titles.count + 1];
        [titles addObject:title];
    }
    if (titles.count == 0) for (AVPlayerItemTrack *t in self.item.tracks)
        if ([t.assetTrack.mediaType isEqualToString:AVMediaTypeAudio] && titles.count == 0) [titles addObject:@"Track 1"];
    return titles;
}

- (NSInteger)currentSound {
    if (!_core->audioTracks().empty()) return _core->audioTrack();
    AVMediaSelectionGroup *g = [self soundGroup];
    AVMediaSelectionOption *o = g ? [self.item selectedMediaOptionInMediaSelectionGroup:g] : nil;
    NSUInteger i = o ? [g.options indexOfObject:o] : NSNotFound;
    return i == NSNotFound ? 0 : (NSInteger)i;
}

// Same sound as last time, if this MP4 has it. (An MKV is handled before the player opens.)
- (void)useSavedSoundOfItem {
    AVMediaSelectionGroup *g = [self soundGroup];
    if (g.options.count < 2) return;
    NSString *last = [[NSUserDefaults standardUserDefaults] stringForKey:kSoundKey];
    NSUInteger i = last.length ? [[self soundTitles] indexOfObject:last] : NSNotFound;
    if (i < g.options.count) [self.item selectMediaOption:g.options[i] inMediaSelectionGroup:g];
}

- (void)soundButtonTapped {
    if (!self.playerVC || self.playerVC.presentedViewController || !_core) return;
    NSArray<NSString *> *titles = [self soundTitles];
    AFChoicePanel *panel = [[AFChoicePanel alloc] init];
    panel.header = @"Sound track";
    panel.titles = titles;
    panel.selected = [self currentSound];
    panel.footer = titles.count == 0 ? (self.itemReady ? @"This video has no sound that the app can play." : @"The video is still opening.")
        : titles.count == 1 ? @"This video has only one sound track." : nil;
    __weak AFPlayer *weakSelf = self;
    panel.picked = ^(NSInteger index) { [weakSelf useSound:index title:titles[(NSUInteger)index]]; };
    [self showPanel:panel from:self.soundButton height:130 + 44 * (CGFloat)titles.count];
}

- (void)useSound:(NSInteger)index title:(NSString *)title {
    if (!self.item || !_core) return;
    [[NSUserDefaults standardUserDefaults] setObject:title forKey:kSoundKey];
    AFLogAdd([@"sound: " stringByAppendingString:title]);
    if (_core->audioTracks().empty()) {
        AVMediaSelectionGroup *g = [self soundGroup];
        if (index < (NSInteger)g.options.count) [self.item selectMediaOption:g.options[(NSUInteger)index] inMediaSelectionGroup:g];
        return;
    }
    if (index == _core->audioTrack()) return;
    _core->selectAudio((int)index);
    CMTime now = self.item.currentTime;
    if (self.positionKnown && CMTIME_IS_NUMERIC(now)) self.lastTime = now;
    self.playWhenReady = self.playerVC.player.rate != 0 || self.stalled || !self.itemReady; // stay paused if it was
    [self loadItem:[NSURL URLWithString:AFText(_core->url())]]; // continues from the same moment
}

- (void)showPanel:(UIViewController *)panel from:(UIView *)button height:(CGFloat)height {
    panel.modalPresentationStyle = UIModalPresentationPopover;
    panel.preferredContentSize = CGSizeMake(360, MIN(600, height));
    panel.popoverPresentationController.sourceView = button;
    panel.popoverPresentationController.sourceRect = button.bounds;
    panel.popoverPresentationController.backgroundColor = AFGroupBack();
    panel.popoverPresentationController.permittedArrowDirections = UIPopoverArrowDirectionUp | UIPopoverArrowDirectionRight;
    [self.playerVC presentViewController:panel animated:YES completion:nil];
}

- (UIButton *)playerButton:(NSString *)title action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    b.backgroundColor = [UIColor colorWithWhite:0 alpha:0.65];
    b.layer.cornerRadius = 8;
    b.layer.borderWidth = 1;
    b.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.35].CGColor;
    b.translatesAutoresizingMaskIntoConstraints = NO;
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (NSArray<NSString *> *)subtitleTitles {
    NSMutableArray *titles = [NSMutableArray array];
    for (ts::SubtitleInfo const &i : _core->subtitles()) {
        NSString *title = [self titleWithLanguage:AFText(i.language) name:AFText(i.name)];
        if (title.length == 0) title = [NSString stringWithFormat:@"Subtitle %d", i.id + 1];
        [titles addObject:title];
    }
    return titles;
}

- (void)addSubtitleViews {
    if (!self.playerVC || !_core) return;
    NSInteger saved = [[NSUserDefaults standardUserDefaults] integerForKey:kSizeKey];
    self.subtitleSize = saved ? saved : 100;
    NSNumber *position = [[NSUserDefaults standardUserDefaults] objectForKey:kPositionKey];
    self.subtitlePosition = [position isKindOfClass:[NSNumber class]] ? MAX(0, MIN(90, position.integerValue)) : 8;

    // Use the same choice as last time, if this video has it.
    if (!self.subtitleChosen) {
        self.subtitleChosen = YES;
        NSString *last = [[NSUserDefaults standardUserDefaults] stringForKey:kLanguageKey];
        NSUInteger found = last.length ? [[self subtitleTitles] indexOfObject:last] : NSNotFound;
        self.subtitleTrack = found == NSNotFound ? -1 : (NSInteger)found;
    }
    _core->selectSubtitle((int)self.subtitleTrack);

    // The text goes between the video and the player's own controls.
    UIView *overlay = self.playerVC.contentOverlayView;
    UILabel *label = [[UILabel alloc] init];
    label.numberOfLines = 0;
    label.textAlignment = NSTextAlignmentCenter;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.layer.shadowColor = [UIColor blackColor].CGColor;
    label.layer.shadowOpacity = 1;
    label.layer.shadowRadius = 2;
    label.layer.shadowOffset = CGSizeMake(0, 1);
    label.layer.shouldRasterize = YES;
    label.layer.rasterizationScale = [UIScreen mainScreen].scale;
    [overlay addSubview:label];
    [NSLayoutConstraint activateConstraints:@[
        [label.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
        [label.widthAnchor constraintLessThanOrEqualToAnchor:overlay.widthAnchor multiplier:0.9],
        [label.topAnchor constraintGreaterThanOrEqualToAnchor:overlay.topAnchor], // never leaves the screen
    ]];
    self.subtitleLabel = label;
    [self placeSubtitle];
    self.subtitleText = nil;

    UIView *view = self.playerVC.view;
    UIView *buttons = [[UIView alloc] init];
    buttons.translatesAutoresizingMaskIntoConstraints = NO;
    self.soundButton = [self playerButton:@"Sound" action:@selector(soundButtonTapped)];
    self.subtitleButton = [self playerButton:@"Subtitles" action:@selector(subtitleButtonTapped)];
    [buttons addSubview:self.soundButton];
    [buttons addSubview:self.subtitleButton];
    [view addSubview:buttons];
    [NSLayoutConstraint activateConstraints:@[
        [buttons.topAnchor constraintEqualToAnchor:view.topAnchor constant:84], // below the player's top bar
        [buttons.trailingAnchor constraintEqualToAnchor:view.trailingAnchor constant:-20],
        [buttons.heightAnchor constraintEqualToConstant:44],
        [self.soundButton.leadingAnchor constraintEqualToAnchor:buttons.leadingAnchor],
        [self.soundButton.topAnchor constraintEqualToAnchor:buttons.topAnchor],
        [self.soundButton.bottomAnchor constraintEqualToAnchor:buttons.bottomAnchor],
        [self.soundButton.widthAnchor constraintEqualToConstant:90],
        [self.subtitleButton.leadingAnchor constraintEqualToAnchor:self.soundButton.trailingAnchor constant:12],
        [self.subtitleButton.trailingAnchor constraintEqualToAnchor:buttons.trailingAnchor],
        [self.subtitleButton.topAnchor constraintEqualToAnchor:buttons.topAnchor],
        [self.subtitleButton.bottomAnchor constraintEqualToAnchor:buttons.bottomAnchor],
        [self.subtitleButton.widthAnchor constraintEqualToConstant:112],
    ]];
    self.playerButtons = buttons;

    // A tap anywhere brings the button back, together with the player's controls.
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(showSubtitleButton)];
    tap.cancelsTouchesInView = NO;
    tap.delegate = self;
    [view addGestureRecognizer:tap];
    [self showSubtitleButton];

    [self.subtitleTimer invalidate];
    self.subtitleTimer = [NSTimer timerWithTimeInterval:0.1 target:self selector:@selector(updateSubtitle) userInfo:nil repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:self.subtitleTimer forMode:NSRunLoopCommonModes];
}

- (void)removeSubtitleViews {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hideSubtitleButton) object:nil];
    [self.subtitleTimer invalidate];
    self.subtitleTimer = nil;
    [self.subtitleLabel removeFromSuperview];
    [self.playerButtons removeFromSuperview];
    self.playerButtons = nil;
    self.soundButton = nil;
    self.subtitleLabel = nil;
    self.subtitleButton = nil;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {
    return YES;
}

- (void)showSubtitleButton {
    [self.playerButtons.superview bringSubviewToFront:self.playerButtons];
    [UIView animateWithDuration:0.2 animations:^{ self.playerButtons.alpha = 1; }];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hideSubtitleButton) object:nil];
    [self performSelector:@selector(hideSubtitleButton) withObject:nil afterDelay:5];
}

- (void)hideSubtitleButton {
    [UIView animateWithDuration:0.4 animations:^{ self.playerButtons.alpha = 0; }]; // alpha 0 = not tappable
}

- (void)subtitleButtonTapped {
    if (!self.playerVC || self.playerVC.presentedViewController || !_core) return;
    AFSubtitlePanel *panel = [[AFSubtitlePanel alloc] init];
    panel.delegate = self;
    panel.tracks = [self subtitleTitles];
    panel.selected = self.subtitleTrack;
    panel.size = self.subtitleSize;
    panel.position = self.subtitlePosition;
    panel.delay = self.subtitleDelay;
    [self showPanel:panel from:self.subtitleButton height:530 + 44 * (CGFloat)panel.tracks.count];
}

- (void)subtitlePanelDidChange:(AFSubtitlePanel *)panel {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (panel.selected != self.subtitleTrack) {
        self.subtitleTrack = panel.selected;
        NSString *title = panel.selected < 0 ? @"" : panel.tracks[panel.selected];
        [defaults setObject:title forKey:kLanguageKey];
        if (_core) _core->selectSubtitle((int)panel.selected);
        AFLogAdd([NSString stringWithFormat:@"subtitles: %@", title.length ? title : @"off"]);
    }
    self.subtitleDelay = panel.delay;
    self.subtitleSize = panel.size;
    [defaults setInteger:panel.size forKey:kSizeKey];
    if (panel.position != self.subtitlePosition) {
        self.subtitlePosition = panel.position;
        [defaults setInteger:panel.position forKey:kPositionKey];
        [self placeSubtitle];
    }
    self.subtitleText = nil; // draw again
    [self updateSubtitle];
}

// The bottom of the text goes at this percentage of the height, with the iPad upright or on its side.
- (void)placeSubtitle {
    UIView *overlay = self.subtitleLabel.superview;
    if (!overlay) return;
    self.subtitleHeight.active = NO;
    self.subtitleHeight = [NSLayoutConstraint constraintWithItem:self.subtitleLabel attribute:NSLayoutAttributeBottom
        relatedBy:NSLayoutRelationEqual toItem:overlay attribute:NSLayoutAttributeBottom
        multiplier:1 - self.subtitlePosition / 100.0 constant:0];
    self.subtitleHeight.priority = 900;
    self.subtitleHeight.active = YES;
}

- (void)updateSubtitle {
    if (!self.subtitleLabel || !self.item || !_core) return;
    double now = CMTimeGetSeconds(self.item.currentTime);
    if (!isfinite(now)) return;
    NSString *text = AFText(_core->subtitleAt(now - self.subtitleDelay / 10.0));
    if (text.length == 0 && self.subtitleTrack >= 0 && _core->subtitleLoading()) text = @"…";
    if (self.subtitleText && [text isEqualToString:self.subtitleText]) return;
    self.subtitleText = text;
    self.subtitleLabel.attributedText = [[NSAttributedString alloc] initWithString:text attributes:@{
        NSFontAttributeName: [UIFont boldSystemFontOfSize:34 * self.subtitleSize / 100.0],
        NSForegroundColorAttributeName: [UIColor whiteColor],
        NSStrokeColorAttributeName: [UIColor blackColor],
        NSStrokeWidthAttributeName: @(-3), // negative = fill and outline
    }];
    self.subtitleLabel.textAlignment = NSTextAlignmentCenter;
}

#pragma mark - Player item

- (void)loadItem:(NSURL *)url {
    [self dropItem];
    self.stalled = NO;
    self.itemReady = NO;
    self.positionKnown = NO;
    self.item = [AVPlayerItem playerItemWithURL:url];
    [self.item addObserver:self forKeyPath:@"status" options:0 context:NULL];
    [self.item addObserver:self forKeyPath:@"playbackLikelyToKeepUp" options:0 context:NULL];
    NSNotificationCenter *c = [NSNotificationCenter defaultCenter];
    [c addObserver:self selector:@selector(playbackStalled:) name:AVPlayerItemPlaybackStalledNotification object:self.item];
    [c addObserver:self selector:@selector(playerNote:) name:AVPlayerItemNewErrorLogEntryNotification object:self.item];
    [c addObserver:self selector:@selector(playbackEnded:) name:AVPlayerItemDidPlayToEndTimeNotification object:self.item];
    [c addObserver:self selector:@selector(playbackBroke:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:self.item];
    if (self.playerVC.player) [self.playerVC.player replaceCurrentItemWithPlayerItem:self.item];
    else self.playerVC.player = [AVPlayer playerWithPlayerItem:self.item];
}

- (void)dropItem {
    if (!self.item) return;
    [self.item removeObserver:self forKeyPath:@"status"];
    [self.item removeObserver:self forKeyPath:@"playbackLikelyToKeepUp"];
    NSNotificationCenter *c = [NSNotificationCenter defaultCenter];
    [c removeObserver:self name:AVPlayerItemPlaybackStalledNotification object:self.item];
    [c removeObserver:self name:AVPlayerItemNewErrorLogEntryNotification object:self.item];
    [c removeObserver:self name:AVPlayerItemDidPlayToEndTimeNotification object:self.item];
    [c removeObserver:self name:AVPlayerItemFailedToPlayToEndTimeNotification object:self.item];
    self.item = nil;
}

- (void)close {
    if (!self.playerVC) return;
    [self removeSubtitleViews];
    [self.playerVC.player pause];
    [self dropItem];
    [self.playerVC.player replaceCurrentItemWithPlayerItem:nil];
    self.playerVC.player = nil;
    self.playerVC = nil;
    self.shown = NO;
    AFLogAdd(@"player closed");
    if (_core) _core->freeMemory();
}

- (void)observeValueForKeyPath:(NSString *)key ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    NSString *what = [key copy];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (object != self.item) return;
        if ([what isEqualToString:@"status"]) [self itemStatusChanged];
        else if (self.stalled && self.item.playbackLikelyToKeepUp) {
            // iOS 9 does not resume by itself after waiting for data.
            self.stalled = NO;
            AFLogAdd(@"enough data again, resuming");
            [self.playerVC.player play];
        }
    });
}

- (void)itemStatusChanged {
    if (self.item.status == AVPlayerItemStatusReadyToPlay) {
        // For an MKV, iOS says "ready" again and again after a jump. Going back to the last position
        // and pressing play every time made the video loop and the pause button useless.
        if (self.itemReady) return;
        self.itemReady = YES;
        AFLogAdd(@"player ready");
        [self useSavedSoundOfItem];
        if (CMTimeGetSeconds(self.lastTime) > 3) {
            __weak AFPlayer *weakSelf = self;
            AVPlayerItem *item = self.item;
            [item seekToTime:self.lastTime completionHandler:^(BOOL finished) {
                dispatch_async(dispatch_get_main_queue(), ^{ if (weakSelf.item == item) weakSelf.positionKnown = YES; });
            }];
        } else {
            self.positionKnown = YES;
        }
        if (self.playWhenReady) [self.playerVC.player play];
    } else if (self.item.status == AVPlayerItemStatusFailed) {
        [self playerFailed:self.item.error];
    }
}

- (void)playbackStalled:(NSNotification *)n {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.stalled = YES;
        AFLogAdd(@"playback is waiting for data");
    });
}

// Small problems that the iOS player reports about the parts of an MKV.
- (void)playerNote:(NSNotification *)n {
    dispatch_async(dispatch_get_main_queue(), ^{
        AVPlayerItemErrorLogEvent *e = self.item.errorLog.events.lastObject;
        if (e) AFLogAdd([NSString stringWithFormat:@"player note: %@ %ld %@", e.errorDomain, (long)e.errorStatusCode, e.errorComment ?: @""]);
    });
}

- (void)playbackEnded:(NSNotification *)n {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.lastTime = kCMTimeZero;
        AFLogAdd(@"end of the video");
    });
}

- (void)playbackBroke:(NSNotification *)n {
    NSError *error = n.userInfo[AVPlayerItemFailedToPlayToEndTimeErrorKey];
    dispatch_async(dispatch_get_main_queue(), ^{ [self playerFailed:error]; });
}

- (void)playerFailed:(NSError *)error {
    if (!self.playerVC) return;
    NSError *cause = error.userInfo[NSUnderlyingErrorKey];
    AFLogAdd([NSString stringWithFormat:@"player error: %@ (%@ %ld) %@", error.localizedDescription, error.domain,
        (long)error.code, cause ? [NSString stringWithFormat:@"/ %@ %ld", cause.domain, (long)cause.code] : @""]);
    if (self.retries < 3 && _core) {
        self.retries++;
        AFLogAdd(@"trying again");
        self.playWhenReady = YES;
        [self loadItem:[NSURL URLWithString:AFText(_core->url())]];
        return;
    }
    NSString *message = error.localizedDescription ?: @"Unknown error";
    UIViewController *vc = self.presenter;
    __weak AFPlayer *weakSelf = self;
    [vc dismissViewControllerAnimated:YES completion:^{
        [weakSelf close];
        AFAlert(vc, @"The iPad couldn't play this video", message);
    }];
}

@end
