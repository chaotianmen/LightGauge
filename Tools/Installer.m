#import <AppKit/AppKit.h>

// This background is rendered once when creating the disk image.
// Finder supplies the real draggable icons and localized file names.
static NSColor *color(unsigned hex,CGFloat a) {
    return [NSColor colorWithSRGBRed:(hex>>16)/255. green:(hex>>8&255)/255. blue:(hex&255)/255. alpha:a];
}
static void centered(NSString *s,CGFloat x,CGFloat y,CGFloat size,CGFloat weight,NSColor *ink) {
    NSDictionary *attributes=@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],NSForegroundColorAttributeName:ink};
    NSSize extent=[s sizeWithAttributes:attributes];
    if (extent.width>2*x-52) {fprintf(stderr,"Installer text overflow\n");exit(1);}
    [s drawAtPoint:NSMakePoint(round(x-extent.width*.5),round(y-extent.height*.5)) withAttributes:attributes];
}
static void line(CGFloat x1,CGFloat y1,CGFloat x2,CGFloat y2,CGFloat width,NSColor *ink) {
    NSBezierPath *p=[NSBezierPath bezierPath];p.lineWidth=width;p.lineCapStyle=NSLineCapStyleRound;
    [p moveToPoint:NSMakePoint(x1,y1)];[p lineToPoint:NSMakePoint(x2,y2)];[ink setStroke];[p stroke];
}
static NSBitmapImageRep *background(int scale, BOOL pair) {
    int w=pair?752:640,h=428;
    NSBitmapImageRep *rep=[[NSBitmapImageRep alloc]initWithBitmapDataPlanes:NULL pixelsWide:w*scale pixelsHigh:h*scale bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
    NSAffineTransform *t=[NSAffineTransform transform];[t scaleBy:scale];[t concat];
    // A deterministic sRGB ramp keeps the 1x and 2x artwork compact.
    for(int row=0;row<h*scale;row++) {
        unsigned char *pixel=rep.bitmapData+row*rep.bytesPerRow;
        double y=(double)row/(h*scale);
        for(int col=0;col<w*scale;col++,pixel+=4) {
            double x=(double)col/(w*scale);
            double glow=x*x*(1-y);
            pixel[0]=lround(246-26*x-12*glow);
            pixel[1]=lround(248-10*x+6*glow);
            pixel[2]=lround(252-x-6*glow);
            pixel[3]=255;
        }
    }
    NSColor *dark=color(0x172b3f,1),*ink=color(0x40576d,1),*arrow=color(0x2876bd,1);
    centered(pair?@"将所需应用拖到「应用程序」，再从那里打开":@"拖到「应用程序」，再从那里打开",w/2,h-43,21,NSFontWeightSemibold,dark);
    centered(pair?@"Drag either or both apps to Applications, then open them there.":@"Drag the app to Applications, then open it from there.",w/2,h-72,14,NSFontWeightRegular,ink);
    CGFloat x=pair?467:320,y=h-163;
    line(x-29,y,x+27,y,4,arrow);
    line(x+10,y-17,x+27,y,4,arrow);line(x+10,y+17,x+27,y,4,arrow);
    if(pair) {line(183,y,197,y,2.5,ink);line(190,y-7,190,y+7,2.5,ink);}
    NSBezierPath *card=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(22,h-381,w-44,122) xRadius:17 yRadius:17];
    [color(0xffffff,.76) setFill]; [card fill];
    centered(@"本版未经 Apple 公证。若提示无法验证，请先核实来源及文件完整性。",w/2,h-283,13,NSFontWeightRegular,ink);
    centered(@"确认可信后，可在「系统设置 → 隐私与安全」中选择「仍要打开」。",w/2,h-305,13,NSFontWeightMedium,dark);
    centered(@"Not notarized. If verification fails, check the source and file integrity first.",w/2,h-337,12.5,NSFontWeightRegular,ink);
    centered(@"If trusted, go to System Settings → Privacy & Security → Open Anyway.",w/2,h-357,12.5,NSFontWeightMedium,dark);
    [NSGraphicsContext restoreGraphicsState];
    rep.size=NSMakeSize(w,h);
    return rep;
}
int main(int argc,char **argv) { @autoreleasepool {
    if(argc!=3)return 2;
    BOOL pair=!strcmp(argv[1],"Pair");
    NSArray *reps=@[background(1,pair),background(2,pair)];
    NSData *bytes=[NSBitmapImageRep TIFFRepresentationOfImageRepsInArray:reps usingCompression:NSTIFFCompressionLZW factor:1.0];
    return [bytes writeToFile:[NSString stringWithUTF8String:argv[2]] atomically:YES]?0:1;
} }
