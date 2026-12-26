import SwiftUI
#if DEBUG
import OSLog
private struct TrainApertureEvidenceKey:EnvironmentKey {
    static let defaultValue:CGSize?=nil
}
extension EnvironmentValues {
    var trainApertureEvidence:CGSize? {
        get {self[TrainApertureEvidenceKey.self]}
        set {self[TrainApertureEvidenceKey.self]=newValue}
    }
}
#endif
private extension View {
    @ViewBuilder func expectedTrainAperture(_ size:CGSize)->some View {
        #if DEBUG
        self.environment(\.trainApertureEvidence,size)
        #else
        self
        #endif
    }
}

/// Only the focus space can frame the existing offline rain exterior inside
/// this original cabin. No video is downloaded, generated or duplicated.
/// Other scenes, imported media, online controls and quiet mode stay intact.
struct FocusJourneyBackdrop:View {
    let scene:AmbientScene
    let quiet:Bool
    var immersiveSurface=false
    @AppStorage("appearance.trainJourney") private var trainJourney=true
    @AppStorage("rain.useVideo") private var useLocal=false
    @AppStorage("rain.useBilibili") private var useOnline=false

    var body:some View {
        Group {
            if TrainJourneyPolicy.framesOfflineRain(enabled:trainJourney,quiet:quiet,sceneKey:scene.rawValue,
                                                    localVideo:useLocal,onlineVideo:useOnline) {
                TrainCabinBackdrop(immersiveSurface:immersiveSurface) {SceneBackdrop(scene:scene,quiet:false)}
            } else {SceneBackdrop(scene:scene,quiet:quiet)}
        }.ignoresSafeArea().accessibilityHidden(true).allowsHitTesting(false)
    }
}

/// One window aperture, one real scene subtree. All cabin surfaces and glass
/// reflections are static, inexpensive vector layers, not a second video or a
/// display-rate procedural train simulation.
private struct TrainCabinBackdrop<Exterior:View>:View {
    let immersiveSurface:Bool
    let exterior:Exterior
    init(immersiveSurface:Bool,@ViewBuilder exterior:()->Exterior) {
        self.immersiveSurface=immersiveSurface;self.exterior=exterior()
    }

    var body:some View {
        GeometryReader {geometry in
            let size=geometry.size
            if let layout=TrainJourneyPolicy.aperture(width:Double(size.width),height:Double(size.height)) {
                let window=CGRect(x:CGFloat(layout.x),y:CGFloat(layout.y),width:CGFloat(layout.width),height:CGFloat(layout.height))
                let radius=CGFloat(layout.cornerRadius)
                ZStack {
                    LinearGradient(colors:[Color(red:0.20,green:0.23,blue:0.27),
                                           Color(red:0.105,green:0.14,blue:0.17),
                                           Color(red:0.15,green:0.17,blue:0.20),
                                           Color(red:0.045,green:0.055,blue:0.075)],
                                   startPoint:.topLeading,endPoint:.bottomTrailing)
                    // Below the window: a soft-panel wall, floor shadow and
                    // sill. The movie or photo sees the actual aperture size.
                    exterior.expectedTrainAperture(window.size)
                        .frame(width:window.width,height:window.height)
                        .clipShape(RoundedRectangle(cornerRadius:radius,style:.continuous))
                        .position(x:window.midX,y:window.midY)
                    Canvas {ctx,canvas in
                        cabin(ctx,size:canvas,window:window,radius:radius,portrait:layout.portrait)
                    }
                }.frame(width:size.width,height:size.height).clipped()
                #if DEBUG
                .onChange(of:layout,initial:true) { _, value in
                    let args=ProcessInfo.processInfo.arguments
                    if args.contains("--preview-train-window") {
                        let log=Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                        if value.portrait {log.notice("train portrait aperture mounted with native window geometry")}
                        else {log.notice("train landscape aperture mounted with native window geometry")}
                    }
                    if immersiveSurface,args.contains("--preview-clean-stage") {
                        Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke")
                            .notice("clean immersive train cabin mounted")
                    }
                }
                #endif
            }
        }.ignoresSafeArea().accessibilityHidden(true).allowsHitTesting(false)
    }

    private func rounded(_ rect:CGRect,_ radius:CGFloat)->Path {
        Path(roundedRect:rect,cornerRadius:max(1,radius),style:.continuous)
    }
    private func line(_ a:CGPoint,_ b:CGPoint)->Path {
        Path {p in p.move(to:a);p.addLine(to:b)}
    }

    private func cabin(_ ctx:GraphicsContext,size:CGSize,window:CGRect,radius:CGFloat,portrait:Bool) {
        let w=size.width,h=size.height
        guard w>0,h>0 else {return}
        let rim=max(5,min(22,min(w,h)*0.033))
        let wallBottom=min(h,window.maxY+rim*1.8)
        // Horizontal shell joins and a softly lit window shelf, with the
        // cool exterior reflecting against a subtle warm interior light.
        let lower=CGRect(x:0,y:wallBottom,width:w,height:max(0,h-wallBottom))
        ctx.fill(Path(lower),with:.linearGradient(Gradient(colors:[Color(red:0.18,green:0.20,blue:0.22),
            Color(red:0.105,green:0.12,blue:0.15),Color(red:0.04,green:0.06,blue:0.09)]),
            startPoint:CGPoint(x:0,y:wallBottom),endPoint:CGPoint(x:0,y:h)))
        let seamY=min(h-1,wallBottom+max(6,rim*1.2))
        ctx.stroke(line(CGPoint(x:0,y:seamY),CGPoint(x:w,y:seamY+rim*0.20)),with:.color(.black.opacity(0.72)),lineWidth:2.4)
        ctx.stroke(line(CGPoint(x:0,y:seamY-2),CGPoint(x:w,y:seamY+rim*0.20-2)),with:.color(.white.opacity(0.13)),lineWidth:0.9)
        let topY=max(rim*0.35,window.minY-rim*2.5)
        ctx.stroke(line(CGPoint(x:0,y:topY),CGPoint(x:w,y:topY)),with:.color(.black.opacity(0.38)),lineWidth:1.6)
        let warmShelf=CGRect(x:window.minX-rim*0.6,y:window.maxY+rim*0.7,width:window.width+rim*1.2,height:rim*0.42)
        ctx.fill(rounded(warmShelf,rim*0.2),with:.linearGradient(Gradient(colors:[.clear,
            Color(red:0.79,green:0.60,blue:0.35).opacity(0.35),.clear]),
            startPoint:CGPoint(x:warmShelf.minX,y:warmShelf.midY),endPoint:CGPoint(x:warmShelf.maxX,y:warmShelf.midY)))
        // Recessed rectangular window, shadow gasket, bevel and narrow
        // metallic inner edge. The continuous corners match the true aperture.
        let outer=window.insetBy(dx:-rim*1.44,dy:-rim*1.44)
        ctx.stroke(rounded(outer,radius+rim*1.44),with:.color(.black.opacity(0.26)),lineWidth:rim*1.20)
        let bevel=window.insetBy(dx:-rim*0.88,dy:-rim*0.88)
        ctx.stroke(rounded(bevel,radius+rim*0.88),with:.linearGradient(Gradient(colors:[
            Color(red:0.40,green:0.43,blue:0.46),Color(red:0.18,green:0.23,blue:0.27),
            Color(red:0.07,green:0.10,blue:0.13),Color(red:0.31,green:0.32,blue:0.35)]),
            startPoint:CGPoint(x:bevel.minX,y:bevel.minY),endPoint:CGPoint(x:bevel.maxX,y:bevel.maxY)),lineWidth:rim*1.26)
        let inner=window.insetBy(dx:-rim*0.24,dy:-rim*0.24)
        ctx.stroke(rounded(inner,radius+rim*0.24),with:.color(Color(red:0.045,green:0.065,blue:0.08)),lineWidth:rim*0.47)
        ctx.stroke(rounded(window,radius),with:.linearGradient(Gradient(colors:[
            .white.opacity(0.20),Color(red:0.50,green:0.68,blue:0.72).opacity(0.07),.black.opacity(0.53)]),
            startPoint:CGPoint(x:window.minX,y:window.minY),endPoint:CGPoint(x:window.maxX,y:window.maxY)),lineWidth:1.5)

        // Only the actual window receives mild static glass reflections.
        // Keep rain visible; the bands are low-opacity and never animated.
        var glass=ctx
        glass.clip(to:rounded(window,radius))
        var reflected=Path()
        reflected.move(to:CGPoint(x:window.minX+window.width*0.06,y:window.minY))
        reflected.addLine(to:CGPoint(x:window.minX+window.width*0.20,y:window.minY))
        reflected.addLine(to:CGPoint(x:window.minX+window.width*0.58,y:window.maxY))
        reflected.addLine(to:CGPoint(x:window.minX+window.width*0.50,y:window.maxY))
        reflected.closeSubpath()
        glass.fill(reflected,with:.linearGradient(Gradient(colors:[.white.opacity(0.075),.clear]),
            startPoint:CGPoint(x:window.minX,y:window.minY),endPoint:CGPoint(x:window.midX,y:window.maxY)))
        let edgeReflection=CGRect(x:window.minX+rim*0.42,y:window.minY+radius,
                                  width:rim*0.12,height:max(0,window.height-radius*2))
        glass.fill(rounded(edgeReflection,rim*0.06),with:.color(.white.opacity(0.11)))
        seat(ctx,size:size,window:window,portrait:portrait)
    }

    /// A partially seen adjacent seat, darker side bolster, lightly textured
    /// woven upholstery and a separate cloth headrest. Perspective is biased
    /// toward the lower-right edge, away from the left route rail and clock.
    private func seat(_ ctx:GraphicsContext,size:CGSize,window:CGRect,portrait:Bool) {
        let w=size.width,h=size.height
        let sw=w*(portrait ? 0.31:0.25)
        let sh=h*(portrait ? 0.39:0.52)
        let x=w-sw*0.75
        let y=max(h*0.46,window.maxY-sh*0.36)
        var back=Path()
        back.move(to:CGPoint(x:x+sw*0.02,y:y+sh*0.30))
        back.addQuadCurve(to:CGPoint(x:x+sw*0.16,y:y+sh*0.04),control:CGPoint(x:x-sw*0.02,y:y+sh*0.10))
        back.addQuadCurve(to:CGPoint(x:x+sw*0.72,y:y),control:CGPoint(x:x+sw*0.43,y:y-sh*0.025))
        back.addQuadCurve(to:CGPoint(x:x+sw*0.99,y:y+sh*0.23),control:CGPoint(x:x+sw*0.97,y:y+sh*0.03))
        back.addLine(to:CGPoint(x:x+sw*1.12,y:y+sh*1.20))
        back.addLine(to:CGPoint(x:x-sw*0.11,y:y+sh*1.20))
        back.addQuadCurve(to:CGPoint(x:x+sw*0.02,y:y+sh*0.30),control:CGPoint(x:x-sw*0.04,y:y+sh*0.64))
        back.closeSubpath()
        ctx.fill(back,with:.linearGradient(Gradient(colors:[
            Color(red:0.30,green:0.36,blue:0.43),Color(red:0.13,green:0.19,blue:0.26),
            Color(red:0.07,green:0.11,blue:0.17),Color(red:0.035,green:0.055,blue:0.085)]),
            startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x+sw,y:y+sh)))
        ctx.stroke(back,with:.color(.black.opacity(0.48)),lineWidth:2)
        var fabric=ctx
        fabric.clip(to:back)
        for i in 0..<24 {
            let px=x-sw*0.14+CGFloat(i)*sw/21
            fabric.stroke(line(CGPoint(x:px,y:y+sh*0.26),CGPoint(x:px-sw*0.16,y:y+sh)),
                          with:.color(.white.opacity(i%3 == 0 ? 0.055:0.025)),lineWidth:0.65)
        }
        // A continuous seam separates the side bolster from the darker centre.
        var seam=Path()
        seam.move(to:CGPoint(x:x+sw*0.13,y:y+sh*0.34))
        seam.addQuadCurve(to:CGPoint(x:x+sw*0.26,y:y+sh*1.10),control:CGPoint(x:x+sw*0.07,y:y+sh*0.70))
        fabric.stroke(seam,with:.color(Color(red:0.60,green:0.65,blue:0.70).opacity(0.27)),style:StrokeStyle(lineWidth:1.2,lineCap:.round))
        var cover=Path()
        cover.move(to:CGPoint(x:x+sw*0.16,y:y+sh*0.055))
        cover.addQuadCurve(to:CGPoint(x:x+sw*0.77,y:y+sh*0.048),control:CGPoint(x:x+sw*0.46,y:y+sh*0.01))
        cover.addQuadCurve(to:CGPoint(x:x+sw*0.83,y:y+sh*0.29),control:CGPoint(x:x+sw*0.86,y:y+sh*0.13))
        cover.addQuadCurve(to:CGPoint(x:x+sw*0.12,y:y+sh*0.30),control:CGPoint(x:x+sw*0.44,y:y+sh*0.342))
        cover.addQuadCurve(to:CGPoint(x:x+sw*0.16,y:y+sh*0.055),control:CGPoint(x:x+sw*0.10,y:y+sh*0.13))
        cover.closeSubpath()
        fabric.fill(cover,with:.linearGradient(Gradient(colors:[
            Color(red:0.65,green:0.67,blue:0.69),Color(red:0.44,green:0.49,blue:0.54),Color(red:0.24,green:0.31,blue:0.39)]),
            startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x+sw*0.5,y:y+sh*0.35)))
        fabric.stroke(cover,with:.color(.white.opacity(0.16)),lineWidth:0.8)
        let arm=CGRect(x:x-sw*0.13,y:min(h-sh*0.08,y+sh*0.78),width:sw*0.65,height:sh*0.10)
        ctx.fill(rounded(arm,sh*0.05),with:.linearGradient(Gradient(colors:[Color(red:0.24,green:0.27,blue:0.30),.black]),
            startPoint:CGPoint(x:arm.midX,y:arm.minY),endPoint:CGPoint(x:arm.midX,y:arm.maxY)))
    }
}
