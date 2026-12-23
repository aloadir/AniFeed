#import "AFStore.h"
#import "AFClient.h"
NSString *const AFStoreChanged = @"AFStoreChanged";

@implementation AFSeries
+ (NSArray *)keys { return @[ @"ident", @"name", @"query", @"exclude", @"category", @"filter", @"sourceTitle", @"lastError",
                              @"latestTitle", @"hideIncompatible", @"seen", @"baseline", @"lastChecked", @"latestDate", @"newCount" ]; }
- (instancetype)init {
    if ((self = [super init])) { _ident = [NSUUID UUID].UUIDString; _category = @"1_0"; _filter = @"0"; _query = @""; _exclude = @""; _seen = @[]; }
    return self;
}
- (NSDictionary *)dictionary {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    for (NSString *k in [AFSeries keys]) { id v = [self valueForKey:k]; if (v) d[k] = v; }
    return d;
}
- (instancetype)initWithDictionary:(NSDictionary *)d {
    if ((self = [self init])) for (NSString *k in [AFSeries keys]) if (d[k]) [self setValue:d[k] forKey:k];
    return self;
}
- (NSString *)fullQuery { return AFFullQuery(self.query, self.exclude); }
- (NSArray *)visible:(NSArray *)items {
    if (!self.hideIncompatible) return items ?: @[];
    NSMutableArray *a = [NSMutableArray array];
    for (AFItem *i in items) if (![i incompatibility]) [a addObject:i];
    return a;
}
@end

@implementation AFStore { NSMutableArray *_series; NSString *_dir; dispatch_queue_t _io; NSMutableDictionary *_cache; }
+ (AFStore *)shared { static AFStore *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [AFStore new]; }); return s; }
- (instancetype)init {
    if ((self = [super init])) {
        _io = dispatch_queue_create("anifeed.io", DISPATCH_QUEUE_SERIAL);
        _cache = [NSMutableDictionary dictionary];
        _dir = [NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"AniFeed"];
        [[NSFileManager defaultManager] createDirectoryAtPath:_dir withIntermediateDirectories:YES attributes:nil error:NULL];
        _series = [NSMutableArray array];
        for (NSDictionary *d in [NSArray arrayWithContentsOfFile:[_dir stringByAppendingPathComponent:@"series.plist"]])
            if ([d isKindOfClass:[NSDictionary class]]) [_series addObject:[[AFSeries alloc] initWithDictionary:d]];
    }
    return self;
}
- (NSArray *)series { return _series; }
- (NSInteger)totalNew { NSInteger n = 0; for (AFSeries *s in _series) n += s.newCount; return n; }

- (void)save {
    NSMutableArray *a = [NSMutableArray array];
    for (AFSeries *s in _series) [a addObject:[s dictionary]];
    NSString *path = [_dir stringByAppendingPathComponent:@"series.plist"];
    dispatch_async(_io, ^{ [a writeToFile:path atomically:YES]; });
    [[NSNotificationCenter defaultCenter] postNotificationName:AFStoreChanged object:self];
}
- (NSString *)itemsPath:(AFSeries *)s { return [_dir stringByAppendingPathComponent:[s.ident stringByAppendingPathExtension:@"items"]]; }
- (void)setItems:(NSArray *)items for:(AFSeries *)s {
    _cache[s.ident] = items;
    NSString *path = [self itemsPath:s];
    dispatch_async(_io, ^{
        NSMutableArray *a = [NSMutableArray array];
        for (AFItem *i in items) [a addObject:[i dictionary]];
        [a writeToFile:path atomically:YES];
    });
}
- (NSArray *)itemsFor:(AFSeries *)s {
    NSArray *c = _cache[s.ident];
    if (!c) {
        NSMutableArray *a = [NSMutableArray array];
        for (NSDictionary *d in [NSArray arrayWithContentsOfFile:[self itemsPath:s]]) [a addObject:[AFItem itemWithDictionary:d]];
        _cache[s.ident] = c = a;
    }
    return c;
}
- (void)applyItems:(NSArray *)items to:(AFSeries *)s {
    [self setItems:items for:s];
    AFItem *top = [s visible:items].firstObject;
    s.latestTitle = top.title; s.latestDate = top.date;
    s.lastChecked = [NSDate date]; s.lastError = nil;
    s.newCount = AFNewItems([s visible:items], s.seen, s.baseline).count;
}
- (void)setSeen:(NSArray *)items for:(AFSeries *)s {
    NSMutableOrderedSet *h = [NSMutableOrderedSet orderedSet];
    NSDate *newest = nil;
    for (AFItem *i in items) {
        if (i.infoHash) [h addObject:i.infoHash];
        if (i.date && (!newest || [i.date compare:newest] == NSOrderedDescending)) newest = i.date;
    }
    [h addObjectsFromArray:s.seen ?: @[]];
    NSArray *all = h.array;
    s.seen = all.count > 400 ? [all subarrayWithRange:NSMakeRange(0, 400)] : all;
    if (newest && (!s.baseline || [newest compare:s.baseline] == NSOrderedDescending)) s.baseline = newest;
}
- (void)add:(AFSeries *)s items:(NSArray *)items {
    [_series insertObject:s atIndex:0];
    [self updated:s items:items];
}
- (void)updated:(AFSeries *)s items:(NSArray *)items {
    s.seen = @[]; s.baseline = items ? [NSDate date] : nil; s.lastError = nil;
    if (items) {
        s.baseline = nil;
        [self setSeen:items for:s];
        if (!s.baseline) s.baseline = [NSDate date];
        [self applyItems:items to:s];
    } else {
        [self setItems:@[] for:s];
        s.latestTitle = nil; s.latestDate = nil; s.newCount = 0; s.lastChecked = nil;
    }
    [self save];
}
- (void)touched:(AFSeries *)s {
    NSArray *v = [s visible:[self itemsFor:s]];
    AFItem *top = v.firstObject;
    s.latestTitle = top.title; s.latestDate = top.date;
    s.newCount = s.baseline ? AFNewItems(v, s.seen, s.baseline).count : 0;
    [self save];
}
- (void)remove:(AFSeries *)s {
    [_series removeObject:s]; [_cache removeObjectForKey:s.ident];
    NSString *path = [self itemsPath:s];
    dispatch_async(_io, ^{ [[NSFileManager defaultManager] removeItemAtPath:path error:NULL]; });
    [self save];
}
- (void)moveFrom:(NSInteger)a to:(NSInteger)b {
    AFSeries *s = _series[a]; [_series removeObjectAtIndex:a]; [_series insertObject:s atIndex:b]; [self save];
}
- (void)markSeen:(AFSeries *)s items:(NSArray *)items {
    [self setSeen:items for:s]; s.newCount = 0; [self save];
}
- (void)refresh:(AFSeries *)s completion:(void (^)(NSArray *, NSError *))done {
    NSString *asked = [NSString stringWithFormat:@"%@|%@|%@", [s fullQuery], s.category, s.filter];
    [[AFClient shared] fetchQuery:[s fullQuery] category:s.category filter:s.filter completion:^(NSArray *items, NSError *error) {
        NSString *now = [NSString stringWithFormat:@"%@|%@|%@", [s fullQuery], s.category, s.filter];
        if ([self->_series indexOfObjectIdenticalTo:s] != NSNotFound && [asked isEqualToString:now]) {   // not deleted or edited meanwhile
            if (items) {
                BOOL first = !s.baseline;          // saved while offline: today's list is the starting point
                if (first) { [self setSeen:items for:s]; if (!s.baseline) s.baseline = [NSDate date]; }
                [self applyItems:items to:s];
            } else s.lastError = AFExplain(error);
            [self save];
        }
        if (done) done(items, error);
    }];
}
- (void)refreshAll:(void (^)(NSInteger))done {
    if (_refreshing) { if (done) done(0); return; }
    _refreshing = YES;
    [self next:[_series copy] at:0 failed:0 done:done];
}
// One at a time with a short pause, to stay polite to the site.
- (void)next:(NSArray *)list at:(NSUInteger)i failed:(NSInteger)failed done:(void (^)(NSInteger))done {
    if (i >= list.count) {
        _refreshing = NO;
        if (list.count && failed < (NSInteger)list.count) [[NSUserDefaults standardUserDefaults] setObject:[NSDate date] forKey:@"lastRefreshAll"];
        [[NSNotificationCenter defaultCenter] postNotificationName:AFStoreChanged object:self];
        if (done) done(failed);
        return;
    }
    if ([_series indexOfObjectIdenticalTo:list[i]] == NSNotFound) { [self next:list at:i + 1 failed:failed done:done]; return; }
    [self refresh:list[i] completion:^(NSArray *items, NSError *error) {
        BOOL offline = [error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorNotConnectedToInternet;
        NSUInteger n = offline ? list.count : i + 1;       // no point in trying the rest
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self next:list at:n failed:offline ? (NSInteger)list.count : failed + (error ? 1 : 0) done:done];
        });
    }];
}
- (void)refreshIfOld {
    NSUserDefaults *u = [NSUserDefaults standardUserDefaults];
    if ([u objectForKey:@"autoRefresh"] && ![u boolForKey:@"autoRefresh"]) return;
    NSDate *last = [u objectForKey:@"lastRefreshAll"];
    if (_series.count && (!last || fabs([last timeIntervalSinceNow]) > 15 * 60)) [self refreshAll:nil];
}
@end
