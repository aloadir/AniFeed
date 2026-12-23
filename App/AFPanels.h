// The small lists that the Stream tab opens: subtitles, sound tracks and the videos of a torrent.
#import "AFUI.h"

@class AFSubtitlePanel;
@protocol AFSubtitlePanelDelegate <NSObject>
- (void)subtitlePanelDidChange:(AFSubtitlePanel *)panel;
@end

// Subtitle list, size, position and delay. It never pauses the video.
@interface AFSubtitlePanel : AFTableController
@property (nonatomic, weak) id<AFSubtitlePanelDelegate> delegate;
@property (nonatomic, copy) NSArray<NSString *> *tracks; // titles, without "Off"
@property (nonatomic) NSInteger selected;                // -1 = off
@property (nonatomic) NSInteger size;                    // percent
@property (nonatomic) NSInteger position;                // percent of the screen height, 0 = bottom
@property (nonatomic) NSInteger delay;                   // tenths of a second, + = later
@end

// A list with one choice marked. It never pauses the video.
@interface AFChoicePanel : AFTableController
@property (nonatomic, copy) NSString *header, *footer;
@property (nonatomic, copy) NSArray<NSString *> *titles;
@property (nonatomic) NSInteger selected;
@property (nonatomic, copy) void (^picked)(NSInteger index);
@end

@interface AFFileRow : NSObject
@property (nonatomic) int index;
@property (nonatomic, copy) NSString *name, *detail;
@property (nonatomic) BOOL playable;
@end

// The list of videos inside a torrent.
@interface AFFilePicker : AFTableController
@property (nonatomic, copy) NSArray<AFFileRow *> *rows;
@property (nonatomic) int current; // the video that is open, or was open last time, or -1
@property (nonatomic, copy) void (^picked)(int index);
@end
