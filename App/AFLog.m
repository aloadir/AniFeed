#import "AFLog.h"
NSString *const AFLogChanged = @"AFLogChanged";

static const NSUInteger kMaxLines = 300;
static NSMutableArray *gLines;
static NSFileHandle *gFile;                 // nil until this session writes its first line

static NSString *Path(NSString *name) {
    return [[NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"AniFeed"] stringByAppendingPathComponent:name];
}
static NSString *Now(void) { return Path(@"stream-log.txt"); }
static NSString *Before(void) { return Path(@"stream-log-previous.txt"); }

static void Begin(void) {
    NSFileManager *f = [NSFileManager defaultManager];
    if ([f fileExistsAtPath:Now()]) { [f removeItemAtPath:Before() error:NULL]; [f moveItemAtPath:Now() toPath:Before() error:NULL]; }
    [f createDirectoryAtPath:Path(@"") withIntermediateDirectories:YES attributes:nil error:NULL];
    [f createFileAtPath:Now() contents:nil attributes:nil];
    gFile = [NSFileHandle fileHandleForWritingAtPath:Now()];
    gLines = [NSMutableArray array];
}
void AFLogAdd(NSString *text) {
    static NSDateFormatter *time;
    if (!time) { time = [NSDateFormatter new]; time.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; time.dateFormat = @"HH:mm:ss"; }
    if (!gLines) Begin();
    NSString *line = [NSString stringWithFormat:@"%@  %@", [time stringFromDate:[NSDate date]], text];
    [gLines addObject:line];
    if (gLines.count > kMaxLines) [gLines removeObjectAtIndex:0];
    [gFile writeData:[[line stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding]];
    [[NSNotificationCenter defaultCenter] postNotificationName:AFLogChanged object:nil];
}
NSString *AFLogText(BOOL previous) {
    if (!previous) return [gLines componentsJoinedByString:@"\n"] ?: @"";
    NSString *all = [NSString stringWithContentsOfFile:gLines ? Before() : Now() encoding:NSUTF8StringEncoding error:NULL];
    NSArray *l = [[all stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]] componentsSeparatedByString:@"\n"];
    if (l.count > kMaxLines) l = [l subarrayWithRange:NSMakeRange(l.count - kMaxLines, kMaxLines)];
    return [l componentsJoinedByString:@"\n"] ?: @"";
}
void AFLogClear(void) {
    [gLines removeAllObjects]; [gFile truncateFileAtOffset:0];
    [[NSFileManager defaultManager] removeItemAtPath:gLines ? Before() : Now() error:NULL];
    [[NSNotificationCenter defaultCenter] postNotificationName:AFLogChanged object:nil];
}
