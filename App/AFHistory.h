// The torrents opened in the Stream tab, and where each of their videos stopped. Foundation only.
#import <Foundation/Foundation.h>
#ifdef __cplusplus
extern "C" {
#endif
extern NSString *const AFHistoryChanged;
#define AFHistoryMax 50

@interface AFWatch : NSObject
@property (nonatomic, copy) NSString *infoHash, *title, *magnet, *fileName;
@property (nonatomic, strong) NSDate *date;             // last time it was opened
@property (nonatomic) NSInteger file, videos;           // the last video, -1 = none yet; how many the torrent has
@property (nonatomic, strong) NSMutableDictionary *spots;   // video number -> seconds watched and length
- (double)positionOf:(NSInteger)file;
- (double)lengthOf:(NSInteger)file;
- (BOOL)watched:(NSInteger)file;
- (double)resumeAt:(NSInteger)file;                     // 0 = from the beginning
- (NSDictionary *)resumes;                              // every video that should not start from the beginning
- (NSString *)spotText:(NSInteger)file;                 // "Stopped at 12:34 of 23:40", "Watched" or nil
@end

@interface AFHistory : NSObject { NSMutableArray *_list; NSString *_path; }
+ (AFHistory *)shared;
- (instancetype)initWithPath:(NSString *)path;
- (NSArray *)list;                                      // newest first
- (AFWatch *)find:(NSString *)infoHash;
- (AFWatch *)opened:(NSString *)magnet title:(NSString *)title at:(NSDate *)date;   // adds it, or moves it to the top
- (void)torrent:(NSString *)infoHash title:(NSString *)title videos:(NSInteger)videos;   // known once the details arrive
- (void)torrent:(NSString *)infoHash file:(NSInteger)file name:(NSString *)name;    // this video was chosen
- (void)torrent:(NSString *)infoHash file:(NSInteger)file position:(double)p length:(double)l;    // call save afterwards
- (void)remove:(AFWatch *)w;
- (void)clear;
- (void)save;
@end

NSString *AFMagnetHash(NSString *magnet);               // 40 small letters and digits, or nil
NSString *AFMagnetName(NSString *magnet);
NSString *AFClock(double seconds);                      // 12:34 or 1:02:03
#ifdef __cplusplus
}
#endif
