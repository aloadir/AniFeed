#import "AFClient.h"
#import <Security/Security.h>

NSString *AFExplain(NSError *e) {
    if (![e.domain isEqualToString:NSURLErrorDomain]) return e.localizedDescription ?: @"Unknown error";
    NSString *host = [e.userInfo[NSURLErrorFailingURLErrorKey] host] ?: @"the site";
    switch (e.code) {
        case NSURLErrorNotConnectedToInternet: return @"The iPad is offline.";
        case NSURLErrorTimedOut: return [NSString stringWithFormat:@"%@ took too long to answer.", host];
        case NSURLErrorCannotFindHost: case NSURLErrorDNSLookupFailed: return [NSString stringWithFormat:@"Couldn't find %@. Your network or provider may be blocking it.", host];
        case NSURLErrorCannotConnectToHost: case NSURLErrorNetworkConnectionLost: return [NSString stringWithFormat:@"Couldn't connect to %@.", host];
        case NSURLErrorServerCertificateUntrusted: case NSURLErrorServerCertificateHasBadDate:
        case NSURLErrorServerCertificateHasUnknownRoot: case NSURLErrorServerCertificateNotYetValid:
            return @"The site's certificate wasn't accepted. Check the iPad's date and time.";
        case NSURLErrorSecureConnectionFailed: return @"A secure connection couldn't be made.";
    }
    return e.localizedDescription;
}

@implementation AFClient { NSURLSession *_session; NSArray *_roots; NSMutableDictionary *_certs; }
+ (AFClient *)shared { static AFClient *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [AFClient new]; }); return s; }

- (instancetype)init {
    if ((self = [super init])) {
        _certs = [NSMutableDictionary dictionary];
        NSURLSessionConfiguration *c = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        c.timeoutIntervalForRequest = 25;
        c.HTTPMaximumConnectionsPerHost = 3;
        c.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
        c.HTTPAdditionalHeaders = @{ @"User-Agent": @"AniFeed/2.0 (iPad; iOS 9)" };
        _session = [NSURLSession sessionWithConfiguration:c delegate:self delegateQueue:nil];
    }
    return self;
}

// iOS 9 stopped getting root certificates, so the app carries current ones.
- (NSArray *)roots {
    @synchronized (self) {
        if (!_roots) {
            NSMutableArray *a = [NSMutableArray array];
            for (NSData *d in [NSArray arrayWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"Roots" ofType:@"plist"]]) {
                SecCertificateRef c = SecCertificateCreateWithData(NULL, (__bridge CFDataRef)d);
                if (c) [a addObject:(__bridge_transfer id)c];
            }
            _roots = a;
        }
        return _roots;
    }
}
static BOOL Trusted(SecTrustRef t) {
    SecTrustResultType r = kSecTrustResultInvalid;
    return SecTrustEvaluate(t, &r) == errSecSuccess && (r == kSecTrustResultProceed || r == kSecTrustResultUnspecified);
}
- (void)URLSession:(NSURLSession *)s didReceiveChallenge:(NSURLAuthenticationChallenge *)ch
 completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *))done {
    if (![ch.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust]) {
        done(NSURLSessionAuthChallengePerformDefaultHandling, nil); return;
    }
    // The trust object already carries the host name check; only the list of roots is extended.
    SecTrustRef t = ch.protectionSpace.serverTrust;
    NSString *how = @"iOS's own certificates";
    BOOL ok = Trusted(t);
    if (!ok) {
        SecTrustSetAnchorCertificates(t, (__bridge CFArrayRef)[self roots]);
        SecTrustSetAnchorCertificatesOnly(t, false);
        ok = Trusted(t);
        how = @"the certificates included in the app";
    }
    CFIndex n = SecTrustGetCertificateCount(t);
    NSString *root = n > 0 ? (__bridge_transfer NSString *)SecCertificateCopySubjectSummary(SecTrustGetCertificateAtIndex(t, n - 1)) : nil;
    NSString *note = [NSString stringWithFormat:@"%@ (%@)", ok ? [@"accepted through " stringByAppendingString:how] : @"not accepted", root ?: @"no name"];
    @synchronized (_certs) { _certs[ch.protectionSpace.host ?: @""] = note; }
    if (ok) done(NSURLSessionAuthChallengeUseCredential, [NSURLCredential credentialForTrust:t]);
    else done(NSURLSessionAuthChallengePerformDefaultHandling, nil);   // iOS rejects it and reports why
}

- (NSString *)certificateNoteFor:(NSString *)host {
    @synchronized (_certs) { return _certs[host] ?: @"the check wasn't reached"; }
}
- (NSURLSessionTask *)get:(NSURL *)url headers:(NSDictionary *)h completion:(void (^)(NSData *, NSInteger, NSString *, NSError *))done {
    NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:url];
    for (NSString *k in h) [q setValue:h[k] forHTTPHeaderField:k];
    NSURLSessionTask *t = [_session dataTaskWithRequest:q completionHandler:^(NSData *data, NSURLResponse *r, NSError *error) {
        if (error.code == NSURLErrorCancelled && [error.domain isEqualToString:NSURLErrorDomain]) return;
        done(data, [r isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)r statusCode] : 0, r.MIMEType, error);
    }];
    [t resume];
    return t;
}

- (NSURLSessionTask *)fetchQuery:(NSString *)q category:(NSString *)c filter:(NSString *)f completion:(void (^)(NSArray *, NSError *))done {
    NSURL *url = [NSURL URLWithString:AFFeedURLString(q, c, f)];
    return [self get:url headers:@{ @"Accept": @"application/rss+xml, application/xml;q=0.9, */*;q=0.5" }
          completion:^(NSData *data, NSInteger status, NSString *type, NSError *error) {
        NSArray *items = nil;
        self.lastStatus = status; self.lastType = type; self.lastBytes = data.length;
        if (!error && status != 200) {
            NSString *m = status == 429 ? @"Nyaa asked the app to slow down (429). Try again in a few minutes."
                : status == 403 ? @"Nyaa refused the request (403). It may be asking for a browser check."
                : [NSString stringWithFormat:@"Nyaa answered with error %ld. Try again later.", (long)status];
            error = [NSError errorWithDomain:@"AniFeed" code:status userInfo:@{ NSLocalizedDescriptionKey: m }];
        }
        if (!error) items = [AFFeedParser itemsFromData:data ?: [NSData data] error:&error];
        if (items) error = nil;
        dispatch_async(dispatch_get_main_queue(), ^{ done(items, error); });
    }];
}
@end
