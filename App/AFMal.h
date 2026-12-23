// Foundation-only logic for the MyAnimeList tab: seasons, API answers, sections, dates.
#import <Foundation/Foundation.h>

@interface AFSeason : NSObject
@property (nonatomic) NSInteger year;
@property (nonatomic) NSInteger part;      // 0 winter, 1 spring, 2 summer, 3 fall, 4 later
- (NSString *)name;                        // "Winter 2027", "Later"
- (NSString *)key;                         // for the saved copy
- (BOOL)isLater;
@end

@interface AFAnime : NSObject
@property (nonatomic, copy) NSString *title, *english, *cover, *start, *type;
@property (nonatomic) NSInteger ident, members, year, part;   // part is -1 when the season is unknown
@property (nonatomic) BOOL kids, adult;                       // off by default on the site
@property (nonatomic) double score;                           // 0 when there is none
@property (nonatomic, strong) NSDictionary *genres;           // id text -> name, without Kids, Hentai and Erotica
- (BOOL)hidden;
@property (nonatomic, copy) NSString *plain;                   // both names ready for matching; filled when first needed
- (NSDictionary *)dictionary;
+ (AFAnime *)animeWithDictionary:(NSDictionary *)d;
- (NSString *)dateText;                                       // "Jan 13, 2027", "Oct 2027", "2027"
@end

typedef NS_ENUM(NSInteger, AFMalSort) { AFMalSortSite, AFMalSortScore, AFMalSortDate, AFMalSortName };

@interface AFMalFilter : NSObject
@property (nonatomic, copy) NSString *text;                   // words to find in either name
@property (nonatomic, strong) NSMutableSet *types;            // "TV", "ONA", "OVA", "Movie", "Special"; empty means all
@property (nonatomic, strong) NSMutableDictionary *genres;    // same form as in AFAnime; an anime must have all
@property (nonatomic) BOOL kids, adult;
@property (nonatomic) AFMalSort sort;
- (NSInteger)count;                                           // filters switched on, for the button
- (BOOL)allows:(AFAnime *)a;                                  // everything except the text
@end

NSArray  *AFSeasonTabs(NSDate *now, NSTimeZone *zone);        // previous, default, next two, later
NSString *AFMalURLString(AFSeason *s);
BOOL      AFMalIsAPI(NSString *url);                          // the client ID is only ever sent there
NSArray  *AFMalParse(NSData *data, NSString **next, NSError **error);
NSString *AFMalErrorText(NSData *data);
NSArray  *AFMalSections(NSArray *anime, AFSeason *s, NSArray *tabs, AFMalFilter *f);   // [{title, items}]; f may be nil
NSArray  *AFMalFound(NSArray *anime, AFMalFilter *f);         // one section, for a search of the whole site
NSString *AFMalSearchURLString(NSString *text);
NSArray  *AFMalGenres(NSArray *anime);                        // [{id, name, count}] by name
BOOL      AFMalMatches(AFAnime *a, NSString *text);
// iOS 9 still applies Brazil's daylight saving time, abolished in 2019.
NSTimeZone *AFFixedZone(NSTimeZone *z, NSDate *d);
NSInteger AFFixedOffset(NSString *name, NSInteger offset, NSInteger dst, NSDate *d);
