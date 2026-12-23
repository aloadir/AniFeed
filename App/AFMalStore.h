#import <UIKit/UIKit.h>
#import "AFMal.h"
@interface AFMalStore : NSObject
+ (AFMalStore *)shared;
@property (nonatomic, copy) NSString *clientID;                         // nil when not set
- (NSArray *)savedFor:(AFSeason *)s date:(NSDate **)date;                // last list, kept on the iPad
// Calls back on the main thread, unless another load of any season has started since.
- (void)load:(AFSeason *)s completion:(void (^)(NSArray *anime, NSError *error))done;
- (void)search:(NSString *)text completion:(void (^)(NSArray *anime, NSError *error))done;   // all of MyAnimeList
- (void)cancelSearch;
@property (nonatomic, readonly) NSInteger lastStatus;                   // for the connection test
@property (nonatomic, readonly) NSUInteger lastBytes;
@end

@interface AFCovers : NSObject
+ (AFCovers *)shared;
- (UIImage *)ready:(NSString *)url size:(CGSize)size;                    // from memory only
- (void)load:(NSString *)url size:(CGSize)size completion:(void (^)(UIImage *image))done;   // main thread; nil if it failed
- (void)cancel:(NSString *)url;
- (void)freeMemory;
@end
