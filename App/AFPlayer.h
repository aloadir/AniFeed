// The video player: AVPlayerViewController plus subtitles, sound tracks and recovery from errors. Objective-C++ only.
#import <UIKit/UIKit.h>
#include "../Engine/StreamCore.hpp"

NSString *AFText(std::string const &s);

@interface AFPlayer : NSObject
@property (nonatomic) ts::StreamCore *core;             // set to null before the engine is deleted
@property (nonatomic, readonly) BOOL isOpen, shown;     // shown: the opening animation ended
@property (nonatomic, readonly) double stoppedAt;       // seconds, for opening the same video again
- (void)forgetVideo;                                    // the next one is another video
- (void)openFrom:(UIViewController *)vc at:(double)seconds;
- (void)close;
- (void)tick;                                           // every second
- (BOOL)position:(double *)p length:(double *)l;        // NO while they can't be trusted
@end
