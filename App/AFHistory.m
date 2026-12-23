#import "AFHistory.h"
NSString *const AFHistoryChanged = @"AFHistoryChanged";

NSString *AFClock(double seconds) {
    NSInteger s = seconds > 0 ? (NSInteger)seconds : 0;
    if (s >= 3600) return [NSString stringWithFormat:@"%ld:%02ld:%02ld", (long)(s / 3600), (long)(s / 60 % 60), (long)(s % 60)];
    return [NSString stringWithFormat:@"%ld:%02ld", (long)(s / 60), (long)(s % 60)];
}

#pragma mark Magnet links

static NSString *Param(NSString *magnet, NSString *key) {
    NSRange q = [magnet rangeOfString:@"?"];
    if (q.location == NSNotFound) return nil;
    for (NSString *p in [[magnet substringFromIndex:q.location + 1] componentsSeparatedByString:@"&"]) {
        NSRange e = [p rangeOfString:@"="];
        if (e.location != NSNotFound && [[p substringToIndex:e.location] caseInsensitiveCompare:key] == NSOrderedSame) return [p substringFromIndex:e.location + 1];
    }
    return nil;
}
NSString *AFMagnetHash(NSString *magnet) {
    NSString *x = [Param(magnet ?: @"", @"xt") stringByRemovingPercentEncoding];
    if (![[x lowercaseString] hasPrefix:@"urn:btih:"]) return nil;
    x = [[x substringFromIndex:9] lowercaseString];
    if (x.length == 40 && [x rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"] invertedSet]].location == NSNotFound) return x;
    if (x.length != 32) return nil;
    // The older form of the same number, with 32 letters.
    NSMutableString *out = [NSMutableString string];
    unsigned long long bits = 0; int n = 0;
    for (NSUInteger i = 0; i < 32; i++) {
        NSUInteger v = [@"abcdefghijklmnopqrstuvwxyz234567" rangeOfString:[x substringWithRange:NSMakeRange(i, 1)]].location;
        if (v == NSNotFound) return nil;
        bits = (bits << 5 | v) & 0xFFFF; n += 5;
        while (n >= 4) { n -= 4; [out appendFormat:@"%x", (unsigned)(bits >> n & 15)]; }
    }
    return out;
}
NSString *AFMagnetName(NSString *magnet) {
    return [[Param(magnet ?: @"", @"dn") stringByReplacingOccurrencesOfString:@"+" withString:@" "] stringByRemovingPercentEncoding];
}

#pragma mark One torrent

@implementation AFWatch
- (NSArray *)spot:(NSInteger)file { return [self.spots objectForKey:[NSString stringWithFormat:@"%ld", (long)file]]; }
- (double)positionOf:(NSInteger)file { return [[[self spot:file] firstObject] doubleValue]; }
- (double)lengthOf:(NSInteger)file { return [[[self spot:file] lastObject] doubleValue]; }
// The credits don't count: 5% from the end, five minutes at most.
- (BOOL)watched:(NSInteger)file {
    double l = [self lengthOf:file], rest = l * 0.05;
    return l > 0 && l - [self positionOf:file] <= (rest > 300 ? 300 : rest);
}
- (double)resumeAt:(NSInteger)file { double p = [self positionOf:file]; return p < 10 || [self watched:file] ? 0 : p; }
- (NSDictionary *)resumes {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    for (NSString *k in self.spots) {
        double p = [self resumeAt:[k integerValue]];
        if (p > 0) [d setObject:[NSNumber numberWithDouble:p] forKey:[NSNumber numberWithInteger:[k integerValue]]];
    }
    return d;
}
- (NSString *)spotText:(NSInteger)file {
    if ([self watched:file]) return @"Watched";
    double p = [self resumeAt:file], l = [self lengthOf:file];
    return p > 0 ? [NSString stringWithFormat:@"Stopped at %@ of %@", AFClock(p), AFClock(l)] : nil;
}
- (NSDictionary *)dictionary {
    return @{ @"hash": self.infoHash ?: @"", @"title": self.title ?: @"", @"magnet": self.magnet ?: @"", @"name": self.fileName ?: @"",
              @"date": self.date ?: [NSDate date], @"file": @(self.file), @"videos": @(self.videos), @"spots": self.spots };
}
+ (AFWatch *)watchWithDictionary:(NSDictionary *)d {
    if (![d isKindOfClass:[NSDictionary class]]) return nil;
    for (NSString *k in @[ @"hash", @"title", @"magnet", @"name" ]) if (![[d objectForKey:k] isKindOfClass:[NSString class]]) return nil;
    AFWatch *w = [AFWatch new];
    w.infoHash = [d objectForKey:@"hash"]; w.title = [d objectForKey:@"title"]; w.magnet = [d objectForKey:@"magnet"]; w.fileName = [d objectForKey:@"name"];
    w.date = [d objectForKey:@"date"]; w.file = [[d objectForKey:@"file"] integerValue]; w.videos = [[d objectForKey:@"videos"] integerValue];
    w.spots = [NSMutableDictionary dictionaryWithDictionary:[d objectForKey:@"spots"]];
    return w.infoHash.length == 40 && w.magnet.length ? w : nil;
}
@end

#pragma mark The list

@implementation AFHistory
+ (AFHistory *)shared {
    static AFHistory *h;
    if (!h) {
        NSString *dir = [[NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES) firstObject] stringByAppendingPathComponent:@"AniFeed"];
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
        h = [[AFHistory alloc] initWithPath:[dir stringByAppendingPathComponent:@"history.plist"]];
    }
    return h;
}
- (instancetype)initWithPath:(NSString *)path {
    if ((self = [super init])) {
        _path = [path copy]; _list = [NSMutableArray new];
        for (NSDictionary *d in [NSArray arrayWithContentsOfFile:path]) {
            AFWatch *w = [AFWatch watchWithDictionary:d];
            if (w) [_list addObject:w];
        }
    }
    return self;
}
- (NSArray *)list { return _list; }
- (AFWatch *)find:(NSString *)h {
    for (AFWatch *w in _list) if ([w.infoHash isEqualToString:h ?: @""]) return w;
    return nil;
}
- (void)save {
    NSMutableArray *a = [NSMutableArray array];
    for (AFWatch *w in _list) [a addObject:[w dictionary]];
    [a writeToFile:_path atomically:YES];
    [[NSNotificationCenter defaultCenter] postNotificationName:AFHistoryChanged object:self];
}
- (AFWatch *)opened:(NSString *)magnet title:(NSString *)title at:(NSDate *)date {
    NSString *h = AFMagnetHash(magnet);
    if (!h) return nil;
    AFWatch *w = [self find:h];
    NSUInteger at = w ? [_list indexOfObjectIdenticalTo:w] : 0;
    if (!w) {
        w = [AFWatch new];
        w.infoHash = h; w.file = -1; w.spots = [NSMutableDictionary dictionary]; w.fileName = @"";
        [_list insertObject:w atIndex:0];
    } else if (at) { [_list insertObject:w atIndex:0]; [_list removeObjectAtIndex:at + 1]; }
    w.magnet = magnet; w.date = date;
    if (!w.title.length) w.title = title.length ? title : AFMagnetName(magnet) ?: @"";
    while (_list.count > AFHistoryMax) [_list removeLastObject];
    [self save];
    return w;
}
- (void)torrent:(NSString *)h title:(NSString *)title videos:(NSInteger)videos {
    AFWatch *w = [self find:h];
    if (!w || ((!title.length || w.title.length) && w.videos == videos)) return;
    if (!w.title.length) w.title = title;
    w.videos = videos;
    [self save];
}
- (void)torrent:(NSString *)h file:(NSInteger)file name:(NSString *)name {
    AFWatch *w = [self find:h];
    if (!w || w.file == file) return;
    w.file = file; w.fileName = name ?: @"";
    [self save];
}
- (void)torrent:(NSString *)h file:(NSInteger)file position:(double)p length:(double)l {
    if (!(p >= 0) || !(l > 0)) return;                  // also false when the player doesn't know them yet
    [[self find:h].spots setObject:@[ @(p), @(l) ] forKey:[NSString stringWithFormat:@"%ld", (long)file]];
}
- (void)remove:(AFWatch *)w { [_list removeObjectIdenticalTo:w]; [self save]; }
- (void)clear { [_list removeAllObjects]; [self save]; }
@end
