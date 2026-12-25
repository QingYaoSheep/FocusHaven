import SwiftUI

/// Original scene illustrations rendered on-device; no remote images or music.
struct ExtendedSceneRenderer: View {
    let scene: AmbientScene
    var animate = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @AppStorage("appearance.economyRendering") private var economy = false
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        ZStack {
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { ctx, size in
                switch scene {
                case .window: windowRoom(ctx, size)
                case .creek: creekBank(ctx, size)
                case .fireplace: hearth(ctx, size)
                default: break
                }
            }
            TimelineView(.animation(minimumInterval: (lowPower || economy) ? 1.0/15 : 1.0/30,
                                    paused: reduceMotion || !animate || phase != .active)) { timeline in
                let time = reduceMotion || !animate ? 0 : timeline.date.timeIntervalSinceReferenceDate
                Canvas { ctx, size in
                    switch scene {
                    case .window: windowDrops(ctx, size, t: time)
                    case .creek: creekWater(ctx, size, t: time)
                    case .fireplace: flames(ctx, size, t: time)
                    default: break
                    }
                }
            }
            // Leave crisp contrast for the glass controls and reading.
            LinearGradient(colors: [.black.opacity(0.06), .black.opacity(0.20), .black.opacity(0.55)],
                           startPoint: .top, endPoint: .bottom)
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    private var colors: [Color] {
        switch scene {
        case .window: [Color(red: 0.16, green: 0.25, blue: 0.34), Color(red: 0.055, green: 0.10, blue: 0.17), .black]
        case .creek: [Color(red: 0.14, green: 0.30, blue: 0.25), Color(red: 0.05, green: 0.15, blue: 0.13), .black]
        default: [Color(red: 0.22, green: 0.13, blue: 0.08), Color(red: 0.13, green: 0.075, blue: 0.06), Color(red: 0.045, green: 0.027, blue: 0.03)]
        }
    }

    private func rand(_ i: Int) -> CGFloat {
        let v = sin(Double(i)*12.9898+78.233)*43758.5453
        return CGFloat(v-floor(v))
    }
    private func shade(_ ctx: GraphicsContext, _ rect: CGRect, _ colors: [Color]) {
        ctx.fill(Path(rect), with: .linearGradient(Gradient(colors: colors),
            startPoint: CGPoint(x:rect.midX,y:rect.minY), endPoint: CGPoint(x:rect.midX,y:rect.maxY)))
    }
    private func glow(_ ctx: GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        let rect = CGRect(x:center.x-radius,y:center.y-radius,width:radius*2,height:radius*2)
        ctx.fill(Path(ellipseIn:rect), with:.radialGradient(Gradient(colors:[color,.clear]),
            center:center,startRadius:0,endRadius:radius))
    }

    private func windowRoom(_ ctx: GraphicsContext, _ size: CGSize) {
        let w=size.width, h=size.height
        glow(ctx,center:CGPoint(x:w*0.65,y:h*0.35),radius:max(w,h)*0.45,color:.blue.opacity(0.19))
        for i in -1..<15 {
            let x = CGFloat(i)*w/12
            let bh = h*(0.18+rand(i+18)*0.34)
            let box=CGRect(x:x,y:h*0.71-bh,width:w/10,height:bh)
            shade(ctx,box,[.black.opacity(0.38),.black.opacity(0.72)])
            for j in 0..<7 {
                if rand(i*90+j)>0.68 {
                    let p=CGPoint(x:x+w*0.035,y:box.minY+CGFloat(j+1)*bh/9)
                    glow(ctx,center:p,radius:8+rand(i*40+j)*10,color:.orange.opacity(0.21))
                }
            }
        }
        let frame=Color(red:0.055,green:0.06,blue:0.065)
        for x in [CGFloat(0),w*0.47,w-11] { ctx.fill(Path(CGRect(x:x,y:0,width:11,height:h)),with:.color(frame)) }
        ctx.fill(Path(CGRect(x:0,y:h*0.78,width:w,height:16)),with:.color(frame))
        shade(ctx,CGRect(x:0,y:h*0.80,width:w,height:h*0.20),[Color(red:0.17,green:0.12,blue:0.1),.black])
    }
    private func windowDrops(_ ctx: GraphicsContext, _ size: CGSize, t: Double) {
        let w=size.width, h=size.height
        for i in 0..<((lowPower || economy) ? 56 : 104) {
            let speed = Double(0.04+rand(i*7)*0.14)
            let y = CGFloat((Double(rand(i*13))+t*speed).truncatingRemainder(dividingBy:1))*h*0.78
            let x=rand(i*27+2)*w
            if abs(x-w*0.47)<12 { continue }
            let len=4+rand(i*11)*30
            var line=Path()
            line.move(to:CGPoint(x:x,y:y))
            line.addQuadCurve(to:CGPoint(x:x-1.5,y:y+len),control:CGPoint(x:x+2,y:y+len*0.65))
            ctx.stroke(line,with:.color(.white.opacity(0.07+Double(rand(i*19))*0.20)),style:StrokeStyle(lineWidth:0.6+rand(i)*1.1,lineCap:.round))
            let r=1+rand(i*31)*2.1
            ctx.fill(Path(ellipseIn:CGRect(x:x-r/2,y:y+len,width:r,height:r*1.3)),with:.color(scene.accent.opacity(0.15)))
        }
    }

    private func creekBank(_ ctx: GraphicsContext, _ size: CGSize) {
        let w=size.width,h=size.height
        glow(ctx,center:CGPoint(x:w*0.53,y:h*0.20),radius:max(w,h)*0.55,color:scene.accent.opacity(0.19))
        for depth in 0..<3 {
            for i in -1..<16 {
                let x=(CGFloat(i)+rand(i*17+depth*113))*w/13
                let trunk=4+CGFloat(depth)*5
                let top=h*(0.03+rand(i*7+depth)*0.19)
                ctx.fill(Path(CGRect(x:x,y:top,width:trunk,height:h*(0.60+CGFloat(depth)*0.13))),with:.color(.black.opacity(0.11+Double(depth)*0.19)))
                let foliage=CGRect(x:x-w*0.08,y:top-h*0.12,width:w*(0.18+CGFloat(depth)*0.025),height:h*0.24)
                ctx.fill(Path(ellipseIn:foliage),with:.color(Color(red:0.09,green:0.22,blue:0.13).opacity(0.56)))
            }
        }
        var stream=Path()
        stream.move(to:CGPoint(x:w*0.48,y:h*0.44))
        stream.addCurve(to:CGPoint(x:w*0.04,y:h),control1:CGPoint(x:w*0.17,y:h*0.60),control2:CGPoint(x:w*0.80,y:h*0.69))
        stream.addLine(to:CGPoint(x:w*0.92,y:h))
        stream.addCurve(to:CGPoint(x:w*0.52,y:h*0.44),control1:CGPoint(x:w*0.83,y:h*0.62),control2:CGPoint(x:w*0.66,y:h*0.51))
        stream.closeSubpath()
        ctx.fill(stream,with:.linearGradient(Gradient(colors:[Color(red:0.25,green:0.43,blue:0.39),Color(red:0.05,green:0.19,blue:0.19)]),startPoint:CGPoint(x:w*0.5,y:h*0.44),endPoint:CGPoint(x:w*0.5,y:h)))
        for i in 0..<55 {
            let y=h*(0.52+rand(i*31)*0.48), x=(i%2==0 ? rand(i*17)*w*0.29 : w*(0.72+rand(i*17)*0.28))
            let sz=6+rand(i*23)*w*0.09
            let rock=CGRect(x:x,y:y,width:sz,height:sz*0.48)
            ctx.fill(Path(ellipseIn:rock),with:.color(Color(red:0.065,green:0.12,blue:0.095)))
            ctx.fill(Path(ellipseIn:rock.insetBy(dx:sz*0.19,dy:sz*0.15)),with:.color(.green.opacity(0.09)))
        }
    }
    private func creekWater(_ ctx: GraphicsContext, _ size: CGSize, t: Double) {
        let w=size.width,h=size.height
        for i in 0..<34 {
            let progress=CGFloat((Double(rand(i*19))+t*(0.06+Double(rand(i))*0.06)).truncatingRemainder(dividingBy:1))
            let y=h*(0.46+progress*0.54)
            let fraction=0.03+progress*0.31
            let center=w*(0.49+sin(progress*4.8)*0.10)
            let x=center+(rand(i*11)-0.5)*w*fraction
            let width=w*(0.01+progress*0.075)*rand(i*3+7)
            var path=Path();path.move(to:CGPoint(x:x-width/2,y:y))
            path.addQuadCurve(to:CGPoint(x:x+width/2,y:y+1),control:CGPoint(x:x,y:y-2))
            ctx.stroke(path,with:.color(scene.accent.opacity(0.06+Double(progress)*0.16)),style:StrokeStyle(lineWidth:1,lineCap:.round))
        }
    }

    private func hearth(_ ctx: GraphicsContext, _ size: CGSize) {
        let w=size.width,h=size.height
        let width=min(w*0.78,h*0.80), x=(w-width)/2
        let y=h*0.46, height=h*0.42
        glow(ctx,center:CGPoint(x:w*0.50,y:h*0.69),radius:max(w,h)*0.49,color:.orange.opacity(0.24))
        ctx.fill(Path(roundedRect:CGRect(x:x-10,y:y-12,width:width+20,height:height+22),cornerRadius:17),with:.color(Color(red:0.19,green:0.12,blue:0.09)))
        ctx.fill(Path(roundedRect:CGRect(x:x,y:y,width:width,height:height),cornerRadius:12),with:.color(.black.opacity(0.85)))
        for row in 0..<7 {
            for col in 0..<8 {
                let bx=x+CGFloat(col)*width/8-(row%2==0 ? 0:width/16)
                let by=y-8+CGFloat(row)*height/7
                if col==0 || col==7 || row==0 {
                    ctx.stroke(Path(roundedRect:CGRect(x:bx,y:by,width:width/8-2,height:height/7-2),cornerRadius:4),with:.color(.orange.opacity(0.09)),lineWidth:1)
                }
            }
        }
        for i in 0..<3 {
            let rect=CGRect(x:w*0.5-width*0.32+CGFloat(i)*width*0.11,y:y+height*(0.86+CGFloat(i%2)*0.04),width:width*0.52,height:height*0.08)
            ctx.fill(Path(roundedRect:rect,cornerRadius:7),with:.color(Color(red:0.27,green:0.13,blue:0.07)))
        }
    }
    private func flames(_ ctx: GraphicsContext, _ size: CGSize, t: Double) {
        let w=size.width,h=size.height
        let width=min(w*0.78,h*0.80), base=h*0.82
        glow(ctx,center:CGPoint(x:w*0.50,y:base-h*0.07),radius:width*0.55,color:.orange.opacity(0.18+0.035*sin(t*2)))
        for i in 0..<10 {
            let u=rand(i*17+4)
            let wiggle=CGFloat(sin(t*(1.4+Double(u)*1.6)+Double(i)*1.7))
            let x=w*0.50+(u-0.5)*width*0.55
            let flameH=h*(0.045+u*0.12+wiggle*0.025)
            let half=width*(0.034+rand(i*37)*0.056)
            var path=Path()
            path.move(to:CGPoint(x:x-half,y:base))
            path.addQuadCurve(to:CGPoint(x:x+wiggle*half*0.7,y:base-flameH),control:CGPoint(x:x-half*1.3,y:base-flameH*0.45))
            path.addQuadCurve(to:CGPoint(x:x+half,y:base),control:CGPoint(x:x+half*1.45,y:base-flameH*0.30))
            path.closeSubpath()
            ctx.fill(path,with:.linearGradient(Gradient(colors:[.orange.opacity(0.12),.orange.opacity(0.65),Color(red:1,green:0.77,blue:0.28).opacity(0.77)]),startPoint:CGPoint(x:x,y:base-flameH),endPoint:CGPoint(x:x,y:base)))
        }
        for i in 0..<22 {
            let v=CGFloat((Double(rand(i*13))+t*(0.06+Double(rand(i*9))*0.08)).truncatingRemainder(dividingBy:1))
            let x=w*0.5+(rand(i*19)-0.5)*width*0.5+CGFloat(sin(t+Double(i)))*v*9,y=base-v*h*0.23
            let r=1+rand(i)*1.6
            ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r,height:r)),with:.color(.orange.opacity(Double(1-v)*0.44)))
        }
    }
}
