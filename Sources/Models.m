#import "Models.h"
#import "Language.h"

NSURL *modelEndpoint(ModelSource source) {
    if (source==Ollama) return [NSURL URLWithString:@"http://127.0.0.1:11434/api/ps"];
    if (source==LMStudio) return [NSURL URLWithString:@"http://127.0.0.1:1234/api/v1/models"];
    return nil;
}
NSString *stateDescription(ModelState state) {
    switch (state) {
        case Checking: return L(@"正在连接…",@"Connecting…");
        case Loaded: return L(@"已载入",@"Loaded");
        case Offline: return L(@"服务未连接",@"Server offline");
        case NeedsAccess: return L(@"服务需要授权",@"Server requires access");
        case InvalidResponse: return L(@"无法识别模型列表",@"Unsupported model list");
        default: return L(@"暂无已载入模型",@"No loaded models");
    }
}
// Accept model identifiers only. Never display a path, an endpoint or a
// multi-line value supplied by another process.
NSString *modelName(NSString *raw) {
    if (![raw isKindOfClass:NSString.class] || !raw.length || raw.length>256 ||
        [raw hasPrefix:@"/"] || [raw hasPrefix:@"~"] || [raw containsString:@".."] ||
        [raw containsString:@"\\"] || [raw containsString:@"://"] || [raw containsString:@"@"]) return nil;
    NSString *s=[raw.lastPathComponent stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (!s.length || s.length>96 || [s hasPrefix:@"."]) return nil;
    static NSCharacterSet *reject;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableCharacterSet *allowed=[NSCharacterSet.alphanumericCharacterSet mutableCopy];
        [allowed addCharactersInString:@" _.:+-()[]"];
        reject=allowed.invertedSet;
    });
    return [s rangeOfCharacterFromSet:reject].location==NSNotFound ? s : nil;
}
NSString *shortName(NSString *name) {
    NSString *s=[name hasSuffix:@":latest"]?[name substringToIndex:name.length-7]:name;
    if (s.length<=20) return s;
    NSRange first=[s rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,12)];
    NSRange last=[s rangeOfComposedCharacterSequencesForRange:NSMakeRange(s.length-6,6)];
    return [NSString stringWithFormat:@"%@…%@",[s substringWithRange:first],[s substringWithRange:last]];
}
NSArray<NSString *> *loadedNames(NSData *data,ModelSource source) {
    if (!data.length || data.length>524288 || !modelEndpoint(source)) return nil;
    id json=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![json isKindOfClass:NSDictionary.class] || ![json[@"models"] isKindOfClass:NSArray.class]) return nil;
    NSMutableOrderedSet *result=[NSMutableOrderedSet new];
    for (id entry in json[@"models"]) {
        if (![entry isKindOfClass:NSDictionary.class]) continue;
        if (source==LMStudio) {
            if (![entry[@"loaded_instances"] isKindOfClass:NSArray.class] ||
                ![entry[@"loaded_instances"] count]) continue;
            if (entry[@"type"] && ![entry[@"type"] isEqual:@"llm"]) continue;
        }
        NSString *n=source==Ollama ? (modelName(entry[@"name"])?:modelName(entry[@"model"])) :
                                  (modelName(entry[@"key"])?:modelName(entry[@"display_name"]));
        if (n) [result addObject:n];
    }
    return result.array;
}

// A user-selected loopback service only. No credentials, proxy, cache,
// cookies, redirects, model loads or inference requests.
@interface ModelReader () <NSURLSessionDataDelegate>
@end
@implementation ModelReader {
    NSURLSession *_session;
    NSURLSessionDataTask *_task;
    NSMutableData *_buffer;
    ModelSource _source;
    double _next;
    NSUInteger _failures;
    NSInteger _status;
    BOOL _tooLarge;
}
- (void)stop {
    [_task cancel]; _task=nil;
    [_session invalidateAndCancel]; _session=nil;
    _source=NoModel; _card=nil; _details=nil; _state=Idle; _next=0;
    _buffer=nil; _failures=0;
}
- (void)update:(ModelSource)source time:(double)now interval:(double)interval {
    if (_source!=source) [self stop];
    NSURL *url=modelEndpoint(source);
    if (!url || _task || now<_next || _state==NeedsAccess) return;
    _source=source;
    if (!_session) {
        _state=Checking;
        NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
        config.connectionProxyDictionary=@{@"HTTPEnable":@NO,@"HTTPSEnable":@NO,@"SOCKSEnable":@NO,@"ProxyAutoConfigEnable":@NO,@"ProxyAutoDiscoveryEnable":@NO};
        config.HTTPShouldSetCookies=NO;
        config.HTTPCookieStorage=nil;
        config.URLCredentialStorage=nil;
        config.URLCache=nil;
        config.timeoutIntervalForRequest=1.5;
        config.timeoutIntervalForResource=2;
        config.HTTPMaximumConnectionsPerHost=1;
        _session=[NSURLSession sessionWithConfiguration:config delegate:self delegateQueue:NSOperationQueue.mainQueue];
    }
    _next=now+interval;
    _buffer=[NSMutableData data]; _status=0; _tooLarge=NO;
    _task=[_session dataTaskWithURL:url]; [_task resume];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
    willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest *))completion {
    completion(nil);
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
    didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge
    completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition,NSURLCredential *))completion {
    if (task==_task) _status=401;
    completion(NSURLSessionAuthChallengeCancelAuthenticationChallenge,nil);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task
    didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completion {
    if (task!=_task || ![response isKindOfClass:NSHTTPURLResponse.class]) {
        completion(NSURLSessionResponseCancel);return;
    }
    _status=((NSHTTPURLResponse *)response).statusCode;
    _tooLarge=response.expectedContentLength>524288;
    completion(_status==200 && !_tooLarge ? NSURLSessionResponseAllow : NSURLSessionResponseCancel);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
    if (task!=_task) return;
    if (data.length>524288-_buffer.length) { _tooLarge=YES; [task cancel]; return; }
    [_buffer appendData:data];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (task!=_task) return;
    NSArray *items=(_status==200 && !_tooLarge && !error) ? loadedNames(_buffer,_source) : nil;
    _buffer=nil;_task=nil;
    NSString *card=nil,*details=nil;
    ModelState state=Idle;
    if (_status==401 || _status==403) state=NeedsAccess;
    else if (error && !_status) state=Offline;
    else if (!items) state=InvalidResponse;
    else if (items.count) {
        state=Loaded;
        card=items.count==1 ? [NSString stringWithFormat:L(@"已载入 %@",@"Loaded · %@"),shortName(items.firstObject)] :
                [NSString stringWithFormat:L(@"已载入 %lu 个模型",@"%lu models loaded"),(unsigned long)items.count];
        details=[[items subarrayWithRange:NSMakeRange(0,MIN(items.count,3))] componentsJoinedByString:@" · "];
        if (items.count>3) details=[details stringByAppendingString:@" …"];
    }
    if (!items) {
        _failures=MIN(_failures+1,4UL);
        _next=NSProcessInfo.processInfo.systemUptime+MIN(120.,8.*(1<<_failures));
    } else _failures=0;
    if (_state==state && (_card==card || [_card isEqual:card]) && (_details==details || [_details isEqual:details])) return;
    _state=state;_card=card;_details=details;
    if (self.changed) self.changed();
}
@end
