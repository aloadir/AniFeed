#import "AFMalStore.h"
#import "AFClient.h"

@implementation AFMalStore { NSString *_dir; dispatch_queue_t _io; NSInteger _run, _searchRun; NSURLSessionTask *_task, *_searchTask; }
+ (AFMalStore *)shared { static AFMalStore *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [AFMalStore new]; }); return s; }
- (instancetype)init {
    if ((self = [super init])) {
        _io = dispatch_queue_create("anifeed.mal", DISPATCH_QUEUE_SERIAL);
        _dir = [NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"AniFeed/mal"];
        [[NSFileManager defaultManager] createDirectoryAtPath:_dir withIntermediateDirectories:YES attributes:nil error:NULL];
    }
    return self;
}
- (NSString *)clientID { NSString *s = [[NSUserDefaults standardUserDefaults] stringForKey:@"malClientID"]; return s.length ? s : nil; }
- (void)setClientID:(NSString *)s {
    if (s.length) [[NSUserDefaults standardUserDefaults] setObject:s forKey:@"malClientID"];
    else [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"malClientID"];
}
- (NSString *)pathFor:(AFSeason *)s { return [_dir stringByAppendingPathComponent:[[s key] stringByAppendingPathExtension:@"plist"]]; }
- (NSArray *)savedFor:(AFSeason *)s date:(NSDate **)date {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:[self pathFor:s]];
    // Lists saved by 1.1 have no genres, scores or Kids and R18+ marks, so they are loaded again.
    if ([d[@"format"] integerValue] != 2 || ![d[@"items"] isKindOfClass:[NSArray class]]) return nil;
    NSMutableArray *a = [NSMutableArray array];
    for (NSDictionary *x in d[@"items"]) [a addObject:[AFAnime animeWithDictionary:x]];
    if (date) *date = d[@"date"];
    return a;
}
- (void)load:(AFSeason *)s completion:(void (^)(NSArray *, NSError *))done {
    [_task cancel];
    NSInteger run = ++_run;
    _lastStatus = 0; _lastBytes = 0;
    [self page:AFMalURLString(s) number:1 sofar:@[] run:run season:s completion:done];
}
// Calls back on a background thread.
- (NSURLSessionTask *)ask:(NSString *)url completion:(void (^)(NSArray *items, NSString *next, NSInteger status, NSUInteger bytes, NSError *error))done {
    return [[AFClient shared] get:[NSURL URLWithString:url] headers:@{ @"X-MAL-CLIENT-ID": self.clientID ?: @"", @"Accept": @"application/json" }
                       completion:^(NSData *data, NSInteger status, NSString *type, NSError *error) {
        NSString *next = nil; NSArray *items = nil;
        if (!error && status != 200) {
            NSString *why = AFMalErrorText(data);
            NSString *m = status == 400 || status == 401 ? @"MyAnimeList didn't accept the request. If this keeps happening, check the client ID in Settings."
                : status == 403 ? @"MyAnimeList refused the request. Wait a few minutes, then check the client ID in Settings."
                : [NSString stringWithFormat:@"MyAnimeList answered with error %ld. Try again later.", (long)status];
            if (why.length) m = [m stringByAppendingFormat:@"\n(%ld: %@)", (long)status, why];
            error = [NSError errorWithDomain:@"MyAnimeList" code:status userInfo:@{ NSLocalizedDescriptionKey: m }];
        }
        if (!error) items = AFMalParse(data, &next, &error);
        done(items, next, status, data.length, error);
    }];
}
- (void)cancelSearch { _searchRun++; [_searchTask cancel]; _searchTask = nil; }
- (void)search:(NSString *)text completion:(void (^)(NSArray *, NSError *))done {
    [self cancelSearch];
    NSInteger run = _searchRun;
    _searchTask = [self ask:AFMalSearchURLString(text) completion:^(NSArray *items, NSString *next, NSInteger status, NSUInteger bytes, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{ if (run == self->_searchRun) done(items, error); });
    }];
}
- (void)page:(NSString *)url number:(NSInteger)number sofar:(NSArray *)sofar run:(NSInteger)run season:(AFSeason *)s completion:(void (^)(NSArray *, NSError *))done {
    _task = [self ask:url completion:^(NSArray *items, NSString *next, NSInteger status, NSUInteger bytes, NSError *error) {
        NSArray *all = items ? [sofar arrayByAddingObjectsFromArray:items] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (run != self->_run) return;
            self->_lastStatus = status; self->_lastBytes += bytes;
            if (!all) { done(nil, error); return; }
            if (AFMalIsAPI(next) && number < 4) { [self page:next number:number + 1 sofar:all run:run season:s completion:done]; return; }
            NSString *path = [self pathFor:s];
            dispatch_async(self->_io, ^{
                NSMutableArray *a = [NSMutableArray array];
                for (AFAnime *x in all) [a addObject:[x dictionary]];
                [@{ @"format": @2, @"date": [NSDate date], @"items": a } writeToFile:path atomically:YES];
            });
            done(all, nil);
        });
    }];
}
@end

@implementation AFCovers { NSCache *_memory; NSString *_dir; dispatch_queue_t _work; NSMutableDictionary *_tasks, *_waiting; CGFloat _scale; }
+ (AFCovers *)shared { static AFCovers *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [AFCovers new]; }); return s; }
- (instancetype)init {
    if ((self = [super init])) {
        _memory = [NSCache new]; _memory.countLimit = 90;
        _tasks = [NSMutableDictionary dictionary]; _waiting = [NSMutableDictionary dictionary];
        _scale = [UIScreen mainScreen].scale;
        _work = dispatch_queue_create("anifeed.covers", DISPATCH_QUEUE_SERIAL);
        _dir = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"AniFeed/covers"];
        NSString *dir = _dir;
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC), _work, ^{        // drop covers older than 45 days
            NSFileManager *f = [NSFileManager defaultManager];
            for (NSString *n in [f contentsOfDirectoryAtPath:dir error:NULL]) {
                NSString *p = [dir stringByAppendingPathComponent:n];
                if ([[f attributesOfItemAtPath:p error:NULL].fileModificationDate timeIntervalSinceNow] < -45 * 86400.0) [f removeItemAtPath:p error:NULL];
            }
        });
    }
    return self;
}
static NSString *Key(NSString *url, CGSize s) { return [NSString stringWithFormat:@"%@|%d", url, (int)s.width]; }
- (UIImage *)ready:(NSString *)url size:(CGSize)size { return url ? [_memory objectForKey:Key(url, size)] : nil; }
- (void)freeMemory { [_memory removeAllObjects]; }

// Draw at the size shown, filling the frame, so the iPad 2 never keeps full-size pictures.
- (UIImage *)draw:(NSData *)data size:(CGSize)size {
    UIImage *i = data.length ? [UIImage imageWithData:data] : nil;
    if (!i || i.size.width < 1 || i.size.height < 1) return nil;
    CGFloat k = MAX(size.width / i.size.width, size.height / i.size.height), w = i.size.width * k, h = i.size.height * k;
    UIGraphicsBeginImageContextWithOptions(size, YES, _scale);
    [i drawInRect:CGRectMake((size.width - w) / 2, (size.height - h) / 2, w, h)];
    UIImage *o = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return o;
}
- (void)load:(NSString *)url size:(CGSize)size completion:(void (^)(UIImage *))done {
    NSURL *u = [NSURL URLWithString:url ?: @""];
    if (![u.scheme isEqualToString:@"https"]) { done(nil); return; }
    NSObject *ticket = [NSObject new];
    _waiting[url] = ticket;                                             // a cancel or a newer load replaces it
    NSString *file = [_dir stringByAppendingPathComponent:[u.path stringByReplacingOccurrencesOfString:@"/" withString:@"_"]];
    void (^finish)(UIImage *) = ^(UIImage *i) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (i) [self->_memory setObject:i forKey:Key(url, size)];
            if (self->_waiting[url] != ticket) return;
            [self->_waiting removeObjectForKey:url]; [self->_tasks removeObjectForKey:url];
            done(i);
        });
    };
    dispatch_async(_work, ^{
        @autoreleasepool {
            UIImage *saved = [self draw:[NSData dataWithContentsOfFile:file] size:size];
            if (saved) { finish(saved); return; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self->_waiting[url] != ticket) return;
            self->_tasks[url] = [[AFClient shared] get:u headers:nil completion:^(NSData *data, NSInteger status, NSString *type, NSError *error) {
                dispatch_async(self->_work, ^{
                    @autoreleasepool {
                        UIImage *i = status == 200 ? [self draw:data size:size] : nil;
                        if (i) [data writeToFile:file atomically:YES];
                        finish(i);
                    }
                });
            }];
        });
    });
}
- (void)cancel:(NSString *)url {
    if (!url) return;
    [_waiting removeObjectForKey:url];
    [(NSURLSessionTask *)_tasks[url] cancel]; [_tasks removeObjectForKey:url];
}
@end
