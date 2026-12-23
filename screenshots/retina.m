// Adds a 1920x1200 @2x virtual display so captures are Retina resolution on
// a machine without one. Uses private CoreGraphics classes, which is fine for
// a capture tool: this is never part of the app. Runs until killed.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

@interface CGVirtualDisplayDescriptor : NSObject
@property(strong) dispatch_queue_t queue;
@property(copy) NSString *name;
@property unsigned int maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum;
@property CGSize sizeInMillimeters;
@end
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned)w height:(unsigned)h refreshRate:(double)r;
@end
@interface CGVirtualDisplaySettings : NSObject
@property unsigned int hiDPI;
@property(copy) NSArray *modes;
@end
@interface CGVirtualDisplay : NSObject
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)d;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)s;
@property(readonly) unsigned int displayID;
@end

int main(void) {
    CGVirtualDisplayDescriptor *d = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
    d.queue = dispatch_get_main_queue();
    d.name = @"Retina"; d.maxPixelsWide = 3840; d.maxPixelsHigh = 2400;
    d.sizeInMillimeters = CGSizeMake(444, 278);
    d.productID = 0x1234; d.vendorID = 0x3456; d.serialNum = 1;
    CGVirtualDisplay *v = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
    CGVirtualDisplaySettings *s = [NSClassFromString(@"CGVirtualDisplaySettings") new];
    Class M = NSClassFromString(@"CGVirtualDisplayMode");
    s.hiDPI = 1;
    s.modes = @[[[M alloc] initWithWidth:3840 height:2400 refreshRate:60], [[M alloc] initWithWidth:1920 height:1200 refreshRate:60]];
    BOOL ok = v && [v applySettings:s];
    sleep(3);
    CGDirectDisplayID did = v.displayID;
    NSArray *modes = CFBridgingRelease(CGDisplayCopyAllDisplayModes(did, (__bridge CFDictionaryRef)@{(__bridge id)kCGDisplayShowDuplicateLowResolutionModes: @YES}));
    for (id m in modes) {
        CGDisplayModeRef r = (__bridge CGDisplayModeRef)m;
        if (CGDisplayModeGetWidth(r) == 1920 && CGDisplayModeGetPixelWidth(r) == 3840) CGDisplaySetDisplayMode(did, r, NULL);
    }
    sleep(1);
    CGRect b = CGDisplayBounds(did);
    CGDisplayModeRef cur = CGDisplayCopyDisplayMode(did);
    printf("%d %d %d\n", (int)b.origin.x, (int)b.origin.y, ok && cur && CGDisplayModeGetPixelWidth(cur) == 2 * CGDisplayModeGetWidth(cur));
    fflush(stdout);
    dispatch_main();
}
