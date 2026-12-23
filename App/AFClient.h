#import "AFCore.h"
@interface AFClient : NSObject <NSURLSessionDelegate>
+ (AFClient *)shared;
// Calls back on the main thread. A cancelled request never calls back.
- (NSURLSessionTask *)fetchQuery:(NSString *)fullQuery category:(NSString *)c filter:(NSString *)f
                      completion:(void (^)(NSArray *items, NSError *error))done;
// Calls back on a background thread. A cancelled request never calls back.
- (NSURLSessionTask *)get:(NSURL *)url headers:(NSDictionary *)h completion:(void (^)(NSData *data, NSInteger status, NSString *type, NSError *error))done;
- (NSString *)certificateNoteFor:(NSString *)host;          // for the connection test
@property (atomic) NSInteger lastStatus;                    // last Nyaa answer
@property (atomic, copy) NSString *lastType;
@property (atomic) NSUInteger lastBytes;
@end
NSString *AFExplain(NSError *e);
