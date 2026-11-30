#import <Cocoa/Cocoa.h>
#import <InputMethodKit/InputMethodKit.h>

// Independent, unofficial client for the Google Cantonese endpoint.
static NSString * const Engine = @"yue-hant-t-i0-und";
static NSString * const Connection = @"local.cantonese.googleime_Connection";
static NSRange NoRange(void) { return NSMakeRange(NSNotFound, NSNotFound); }
static IMKServer *server;
static NSCache<NSString *, NSArray<NSDictionary *> *> *SharedCache(void) {
    static NSCache *cache; static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 128; cache.totalCostLimit = 512 * 1024; });
    return cache;
}
static NSURLSession *LookupSession(void) {
    static NSURLSession *session; static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *config = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        config.URLCache = nil; config.HTTPCookieStorage = nil; config.HTTPShouldSetCookies = NO;
        config.timeoutIntervalForRequest = 4; config.timeoutIntervalForResource = 7;
        session = [NSURLSession sessionWithConfiguration:config];
    });
    return session;
}

@interface CantoneseController : IMKInputController
@property(nonatomic, copy) NSString *buffer;
@property(nonatomic, copy) NSArray<NSDictionary *> *results;
@property(nonatomic, strong) IMKCandidates *panel;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) NSUInteger page;
@property(nonatomic) BOOL waiting;
@property(nonatomic) NSInteger pendingChoice;
@property(nonatomic, copy) NSString *pendingKey;
@property(nonatomic) BOOL active;
@property(nonatomic) BOOL panelVisible;
@property(nonatomic, strong) NSCache<NSString *, NSArray<NSDictionary *> *> *cache;
@property(nonatomic, copy) NSString *queuedSuffix;
@property(nonatomic) BOOL requestScheduled;
- (void)sendLookup:(NSUInteger)version source:(NSString *)source;
- (void)acceptResults:(NSArray *)parsed version:(NSUInteger)version source:(NSString *)source;
- (void)lookup:(id)sender;
- (void)invalidateLookup;
@end

@implementation CantoneseController
- (void)activateServer:(id)sender {
    [super activateServer:sender];
    [self invalidateLookup];
    self.active = YES;
    self.buffer = @""; self.results = @[]; self.pendingChoice = -1; self.pendingKey = nil; self.queuedSuffix = @"";
    if (!self.cache) self.cache = SharedCache();
    if (!self.panel) {
        self.panel = [[IMKCandidates alloc] initWithServer:server panelType:kIMKSingleRowSteppingCandidatePanel];
        [self.panel setSelectionKeys:@[@18,@19,@20,@21,@23,@22]];
    }
}
- (void)invalidateLookup {
    self.generation++;
    [self.task cancel]; self.task = nil;
    self.waiting = NO; self.requestScheduled = NO; self.pendingChoice = -1; self.pendingKey = nil; self.queuedSuffix = @"";
    self.results = @[]; self.page = 0;
    [self.panel hide]; self.panelVisible = NO;
}
- (void)mark:(id)sender {
    NSString *marked = [(self.buffer ?: @"") stringByAppendingString:self.queuedSuffix ?: @""];
    [sender setMarkedText:marked selectionRange:NSMakeRange(marked.length,0) replacementRange:NoRange()];
}
- (void)finish:(NSString *)text client:(id)sender {
    [self invalidateLookup]; self.buffer = @"";
    if (text.length) [sender insertText:text replacementRange:NoRange()];
    else [self mark:sender];
}
- (void)deactivateServer:(id)sender {
    self.active = NO;
    if (self.buffer.length) [self finish:[self.buffer stringByAppendingString:self.queuedSuffix ?: @""] client:sender];
    else [self invalidateLookup];
    [super deactivateServer:sender];
}
- (void)commitComposition:(id)sender {
    if (self.buffer.length) [self finish:[self.buffer stringByAppendingString:self.queuedSuffix ?: @""] client:sender];
    else [self invalidateLookup];
}
- (NSMenu *)menu {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Cantonese for Mac"];
    NSMenuItem *version = [[NSMenuItem alloc] initWithTitle:@"Cantonese for Mac 0.3.0 (Beta)" action:NULL keyEquivalent:@""];
    [version setEnabled:NO]; [menu addItem:version];
    return menu;
}
- (NSArray<NSDictionary *> *)visibleResults {
    NSUInteger start = self.page * 6;
    if (start >= self.results.count) return @[];
    return [self.results subarrayWithRange:NSMakeRange(start, MIN((NSUInteger)6,self.results.count-start))];
}
- (NSArray *)candidates:(id)sender {
    NSMutableArray *a = [NSMutableArray array];
    for (NSDictionary *c in [self visibleResults]) [a addObject:c[@"text"]];
    return a;
}
- (void)showResults {
    if (!self.active || !self.buffer.length || !self.results.count) {
        if (self.panelVisible) [self.panel hide]; self.panelVisible = NO; return;
    }
    [self.panel updateCandidates];
    if (!self.panelVisible) { [self.panel show:kIMKLocateCandidatesBelowHint]; self.panelVisible = YES; }
}
- (void)choose:(NSUInteger)index client:(id)sender {
    NSArray *visible = [self visibleResults];
    if (index >= visible.count) return;
    NSDictionary *item = visible[index];
    NSString *text = item[@"text"];
    NSUInteger length = [item[@"length"] unsignedIntegerValue];
    NSString *remaining = (length == 0 || length >= self.buffer.length) ? @"" : [self.buffer substringFromIndex:length];
    remaining = [remaining stringByAppendingString:self.queuedSuffix ?: @""];
    [self finish:text client:sender];
    if (remaining.length) { self.buffer = remaining; [self mark:sender]; [self lookup:sender]; }
}
- (void)candidateSelected:(NSAttributedString *)candidateString {
    if (!self.active || !self.buffer.length || self.waiting) return;
    NSString *text = candidateString.string;
    NSArray *visible = [self visibleResults];
    for (NSUInteger i=0;i<visible.count;i++) {
        if ([visible[i][@"text"] isEqualToString:text]) { [self choose:i client:[self client]]; return; }
    }
}
- (void)lookup:(id)sender {
    // Never leave selectable stale candidates on screen during a cache miss.
    self.generation++;
    [self.task cancel]; self.task = nil;
    self.requestScheduled = NO; self.pendingChoice = -1; self.pendingKey = nil;
    self.results = @[]; self.page = 0; self.waiting = NO;
    if (!self.buffer.length) { [self invalidateLookup]; return; }
    if (!self.panel) {
        self.panel = [[IMKCandidates alloc] initWithServer:server panelType:kIMKSingleRowSteppingCandidatePanel];
        [self.panel setSelectionKeys:@[@18,@19,@20,@21,@23,@22]];
    }
    self.active = YES;
    if (!self.cache) self.cache = SharedCache();
    NSUInteger version = self.generation;
    NSString *source = [self.buffer copy];
    NSArray *cached = [self.cache objectForKey:source];
    if (cached) { [self acceptResults:cached version:version source:source]; return; }
    if (self.panelVisible) { [self.panel hide]; self.panelVisible = NO; }
    self.waiting = YES; self.requestScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        CantoneseController *strong = weakSelf;
        if (!strong || !strong.active || strong.generation != version || !strong.requestScheduled) return;
        [strong sendLookup:version source:source];
    });
}
- (void)sendLookup:(NSUInteger)version source:(NSString *)source {
    self.requestScheduled = NO;
    NSURLComponents *url = [NSURLComponents componentsWithString:@"https://inputtools.google.com/request"];
    NSMutableArray *query = [NSMutableArray array];
    NSArray *pairs = @[@[@"text", source], @[@"itc", Engine], @[@"num",@"13"], @[@"cp",@"0"], @[@"cs",@"1"], @[@"ie",@"utf-8"], @[@"oe",@"utf-8"], @[@"app",@"chext"]];
    for (NSArray *p in pairs) [query addObject:[NSURLQueryItem queryItemWithName:p[0] value:p[1]]];
    url.queryItems = query;
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url.URL cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:4];
    request.HTTPMethod = @"POST";
    self.waiting = YES;
    __weak typeof(self) weakSelf = self;
    self.task = [LookupSession() dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSMutableArray *parsed = [NSMutableArray array];
        BOOL valid = NO;
        if (!error && data && data.length <= 256 * 1024 && [response isKindOfClass:NSHTTPURLResponse.class] && [(NSHTTPURLResponse *)response statusCode] == 200) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
            if ([json isKindOfClass:NSArray.class] && [json count] >= 2 && [json[0] isEqual:@"SUCCESS"] && [json[1] isKindOfClass:NSArray.class]) {
                for (id row in json[1]) {
                    if (![row isKindOfClass:NSArray.class] || [row count] < 2 || ![row[0] isKindOfClass:NSString.class] || ![row[0] isEqualToString:source] || ![row[1] isKindOfClass:NSArray.class]) continue;
                    valid = YES;
                    id meta = [row lastObject];
                    id lengths = [meta isKindOfClass:NSDictionary.class] ? meta[@"matched_length"] : nil;
                    NSUInteger i=0;
                    for (id candidate in row[1]) {
                        NSUInteger len = source.length;
                        if ([lengths isKindOfClass:NSArray.class] && i < [lengths count] && [lengths[i] isKindOfClass:NSNumber.class]) len = [lengths[i] unsignedIntegerValue];
                        i++;
                        if (parsed.count < 13 && [candidate isKindOfClass:NSString.class] && [candidate length] && [candidate length] <= 256 && len > 0 && len <= source.length) [parsed addObject:@{@"text":candidate,@"length":@(len)}];
                    }
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            CantoneseController *strong = weakSelf;
            if (!strong || !strong.active || strong.generation != version || ![strong.buffer isEqualToString:source]) return;
            if (valid && parsed.count) {
                NSUInteger cost = 256 + source.length * 2;
                for (NSDictionary *item in parsed) cost += 256 + [item[@"text"] length] * 2;
                [strong.cache setObject:[parsed copy] forKey:source cost:cost];
            }
            [strong acceptResults:parsed version:version source:source];
        });
    }];
    [self.task resume];
}
- (void)acceptResults:(NSArray *)parsed version:(NSUInteger)version source:(NSString *)source {
    if (!self.active || self.generation != version || ![self.buffer isEqualToString:source]) return;
    self.waiting = NO; self.task = nil; self.requestScheduled = NO;
    self.results = parsed; self.page = 0;
    NSInteger pending = self.pendingChoice; self.pendingChoice = -1;
    if (pending >= 0 && (NSUInteger)pending < [self visibleResults].count) {
        [self choose:(NSUInteger)pending client:[self client]]; return;
    }
    if (pending >= 0 && !parsed.count) {
        NSString *key = pending == 0 ? @" " : [NSString stringWithFormat:@"%ld", (long)pending+1];
        // Space and number 1 both select the first candidate; preserve the actual key.
        key = self.pendingKey ?: key;
        [self finish:[NSString stringWithFormat:@"%@%@%@", self.buffer, key, self.queuedSuffix ?: @""] client:[self client]];
        return;
    }
    if (pending >= 0) {
        NSBeep();
        if (self.queuedSuffix.length) {
            self.buffer = [self.buffer stringByAppendingString:self.queuedSuffix];
            self.queuedSuffix = @""; [self mark:[self client]]; [self lookup:[self client]]; return;
        }
    }
    [self showResults];
}

- (BOOL)handleEvent:(NSEvent *)event client:(id)sender {
    if (event.type != NSEventTypeKeyDown) return NO;
    if (event.modifierFlags & (NSEventModifierFlagCommand|NSEventModifierFlagControl|NSEventModifierFlagOption)) return NO;
    NSString *chars = event.characters ?: @"";
    if (chars.length != 1) return NO;
    unichar ch = [chars characterAtIndex:0];
    BOOL letter = (ch >= 'a' && ch <= 'z');
    if (letter || (ch == '\'' && self.buffer.length)) {
        if (self.buffer.length + self.queuedSuffix.length >= 80) { NSBeep(); return YES; }
        if (self.waiting && self.pendingChoice >= 0) {
            self.queuedSuffix = [(self.queuedSuffix ?: @"") stringByAppendingString:chars];
            [self mark:sender]; return YES;
        }
        self.buffer = [(self.buffer ?: @"") stringByAppendingString:chars];
        [self mark:sender]; [self lookup:sender]; return YES;
    }
    if (!self.buffer.length) return NO;
    if (event.keyCode == 53) { [self finish:@"" client:sender]; return YES; }
    if (event.keyCode == 51) {
        if (self.queuedSuffix.length) {
            self.queuedSuffix = [self.queuedSuffix substringToIndex:self.queuedSuffix.length-1];
            [self mark:sender]; return YES;
        }
        self.buffer = [self.buffer substringToIndex:self.buffer.length-1];
        [self mark:sender]; [self lookup:sender]; return YES;
    }
    if (event.keyCode == 36 || event.keyCode == 76) { [self finish:[self.buffer stringByAppendingString:self.queuedSuffix ?: @""] client:sender]; return YES; }
    if (ch == ' ' || (ch >= '1' && ch <= '6')) {
        NSUInteger idx = ch == ' ' ? 0 : ch-'1';
        if (self.waiting) {
            if (self.pendingChoice < 0) { self.pendingChoice = (NSInteger)idx; self.pendingKey = chars; }
            else NSBeep();
            if (self.requestScheduled) [self sendLookup:self.generation source:[self.buffer copy]];
        }
        else if (idx < [self visibleResults].count) [self choose:idx client:sender];
        else if (!self.results.count) {
            [self finish:[self.buffer stringByAppendingString:chars] client:sender];
        } else NSBeep();
        return YES;
    }
    if (event.keyCode == 125 || event.keyCode == 124 || ch == '=') {
        if ((self.page+1)*6 < self.results.count) { self.page++; [self showResults]; }
        return YES;
    }
    if (event.keyCode == 126 || event.keyCode == 123 || ch == '-') {
        if (self.page > 0) { self.page--; [self showResults]; }
        return YES;
    }
    // Don't silently discard composition when encountering an unsupported key.
    [self finish:[self.buffer stringByAppendingString:self.queuedSuffix ?: @""] client:sender];
    return NO;
}
@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        server = [[IMKServer alloc] initWithName:Connection bundleIdentifier:NSBundle.mainBundle.bundleIdentifier];
        if (!server) return 1;
        [NSApp run];
    }
    return 0;
}

