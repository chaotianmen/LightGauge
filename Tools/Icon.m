// Build-time vector artwork only.
#import <AppKit/AppKit.h>
static NSColor *color(unsigned x){
    return [NSColor colorWithSRGBRed:(x>>16)/255. green:((x>>8)&255)/255. blue:(x&255)/255. alpha:1];
}
int main(int argc, char **argv){@autoreleasepool{
    NSString *dir=[NSString stringWithUTF8String:argv[1]];
    for(int s=16;s<=512;s*=2) for(int d=1;d<=2;d++){
        int n=s*d;
        NSBitmapImageRep *rep=[[NSBitmapImageRep alloc]initWithBitmapDataPlanes:NULL pixelsWide:n pixelsHigh:n bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        [NSGraphicsContext saveGraphicsState];
        NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
        NSAffineTransform *t=[NSAffineTransform transform];[t scaleBy:n/1024.];[t concat];
        NSBezierPath *b=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(100,100,824,824) xRadius:194 yRadius:194];
        [[[NSGradient alloc]initWithStartingColor:color(0x273e5a) endingColor:color(0x071523)] drawInBezierPath:b angle:-70];
        if(argc>2 && !strcmp(argv[2],"flow")){
            for(int k=0;k<2;k++){
                CGFloat x=k?654:370,d=k?-1:1;
                NSBezierPath *a=[NSBezierPath bezierPath];a.lineWidth=77;
                a.lineJoinStyle=NSLineJoinStyleRound;a.lineCapStyle=NSLineCapStyleRound;
                [a moveToPoint:NSMakePoint(x,512-d*218)];[a lineToPoint:NSMakePoint(x,512+d*222)];
                [a moveToPoint:NSMakePoint(x-118,512+d*105)];[a lineToPoint:NSMakePoint(x,512+d*226)];
                [a lineToPoint:NSMakePoint(x+118,512+d*105)];
                [color(k?0x5ff2ce:0x5bc4ff) setStroke];[a stroke];
            }
        }else for(int k=0;k<2;k++){
            NSBezierPath *a=[NSBezierPath bezierPath];a.lineWidth=84;a.lineCapStyle=NSLineCapStyleRound;
            [a appendBezierPathWithArcWithCenter:NSMakePoint(512,510) radius:k?147:274 startAngle:-135 endAngle:k?55:-10 clockwise:YES];
            [color(k?0x5ff2ce:0x5bc4ff) setStroke];[a stroke];
        }
        [NSGraphicsContext restoreGraphicsState];
        NSString *name=[NSString stringWithFormat:@"icon_%dx%d%@.png",s,s,d==2?@"@2x":@""];
        if(![[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[dir stringByAppendingPathComponent:name] atomically:YES])return 1;
    }
}return 0;}
