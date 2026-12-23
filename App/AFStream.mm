#import "AFStream.h"
#import "AFPlayer.h"
#import "AFHistory.h"
#import "AFLog.h"
#import "AFPanels.h"
#import <AVFoundation/AVFoundation.h>

NSString *const AFStreamChanged = @"AFStreamChanged";

@implementation AFStream {
    ts::StreamCore *_core;                  // null while nothing is open
    ts::Status _status;
    AFPlayer *_player;
    NSString *_folder, *_playing;           // this engine's videos; the last video given to the player
    NSTimer *_timer;
    NSInteger _sinceSave, _storageAge;
    NSString *_storage;
    BOOL _asked, _opened;                   // the list of videos, and the player, opened by themselves once
    AFStreamState _told;                    // the last thing said on another tab
}
+ (AFStream *)shared { static AFStream *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [AFStream new]; }); return s; }

static NSString *Videos(void) {
    return [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"AniFeed/videos"];
}
- (instancetype)init {
    if ((self = [super init])) {
        _player = [AFPlayer new];
        // Videos left behind when iOS closed the app. Each engine has its own folder, so this can't touch a new one.
        NSFileManager *f = [NSFileManager defaultManager];
        NSArray *old = [f contentsOfDirectoryAtPath:Videos() error:NULL];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            for (NSString *n in old) [[NSFileManager defaultManager] removeItemAtPath:[Videos() stringByAppendingPathComponent:n] error:NULL];
        });
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(memoryIsLow) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
    }
    return self;
}

#pragma mark For the screens

- (AFStreamState)state {
    switch (_status.state) {
        case ts::State::Idle: return AFStreamIdle;
        case ts::State::Metadata: return AFStreamLooking;
        case ts::State::ChooseFile: return AFStreamChoosing;
        case ts::State::Buffering: return AFStreamBuffering;
        case ts::State::Ready: return AFStreamReady;
        case ts::State::Error: return AFStreamFailed;
    }
}
- (NSString *)infoHash { return AFText(_status.hash); }
- (NSString *)title { return AFText(_status.title); }
- (float)progress { return _status.fileProgress; }
- (BOOL)severalVideos { return _status.videoCount > 1; }
- (AFWatch *)watch { return [[AFHistory shared] find:self.infoHash]; }
- (NSString *)stateText {
    switch (self.state) {
        case AFStreamIdle: return @"";
        case AFStreamLooking: return _status.peers > 0 ? @"Reading the torrent's details…" : @"Looking for people sharing this torrent…";
        case AFStreamChoosing: return @"This torrent has several videos. Tap Videos to choose one.";
        case AFStreamBuffering: return _status.buffer > 0 ? [NSString stringWithFormat:@"Buffering… %.0f%%", _status.buffer * 100] : @"Reading the video's index…";
        case AFStreamReady: {
            NSString *spot = [self.watch spotText:_status.file];
            return spot ? [@"Ready to play. " stringByAppendingString:spot] : @"Ready to play.";
        }
        case AFStreamFailed: return AFText(_status.error);
    }
}
- (NSString *)detailText {
    if (!_core) return @"";
    return [NSString stringWithFormat:@"Peers: %d (%d complete)   Down: %.0f KB/s   Up: %.0f KB/s   Downloaded: %.0f%%\n%@\n%@", _status.peers, _status.seeds,
        _status.downRate / 1024.0, _status.upRate / 1024.0, _status.fileProgress * 100, AFText(_status.videoInfo), [self storage]];
}
// What the videos take on the iPad. Measured every 5 seconds.
- (NSString *)storage {
    if (_storage && ++_storageAge < 5) return _storage;
    _storageAge = 0;
    unsigned long long used = 0;
    for (NSURL *file in [[NSFileManager defaultManager] enumeratorAtURL:[NSURL fileURLWithPath:_folder] includingPropertiesForKeys:@[ NSURLTotalFileAllocatedSizeKey ] options:0 errorHandler:nil]) {
        NSNumber *size = nil;
        [file getResourceValue:&size forKey:NSURLTotalFileAllocatedSizeKey error:nil];
        used += size.unsignedLongLongValue;
    }
    NSDictionary *disk = [[NSFileManager defaultManager] attributesOfFileSystemForPath:_folder error:nil];
    _storage = [NSString stringWithFormat:@"Storage used: %.0f MB   Free on the iPad: %.1f GB", used / 1048576.0, [disk[NSFileSystemFreeSize] unsignedLongLongValue] / 1073741824.0];
    return _storage;
}

#pragma mark Opening a link

- (BOOL)startEngine {
    if (_core) return YES;
    _folder = [Videos() stringByAppendingPathComponent:[NSUUID UUID].UUIDString];
    NSError *error = nil;
    if (![[NSFileManager defaultManager] createDirectoryAtPath:_folder withIntermediateDirectories:YES attributes:nil error:&error])
        AFLogAdd([NSString stringWithFormat:@"cannot create %@: %@", _folder, error.localizedDescription]);
    AFLogAdd([NSString stringWithFormat:@"AniFeed %@, iOS %@", [NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"], [UIDevice currentDevice].systemVersion]);
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    try {
        _core = new ts::StreamCore(_folder.fileSystemRepresentation, [](std::string const &line) {
            NSString *text = AFText(line);
            dispatch_async(dispatch_get_main_queue(), ^{ AFLogAdd(text); });
        });
    } catch (std::exception const &e) { AFLogAdd([NSString stringWithFormat:@"engine failed: %s", e.what()]); }
    _player.core = _core;
    return _core != nullptr;
}
- (void)open:(NSString *)link title:(NSString *)title {
    NSString *magnet = [link stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!magnet.length) { AFAlert(AFTabs(), @"No link", @"Paste a magnet link first."); return; }
    AFStreamState now = self.state;
    if (now != AFStreamIdle && now != AFStreamFailed && [AFMagnetHash(magnet) isEqualToString:self.infoHash]) {
        AFSelectTab(AFTabStream);           // already open: starting again would delete what was downloaded
        if (now == AFStreamReady) [self play];
        else if (now == AFStreamChoosing) [self chooseVideo];
        return;
    }
    BOOL loses = (now == AFStreamBuffering || now == AFStreamReady) && _status.fileProgress > 0.02 && ![self.watch watched:_status.file];
    if (!loses) { [self begin:magnet title:title]; return; }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Open this video instead?"
        message:[NSString stringWithFormat:@"“%@” will be deleted from the iPad. History remembers where you stopped.", self.title] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Open" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [self begin:magnet title:title]; }]];
    AFPresent(AFTabs(), a);
}
- (void)begin:(NSString *)magnet title:(NSString *)title {
    BOOL fresh = !_core;
    [self savePosition];
    if (![self startEngine]) { AFAlert(AFTabs(), @"The video engine didn't start", @"See the log in Settings."); return; }
    [_player close];
    std::map<int, double> resume;
    NSDictionary *spots = [[[AFHistory shared] find:AFMagnetHash(magnet)] resumes];
    for (NSNumber *file in spots) resume[file.intValue] = [spots[file] doubleValue];
    std::string error;
    try { error = _core->start(magnet.UTF8String, resume); }
    catch (std::exception const &e) { error = e.what(); }
    if (!error.empty()) {
        if (fresh) [self stop];
        AFAlert(AFTabs(), @"Can't open this link", AFText(error));
        return;
    }
    [[AFHistory shared] opened:magnet title:title at:[NSDate date]];
    [self newVideo];
    _asked = NO;
    if (!_timer) _timer = [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(tick) userInfo:nil repeats:YES];
    AFSelectTab(AFTabStream);
    [self tick];
}
- (void)newVideo { _opened = NO; _told = AFStreamIdle; _storage = nil; _playing = nil; }

- (void)stop {
    if (!_core) return;
    [self savePosition];
    [_player close];
    [_timer invalidate]; _timer = nil;
    ts::StreamCore *old = _core;
    NSString *folder = _folder;
    _core = nullptr; _player.core = nullptr; _status = ts::Status();
    [self newVideo];
    [UIApplication sharedApplication].idleTimerDisabled = NO;
    AFLogAdd(@"stopped");
    // Saying goodbye to the trackers takes the engine a few seconds. Then nothing of it stays in memory.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        delete old;
        [[NSFileManager defaultManager] removeItemAtPath:folder error:NULL];
    });
    [self changed];
}

#pragma mark Every second

- (void)changed {
    AFTabs().viewControllers[AFTabStream].tabBarItem.badgeValue = self.state == AFStreamReady && !_playing ? @"Ready" : nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:AFStreamChanged object:self];
}
- (void)tick {
    if (!_core) return;
    _status = _core->status();
    AFHistory *h = [AFHistory shared];
    if (_status.videoCount > 0) [h torrent:self.infoHash title:AFText(_status.torrentName) videos:_status.videoCount];
    if (_status.file >= 0) [h torrent:self.infoHash file:_status.file name:self.title];
    [self notePosition];
    BOOL open = _player.isOpen;
    [_player tick];
    if (open && !_player.isOpen) [h save];                  // it noticed that the player was closed
    if (_player.isOpen && ++_sinceSave >= 15) [self savePosition];
    // Sleep would stop the download. Once it is complete, the iPad may sleep as usual.
    [UIApplication sharedApplication].idleTimerDisabled = self.state != AFStreamFailed && _status.fileProgress < 1;
    [self react];
    [self changed];
}
- (void)notePosition {
    double p = 0, l = 0;
    if ([_player position:&p length:&l]) [[AFHistory shared] torrent:self.infoHash file:_status.file position:p length:l];
}
- (void)savePosition {
    if (!_core || !_player.isOpen) return;
    _sinceSave = 0;
    [self notePosition];
    [[AFHistory shared] save];
}
// Opens what can be opened on the Stream tab. On another tab it only says so, and never interrupts.
- (void)react {
    UITabBarController *tabs = AFTabs();
    if ([UIApplication sharedApplication].applicationState != UIApplicationStateActive || tabs.presentedViewController) return;
    BOOL here = tabs.selectedIndex == AFTabStream;
    AFStreamState now = self.state;
    if (now == AFStreamChoosing && !_asked) {
        AFWatch *w = self.watch;
        if (w.file >= 0 && [w resumeAt:w.file] > 0 && [self canPlay:(int)w.file]) { _asked = YES; [self pick:(int)w.file]; return; }    // from History
        if (here) { _asked = YES; [self chooseVideo]; return; }
    }
    if (now == AFStreamReady && !_opened) {
        _opened = YES;
        if (here) { [self play]; return; }
    } else if (now == AFStreamReady) return;
    if (here || _told == now) return;
    _told = now;
    if (now == AFStreamReady) AFToastAction([@"Ready to play: " stringByAppendingString:self.title], @"Play", ^{ AFSelectTab(AFTabStream); [self play]; });
    if (now == AFStreamChoosing) AFToastAction([@"Several videos in " stringByAppendingString:self.title], @"Choose", ^{ AFSelectTab(AFTabStream); [self react]; });
    if (now == AFStreamFailed) AFToastAction([@"The video didn't open: " stringByAppendingString:self.stateText], @"Show", ^{ AFSelectTab(AFTabStream); });
}

#pragma mark The player

- (void)play {
    UITabBarController *tabs = AFTabs();
    if (self.state != AFStreamReady || _player.isOpen || tabs.presentedViewController) return;
    NSString *video = [NSString stringWithFormat:@"%@/%d", self.infoHash, _status.file];
    BOOL again = [video isEqualToString:_playing];
    if (!again) [_player forgetVideo];
    _playing = video; _opened = YES;
    [[AFCovers shared] freeMemory];         // the iPad 2 has 512 MB for everything
    [_player openFrom:tabs at:again ? _player.stoppedAt : [self.watch resumeAt:_status.file]];
    [self changed];
}
- (void)screenReturned {
    if (!_player.shown || AFTabs().presentedViewController) return;
    [self savePosition];
    [_player close];
    [self changed];
}

#pragma mark Several videos

- (BOOL)canPlay:(int)file {
    if (_core) for (ts::FileItem const &f : _core->videoFiles()) if (f.index == file) return f.playable;
    return NO;
}
- (void)chooseVideo {
    UITabBarController *tabs = AFTabs();
    if (!_core || tabs.presentedViewController) return;
    AFWatch *w = self.watch;
    NSMutableArray *rows = [NSMutableArray array];
    for (ts::FileItem const &f : _core->videoFiles()) {
        AFFileRow *row = [AFFileRow new];
        row.index = f.index; row.name = AFText(f.name); row.playable = f.playable;
        NSMutableString *d = [NSMutableString stringWithFormat:@"%.0f MB", f.size / 1048576.0];
        if (!f.folder.empty()) [d appendFormat:@" · %@", AFText(f.folder)];
        if (!f.playable) [d appendString:@" · this app can't play this format"];
        NSString *spot = [w spotText:f.index];
        if (spot) [d appendFormat:@" · %@", spot];
        row.detail = d;
        [rows addObject:row];
    }
    if (!rows.count) return;
    AFFilePicker *p = [AFFilePicker new];
    p.rows = rows; p.current = _status.file >= 0 ? _status.file : w ? (int)w.file : -1;
    p.picked = ^(int index) { [self pick:index]; };
    UINavigationController *n = [[UINavigationController alloc] initWithRootViewController:p];
    n.navigationBar.barStyle = AFBarStyle();
    n.modalPresentationStyle = UIModalPresentationFormSheet;
    [tabs presentViewController:n animated:YES completion:nil];
}
- (void)pick:(int)index {
    if (!_core) return;
    _status = _core->status();
    if (_status.file == index && self.state != AFStreamFailed) { [self play]; return; }     // the same video: just go back to it
    [self newVideo];
    _core->selectFile(index, [self.watch resumeAt:index]);
    [self tick];
}

#pragma mark Leaving and returning

- (void)memoryIsLow {
    if (!_core) return;
    AFLogAdd(@"iOS says that memory is low");
    _core->freeMemory();
    [[AFCovers shared] freeMemory];
}
- (void)appDidLeave {
    if (!_core) return;
    [self savePosition];
    AFLogAdd(@"the app left the screen");
    UIApplication *app = [UIApplication sharedApplication];
    __block UIBackgroundTaskIdentifier task = [app beginBackgroundTaskWithExpirationHandler:^{ [app endBackgroundTask:task]; task = UIBackgroundTaskInvalid; }];
    _core->setBackground(true);
    [[AFCovers shared] freeMemory];
    // The storage needs a moment to receive the last data; then free that memory too.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (app.applicationState == UIApplicationStateBackground && self->_core) self->_core->freeMemory();
        if (task == UIBackgroundTaskInvalid) return;
        [app endBackgroundTask:task]; task = UIBackgroundTaskInvalid;
    });
}
- (void)appWillReturn {
    if (!_core) return;
    AFLogAdd(@"the app is back");
    _core->setBackground(false);
    _core->restartServer();
}
- (void)appWillEnd { if (_core) { [self savePosition]; AFLogAdd(@"the app was closed"); } }
@end
