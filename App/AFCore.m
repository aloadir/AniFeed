#import "AFCore.h"

@implementation AFPiece
@end

static BOOL Match(NSString *s, NSString *pattern) {
    return [s rangeOfString:pattern options:NSRegularExpressionSearch | NSCaseInsensitiveSearch].location != NSNotFound;
}
static NSString *Sub(NSString *s, NSString *pattern, NSString *with) {
    return [s stringByReplacingOccurrencesOfString:pattern withString:with
            options:NSRegularExpressionSearch | NSCaseInsensitiveSearch range:NSMakeRange(0, s.length)];
}

NSArray *AFWords(NSString *s) {
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *w in [s componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]])
        if (w.length) [out addObject:w];
    return out;
}

// Replace every character of a set with a space.
static NSString *Blank(NSString *s, NSString *chars) {
    return [[s componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:chars]] componentsJoinedByString:@" "];
}

NSString *AFEncode(NSString *s) {
    static NSCharacterSet *ok;
    if (!ok) ok = [NSCharacterSet characterSetWithCharactersInString:
        @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"];
    return [s stringByAddingPercentEncodingWithAllowedCharacters:ok] ?: @"";
}

#pragma mark - Title pieces

// Drop characters that Nyaa's search treats as operators, and loose punctuation at the ends.
static NSString *CleanTerm(NSString *s) {
    s = Blank(s, @"\"|()*~[]{}\\");
    NSMutableArray *words = [NSMutableArray array];
    for (NSString *raw in AFWords(s)) {
        NSString *w = [raw stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"-+!?,.:;'\u2019\u2026"]];
        if (w.length && [w rangeOfCharacterFromSet:[NSCharacterSet alphanumericCharacterSet]].location != NSNotFound)
            [words addObject:w];
    }
    return [words componentsJoinedByString:@" "];
}

#define RES   @"^(\\d{3,4}[pi]|\\d{3,4}x\\d{3,4}|4k)$"
#define CODEC @"^([xh]\\.?26[45]|26[45]|hevc|avc|av1|aac[\\d.]*|flac[\\d.]*|opus[\\d.]*|e-?ac-?3|ddp?[\\d.]*|dts.*|10-?bits?|8-?bits?|hi10p?)$"
#define TECH  @"^(web-?dl|web-?rip|web|blu-?ray|bd-?rip|bd-?remux|dvd-?rip|hdtv|multi-?subs?|multi-?audio|multiple|dual-?audio|dual|batch|repack|proper|uncensored|weekly|subs?|subbed|dubbed)$"
#define SHORTTECH @"^(cr|nf|bd|amzn|dsnp|hidive|adn|hulu|bili|iqiyi|h|ma|tv|raw)$"

@interface AFSplitter : NSObject {
    NSMutableArray *_pieces;
    NSMutableSet *_terms;
    BOOL _hasRes, _hasGroup, _nameOpen, _hasName;
}
@end

@implementation AFSplitter
- (id)init {
    if ((self = [super init])) { _pieces = [NSMutableArray array]; _terms = [NSMutableSet set]; _nameOpen = YES;
#if !__has_feature(objc_arc)
        [_pieces retain]; [_terms retain];
#endif
    }
    return self;
}
- (void)add:(NSString *)text kind:(AFPieceKind)kind on:(BOOL)on {
    NSString *term = CleanTerm(text);
    if (!term.length || [_terms containsObject:term.lowercaseString]) return;
    [_terms addObject:term.lowercaseString];
    AFPiece *p = [AFPiece new];
    p.text = term; p.term = term; p.kind = kind; p.selected = on;
    [_pieces addObject:p];
    if (kind == AFPieceGroup) _hasGroup = YES;
    if (kind == AFPieceName) _hasName = YES;
}
- (BOOL)addTechnical:(NSString *)w {
    if (Match(w, RES)) { [self add:w kind:AFPieceResolution on:!_hasRes]; _hasRes = YES; return YES; }
    if (Match(w, CODEC) || Match(w, TECH)) { [self add:w kind:AFPieceTech on:NO]; return YES; }
    // "x264-GROUP", "WEB-DL-GROUP", "AAC2.0-GROUP"
    NSRange dash = [w rangeOfString:@"-" options:NSBackwardsSearch];
    if (dash.location != NSNotFound && dash.location > 0 && NSMaxRange(dash) < w.length) {
        NSString *l = [w substringToIndex:dash.location], *r = [w substringFromIndex:NSMaxRange(dash)];
        if (Match(l, CODEC) || Match(l, TECH) || Match(l, RES)) {
            [self addTechnical:l];
            if (![self addTechnicalOnly:r]) [self add:r kind:AFPieceGroup on:!_hasGroup];
            return YES;
        }
    }
    return NO;
}
- (BOOL)addTechnicalOnly:(NSString *)w {
    if (!(Match(w, CODEC) || Match(w, TECH) || Match(w, RES))) return NO;
    return [self addTechnical:w];
}
- (void)addBracket:(NSString *)s first:(BOOL)first {
    NSArray *words = AFWords(Blank(s, @",/|+&"));
    BOOL tech = NO;
    for (NSString *w in words) if (Match(w, RES) || Match(w, CODEC)) tech = YES;
    if (first && !tech && words.count && words.count <= 5) { [self add:s kind:AFPieceGroup on:YES]; return; }
    for (NSString *w in words) {
        if (Match(w, @"^[0-9a-f]{8}$") && Match(w, @"\\d")) continue;      // file checksum
        if ([self addTechnical:w]) continue;
        if (Match(w, @"^\\d{1,4}(\\.\\d)?(v\\d)?([-~]\\d{1,4})?$")) { [self add:w kind:Match(w, @"^(19|20)\\d\\d$") ? AFPieceOther : AFPieceEpisode on:NO]; continue; }
        [self add:w kind:AFPieceOther on:NO];
    }
}
- (void)addPlain:(NSString *)s {
    NSArray *words = AFWords(Blank(s, @","));
    BOOL afterDash = NO, afterEpisodeWord = NO;
    for (NSUInteger i = 0; i < words.count; i++) {
        NSString *w = [words objectAtIndex:i];
        if (Match(w, @"^[-–—|~/:+&]+$")) { afterDash = YES; continue; }
        BOOL dash = afterDash, epWord = afterEpisodeWord, last = (i + 1 == words.count);
        afterDash = afterEpisodeWord = NO;
        NSRange e = [w rangeOfString:@"^S\\d{1,2}(?=E\\d)" options:NSRegularExpressionSearch | NSCaseInsensitiveSearch];
        if (e.location != NSNotFound) {
            // Nyaa matches the start of words, so "S02" finds S02E01, S02E02...
            [self add:[w substringWithRange:e] kind:AFPieceSeason on:YES];
            [self add:w kind:AFPieceEpisode on:NO];
            _nameOpen = NO; continue;
        }
        if (Match(w, @"^S\\d{1,2}$")) { [self add:w kind:AFPieceSeason on:_nameOpen]; continue; }
        if (Match(w, @"^(episode|ep)$") && _hasName && !last) { afterEpisodeWord = YES; _nameOpen = NO; continue; }
        BOOL num = Match(w, @"^#?\\d{1,4}(\\.\\d)?(v\\d)?$");
        BOOL range = Match(w, @"^\\d{1,4}[-~]\\d{1,4}$");
        BOOL ep = Match(w, @"^(e|ep|#)\\d{1,4}(v\\d)?$") || (range && _hasName) || (num && (dash || epWord) && _hasName);
        if (!ep && num && last && _hasName && _nameOpen && Match(w, @"^(0\\d{1,3}|\\d\\d)(v\\d)?$")) ep = YES;  // "Title 05 [1080p]"
        if (ep) { [self add:w kind:AFPieceEpisode on:NO]; _nameOpen = NO; continue; }
        if (_hasName && [self addTechnical:w]) { _nameOpen = NO; continue; }
        if (!_nameOpen && Match(w, SHORTTECH)) { [self add:w kind:AFPieceTech on:NO]; continue; }
        if (_nameOpen) [self add:w kind:AFPieceName on:YES];
        else [self add:w kind:AFPieceOther on:NO];
    }
}
- (NSArray *)split:(NSString *)title {
    NSString *s = [title stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    s = Sub(s, @"\\.(mkv|mp4|avi|ts|webm)$", @"");
    s = [s stringByReplacingOccurrencesOfString:@"_" withString:@" "];   // Nyaa treats them the same
    if ([s rangeOfString:@" "].location == NSNotFound) {
        if ([s componentsSeparatedByString:@"."].count > 3) {
            s = Sub(s, @"\\b([xh])\\.(26[45])", @"$1\x01$2");
            s = Sub(s, @"([a-z]\\d)\\.(\\d)(?![\\dp])", @"$1\x01$2");       // AAC2.0
            s = [s stringByReplacingOccurrencesOfString:@"." withString:@" "];
            s = [s stringByReplacingOccurrencesOfString:@"\x01" withString:@"."];
        }
    }
    NSMutableString *run = [NSMutableString string];
    NSUInteger depth = 0, start = 0; BOOL first = YES;
    for (NSUInteger i = 0; i <= s.length; i++) {
        unichar c = i < s.length ? [s characterAtIndex:i] : 0;
        BOOL end = (i == s.length);
        BOOL o = !end && (c == '[' || c == '(' || c == '{' || c == 0x3010 || c == 0x300C);
        BOOL x = !end && depth && (c == ']' || c == ')' || c == '}' || c == 0x3011 || c == 0x300D);
        if (!(end || o || x)) continue;
        [run appendString:[s substringWithRange:NSMakeRange(start, i - start)]];
        start = i + 1;
        if (end || (o && depth == 0) || (x && depth == 1)) {
            NSString *part = [NSString stringWithString:run];
            [run setString:@""];
            if (AFWords(part).count) {
                if (depth) [self addBracket:part first:first]; else [self addPlain:part];
                first = NO;
            }
        } else [run appendString:@" "];
        if (o) depth++; else if (x) depth--;
    }
    return _pieces;
}
@end

NSArray *AFPiecesFromTitle(NSString *title) { return [[AFSplitter new] split:title ?: @""]; }

NSString *AFQueryFromPieces(NSArray *pieces) {
    NSMutableArray *t = [NSMutableArray array];
    for (AFPiece *p in pieces) if (p.selected) [t addObject:p.term];
    return [t componentsJoinedByString:@" "];
}
NSString *AFNameFromPieces(NSArray *pieces) {
    NSMutableArray *t = [NSMutableArray array];
    for (AFPiece *p in pieces)
        if (p.selected && (p.kind == AFPieceName || p.kind == AFPieceSeason)) [t addObject:p.text];
    return t.count ? [t componentsJoinedByString:@" "] : AFQueryFromPieces(pieces);
}
static NSArray *LowerWords(NSString *s) { return AFWords((s ?: @"").lowercaseString); }
BOOL AFQueryHasTerm(NSString *query, NSString *term) {
    NSSet *q = [NSSet setWithArray:LowerWords(query)];
    NSArray *t = LowerWords(term);
    if (!t.count) return NO;
    for (NSString *w in t) if (![q containsObject:w]) return NO;
    return YES;
}
NSString *AFQueryRemovingTerm(NSString *query, NSString *term) {
    NSSet *t = [NSSet setWithArray:LowerWords(term)];
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *w in AFWords(query ?: @"")) if (![t containsObject:w.lowercaseString]) [out addObject:w];
    return [out componentsJoinedByString:@" "];
}

#pragma mark - Short names

static NSUInteger Letters(NSString *s) {
    NSUInteger n = 0;
    for (NSUInteger i = 0; i < s.length; i++) if ([[NSCharacterSet alphanumericCharacterSet] characterIsMember:[s characterAtIndex:i]]) n++;
    return n;
}
NSString *AFNyaaName(NSString *title) {
    NSString *s = Blank(title ?: @"", @"\u2606\u2605\u266A\u2665\u2661\u2020\u00D7\u30FB\u2192");
    // Keep what comes before a subtitle, if that is long enough to mean something.
    for (NSString *sep in [NSArray arrayWithObjects:@": ", @" -", @" ~", @" (", @", ", nil]) {
        NSRange r = [s rangeOfString:sep];
        if (r.location != NSNotFound && Letters([s substringToIndex:r.location]) >= 4) s = [s substringToIndex:r.location];
    }
    NSMutableArray *w = [NSMutableArray arrayWithArray:AFWords(s)];
    for (BOOL again = YES; again;) {
        again = NO;
        for (NSUInteger i = 1; i < w.count; i++) {
            NSString *a = [w objectAtIndex:i], *b = i + 1 < w.count ? [w objectAtIndex:i + 1] : @"", *before = [w objectAtIndex:i - 1];
            BOOL last = i + 1 == w.count;
            BOOL cut = (Match(a, @"^(\\d+(st|nd|rd|th)|final)$") && Match(b, @"^(season|part|cour|stage)$"))
                || (Match(a, @"^(season|part|cour|stage)$") && Match(b, @"^(\\d+|ii|iii|iv|v|vi)$"))
                || Match(a, @"^s\\d{1,2}$")
                || (last && Match(a, @"^(ii|iii|iv|vi|vii|viii)$"))
                || (last && Match(a, @"^(2|3|4|5|6|7|8|9)$") && !Match(before, @"^(no\\.?|number|vol\\.?)$"));
            if (cut) { [w removeObjectsInRange:NSMakeRange(i, w.count - i)]; again = YES; break; }
        }
    }
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *x in AFWords(CleanTerm([w componentsJoinedByString:@" "]))) if (out.count < 5) [out addObject:x];
    // Don't end on a particle: "Tensei shitara Slime Datta Ken no" adds nothing.
    while (out.count > 2 && Match([out lastObject], @"^(no|ni|wo|wa|ga|de|to|na|o|e|mo|ja|the|of|a|an|and|in|to|is)$")) [out removeLastObject];
    return out.count ? [out componentsJoinedByString:@" "] : AFFullQuery(CleanTerm(title ?: @""), nil);
}

#pragma mark - Search address

NSString *AFFullQuery(NSString *query, NSString *exclude) {
    NSMutableArray *t = [NSMutableArray arrayWithArray:AFWords(query ?: @"")];
    for (NSString *w in AFWords(Blank(exclude ?: @"", @",;"))) {
        NSString *c = CleanTerm(w);
        if (c.length) [t addObject:[@"-" stringByAppendingString:[c stringByReplacingOccurrencesOfString:@" " withString:@" -"]]];
    }
    return [t componentsJoinedByString:@" "];
}
NSString *AFFeedURLString(NSString *q, NSString *category, NSString *filter) {
    return [NSString stringWithFormat:@"https://nyaa.si/?page=rss&q=%@&c=%@&f=%@", AFEncode(q ?: @""), category ?: @"1_0", filter ?: @"0"];
}

#pragma mark - Items

@implementation AFItem
- (NSDictionary *)dictionary {
    return @{ @"t": self.title ?: @"", @"h": self.infoHash ?: @"", @"u": self.torrentURL ?: @"", @"p": self.pageURL ?: @"",
              @"z": self.sizeText ?: @"", @"c": self.category ?: @"", @"d": self.date ?: [NSDate dateWithTimeIntervalSince1970:0],
              @"s": @(self.seeders), @"l": @(self.leechers), @"r": @(self.trusted), @"k": @(self.remake) };
}
+ (AFItem *)itemWithDictionary:(NSDictionary *)d {
    AFItem *i = [AFItem new];
    i.title = [d objectForKey:@"t"]; i.infoHash = [d objectForKey:@"h"]; i.torrentURL = [d objectForKey:@"u"]; i.pageURL = [d objectForKey:@"p"]; i.sizeText = [d objectForKey:@"z"];
    i.category = [d objectForKey:@"c"]; i.date = [d objectForKey:@"d"]; i.seeders = [[d objectForKey:@"s"] integerValue]; i.leechers = [[d objectForKey:@"l"] integerValue];
    i.trusted = [[d objectForKey:@"r"] boolValue]; i.remake = [[d objectForKey:@"k"] boolValue];
    return i;
}
- (double)sizeBytes {
    NSArray *p = AFWords(self.sizeText ?: @"");
    if (p.count < 2) return [self.sizeText doubleValue];
    double v = [[p objectAtIndex:0] doubleValue];
    NSUInteger e = [@"BKMGTP" rangeOfString:[[[p objectAtIndex:1] substringToIndex:1] uppercaseString]].location;
    if (e != NSNotFound) while (e--) v *= 1024;
    return v;
}
- (NSString *)magnet {
    if (!self.infoHash.length) return nil;
    NSMutableString *m = [NSMutableString stringWithFormat:@"magnet:?xt=urn:btih:%@&dn=%@", self.infoHash, AFEncode(self.title ?: @"")];
    // The trackers Nyaa puts in its own magnet links (checked 2026-12-22).
    for (NSString *t in @[ @"http://nyaa.tracker.wf:7777/announce", @"udp://open.stealth.si:80/announce",
                           @"udp://tracker.opentrackr.org:1337/announce", @"udp://exodus.desync.com:6969/announce",
                           @"udp://tracker.torrent.eu.org:451/announce" ])
        [m appendFormat:@"&tr=%@", AFEncode(t)];
    return m;
}
- (NSString *)incompatibility {
    NSString *t = self.title ?: @"";
    if (Match(t, @"hevc|(?<![a-z0-9])[xh][. ]?265(?!\\d)")) return @"HEVC";
    if (Match(t, @"(?<![a-z0-9])av1(?![a-z0-9])")) return @"AV1";
    if (Match(t, @"(?<!\\d)10[-_. ]?bits?(?![a-z])|(?<![a-z])hi10p?(?![a-z0-9])")) return @"10-bit";
    if (Match(t, @"(?<!\\d)2160p|(?<![a-z0-9])4k(?![a-z0-9])")) return @"4K";
    return nil;
}
@end

NSArray *AFNewItems(NSArray *items, NSArray *seen, NSDate *baseline) {
    NSSet *s = [NSSet setWithArray:seen ?: @[]];
    NSMutableArray *out = [NSMutableArray array];
    for (AFItem *i in items) {
        if ([s containsObject:i.infoHash ?: @""]) continue;
        if (baseline && [i.date timeIntervalSinceDate:baseline] < -3600) continue;
        [out addObject:i];
    }
    return out;
}

#pragma mark - Order and filters

@implementation AFItemFilter
- (NSInteger)count { return (self.order != AFOrderNewest ? 1 : 0) + (self.span ? 1 : 0) + (self.hideDead ? 1 : 0); }
@end
NSString *AFOrderName(NSInteger o) {
    return [[NSArray arrayWithObjects:@"Newest", @"Oldest", @"Most seeders", @"Largest", @"Smallest", nil] objectAtIndex:o];
}
NSString *AFSpanName(NSInteger s) {
    return [[NSArray arrayWithObjects:@"Any time", @"Last 24 hours", @"Last 7 days", @"Last 30 days", @"Last 3 months", @"Last year", nil] objectAtIndex:s];
}
typedef struct { NSInteger order; } AFOrderContext;
static NSInteger Compare(double x, double y) { return x > y ? NSOrderedAscending : x < y ? NSOrderedDescending : NSOrderedSame; }   // larger first
static NSInteger ItemOrder(id p, id q, void *c) {
    AFItem *a = p, *b = q;
    NSInteger o = ((AFOrderContext *)c)->order, r = NSOrderedSame;
    if (o == AFOrderSeeders) r = Compare(a.seeders, b.seeders);
    else if (o == AFOrderLargest) r = Compare(a.sizeBytes, b.sizeBytes);
    else if (o == AFOrderSmallest) r = Compare(b.sizeBytes, a.sizeBytes);
    if (r != NSOrderedSame) return r;
    r = Compare([a.date timeIntervalSince1970], [b.date timeIntervalSince1970]);
    return o == AFOrderOldest ? -r : r;                 // equal ones: newest first
}
NSArray *AFFilterItems(NSArray *items, AFItemFilter *f, NSDate *now) {
    static const double days[AFSpanCount] = { 0, 1, 7, 30, 91, 365 };
    // If the iPad's clock runs behind, count back from the newest upload instead.
    NSTimeInterval end = [now timeIntervalSince1970];
    for (AFItem *i in items) if ([i.date timeIntervalSince1970] > end) end = [i.date timeIntervalSince1970];
    NSTimeInterval from = f.span > 0 && f.span < AFSpanCount ? end - days[f.span] * 86400 : 0;
    NSMutableArray *out = [NSMutableArray array];
    for (AFItem *i in items) {
        if (f.hideDead && i.seeders <= 0) continue;
        if (from > 0 && (!i.date || [i.date timeIntervalSince1970] < from)) continue;
        [out addObject:i];
    }
    if (f.order == AFOrderNewest) return out;           // the feed's own order
    AFOrderContext c = { f.order };
    return [out sortedArrayUsingFunction:ItemOrder context:&c];
}
NSString *AFCountText(NSInteger total, NSInteger shown, BOOL full) {
    NSString *s = shown == total ? [NSString stringWithFormat:@"%ld %@", (long)total, total == 1 ? @"result" : @"results"]
                                 : [NSString stringWithFormat:@"%ld of %ld results shown", (long)shown, (long)total];
    return full ? [s stringByAppendingString:@". Nyaa sends only the 75 newest; add words to find older ones."] : s;
}

#pragma mark - Feed parser

@interface AFFeedParser ()
@property (nonatomic, strong) NSMutableArray *items;
@property (nonatomic, strong) AFItem *item;
@property (nonatomic, strong) NSMutableString *text;
@property (nonatomic) BOOL sawFeed;
@end

@implementation AFFeedParser
+ (NSDateFormatter *)dates {
    static NSDateFormatter *f;
    if (!f) {
        f = [NSDateFormatter new];
        f.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
        f.dateFormat = @"EEE, dd MMM yyyy HH:mm:ss Z";
    }
    return f;
}
+ (AFFeedParser *)run:(NSData *)data error:(NSError **)error {
    AFFeedParser *d = [AFFeedParser new];
    d.items = [NSMutableArray array];
    NSXMLParser *x = [[NSXMLParser alloc] initWithData:data];
    x.delegate = d;
    if (![x parse] && error) *error = x.parserError;
    return d;
}
+ (NSArray *)itemsFromData:(NSData *)data error:(NSError **)error {
    NSError *bad = nil;
    AFFeedParser *d = [self run:data error:&bad];
    if (bad && d.sawFeed) {
        // A stray control character in one title would otherwise stop the whole feed.
        NSMutableData *clean = [NSMutableData dataWithData:data];
        unsigned char *b = clean.mutableBytes;
        for (NSUInteger i = 0; i < clean.length; i++) if (b[i] < 32 && b[i] != 9 && b[i] != 10 && b[i] != 13) b[i] = ' ';
        AFFeedParser *again = [self run:clean error:NULL];
        if (again.items.count >= d.items.count) d = again;
    }
    if (!d.sawFeed || (bad && !d.items.count)) {
        if (error) *error = [NSError errorWithDomain:@"AniFeed" code:1 userInfo:
            @{ NSLocalizedDescriptionKey: @"Nyaa answered, but not with a feed. It may be showing a browser check or be down for maintenance." }];
        return nil;
    }
    return d.items;
}
- (void)parser:(NSXMLParser *)p didStartElement:(NSString *)n namespaceURI:(NSString *)u qualifiedName:(NSString *)q attributes:(NSDictionary *)a {
    if ([n isEqualToString:@"rss"]) self.sawFeed = YES;
    if ([n isEqualToString:@"item"]) self.item = [AFItem new];
    self.text = [NSMutableString string];
}
- (void)parser:(NSXMLParser *)p foundCharacters:(NSString *)s { [self.text appendString:s]; }
- (void)parser:(NSXMLParser *)p didEndElement:(NSString *)n namespaceURI:(NSString *)u qualifiedName:(NSString *)q {
    AFItem *i = self.item;
    if (!i) return;
    NSString *t = [self.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([n isEqualToString:@"item"]) { if (i.title.length && i.infoHash.length) [self.items addObject:i]; self.item = nil; }
    else if ([n isEqualToString:@"title"]) i.title = t;
    else if ([n isEqualToString:@"link"]) i.torrentURL = t;
    else if ([n isEqualToString:@"guid"]) i.pageURL = t;
    else if ([n isEqualToString:@"pubDate"]) i.date = [[AFFeedParser dates] dateFromString:t];
    else if ([n isEqualToString:@"nyaa:seeders"]) i.seeders = t.integerValue;
    else if ([n isEqualToString:@"nyaa:leechers"]) i.leechers = t.integerValue;
    else if ([n isEqualToString:@"nyaa:infoHash"]) i.infoHash = t.lowercaseString;
    else if ([n isEqualToString:@"nyaa:category"]) i.category = t;
    else if ([n isEqualToString:@"nyaa:size"]) i.sizeText = t;
    else if ([n isEqualToString:@"nyaa:trusted"]) i.trusted = [t isEqualToString:@"Yes"];
    else if ([n isEqualToString:@"nyaa:remake"]) i.remake = [t isEqualToString:@"Yes"];
}
@end
