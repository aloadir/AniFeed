// Foundation-only logic: title pieces, search addresses, feed parsing, magnets.
#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, AFPieceKind) {
    AFPieceGroup, AFPieceName, AFPieceSeason, AFPieceEpisode, AFPieceResolution, AFPieceTech, AFPieceOther
};

@interface AFPiece : NSObject
@property (nonatomic, copy) NSString *text;     // what the button shows
@property (nonatomic, copy) NSString *term;     // what goes in the search
@property (nonatomic) AFPieceKind kind;
@property (nonatomic) BOOL selected;
@end

@interface AFItem : NSObject
@property (nonatomic, copy) NSString *title, *infoHash, *torrentURL, *pageURL, *sizeText, *category;
@property (nonatomic, strong) NSDate *date;
@property (nonatomic) NSInteger seeders, leechers;
@property (nonatomic) BOOL trusted, remake;
- (NSDictionary *)dictionary;
+ (AFItem *)itemWithDictionary:(NSDictionary *)d;
- (double)sizeBytes;
- (NSString *)magnet;
- (NSString *)incompatibility;                  // nil, or "HEVC", "10-bit", "AV1", "4K"
@end

@interface AFFeedParser : NSObject <NSXMLParserDelegate>
+ (NSArray *)itemsFromData:(NSData *)data error:(NSError **)error;
@end

NSArray  *AFPiecesFromTitle(NSString *title);
NSString *AFQueryFromPieces(NSArray *pieces);
NSString *AFNameFromPieces(NSArray *pieces);
NSArray  *AFWords(NSString *s);
BOOL      AFQueryHasTerm(NSString *query, NSString *term);
NSString *AFQueryRemovingTerm(NSString *query, NSString *term);
NSString *AFFullQuery(NSString *query, NSString *exclude);
NSString *AFFeedURLString(NSString *fullQuery, NSString *category, NSString *filter);
NSString *AFEncode(NSString *s);
// A MyAnimeList name cut down to what uploads usually share: no season, subtitle or long tail.
NSString *AFNyaaName(NSString *title);
// Items not seen before. Old uploads that slide back into the 75-item window don't count.
NSArray  *AFNewItems(NSArray *items, NSArray *seenHashes, NSDate *baseline);

typedef NS_ENUM(NSInteger, AFOrder) { AFOrderNewest, AFOrderOldest, AFOrderSeeders, AFOrderLargest, AFOrderSmallest };
#define AFOrderCount 5
#define AFSpanCount 6
@interface AFItemFilter : NSObject
@property (nonatomic) NSInteger order;      // AFOrder
@property (nonatomic) NSInteger span;       // 0 any time, 1 day, 2 week, 3 thirty days, 4 three months, 5 a year
@property (nonatomic) BOOL hideDead;        // results with 0 seeders
- (NSInteger)count;                         // options switched on, for the button
@end
NSString *AFOrderName(NSInteger order), *AFSpanName(NSInteger span);
NSArray  *AFFilterItems(NSArray *items, AFItemFilter *f, NSDate *now);
NSString *AFCountText(NSInteger total, NSInteger shown, BOOL full);     // full: the feed reached Nyaa's limit
