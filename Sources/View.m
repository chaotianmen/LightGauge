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
            if (!(i?down:up)) continue;
            CGFloat y=up && down ? (i?5.5:16.5) : 11, d=i?-1:1;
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
static void centered(NSString *text, CGFloat y, NSColor *color) {
    NSFont *font=medium(11.5);
    while (font.pointSize>10 && [text sizeWithAttributes:@{NSFontAttributeName:font}].width>132)
        font=medium(font.pointSize-.5);
    NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];
    style.alignment=NSTextAlignmentCenter;
    style.lineBreakMode=NSLineBreakByTruncatingMiddle;
    NSDictionary *a=@{NSFontAttributeName:font,NSForegroundColorAttributeName:color,NSParagraphStyleAttributeName:style};
    CGFloat h=ceil([text sizeWithAttributes:a].height);
    [text drawInRect:NSMakeRect(16,round(y-h/2),132,h+1) withAttributes:a];
}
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
    Fields _fields;
    NSString *_heat,*_model;
    BOOL _chinese;
    NSInteger _severity;
    CGFloat _cx[2],_cy,_radius;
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
- (int)rows {
    return !!(_fields&(UsedRAM|Pressure)) + !!(_fields&Runtime) + !!_heat.length + !!_model.length;
}
- (void)showCPU:(int)cpu gpu:(int)gpu memory:(Memory)m charge:(Charge)charge
         fields:(Fields)fields model:(NSString *)model heat:(NSString *)heat severity:(NSInteger)severity
        animate:(BOOL)animate {
    int used=(int)lround(m.used), total=(int)lround(m.total);
    if (!(fields&ModelStatus)) model=nil;
    if (!(fields&Thermal)) heat=nil;
    if (_chinese==usesChinese() && (model==_model || [model isEqual:_model]) && fields==_fields && charge.battery==_charge.battery && charge.minutes==_charge.minutes &&
        charge.percent==_charge.percent && cpu==_cpu && gpu==_gpu && used==_used &&
        total==_total && _pressure==m.pressure && _severity==severity &&
        (heat==_heat || [heat isEqual:_heat])) return;
    _chinese=usesChinese();
    _model=[model copy];_fields=fields; _heat=[heat copy]; _severity=severity;
    _used=used; _total=total; _pressure=m.pressure; _charge=charge;
    int rows=self.rows;
    BOOL pair=(fields&(LoadCPU|LoadGPU))==(LoadCPU|LoadGPU);
    CGFloat radius=rows>=4 ? 23 : rows>=2 ? 27 : rows==1 ? 28 : pair ? 30 : 49;
    BOOL simple=rows==1 && !(fields&UsedRAM);
    if (simple && !pair) radius=38;
    CGFloat cy=simple ? 104 : rows>=4 ? 126 : rows>=3 ? 121 : rows ? 118 : 82;
    [CATransaction begin];[CATransaction setDisableActions:YES];
    for (int i=0;i<2;i++) {
        CAShapeLayer *ring=_rings[i];
        ring.hidden=!(fields&(i?LoadGPU:LoadCPU));
        if (ring.hidden) { [ring removeAllAnimations];continue; }
        CGFloat x=pair ? 46+i*72 : 82;
        BOOL moved=radius!=_radius || cy!=_cy || x!=_cx[i] || !ring.path;
        if (moved) {
            CGMutablePathRef path=CGPathCreateMutable();
            CGPathAddArc(path,NULL,x,cy,radius,M_PI_2,-M_PI*1.5,true);
            ring.path=path;CGPathRelease(path);
            ring.lineWidth=radius>35 ? 6 : 4.5;
            _cx[i]=x;
        }
        int old=i?_gpu:_cpu, next=i?gpu:cpu;
        if (!moved && next==old) continue;
        ring.strokeEnd=MAX(next,0)*.01;
        if (!moved && animate && old>=0 && next>=0 && abs(next-old)>=5 &&
            !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion) {
            CABasicAnimation *change=[CABasicAnimation animationWithKeyPath:@"strokeEnd"];
            change.fromValue=@(old*.01);change.toValue=@(next*.01);change.duration=.18;
            change.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
            [ring addAnimation:change forKey:@"level"];
        } else [ring removeAnimationForKey:@"level"];
    }
    [CATransaction commit];
    _cpu=cpu;_gpu=gpu;_cy=cy;_radius=radius;
    NSMutableArray *a=[NSMutableArray array];
    if (fields&LoadCPU) [a addObject:[@"CPU " stringByAppendingString:pct(cpu)]];
    if (fields&LoadGPU) [a addObject:[@"GPU " stringByAppendingString:pct(gpu)]];
    if (fields&UsedRAM) [a addObject:used<0 ? L(@"内存暂无数据",@"Memory unavailable") :
        [NSString stringWithFormat:L(@"内存约 %d GiB，共 %d GiB",@"Memory about %d GiB of %d GiB"),used,total]];
    if (fields&Pressure) [a addObject:[L(@"内存压力 ",@"Pressure ") stringByAppendingString:pressureLabel(m.pressure)]];
    if (heat.length) [a addObject:heat];
    if (model.length) [a addObject:model];
    if (fields&Runtime) [a addObject:charge.battery ?
        [L(@"预计续航 ",@"Estimated battery time ") stringByAppendingString:durationText(charge.minutes)] : L(@"外接电源",@"Plugged in")];
    self.accessibilityLabel=[a componentsJoinedByString:L(@"，",@", ")];
    self.needsDisplay=YES;
}
- (void)drawRect:(NSRect)dirty {
    BOOL solid=NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency;
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 260000
    if (@available(macOS 26.0,*)) {} else solid=YES;
#else
    solid=YES;
#endif
    if (solid) [rgb(0x262729,1) setFill];
    else [rgb(0,NSWorkspace.sharedWorkspace.accessibilityDisplayShouldIncreaseContrast?.48:.12) setFill];
    NSRectFill(self.bounds);
    BOOL rings=(_fields&(LoadCPU|LoadGPU))!=0;
    int rows=self.rows;
    for (int i=0;i<2;i++) {
        if (!(_fields&(i?LoadGPU:LoadCPU))) continue;
        int value=i?_gpu:_cpu; CGFloat x=_cx[i];
        NSBezierPath *base=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x-_radius,_cy-_radius,_radius*2,_radius*2)];
        base.lineWidth=_rings[i].lineWidth;[[accent(i) colorWithAlphaComponent:.21] setStroke];[base stroke];
        CGFloat k=_radius>35 ? 1.5 : _radius<25 ? .86 : 1;
        label(i?@"GPU":@"CPU",NSMakePoint(x,_cy+9*k),[NSFont systemFontOfSize:10*k weight:NSFontWeightSemibold],ink(.79),.5);
        label(pct(value),NSMakePoint(x,_cy-7*k),digits((value==100?14:17)*k),ink(1),.5);
    }
    if (!rings && !rows) {
        label(L(@"暂无读数",@"No readings"),NSMakePoint(82,82),medium(13),ink(.75),.5);
        return;
    }
    BOOL used=_fields&UsedRAM, pressure=_fields&Pressure;
    BOOL expanded=used && (rows==1 || (!rings && rows<=3));
    CGFloat step=rings ? (rows>=4 ? 21 : rows>=3 ? 24 : 40) : 31;
    CGFloat y=rings ? (rows==1 && !expanded ? 35 : rows>=4 ? 83 : rows==3 ? 72 : 69)
                    : 82+(rows-1)*step/2+(expanded?19:0);
    if (used || pressure) {
        NSColor *state=pressure ? signalColor(_pressure) : ink(.9);
        if (!expanded && _pressure==1) state=rgb(0x9bffc0,1);
        if (pressure) {
            CGFloat statusWidth=[pressureLabel(_pressure) sizeWithAttributes:@{NSFontAttributeName:medium(11)}].width;
            CGFloat x=(expanded || !used) ? 135-statusWidth : 17;
            [state setFill];[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x,y-3,6,6)] fill];
            if (expanded || !used) label(pressureLabel(_pressure),NSMakePoint(147,y),medium(11),ink(.9),1);
        }
        NSString *title=!used?L(@"内存压力",@"Pressure"):L(@"内存",@"Memory");
        if (!expanded && used && !usesChinese()) title=@"RAM";
        label(title,NSMakePoint(pressure && !expanded && used?29:17,y),medium(11.5),ink(.9),0);
        if (used) {
            NSString *n=_used<0?@"—":[NSString stringWithFormat:@"%d",_used];
            NSString *suffix=[NSString stringWithFormat:@" / %d GiB",_total];
            NSFont *big=digits(expanded?20:13), *sm=medium(expanded?12:10);
            CGFloat width=[suffix sizeWithAttributes:@{NSFontAttributeName:sm}].width;
            CGFloat nx=[n sizeWithAttributes:@{NSFontAttributeName:big}].width;
            CGFloat x=expanded?17:147-width-nx;
            CGFloat ny=y-(expanded?24:0);
            label(n,NSMakePoint(x,ny),big,ink(1),0);
            label(suffix,NSMakePoint(x+nx,ny-(expanded?2:.5)),sm,ink(.75),0);
            if (expanded || rows==2) {
                CGFloat bottom=y-(expanded?47:21);
                [ink(.22) setFill];[[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(17,bottom,130,6) xRadius:3 yRadius:3] fill];
                if (_used>0 && _total>0) {
                    [(pressure && _pressure>1 ? state : ink(.92)) setFill];
                    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(17,bottom,MAX(6.,130.*_used/_total),6) xRadius:3 yRadius:3] fill];
                }
            }
            if (expanded) y-=38;
        }
        y-=step;
    }
    if (_heat.length) {
        NSColor *c=_severity>=3 ? rgb(0xff8279,1) : _severity>=2 ? rgb(0xffd076,1) : ink(.91);
        centered(_heat,y,c);
        y-=step;
    }
    if (_model.length) {
        centered(_model,y,ink(.93));
        y-=step;
    }
    if (_fields&Runtime) {
        if (!_charge.battery) {
            label(L(@"外接电源",@"Plugged in"),NSMakePoint(82,y),medium(12),ink(.85),.5);
            return;
        }
        NSString *duration=durationText(_charge.minutes);
        NSFont *font=digits(rows>=3?12:14);
        CGFloat width=[duration sizeWithAttributes:@{NSFontAttributeName:font}].width;
        CGFloat x=round(82-(width+30)/2);
        NSBezierPath *shell=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x+.5,y-4.75,19.5,9.5) xRadius:2.5 yRadius:2.5];
        shell.lineWidth=1;[ink(.7) setStroke];[shell stroke];
        [ink(.75) setFill];[[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x+21.5,y-1.75,1.5,3.5) xRadius:.75 yRadius:.75] fill];
        if (_charge.percent>0) {
            [(_charge.percent<=10?rgb(0xff7972,1):ink(.96)) setFill];
            CGFloat w=MAX(1.,MIN(16.5,16.5*_charge.percent/100.));
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x+2,y-3.25,w,6.5) xRadius:MIN(1.2,w/2) yRadius:1.5] fill];
        }
        label(duration,NSMakePoint(x+30,y),font,ink(1),0);
    }
}
@end

#endif
