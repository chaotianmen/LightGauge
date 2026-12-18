#import "View.h"
#import <QuartzCore/QuartzCore.h>

#if !NETWORK_ONLY
static NSColor *rgb(int hex,CGFloat alpha){
    return [NSColor colorWithSRGBRed:(hex>>16)/255. green:((hex>>8)&255)/255. blue:(hex&255)/255. alpha:alpha];
}
#endif
static void label(NSString *s, NSPoint pt,NSFont *font,NSColor *color,CGFloat ax){
    NSDictionary *opts=@{NSFontAttributeName:font,NSForegroundColorAttributeName:color};
    NSSize size=[s sizeWithAttributes:opts];
    [s drawAtPoint:NSMakePoint(pt.x-ax*size.width,pt.y-size.height/2) withAttributes:opts];
}
#if NETWORK_ONLY
NSImage *menuImage(NSString *up, NSString *down){
    NSImage *image=[NSImage imageWithSize:NSMakeSize(44,22) flipped:NO drawingHandler:^BOOL(NSRect r){
        NSFont *font=[NSFont monospacedDigitSystemFontOfSize:10 weight:NSFontWeightSemibold];
        for(int i=0;i<2;i++){
            CGFloat y=i?5.5:16.5, d=i?-1:1;
            NSBezierPath *arrow=[NSBezierPath bezierPath];
            arrow.lineWidth=1.25;arrow.lineCapStyle=NSLineCapStyleRound;arrow.lineJoinStyle=NSLineJoinStyleRound;
            [arrow moveToPoint:NSMakePoint(5,y-3.25*d)];
            [arrow lineToPoint:NSMakePoint(5,y+3.25*d)];
            [arrow moveToPoint:NSMakePoint(2.25,y+.6*d)];
            [arrow lineToPoint:NSMakePoint(5,y+3.35*d)];
            [arrow lineToPoint:NSMakePoint(7.75,y+.6*d)];
            [NSColor.blackColor setStroke]; [arrow stroke];
            label(i?down:up,NSMakePoint(43,y),font,NSColor.blackColor,1);
        }
        return YES;
    }];
    image.template=YES;
    return image;
}

#endif
#if !NETWORK_ONLY
static NSString *pct(int x){return x<0?@"—":[NSString stringWithFormat:@"%d%%",x];}
static NSFont *digits(CGFloat size){return [NSFont monospacedDigitSystemFontOfSize:size weight:NSFontWeightMedium];}
static NSFont *medium(CGFloat size){return [NSFont systemFontOfSize:size weight:NSFontWeightMedium];}
static NSColor *ink(CGFloat alpha){return rgb(0xffffff,alpha);}
static NSColor *accent(int i){return ink(.96);}
static NSColor *signalColor(int pressure){
    switch(pressure){
        case 1:return ink(.90);
        case 2:return rgb(0xffcf45,1);
        case 4:return rgb(0xff716b,1);
        default:return ink(.6);
    }
}
// A static, asymmetric edge glint; no display link, wallpaper image or blur pass.
static void glassRim(CALayer *host) {
    CAGradientLayer *glint=[CAGradientLayer layer];
    glint.frame=host.bounds;
    glint.startPoint=CGPointMake(.42,1);
    glint.endPoint=CGPointMake(.58,0);
    glint.colors=@[(id)ink(.44).CGColor,(id)ink(.045).CGColor,(id)ink(.015).CGColor,(id)ink(.48).CGColor];
    glint.locations=@[@0,@.16,@.84,@1];
    CALayer *mask=[CALayer layer];
    mask.frame=CGRectInset(host.bounds,.45,.45);
    mask.cornerCurve=kCACornerCurveContinuous;
    mask.cornerRadius=27.55;
    mask.borderWidth=.8;
    mask.borderColor=ink(1).CGColor;
    glint.mask=mask;
    [host addSublayer:glint];
}
@implementation GaugeView {
    int _cpu,_gpu,_used,_total,_pressure;
    Charge _charge;
    CAShapeLayer *_rings[2];
}
- (instancetype)initWithFrame:(NSRect)frame{
    if((self=[super initWithFrame:frame])){
        _cpu=_gpu=_used=-1;
        self.wantsLayer=YES;
        self.layer.cornerRadius=28;
        self.layer.cornerCurve=kCACornerCurveContinuous;
        self.layer.masksToBounds=YES;
        glassRim(self.layer);
        for(int i=0;i<2;i++){
            CAShapeLayer *ring=[CAShapeLayer layer];
            ring.frame=self.bounds;
            ring.contentsScale=2;
            ring.lineWidth=4.5;
            ring.lineCap=kCALineCapRound;
            ring.fillColor=nil;
            ring.strokeColor=accent(i).CGColor;
            ring.strokeEnd=0;
            CGMutablePathRef path=CGPathCreateMutable();
            CGPathAddArc(path,NULL,46+i*72,118,27,M_PI_2,-M_PI*1.5,true);
            ring.path=path;
            CGPathRelease(path);
            [self.layer addSublayer:ring];
            _rings[i]=ring;
        }
        [self setAccessibilityElement:YES];
        [self setAccessibilityRole:NSAccessibilityGroupRole];
    }
    return self;
}
- (BOOL)acceptsFirstMouse:(NSEvent *)event{return YES;}
- (void)mouseDown:(NSEvent *)event{[self.window performWindowDragWithEvent:event];}
- (void)viewDidChangeEffectiveAppearance{[super viewDidChangeEffectiveAppearance];self.needsDisplay=YES;}
- (void)showCPU:(int)cpu gpu:(int)gpu memory:(Memory)m charge:(Charge)charge animate:(BOOL)animate{
    int used=(int)lround(m.used),total=(int)lround(m.total);
    if(charge.battery==_charge.battery && charge.minutes==_charge.minutes && charge.percent==_charge.percent && cpu==_cpu && gpu==_gpu && used==_used && total==_total && _pressure==m.pressure)return;
    [CATransaction begin];[CATransaction setDisableActions:YES];
    for(int i=0;i<2;i++){
        int old=i?_gpu:_cpu,next=i?gpu:cpu;
        if(next==old)continue;
        CAShapeLayer *ring=_rings[i];
        ring.strokeEnd=MAX(next,0)*.01;
        if(animate && old>=0 && next>=0 && abs(next-old)>=5 && !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion){
            CABasicAnimation *change=[CABasicAnimation animationWithKeyPath:@"strokeEnd"];
            change.fromValue=@(old*.01);change.toValue=@(next*.01);
            change.duration=.18;
            change.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
            [ring addAnimation:change forKey:@"level"];
        }else [ring removeAnimationForKey:@"level"];
    }
    [CATransaction commit];
    _cpu=cpu;_gpu=gpu;_used=used;_total=total;_pressure=m.pressure;_charge=charge;
    NSString *mem=used<0?@"暂无数据":[NSString stringWithFormat:@"约 %d GiB，共 %d GiB",used,total];
    self.accessibilityLabel=[NSString stringWithFormat:@"CPU %@，GPU %@，统一内存 %@，压力%@。",pct(cpu),pct(gpu),mem,pressureLabel(m.pressure)];
    if(charge.battery){
        NSString *remaining=charge.minutes>0?[NSString stringWithFormat:@"系统预计剩余 %d 小时 %d 分钟",charge.minutes/60,charge.minutes%60]:@"系统正在估算剩余时间";
        self.accessibilityLabel=[self.accessibilityLabel stringByAppendingFormat:@"，%@",remaining];
    }
    self.needsDisplay=YES;
}
- (void)drawRect:(NSRect)dirty{
    BOOL solid=NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency;
    if(@available(macOS 26.0,*)){}else solid=YES;
    if(solid){[rgb(0x262729,1) setFill];NSRectFill(self.bounds);}
    else { [rgb(0x000000,NSWorkspace.sharedWorkspace.accessibilityDisplayShouldIncreaseContrast?.48:.12) setFill];NSRectFill(self.bounds); }
    for(int i=0;i<2;i++){
        int value=i?_gpu:_cpu;
        CGFloat x=46+72*i;
        NSBezierPath *base=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x-27,91,54,54)];
        base.lineWidth=4.5;
        [[accent(i) colorWithAlphaComponent:.21] setStroke];[base stroke];
        label(i?@"GPU":@"CPU",NSMakePoint(x,127),[NSFont systemFontOfSize:10 weight:NSFontWeightSemibold],ink(.79),.5);
        label(pct(value),NSMakePoint(x,111),digits(value==100?14:17),ink(1),.5);
    }
    BOOL extra=_charge.battery;
    NSColor *state=signalColor(_pressure);
    if(extra && _pressure==1)state=rgb(0x9bffc0,1);
    if(!extra){
        label(@"内存",NSMakePoint(17,69),medium(11.5),ink(.86),0);
        [state setFill];[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(112,66,6,6)] fill];
        label(pressureLabel(_pressure),NSMakePoint(147,69),medium(11),ink(.86),1);
    }else{
        [state setFill];[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(17,65,7,7)] fill];
        label(@"内存",NSMakePoint(29,69),medium(11.5),ink(.9),0);
    }
    NSString *used=_used>=0?[NSString stringWithFormat:@"%d",_used]:@"—";
    NSString *suffix=[NSString stringWithFormat:@" / %d GiB",_total];
    CGFloat y=extra?69:45;
    NSFont *num=digits(extra?13:20),*small=medium(extra?10.5:12);
    CGFloat width=[suffix sizeWithAttributes:@{NSFontAttributeName:small}].width;
    CGFloat origin=extra?147-width-[used sizeWithAttributes:@{NSFontAttributeName:num}].width:17;
    label(used,NSMakePoint(origin,y),num,ink(1),0);
    label(suffix,NSMakePoint(origin+[used sizeWithAttributes:@{NSFontAttributeName:num}].width,y-(extra?.5:2)),small,ink(.75),0);
    CGFloat bottom=extra?47:20;
    [ink(.22) setFill];[[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(17,bottom,130,6) xRadius:3 yRadius:3] fill];
    if(_used>0 && _total>0){
        [(_pressure>1?state:ink(.92)) setFill];
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(17,bottom,MAX(6,130.*_used/_total),6) xRadius:3 yRadius:3] fill];
    }
    if(_charge.battery){
        CGFloat y=25;
        NSString *duration=durationText(_charge.minutes);
        NSFont *font=digits(14);
        CGFloat width=[duration sizeWithAttributes:@{NSFontAttributeName:font}].width;
        CGFloat x=round(82-(width+30)/2);
        NSBezierPath *shell=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x+.5,y-4.75,19.5,9.5) xRadius:2.5 yRadius:2.5];
        shell.lineWidth=1;[ink(.7) setStroke];[shell stroke];
        [ink(.75) setFill];
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x+21.5,y-1.75,1.5,3.5) xRadius:.75 yRadius:.75]fill];
        if(_charge.percent>0){
            [(_charge.percent<=10?rgb(0xff7972,1):ink(.96)) setFill];
            CGFloat w=MAX(1.,MIN(16.5,16.5*_charge.percent/100.));
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x+2,y-3.25,w,6.5) xRadius:MIN(1.2,w/2) yRadius:1.2]fill];
        }
        label(duration,NSMakePoint(x+30,y),font,ink(1),0);
    }
}
@end

#endif
