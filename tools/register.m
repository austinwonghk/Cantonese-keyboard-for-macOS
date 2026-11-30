#import <Foundation/Foundation.h>
#import <Carbon/Carbon.h>
#include <string.h>
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 3) return 2;
        if (strcmp(argv[1], "--check-current") == 0) {
            TISInputSourceRef current = TISCopyCurrentKeyboardInputSource();
            NSString *bid = current ? (__bridge NSString *)TISGetInputSourceProperty(current,kTISPropertyBundleID) : nil;
            BOOL selected = [bid isEqualToString:[NSString stringWithUTF8String:argv[2]]] || [bid isEqualToString:@"local.cantonese.googleime"];
            if (current) CFRelease(current);
            if (selected) fprintf(stderr,"Switch to an English input source before updating.\n");
            return selected ? 3 : 0;
        }
        NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]] isDirectory:YES];
        NSString *bid = [NSString stringWithUTF8String:argv[2]];
        OSStatus status = TISRegisterInputSource((__bridge CFURLRef)url);
        printf("TISRegisterInputSource: %d\n", (int)status);
        NSDictionary *filter = @{(__bridge NSString *)kTISPropertyBundleID:bid};
        CFArrayRef sources = TISCreateInputSourceList((__bridge CFDictionaryRef)filter, true);
        CFIndex count = sources ? CFArrayGetCount(sources) : 0;
        printf("Matching input sources: %ld\n", (long)count);
        BOOL enabled = NO;
        for (CFIndex i = 0; i < count; i++) {
            TISInputSourceRef source = (TISInputSourceRef)CFArrayGetValueAtIndex(sources, i);
            NSString *name = (__bridge NSString *)TISGetInputSourceProperty(source,kTISPropertyLocalizedName);
            NSString *sid = (__bridge NSString *)TISGetInputSourceProperty(source,kTISPropertyInputSourceID);
            CFBooleanRef capable = (CFBooleanRef)TISGetInputSourceProperty(source,kTISPropertyInputSourceIsEnableCapable);
            printf("Source: %s (%s)\n", name.UTF8String ?: "?", sid.UTF8String ?: "?");
            if (capable && CFBooleanGetValue(capable)) {
                OSStatus enable = TISEnableInputSource(source);
                printf("TISEnableInputSource: %d\n", (int)enable);
                if (enable == noErr) enabled = YES;
            }
        }
        if (sources) CFRelease(sources);
        return (status == noErr && enabled) ? 0 : 4;
    }
}
