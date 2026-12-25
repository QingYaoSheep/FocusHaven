import SwiftUI

/// Original 2.5D forest scene rendered natively. The far forest is a static
/// Canvas; only wind, mist and depth-sorted rain are redrawn each frame.
struct RainforestRenderer: View {
    var animate: Bool
    @AppStorage("rain.intensity") private var intensity = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorSchemeContrast) private var contrast
    @AppStorage("appearance.economyRendering") private var economy = false
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        let paused = reduceMotion || !animate || scenePhase != .active
        ZStack {
            Canvas { context, size in
                let w = size.width, h = size.height
                guard w > 0, h > 0 else { return }
                let horizon = CGPoint(x: w * 0.53, y: h * 0.51)
                let bounds = Path(CGRect(origin: .zero, size: size))
                context.fill(bounds, with: .linearGradient(
                    Gradient(colors: [Color(red: 0.05, green: 0.12, blue: 0.13), Color(red: 0.18, green: 0.32, blue: 0.30), Color(red: 0.035, green: 0.09, blue: 0.10)]),
                    startPoint: .zero, endPoint: CGPoint(x: w * 0.3, y: h)))
                context.fill(bounds, with: .radialGradient(
                    Gradient(colors: [Color(red: 0.55, green: 0.71, blue: 0.63).opacity(0.37), .clear]),
                    center: horizon, startRadius: 0, endRadius: min(w,h) * 0.53))
                // Five planes of tapered trunks, foliage, and atmospheric perspective.
                for layer in 0..<5 {
                    let depth = Double(layer) / 4
                    let floor = h * (0.54 + depth * 0.44)
                    let count = 14 - layer * 2
                    for i in 0..<count {
                        let seed = layer * 227 + i * 31
                        let side: CGFloat = i % 2 == 0 ? -1 : 1
                        let spread = w * (0.09 + depth * 0.20 + unit(seed + 3) * (0.40 - depth * 0.10))
                        let x = horizon.x + side * spread
                        let width = max(2, min(w, h) * (0.007 + depth * (0.033 + unit(seed + 9) * 0.033)))
                        let top = h * (-0.05 - depth * 0.12 + unit(seed + 13) * 0.15)
                        let tone = Color(red: 0.17 - depth * 0.13, green: 0.27 - depth * 0.18, blue: 0.24 - depth * 0.15)
                        var trunk = Path()
                        let bend = side * w * (0.014 + depth * 0.030) * (unit(seed + 17) - 0.23)
                        trunk.move(to: CGPoint(x: x - width * 0.68, y: floor))
                        trunk.addQuadCurve(to: CGPoint(x: x + bend - width * 0.28, y: top), control: CGPoint(x: x - width * 0.45 + bend * 0.5, y: h * 0.25))
                        trunk.addLine(to: CGPoint(x: x + bend + width * 0.26, y: top))
                        trunk.addQuadCurve(to: CGPoint(x: x + width * 0.70, y: floor), control: CGPoint(x: x + width * 0.35 + bend, y: h * 0.32))
                        trunk.closeSubpath()
                        context.fill(trunk, with: .linearGradient(Gradient(colors: [tone, tone.opacity(0.8), .black.opacity(0.55)]), startPoint: CGPoint(x: x + width, y: top), endPoint: CGPoint(x: x - width, y: floor)))
                        // Static bark seams and wet highlights are shaded once, not per frame.
                        if layer >= 2 {
                            for j in 0..<5 {
                                let offset = (unit(seed*3+j*19)-0.5)*width*0.88
                                var seam=Path()
                                seam.move(to:CGPoint(x:x+bend*0.5+offset,y:top+h*0.09))
                                seam.addQuadCurve(to:CGPoint(x:x+offset*0.85,y:floor-width*0.2),
                                    control:CGPoint(x:x+bend*0.3+offset*1.12,y:(floor+top)*0.56))
                                context.stroke(seam,with:.color(j%2==0 ? .black.opacity(0.15):Color(red:0.54,green:0.65,blue:0.51).opacity(0.075)),
                                    style:StrokeStyle(lineWidth:max(0.5,width*0.025),lineCap:.round))
                            }
                        }
                        if layer > 1 {
                            // Buttress roots taper organically into the forest floor.
                            for r in 0..<3 {
                                let direction: CGFloat = r.isMultiple(of: 2) ? -1 : 1
                                let reach = width * (1.4 + unit(seed + r*11)*2.0)
                                var root = Path()
                                root.move(to: CGPoint(x:x+direction*width*0.15,y:floor-width*1.5))
                                root.addQuadCurve(to: CGPoint(x:x+direction*reach,y:floor+width*0.32),control: CGPoint(x:x+direction*width*0.9,y:floor-width*0.15))
                                root.addLine(to:CGPoint(x:x+direction*width*0.48,y:floor+width*0.10))
                                root.closeSubpath()
                                context.fill(root,with:.color(tone.opacity(0.78)))
                            }
                            for r in 0..<3 {
                                var bark = Path()
                                let a = x - width * 0.38 + width * CGFloat(r) * 0.23
                                bark.move(to: CGPoint(x: a, y: floor - width * 0.35))
                                bark.addQuadCurve(to: CGPoint(x: a + bend, y: top), control: CGPoint(x: a + bend * 0.7, y: h * 0.35))
                                context.stroke(bark, with: .color(Color.black.opacity(0.12 + depth * 0.12)), lineWidth: max(0.5, width * 0.037))
                            }
                        }
                        // Canopy clusters are individually shaped leaves, not circular placeholders.
                        let leafSize = min(w,h) * (0.037 + depth * 0.066)
                        for n in 0..<9 {
                            let t = Double(n) / 8
                            let dx = (unit(seed + n * 8 + 91) - 0.5) * leafSize * 3.7
                            let y = h * (0.10 + depth * 0.14) + (unit(seed + n * 37 + 19) - 0.5) * leafSize * 2.5
                            let leafColor = Color(red: 0.10 - depth * 0.047 + t * 0.023, green: 0.26 - depth * 0.11 + t * 0.045, blue: 0.19 - depth * 0.082)
                            if layer > 0 {
                                var twig = Path()
                                twig.move(to: CGPoint(x:x+bend*0.4, y:y+leafSize*0.75))
                                twig.addQuadCurve(to:CGPoint(x:x+dx,y:y),control:CGPoint(x:x+dx*0.34,y:y-leafSize*0.16))
                                context.stroke(twig,with:.color(tone.opacity(0.85)),style:StrokeStyle(lineWidth:max(0.5,leafSize*0.036),lineCap:.round))
                            }
                            leaf(context, base: CGPoint(x: x + dx, y: y), length: leafSize * (0.72 + unit(seed+n*9)*0.60), angle: (unit(seed+n*13+2) - 0.5)*3.7, color: leafColor, vein: layer >= 3)
                        }
                    }
                    if layer < 4 {
                        // Mist separates silhouette planes and keeps the central clearing open.
                        let mist = CGRect(x: -w * 0.2, y: h * (0.40 + depth * 0.084), width: w * 1.4, height: h * 0.20)
                        context.fill(Path(ellipseIn: mist), with: .radialGradient(Gradient(colors: [Color(red: 0.52, green: 0.66, blue: 0.58).opacity(0.05 + (1-depth)*0.035), .clear]), center: CGPoint(x: mist.midX, y: mist.midY), startRadius: 0, endRadius: max(mist.width,mist.height)*0.50))
                    }
                }
                // A small rain-darkened clearing, widening toward the viewer.
                var stream = Path()
                stream.move(to: CGPoint(x: w*0.48, y: h*0.53))
                stream.addQuadCurve(to: CGPoint(x: w*0.18, y: h), control: CGPoint(x: w*0.69, y: h*0.74))
                stream.addLine(to: CGPoint(x: w*0.84, y: h))
                stream.addQuadCurve(to: CGPoint(x: w*0.55, y: h*0.53), control: CGPoint(x: w*0.48, y: h*0.74))
                stream.closeSubpath()
                context.fill(stream, with: .linearGradient(Gradient(colors: [Color(red: 0.26, green: 0.40, blue: 0.39).opacity(0.65), Color(red: 0.025, green: 0.095, blue: 0.11)]), startPoint: CGPoint(x: w*0.5, y: h*0.53), endPoint: CGPoint(x:w*0.5,y:h)))
                // Small static flecks of reflected light add rain-wet surface texture.
                for i in 0..<290 {
                    let y = h * (0.57 + unit(i*52+1)*0.43)
                    let depth = (y-h*0.57)/(h*0.43)
                    let x = w*(0.51+(unit(i*73+7)-0.5)*(0.05+depth*0.57))
                    let length = 0.6+depth*unit(i*13+5)*3.5
                    let rect = CGRect(x:x,y:y,width:length,height:max(0.4,length*0.18))
                    context.fill(Path(ellipseIn:rect),with:.color(Color(red:0.66,green:0.80,blue:0.73).opacity(0.014+unit(i*17)*0.04)))
                }
                // Ferns along the shore; darker leaves anchor the foreground.
                for i in 0..<14 {
                    let side: CGFloat = i.isMultiple(of: 2) ? -1 : 1
                    let x = w*0.5 + side*w*(0.28 + unit(i*11+2)*0.24)
                    let bottom = h*(0.80 + unit(i*7+19)*0.25)
                    let len = min(w,h)*(0.09+unit(i*31)*0.14)
                    for j in 0..<8 {
                        let a = -1.57 + (Double(j)-3.5)*0.32
                        leaf(context,base:CGPoint(x:x,y:bottom),length:len*(0.65+unit(i*29+j)*0.40),angle:a,color:Color(red:0.035+unit(i*11)*0.035,green:0.17+unit(i+j*17)*0.08,blue:0.105),vein:true)
                    }
                }
            }
            TimelineView(.animation(minimumInterval: (lowPower || economy) ? 1.0/15 : 1.0/30, paused: paused)) { timeline in
                Canvas { context, size in
                    let w = size.width, h = size.height
                    guard w > 0, h > 0 else { return }
                    let t = paused ? 0.0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
                    // Passing mist and reflected ripples.
                    for i in 0..<3 {
                        let x = w * (0.48 + sin(t*0.04 + Double(i)*1.9)*0.19)
                        let y = h * (0.44 + Double(i)*0.09)
                        let rect = CGRect(x:x-w*0.62,y:y-h*0.095,width:w*1.24,height:h*0.19)
                        context.fill(Path(ellipseIn:rect),with:.radialGradient(Gradient(colors:[Color(red:0.64,green:0.77,blue:0.69).opacity(0.055),.clear]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:w*0.62))
                    }
                    for i in 0..<11 {
                        let cycle = (unit(i*29+31) + t*(0.12+unit(i*13)*0.14)).truncatingRemainder(dividingBy:1)
                        let depth = unit(i*27+77)
                        let x = w*(0.45 + (unit(i*43)-0.5)*(0.10+depth*0.32))
                        let y = h*(0.64+depth*0.35)
                        let width = (2+cycle*18)*(0.3+depth)
                        context.stroke(Path(ellipseIn:CGRect(x:x-width*0.5,y:y-width*0.11,width:width,height:width*0.24)),with:.color(.white.opacity((1-cycle)*0.17)),lineWidth:0.65)
                    }
                    // Foreground broad leaves sway at different rates, producing parallax.
                    for i in 0..<12 {
                        let left = i % 2 == 0
                        let x = left ? -w*0.014 : w*1.014
                        let y = h*(0.07 + Double(i/2)*0.105)
                        let len = min(w,h)*(0.13+unit(i*19+1)*0.12)
                        let baseAngle = left ? (0.12+unit(i*17+9)*0.85) : (Double.pi-0.12-unit(i*17+9)*0.85)
                        let angle = baseAngle + sin(t*(0.45+unit(i*5)*0.45)+Double(i))*0.065
                        leaf(context, base: CGPoint(x:x,y:y),length:len,angle:angle,color:Color(red:0.027,green:0.14+unit(i*9+5)*0.035,blue:0.098),vein:true)
                    }
                    // Three rain depths; near streaks are longer and more diffuse.
                    let target = [95, 170, 260][max(0,min(2,intensity))]
                    let count = (lowPower || economy) ? target/2 : target
                    // Batch by depth: 8 Canvas strokes rather than 2 per particle.
                    var tails = Array(repeating:Path(),count:4)
                    var tips = Array(repeating:Path(),count:4)
                    for i in 0..<count {
                        let depth = unit(i*17+13)
                        let speed = 0.22 + depth*0.88
                        let y = (unit(i*19+3)+t*speed).truncatingRemainder(dividingBy:1)*h
                        let drift = unit(i*37+5)-t*(0.020+depth*0.024)
                        let x = (drift-floor(drift))*w
                        let length = 3 + depth*24
                        // A dimmer top and brighter falling tip give depth without harsh straight bars.
                        let slant=length*(0.12+unit(i*7)*0.11)
                        let a=CGPoint(x:x,y:y), b=CGPoint(x:x-slant*0.58,y:y+length*0.58)
                        let c=CGPoint(x:x-slant,y:y+length)
                        let bucket=min(3,Int(depth*4))
                        tails[bucket].move(to:a);tails[bucket].addLine(to:b)
                        tips[bucket].move(to:b);tips[bucket].addLine(to:c)
                    }
                    let tint=Color(red:0.78,green:0.92,blue:0.89)
                    for bucket in 0..<4 {
                        let depth=(Double(bucket)+0.5)/4
                        context.stroke(tails[bucket],with:.color(tint.opacity(0.025+depth*0.10)),style:StrokeStyle(lineWidth:0.35+depth*0.53,lineCap:.round))
                        context.stroke(tips[bucket],with:.color(tint.opacity(0.055+depth*0.22)),style:StrokeStyle(lineWidth:0.42+depth*0.60,lineCap:.round))
                    }
                }
            }
            LinearGradient(colors:[.black.opacity(0.10), .black.opacity(0.15), .black.opacity(0.58)],startPoint:.top,endPoint:.bottom)
                .opacity(contrast == .increased ? 1 : 0.85)
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .accessibilityHidden(true).allowsHitTesting(false)
    }

    private func unit(_ seed: Int) -> Double {
        let v = sin(Double(seed)*12.9898+68.129)*43758.5453
        return v-floor(v)
    }
    private func leaf(_ context: GraphicsContext, base: CGPoint, length: CGFloat, angle: Double, color: Color, vein: Bool) {
        let direction = CGVector(dx:cos(angle),dy:sin(angle))
        let normal = CGVector(dx:-sin(angle),dy:cos(angle))
        func point(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
            CGPoint(x:base.x+direction.dx*length*u+normal.dx*length*v,y:base.y+direction.dy*length*u+normal.dy*length*v)
        }
        var path = Path()
        path.move(to:base)
        path.addQuadCurve(to:point(0.58,0.19),control:point(0.20,0.23))
        path.addQuadCurve(to:point(1,0),control:point(0.82,0.15))
        path.addQuadCurve(to:point(0.53,-0.17),control:point(0.78,-0.19))
        path.addQuadCurve(to:base,control:point(0.16,-0.15))
        path.closeSubpath()
        context.fill(path,with:.linearGradient(Gradient(colors:[color, color.opacity(0.9), Color.black.opacity(0.56)]),startPoint:point(0.35,-0.23),endPoint:point(0.65,0.20)))
        if vein {
            var mid=Path()
            mid.move(to:base);mid.addQuadCurve(to:point(0.93,0.0),control:point(0.48,0.025))
            context.stroke(mid,with:.color(Color(red:0.51,green:0.69,blue:0.47).opacity(0.14)),lineWidth:max(0.45,length*0.006))
            for j in 1...5 {
                let u=CGFloat(j)*0.13
                var branch=Path()
                branch.move(to:point(u,0))
                branch.addLine(to:point(u+0.16,0.105))
                branch.move(to:point(u,0))
                branch.addLine(to:point(u+0.16,-0.105))
                context.stroke(branch,with:.color(.white.opacity(0.035)),lineWidth:0.45)
            }
        }
    }
}
