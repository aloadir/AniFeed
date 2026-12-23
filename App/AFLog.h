// What the Stream tab did, for finding problems. The session before this one is kept too,
// so that the last lines survive when iOS closes the app.
#import <Foundation/Foundation.h>
#ifdef __cplusplus
extern "C" {
#endif
extern NSString *const AFLogChanged;
void AFLogAdd(NSString *text);              // main thread only
NSString *AFLogText(BOOL previous);         // this session, or the one before it that wrote something
void AFLogClear(void);                      // both
#ifdef __cplusplus
}
#endif
