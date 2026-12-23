#import "AFMal.h"

@interface AFAnime (Order)
- (NSInteger)month;
- (NSInteger)dateOrder;
@end

@implementation AFSeason
- (BOOL)isLater { return self.part == 4; }
- (NSString *)word { return [[NSArray arrayWithObjects:@"winter", @"spring", @"summer", @"fall", @"later", nil] objectAtIndex:self.part]; }
- (NSString *)name { return self.isLater ? @"Later" : [NSString stringWithFormat:@"%@ %ld", [[self word] capitalizedString], (long)self.year]; }
- (NSString *)key { return self.isLater ? @"later" : [NSString stringWithFormat:@"%ld_%@", (long)self.year, [self word]]; }
@end

static AFSeason *Season(NSInteger n) { AFSeason *s = [AFSeason new]; s.year = n / 4; s.part = n % 4; return s; }

NSArray *AFSeasonTabs(NSDate *now, NSTimeZone *zone) {
    // The site opens on the next season shortly before it starts: on 23 December it already showed Winter.
    NSCalendar *c = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    if (zone) c.timeZone = zone;
    NSDateComponents *d = [c components:NSCalendarUnitYear | NSCalendarUnitMonth fromDate:[now dateByAddingTimeInterval:10 * 86400]];
    NSInteger n = d.year * 4 + (d.month - 1) / 3;
    AFSeason *later = [AFSeason new]; later.part = 4;
    return [NSArray arrayWithObjects:Season(n - 1), Season(n), Season(n + 1), Season(n + 2), later, nil];
}

static NSString *const kAPI = @"https://api.myanimelist.net/v2/";
BOOL AFMalIsAPI(NSString *url) { return [url hasPrefix:kAPI]; }

static NSString *const kFields = @"nsfw=true&fields=alternative_titles,start_date,start_season,media_type,num_list_users,genres,rating,mean";

NSString *AFMalURLString(AFSeason *s) {
    NSString *tail = [@"limit=500&" stringByAppendingString:kFields];
    if (s.isLater) return [NSString stringWithFormat:@"%@anime/ranking?ranking_type=upcoming&%@", kAPI, tail];
    return [NSString stringWithFormat:@"%@anime/season/%ld/%@?sort=anime_num_list_users&%@", kAPI, (long)s.year, [s word], tail];
}

NSString *AFMalSearchURLString(NSString *text) {
    NSString *q = [text stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet characterSetWithCharactersInString:
        @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"]];
    return [NSString stringWithFormat:@"%@anime?q=%@&limit=100&%@", kAPI, q ?: @"", kFields];
}

static id Get(id d, NSString *k, Class c) {
    if (![d isKindOfClass:[NSDictionary class]]) return nil;
    id v = [(NSDictionary *)d objectForKey:k];
    return [v isKindOfClass:c] ? v : nil;
}

@implementation AFAnime
- (NSDictionary *)dictionary {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    [d setObject:self.title ?: @"" forKey:@"t"];
    if (self.english) [d setObject:self.english forKey:@"e"];
    if (self.cover) [d setObject:self.cover forKey:@"c"];
    if (self.start) [d setObject:self.start forKey:@"d"];
    if (self.type) [d setObject:self.type forKey:@"k"];
    [d setObject:[NSNumber numberWithInteger:self.ident] forKey:@"i"];
    [d setObject:[NSNumber numberWithInteger:self.members] forKey:@"m"];
    [d setObject:[NSNumber numberWithInteger:self.year] forKey:@"y"];
    [d setObject:[NSNumber numberWithInteger:self.part] forKey:@"p"];
    [d setObject:[NSNumber numberWithBool:self.kids] forKey:@"kid"];
    [d setObject:[NSNumber numberWithBool:self.adult] forKey:@"r18"];
    [d setObject:[NSNumber numberWithDouble:self.score] forKey:@"s"];
    if (self.genres) [d setObject:self.genres forKey:@"g"];
    return d;
}
+ (AFAnime *)animeWithDictionary:(NSDictionary *)d {
    AFAnime *a = [AFAnime new];
    a.title = Get(d, @"t", [NSString class]); a.english = Get(d, @"e", [NSString class]); a.cover = Get(d, @"c", [NSString class]);
    a.start = Get(d, @"d", [NSString class]); a.type = Get(d, @"k", [NSString class]);
    a.ident = [Get(d, @"i", [NSNumber class]) integerValue]; a.members = [Get(d, @"m", [NSNumber class]) integerValue];
    a.year = [Get(d, @"y", [NSNumber class]) integerValue]; a.part = [Get(d, @"p", [NSNumber class]) integerValue];
    a.kids = [Get(d, @"kid", [NSNumber class]) boolValue]; a.adult = [Get(d, @"r18", [NSNumber class]) boolValue];
    a.score = [Get(d, @"s", [NSNumber class]) doubleValue]; a.genres = Get(d, @"g", [NSDictionary class]);
    return a;
}
+ (AFAnime *)animeWithNode:(NSDictionary *)n {
    NSString *title = Get(n, @"title", [NSString class]);
    if (!title.length) return nil;
    AFAnime *a = [AFAnime new];
    a.title = title;
    a.ident = [Get(n, @"id", [NSNumber class]) integerValue];
    NSString *en = Get(Get(n, @"alternative_titles", [NSDictionary class]), @"en", [NSString class]);
    a.english = en.length ? en : nil;
    NSDictionary *pic = Get(n, @"main_picture", [NSDictionary class]);
    a.cover = Get(pic, @"medium", [NSString class]) ?: Get(pic, @"large", [NSString class]);
    a.start = Get(n, @"start_date", [NSString class]);
    a.type = Get(n, @"media_type", [NSString class]) ?: @"unknown";
    a.members = [Get(n, @"num_list_users", [NSNumber class]) integerValue];
    NSDictionary *s = Get(n, @"start_season", [NSDictionary class]);
    a.year = [Get(s, @"year", [NSNumber class]) integerValue];
    NSUInteger p = [[NSArray arrayWithObjects:@"winter", @"spring", @"summer", @"fall", nil] indexOfObject:Get(s, @"season", [NSString class]) ?: @""];
    a.part = p == NSNotFound ? -1 : (NSInteger)p;
    a.score = [Get(n, @"mean", [NSNumber class]) doubleValue];
    a.adult = [Get(n, @"rating", [NSString class]) isEqualToString:@"rx"];
    NSMutableDictionary *genres = [NSMutableDictionary dictionary];
    for (id g in Get(n, @"genres", [NSArray class])) {
        NSInteger i = [Get(g, @"id", [NSNumber class]) integerValue];
        NSString *name = Get(g, @"name", [NSString class]);
        if (i == 12 || i == 49) a.adult = YES;               // Hentai, Erotica
        else if (i == 15) a.kids = YES;
        else if (name.length) [genres setObject:name forKey:[NSString stringWithFormat:@"%ld", (long)i]];
    }
    a.genres = genres;
    return a;
}
- (BOOL)hidden { return self.kids || self.adult; }
- (NSArray *)parts { return self.start.length ? [self.start componentsSeparatedByString:@"-"] : [NSArray array]; }
- (NSInteger)month {        // months since year 0, or -1 when only the year (or nothing) is known
    NSArray *p = [self parts];
    if (p.count < 2) return -1;
    NSInteger m = [[p objectAtIndex:1] integerValue];
    return m >= 1 && m <= 12 ? [[p objectAtIndex:0] integerValue] * 12 + m - 1 : -1;
}
- (NSInteger)dateOrder {    // unknown days, months and dates go after the known ones
    NSArray *p = [self parts];
    if (!p.count) return NSIntegerMax;
    NSInteger m = p.count > 1 ? [[p objectAtIndex:1] integerValue] : 0, d = p.count > 2 ? [[p objectAtIndex:2] integerValue] : 0;
    return [[p objectAtIndex:0] integerValue] * 10000 + (m ?: 99) * 100 + (d ?: 99);
}
- (NSString *)dateText {
    NSArray *p = [self parts];
    if (!p.count) return @"No date yet";
    NSInteger m = [self month];
    if (m < 0) return [p objectAtIndex:0];
    NSString *name = [[@"Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec" componentsSeparatedByString:@" "] objectAtIndex:m % 12];
    NSInteger day = p.count > 2 ? [[p objectAtIndex:2] integerValue] : 0;
    return day > 0 ? [NSString stringWithFormat:@"%@ %ld, %@", name, (long)day, [p objectAtIndex:0]] : [NSString stringWithFormat:@"%@ %@", name, [p objectAtIndex:0]];
}
@end

NSString *AFMalErrorText(NSData *data) {
    id o = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
    NSString *m = Get(o, @"message", [NSString class]), *e = Get(o, @"error", [NSString class]);
    return m.length ? m : e;
}

NSArray *AFMalParse(NSData *data, NSString **next, NSError **error) {
    id o = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
    NSArray *list = Get(o, @"data", [NSArray class]);
    if (!list) {
        if (error) *error = [NSError errorWithDomain:@"AniFeed" code:2 userInfo:
            [NSDictionary dictionaryWithObject:@"MyAnimeList answered, but not with a list the app can read." forKey:NSLocalizedDescriptionKey]];
        return nil;
    }
    NSMutableArray *out = [NSMutableArray array];
    for (id row in list) {
        AFAnime *a = [AFAnime animeWithNode:Get(row, @"node", [NSDictionary class])];
        if (a) [out addObject:a];
    }
    if (next) *next = Get(Get(o, @"paging", [NSDictionary class]), @"next", [NSString class]);
    return out;
}

@implementation AFMalFilter
- (NSInteger)count {
    return (self.types.count ? 1 : 0) + (NSInteger)self.genres.count + (self.kids ? 1 : 0) + (self.adult ? 1 : 0) + (self.sort != AFMalSortSite ? 1 : 0);
}
- (BOOL)allows:(AFAnime *)a {
    if ((a.kids && !self.kids) || (a.adult && !self.adult)) return NO;
    for (NSString *g in self.genres) if (![a.genres objectForKey:g]) return NO;
    return YES;
}
@end

// Lowercase letters and digits only, without accents, so "Shangri-La" and "shangri la" are the same.
static NSString *Plain(NSString *s) {
    s = [[s ?: @"" decomposedStringWithCanonicalMapping] lowercaseString];
    NSCharacterSet *ok = [NSCharacterSet alphanumericCharacterSet], *marks = [NSCharacterSet nonBaseCharacterSet];
    NSUInteger len = s.length, n = 0;
    if (!len) return @"";
    unichar *b = malloc(len * sizeof(unichar));
    [s getCharacters:b range:NSMakeRange(0, len)];
    for (NSUInteger i = 0; i < len; i++) {
        unichar c = b[i];
        if (c >= 'a' && c <= 'z') { b[n++] = c; continue; }
        if (c == '\'' || c == 0x2019 || [marks characterIsMember:c]) continue;
        b[n++] = [ok characterIsMember:c] ? c : ' ';
    }
    s = [NSString stringWithCharacters:b length:n];
    free(b);
    return s;
}
static BOOL HasWords(AFAnime *a, NSArray *words) {
    if (!words.count) return YES;
    if (!a.plain) a.plain = [NSString stringWithFormat:@"%@ %@", Plain(a.title), Plain(a.english)];
    for (NSString *w in words) if (w.length && [a.plain rangeOfString:w].location == NSNotFound) return NO;
    return YES;
}
static NSArray *SearchWords(NSString *text) { return text.length ? [Plain(text) componentsSeparatedByString:@" "] : nil; }
BOOL AFMalMatches(AFAnime *a, NSString *text) { return HasWords(a, SearchWords(text)); }

static NSInteger Order(id x, id y, void *context) {
    AFAnime *a = x, *b = y;
    NSInteger sort = *(NSInteger *)context;
    if (sort == AFMalSortScore && a.score != b.score) return a.score > b.score ? NSOrderedAscending : NSOrderedDescending;
    if (sort == AFMalSortDate && a.dateOrder != b.dateOrder) return a.dateOrder < b.dateOrder ? NSOrderedAscending : NSOrderedDescending;
    if (sort != AFMalSortName && a.members != b.members) return a.members > b.members ? NSOrderedAscending : NSOrderedDescending;
    return [a.title caseInsensitiveCompare:b.title];
}
static NSArray *Sorted(NSArray *list, NSInteger sort) { return [list sortedArrayUsingFunction:Order context:&sort]; }

// The site's name for a type; nil for music, adverts and trailers, which its season pages leave out.
static NSString *TypeName(NSString *t) {
    if ([t isEqualToString:@"tv"]) return @"TV";
    if ([t isEqualToString:@"ona"]) return @"ONA";
    if ([t isEqualToString:@"ova"]) return @"OVA";
    if ([t isEqualToString:@"movie"]) return @"Movie";
    if ([t isEqualToString:@"special"] || [t isEqualToString:@"tv_special"]) return @"Special";
    if ([t isEqualToString:@"music"] || [t isEqualToString:@"cm"] || [t isEqualToString:@"pv"]) return nil;
    return @"Unknown";
}
// Every anime once, in a type and genre the filter lets through.
static NSArray *Kept(NSArray *anime, AFMalFilter *f) {
    if (!f) f = [AFMalFilter new];
    NSMutableArray *out = [NSMutableArray array];
    NSMutableSet *ids = [NSMutableSet set];
    for (AFAnime *a in anime) {
        NSString *t = TypeName(a.type);
        NSNumber *i = [NSNumber numberWithInteger:a.ident];
        if (!t || (f.types.count && ![f.types containsObject:t]) || ![f allows:a] || [ids containsObject:i]) continue;
        [ids addObject:i]; [out addObject:a];
    }
    return out;
}

NSArray *AFMalSections(NSArray *anime, AFSeason *s, NSArray *tabs, AFMalFilter *f) {
    NSArray *order = [NSArray arrayWithObjects:@"TV", @"TV (New)", @"TV (Continuing)", @"ONA", @"OVA", @"Movie", @"Special", @"Unknown", nil];
    NSMutableDictionary *groups = [NSMutableDictionary dictionary];
    NSArray *words = SearchWords(f.text);
    AFSeason *last = [tabs objectAtIndex:tabs.count - 2];
    NSInteger end = last.year * 12 + last.part * 3 + 3;                 // first month after the last season tab
    for (AFAnime *a in Sorted(Kept(anime, f), f.sort)) {
        if (s.isLater && [a month] >= 0 && [a month] < end) continue;    // it's in one of the season tabs
        if (!HasWords(a, words)) continue;
        NSString *g = TypeName(a.type);
        if ([g isEqualToString:@"TV"] && !s.isLater) g = (a.part >= 0 && (a.part != s.part || a.year != s.year)) ? @"TV (Continuing)" : @"TV (New)";
        NSMutableArray *l = [groups objectForKey:g];
        if (!l) { l = [NSMutableArray array]; [groups setObject:l forKey:g]; }
        [l addObject:a];
    }
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *g in order) {
        NSArray *l = [groups objectForKey:g];
        if (l) [out addObject:[NSDictionary dictionaryWithObjectsAndKeys:g, @"title", l, @"items", nil]];
    }
    return out;
}
NSArray *AFMalFound(NSArray *anime, AFMalFilter *f) {
    NSArray *l = Kept(anime, f);                                        // best match first, unless a sort was chosen
    if (f.sort != AFMalSortSite) l = Sorted(l, f.sort);
    return l.count ? [NSArray arrayWithObject:[NSDictionary dictionaryWithObjectsAndKeys:@"All of MyAnimeList", @"title", l, @"items", nil]] : [NSArray array];
}

static NSInteger ByName(id a, id b, void *x) { return [[a objectForKey:@"name"] caseInsensitiveCompare:[b objectForKey:@"name"]]; }
NSArray *AFMalGenres(NSArray *anime) {
    NSCountedSet *n = [NSCountedSet set];
    NSMutableDictionary *names = [NSMutableDictionary dictionary];
    for (AFAnime *a in anime) for (NSString *g in a.genres) { [n addObject:g]; [names setObject:[a.genres objectForKey:g] forKey:g]; }
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *g in names) [out addObject:[NSDictionary dictionaryWithObjectsAndKeys:g, @"id", [names objectForKey:g], @"name",
                                               [NSNumber numberWithUnsignedInteger:[n countForObject:g]], @"count", nil]];
    return [out sortedArrayUsingFunction:ByName context:NULL];
}

NSInteger AFFixedOffset(NSString *name, NSInteger offset, NSInteger dst, NSDate *d) {
    if (dst <= 0 || [d timeIntervalSince1970] < 1551409200) return offset;    // March 2019
    NSArray *z = [NSArray arrayWithObjects:@"America/Sao_Paulo", @"America/Campo_Grande", @"America/Cuiaba", @"Brazil/East", @"Brazil/West", nil];
    return [z containsObject:name ?: @""] ? offset - dst : offset;
}
NSTimeZone *AFFixedZone(NSTimeZone *z, NSDate *d) {
    NSInteger o = [z secondsFromGMTForDate:d], f = AFFixedOffset(z.name, o, (NSInteger)[z daylightSavingTimeOffsetForDate:d], d);
    return f == o ? z : [NSTimeZone timeZoneForSecondsFromGMT:f];
}
