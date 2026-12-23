#import "AFCore.h"
extern NSString *const AFStoreChanged;

@interface AFSeries : NSObject
@property (nonatomic, copy) NSString *ident, *name, *query, *exclude, *category, *filter, *sourceTitle, *lastError, *latestTitle;
@property (nonatomic) BOOL hideIncompatible;
@property (nonatomic, strong) NSArray *seen;
@property (nonatomic, strong) NSDate *baseline, *lastChecked, *latestDate;
@property (nonatomic) NSInteger newCount;
- (NSString *)fullQuery;
- (NSArray *)visible:(NSArray *)items;
@end

@interface AFStore : NSObject
+ (AFStore *)shared;
@property (nonatomic, readonly) NSArray *series;
@property (nonatomic, readonly) BOOL refreshing;
- (NSInteger)totalNew;
- (void)add:(AFSeries *)s items:(NSArray *)items;      // what is already listed counts as seen
- (void)updated:(AFSeries *)s items:(NSArray *)items;  // after an edit: starts over
- (void)touched:(AFSeries *)s;                         // name or hide switch changed
- (void)remove:(AFSeries *)s;
- (void)moveFrom:(NSInteger)a to:(NSInteger)b;
- (NSArray *)itemsFor:(AFSeries *)s;
- (void)markSeen:(AFSeries *)s items:(NSArray *)items;
- (void)refresh:(AFSeries *)s completion:(void (^)(NSArray *items, NSError *error))done;
- (void)refreshAll:(void (^)(NSInteger failed))done;
- (void)refreshIfOld;
@end
