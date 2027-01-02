import SwiftUI
#if DEBUG
import AVFoundation
import UIKit

private struct SnowBedroomApertureKey:EnvironmentKey {
    static let defaultValue:CGSize?=nil
}
extension EnvironmentValues {
    var snowBedroomAperture:CGSize? {
        get {self[SnowBedroomApertureKey.self]}
        set {self[SnowBedroomApertureKey.self]=newValue}
    }
}

private enum NightSleeperRequestEvidence {
    static var requested:Bool {
        #if targetEnvironment(simulator)
        return ProcessInfo.processInfo.arguments.contains("--sleep-preparation-token")
        #else
        return false
        #endif
    }
}
#if targetEnvironment(simulator)
private struct NightSleeperApertureKey:EnvironmentKey {static let defaultValue:CGSize?=nil}
extension EnvironmentValues {
    var nightSleeperAperture:CGSize? {
        get {self[NightSleeperApertureKey.self]}
        set {self[NightSleeperApertureKey.self]=newValue}
    }
}
/// Native evidence belongs to the separately authorized real preparation
/// fixture, not a screenshot renderer. No second player or retained view.
@MainActor final class SleepNightSleeperSmoke {
    static let shared=SleepNightSleeperSmoke()
    static var requested:Bool {
        UIDevice.current.userInterfaceIdiom == .phone &&
        ProcessInfo.processInfo.arguments.contains("--sleep-preparation-token")
    }
    var limit:ContinuousClock.Instant?
    enum Part:Hashable {case enter,exit,menu,start,stop,clock}
    private struct Control {
        weak var view:UIView?
        let displayed:Bool?
        let seconds:Int?
        let action:@MainActor ()->Bool
    }
    private var controls:[Part:[UUID:Control]]=[:]
    func control(_ part:Part,id:UUID,view:UIView?,displayed:Bool?=nil,seconds:Int?=nil,
                 action:@escaping @MainActor ()->Bool) {
        if let view {controls[part,default:[:]][id]=Control(view:view,displayed:displayed,seconds:seconds,action:action)}
        else {controls[part]?[id]=nil}
    }
    struct Mount {
        let id:UUID
        let frame:CGRect
        let seconds:Int?
        let action:@MainActor ()->Bool
    }
    private func actual(_ view:UIView,window:UIWindow,owner:UIViewController,text:Bool)->CGRect? {
        guard view.window===window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              let root=owner.viewIfLoaded,view.isDescendant(of:root),!owner.isBeingPresented,!owner.isBeingDismissed,
              !view.isHidden,view.alpha>0.01 else {return nil}
        if !text {return NativeSmokeScrollVisibility.visible(view) ? view.convert(view.bounds,to:window):nil}
        let frame=view.convert(view.bounds,to:window)
        guard frame.width>0,frame.height>0,window.bounds.contains(frame) else {return nil}
        var parent=view.superview
        while let item=parent {
            guard !item.isHidden,item.alpha>0.01 else {return nil}
            if item.clipsToBounds,!item.convert(item.bounds,to:window).contains(frame) {return nil}
            parent=item.superview
        }
        return frame
    }
    func mount(_ part:Part,window:UIWindow,owner:UIViewController,displayed:Bool?=nil)->Mount? {
        let entries=(controls[part] ?? [:]).filter{_,entry in
            guard let view=entry.view,let root=owner.viewIfLoaded else {return false}
            return view.window===window && view.isDescendant(of:root)
        }
        guard entries.count==1,let entry=entries.first,entry.value.displayed==displayed,
              let view=entry.value.view,let rect=actual(view,window:window,owner:owner,text:part == .clock) else {return nil}
        return Mount(id:entry.key,frame:rect,seconds:entry.value.seconds,action:entry.value.action)
    }
    private struct Photo {weak var view:UIView?;let image:ObjectIdentifier;let aspect:Double;let name:String}
    private var photos:[UUID:Photo]=[:]
    func photo(id:UUID,view:UIView?,name:String,image:ObjectIdentifier,aspect:Double) {
        if let view {photos[id]=Photo(view:view,image:image,aspect:aspect,name:name)}
        else {photos[id]=nil}
    }
    private weak var videoView:UIView?
    private weak var videoLayer:AVPlayerLayer?
    private weak var videoPlayer:AVQueuePlayer?
    private weak var retiredLayer:AVPlayerLayer?
    private weak var retiredPlayer:AVQueuePlayer?
    private var videoSource:String?
    private var retired=false
    func video(name:String,view:UIView,layer:AVPlayerLayer,player:AVQueuePlayer) {
        videoView=view;videoLayer=layer;videoPlayer=player;videoSource=name
    }
    func beforeRetirement(layer:AVPlayerLayer,player:AVQueuePlayer) {
        guard videoLayer===layer,videoPlayer===player else {return}
        retiredLayer=layer;retiredPlayer=player;retired=true
        videoView=nil;videoLayer=nil;videoPlayer=nil;videoSource=nil
    }
    var videoReleased:Bool {
        videoView==nil && videoLayer==nil && videoPlayer==nil &&
        (!retired || (retiredLayer?.player==nil && (retiredPlayer?.rate ?? 0)==0 &&
                      (retiredPlayer?.items().isEmpty ?? true)))
    }
    func portrait(window:UIWindow,owner:UIViewController,opening:CGRect)->ObjectIdentifier? {
        let entries=photos.values.filter{entry in
            guard let view=entry.view,let root=owner.viewIfLoaded else {return false}
            return view.window===window && view.isDescendant(of:root)
        }
        guard entries.count==1,let photo=entries.first,let view=photo.view,
              photo.name=="photo-hd-rain-portrait",abs(photo.aspect-9.0/16)<0.01,
              let frame=actual(view,window:window,owner:owner,text:true),
              abs(frame.width-opening.width)<2,abs(frame.height-opening.height)<2,
              abs(frame.minX-opening.minX)<2,abs(frame.minY-opening.minY)<2,videoReleased else {return nil}
        return photo.image
    }
    var videoPosition:Double? {
        guard let player=videoPlayer else {return nil}
        let seconds=player.currentTime().seconds
        return seconds.isFinite ? seconds:nil
    }
    func landscape(window:UIWindow,owner:UIViewController,opening:CGRect)->ObjectIdentifier? {
        guard photos.values.allSatisfy({$0.view?.window==nil}),
              let view=videoView,let layer=videoLayer,let player=videoPlayer,
              ["rain-live-loop.mp4","rain-landscape-live-loop.mp4"].contains(videoSource ?? ""),
              let frame=actual(view,window:window,owner:owner,text:true),
              abs(frame.width-opening.width)<2.5,abs(frame.height-opening.height)<2.5,
              abs(frame.minX-opening.minX)<2.5,abs(frame.minY-opening.minY)<2.5,
              layer.player===player,layer.videoGravity == .resizeAspect,
              layer.isReadyForDisplay,layer.opacity==1,player.isMuted,player.volume==0,player.rate>0,
              abs(layer.videoRect.width-opening.width)<2.5,abs(layer.videoRect.height-opening.height)<2.5 else {return nil}
        return ObjectIdentifier(player)
    }
    var diagnostic:String {"photos=\(photos.count) video=\(videoSource ?? "none") released=\(videoReleased) controls=\(controls.mapValues{ $0.count })"}
}
#endif

/// DEBUG evidence comes only from the native mounted room, actual decoded
/// photograph and actual AV layer. Weak references do not retain a decoder.
@MainActor final class SnowBedroomSmoke {
    static let shared=SnowBedroomSmoke()
    struct Mount:Equatable {
        let viewport:CGSize
        let viewportFrame:CGRect
        let composition:SnowBedroomPolicy.Composition
        let opening:SnowBedroomPolicy.Aperture?
        let quiet:Bool
        let halfCurtain:Bool
    }
    struct Photo:Equatable {
        let name:String
        let size:CGSize
    }
    enum Part:Equatable {case readout,primary,content}
    private var readouts:[UUID:CGRect]=[:]
    private var controls:[UUID:CGRect]=[:]
    private var contentBounds:[UUID:CGRect]=[:]
    func observePart(id:UUID,part:Part,frame:CGRect) {
        switch part {
        case .readout:readouts[id]=frame
        case .primary:controls[id]=frame
        case .content:contentBounds[id]=frame
        }
    }
    func removePart(id:UUID,part:Part) {
        switch part {
        case .readout:readouts[id]=nil
        case .primary:controls[id]=nil
        case .content:contentBounds[id]=nil
        }
    }
    func layoutReady(landscape:Bool)->Bool {
        guard let surface,let opening=surface.opening,
              surface.composition == (landscape ? .windowBeside:.windowAbove),
              (surface.viewport.width>surface.viewport.height)==landscape else {return false}
        let viewport=surface.viewportFrame
        let exterior=CGRect(x:viewport.minX+CGFloat(opening.x),y:viewport.minY+CGFloat(opening.y),
                            width:CGFloat(opening.width),height:CGFloat(opening.height))
        func separated(_ rect:CGRect)->Bool {
            guard viewport.insetBy(dx:-1,dy:-1).contains(rect),rect.width>=44,rect.height>=44 else {return false}
            if landscape {return rect.minX>=exterior.maxX+1}
            return rect.minY>=exterior.maxY+1
        }
        return contentBounds.values.contains { content in
            readouts.values.contains { rect in separated(rect) && content.insetBy(dx:-1,dy:-1).contains(rect) } &&
            controls.values.contains { rect in separated(rect) && content.insetBy(dx:-1,dy:-1).contains(rect) }
        }
    }
    /// Snapshot only actual mounted geometry/AV identity for a rejected
    /// native landscape capture; never supplies acceptance evidence.
    func captureDiagnostic(landscape:Bool)->String {
        let surfaceText=surface.map {
            "viewport=\($0.viewportFrame) size=\($0.viewport) composition=\($0.composition) opening=\(String(describing:$0.opening)) quiet=\($0.quiet)"
        } ?? "surface missing"
        let identityText="foregroundSame=\(foregroundID != nil && foregroundID==surfaceID) originalView=\(originalView != nil && originalView===view) originalLayer=\(originalLayer != nil && originalLayer===layer) originalPlayer=\(originalPlayer != nil && originalPlayer===player)"
        let layerText="expected=\(String(describing:expectedSize)) bounds=\(String(describing:layer?.bounds)) nativeWindow=\(view?.window != nil) layerReady=\(layer?.isReadyForDisplay == true) opacity=\(String(describing:layer?.opacity))"
        let audioText="muted=\(player?.isMuted == true) gain=\(String(describing:player?.volume)) rate=\(String(describing:player?.rate)) photo=\(photo != nil)"
        let mediaText=[identityText,layerText,audioText].joined(separator:"; ")
        let layoutText="layoutReady=\(layoutReady(landscape:landscape)) readouts=\(Array(readouts.values)) controls=\(Array(controls.values)) content=\(Array(contentBounds.values))"
        return "\(surfaceText); \(mediaText); \(layoutText); framedReady=\(framedReady)"
    }
    private var surfaceID:UUID?
    private var surface:Mount?
    private var foregroundID:UUID?
    private var photoID:UUID?
    private var photo:Photo?
    private var economyPhotoID:UUID?
    private weak var economyPhotoView:UIView?
    private var economyPhotoName:String?
    private var quietSeen=false
    private weak var view:UIView?
    private weak var layer:AVPlayerLayer?
    private weak var player:AVQueuePlayer?
    private var expectedSize:CGSize?
    private weak var originalView:UIView?
    private weak var originalLayer:AVPlayerLayer?
    private weak var originalPlayer:AVQueuePlayer?

    func observeSurface(id:UUID,value:Mount) {
        surfaceID=id;surface=value
        if !value.quiet {quietSeen=false}
    }
    func removeSurface(id:UUID) {if surfaceID==id {surfaceID=nil;surface=nil}}
    func observeForeground(id:UUID) {foregroundID=id}
    func removeForeground(id:UUID) {if foregroundID==id {foregroundID=nil}}
    func observePhoto(id:UUID,value:Photo?) {
        if let value {photoID=id;photo=value}
        else if photoID==id {photoID=nil;photo=nil}
    }
    func observeEconomyPhoto(id:UUID,view:UIView?,name:String) {
        if let view {economyPhotoID=id;economyPhotoView=view;economyPhotoName=name}
        else if economyPhotoID==id {economyPhotoID=nil;economyPhotoView=nil;economyPhotoName=nil}
    }
    /// Economy deliberately releases the original decoder. The replacement
    /// must be the actual decoded plain snow photograph in the live owner.
    var plainEconomyReady:Bool {
        guard let surface,!surface.quiet,surface.opening==nil,foregroundID==nil,
              let image=economyPhotoView,let window=image.window,window.isKeyWindow,
              window.windowScene?.activationState == .foregroundActive,
              let name=economyPhotoName,["photo-snow-portrait","photo-snow-landscape"].contains(name),
              sameSize(image.bounds.size,surface.viewport),
              view==nil,layer==nil,player==nil,expectedSize==nil,
              releasedOriginal,(originalPlayer?.items().isEmpty ?? true) else {return false}
        return window.bounds.insetBy(dx:-1,dy:-1).contains(image.convert(image.bounds,to:window))
    }
    var plainEconomyPhotoAbsent:Bool {economyPhotoID==nil && economyPhotoView==nil}
    func observeQuiet() {quietSeen=true}
    func observeVideo(view:UIView,layer:AVPlayerLayer,player:AVQueuePlayer,aperture:CGSize?) {
        self.view=view;self.layer=layer;self.player=player;expectedSize=aperture
    }
    func removeVideo(layer:AVPlayerLayer) {
        if self.layer === layer {view=nil;self.layer=nil;player=nil;expectedSize=nil}
    }
    private func sameSize(_ lhs:CGSize,_ rhs:CGSize)->Bool {
        abs(lhs.width-rhs.width)<2.5 && abs(lhs.height-rhs.height)<2.5
    }
    private func nativeReady(size:CGSize)->Bool {
        guard let view,let layer,let player,view.window != nil,layer.player === player,
              layer.isReadyForDisplay,layer.opacity==1,player.isMuted,player.volume==0,player.rate>0 else {return false}
        return sameSize(layer.bounds.size,size)
    }
    var plainReady:Bool {
        guard let surface,!surface.quiet,surface.opening==nil,foregroundID==nil,
              expectedSize==nil,photo==nil else {return false}
        return nativeReady(size:surface.viewport)
    }
    func rememberOriginal()->Bool {
        guard plainReady,let view,let layer,let player else {return false}
        originalView=view;originalLayer=layer;originalPlayer=player
        return true
    }
    // Only used after remembering an actual ordinary native view/layer/player.
    // A successful untimed presentation must not replace that existing film.
    var sameOriginalPlainReady:Bool {
        guard plainReady,let originalView,let originalLayer,let originalPlayer else {return false}
        return originalView===view && originalLayer===layer && originalPlayer===player
    }
    var framedReady:Bool {
        guard let opening=surface?.opening,let surfaceID,foregroundID==surfaceID,
              let expectedSize,let originalView,let originalLayer,let originalPlayer,
              originalView === view,originalLayer === layer,originalPlayer === player else {return false}
        let size=CGSize(width:CGFloat(opening.width),height:CGFloat(opening.height))
        return sameSize(expectedSize,size) && nativeReady(size:size) && photo==nil
    }
    var position:Double? {
        guard framedReady,let player else {return nil}
        let value=player.currentTime().seconds
        return value.isFinite ? value:nil
    }
    private var releasedOriginal:Bool {
        (originalLayer==nil || originalLayer?.player==nil) &&
        (originalPlayer==nil || originalPlayer?.rate==0)
    }
    var framedCurtain:Bool {
        surface?.opening != nil && surface?.quiet==false && surface?.halfCurtain==true &&
            surfaceID != nil && foregroundID==surfaceID
    }
    var stillMountIdentity:UUID? {framedStillReady ? photoID:nil}
    var mountedOpening:SnowBedroomPolicy.Aperture? {surface?.opening}
    var mountedViewportFrame:CGRect? {surface?.viewportFrame}
    var mountedComposition:SnowBedroomPolicy.Composition? {surface?.composition}
    var framedStillReady:Bool {
        guard let opening=surface?.opening,let surfaceID,foregroundID==surfaceID,
              let photo,photo.name=="photo-snow-landscape",
              layer==nil,player==nil,releasedOriginal else {return false}
        return sameSize(photo.size,CGSize(width:CGFloat(opening.width),height:CGFloat(opening.height)))
    }
    var blackReady:Bool {
        quietSeen && surface?.quiet==true && surface?.opening==nil && foregroundID==nil &&
        photo==nil && layer==nil && player==nil && releasedOriginal
    }
    // The temporary full-screen blackout is stronger than quiet framing:
    // no actual bedroom/exterior owner, photo or AV exists at all.
    var blackoutDiagnostic:String {
        "surfaceID=\(surfaceID != nil) surface=\(surface != nil) foreground=\(foregroundID != nil) photoID=\(photoID != nil) photo=\(photo != nil) economyPhoto=\(economyPhotoView != nil) nativeView=\(view != nil) layer=\(layer != nil) player=\(player != nil) apertureSize=\(expectedSize != nil) releasedOriginal=\(releasedOriginal) plainReady=\(plainReady) replacementReady=\(lightsOutReplacementReady)"
    }
    var lightsOutUnloaded:Bool {
        surfaceID==nil && surface==nil && foregroundID==nil && photoID==nil && photo==nil &&
            view==nil && layer==nil && player==nil && expectedSize==nil && releasedOriginal
    }
    /// The ordinary bedroom surface may remain after a selected different
    /// scene, but the remembered original snow decoder must really retire.
    var gallerySnowReleased:Bool {
        view==nil && layer==nil && player==nil && expectedSize==nil &&
            foregroundID==nil && photo==nil && releasedOriginal &&
            (originalPlayer?.items().isEmpty ?? true)
    }
    var lightsOutReplacementReady:Bool {
        plainReady && releasedOriginal &&
            (originalLayer==nil || originalLayer !== layer) && (originalPlayer==nil || originalPlayer !== player)
    }
}
/// Actual mounted readout/primary-control geometry, in the same global
/// coordinate space as the live aperture, never inferred from a PNG.
struct SnowBedroomPartEvidence:ViewModifier {
    let part:SnowBedroomSmoke.Part
    @State private var id=UUID()
    func body(content:Content)->some View {
        content.background {
            GeometryReader {geometry in
                let rect=geometry.frame(in:.global)
                Color.clear
                    .onAppear {SnowBedroomSmoke.shared.observePart(id:id,part:part,frame:rect)}
                    .onChange(of:rect) {_,value in SnowBedroomSmoke.shared.observePart(id:id,part:part,frame:value)}
                    .onDisappear {SnowBedroomSmoke.shared.removePart(id:id,part:part)}
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
#endif

/// Sleep-only original setting. Snow is the same existing silent offline film
/// and matched photography; the foreground adds no synthetic snowfall,
/// continuous render clock, media resource or control.
struct SleepBedroomBackdrop:View {
    let scene:AmbientScene
    var animate=true
    var quiet=false
    var still=false
    var composition:SnowBedroomPolicy.Composition = .original
    var halfCurtain=false
    var nightSleeper:SleepNightSleeperPolicy.Layout?=nil
    @AppStorage("appearance.sleepSnowBedroom") private var selected=false

    var body:some View {
        // One continuous original scene identity across every sleep scene,
        // including the unselected default and quiet mode. Existing
        // SceneBackdrop owns its original cached-photo scene transition.
        // In quiet there is only this inert geometry and the true black
        // branch; no room foreground, photo, video or weather survives.
        BedroomWindowSurface(scene:scene,animate:animate,quiet:quiet,still:still,composition:composition,
            enabled:SnowBedroomPolicy.enabled(sceneKey:scene.rawValue,sleep:true,selected:selected,quiet:quiet),
            halfCurtain:halfCurtain,nightSleeper:nightSleeper)
    }
}

private struct BedroomWindowSurface:View {
    let scene:AmbientScene
    let animate:Bool
    let quiet:Bool
    let still:Bool
    let composition:SnowBedroomPolicy.Composition
    let enabled:Bool
    let halfCurtain:Bool
    let nightSleeper:SleepNightSleeperPolicy.Layout?
    #if DEBUG
    @State private var debugID=UUID()
    #endif

    var body:some View {
        GeometryReader {geometry in
            let size=geometry.size
            let opening=enabled ? SnowBedroomPolicy.aperture(width:Double(size.width),height:Double(size.height),composition:composition):
                (quiet ? nil:nightSleeper?.opening)
            let window=opening.map {CGRect(x:CGFloat($0.x),y:CGFloat($0.y),width:CGFloat($0.width),height:CGFloat($0.height))}
                ?? CGRect(origin:.zero,size:size)
            let radius=CGFloat(opening?.cornerRadius ?? 0)
            ZStack {
                if opening != nil,nightSleeper != nil {
                    LinearGradient(colors:[Color(red:0.18,green:0.20,blue:0.21),
                                           Color(red:0.13,green:0.15,blue:0.17),
                                           Color(red:0.075,green:0.085,blue:0.10)],
                                   startPoint:.topLeading,endPoint:.bottomTrailing)
                } else if opening != nil {
                    // Quiet, indirect interior light rather than a bright
                    // lamp or a constant animated effect.
                    LinearGradient(colors:[Color(red:0.30,green:0.24,blue:0.21),
                                           Color(red:0.18,green:0.15,blue:0.14),
                                           // Keep a gentle warm reflected wall tone in the
                                           // wide room. The cool portrait palette, existing
                                           // global dim and exterior remain unchanged.
                                           composition == .windowBeside
                                               ? Color(red:0.085,green:0.064,blue:0.052)
                                               : Color(red:0.075,green:0.065,blue:0.066)],
                                   startPoint:.topLeading,endPoint:.bottomTrailing)
                    if composition != .original {
                        // Static, indirect reflection on the wall, not a
                        // lamp graphic or a new animation/decoding pass.
                        RadialGradient(colors:[Color(red:0.43,green:0.32,blue:0.23).opacity(0.18),.clear],
                            center:composition == .windowBeside ? UnitPoint(x:0.31,y:0.66):UnitPoint(x:0.5,y:0.43),
                            startRadius:0,endRadius:max(size.width,size.height)*0.44)
                    }
                }
                // Stable original scene instance and real aperture. If the
                // existing snow video is already in use, the same URL/layer
                // simply gets resized. There is never a second exterior.
                SceneBackdrop(scene:scene,animate:animate,quiet:quiet,still:still,
                              sleepTrainWindowExterior:opening != nil && nightSleeper != nil,
                              snowWindowExterior:opening != nil && enabled,sleepingTransition:true)
                    #if DEBUG
                    .environment(\.snowBedroomAperture,opening == nil ? nil:window.size)
                    #if targetEnvironment(simulator)
                    .environment(\.nightSleeperAperture,nightSleeper == nil || opening == nil ? nil:window.size)
                    #endif
                    #endif
                    .frame(width:window.width,height:window.height)
                    .clipShape(RoundedRectangle(cornerRadius:radius,style:.continuous))
                    .position(x:window.midX,y:window.midY)
                if opening != nil {
                    Canvas {context,canvas in
                        if nightSleeper != nil {
                            sleeperInterior(context,size:canvas,window:window,radius:radius)
                        } else {
                            interior(context,size:canvas,window:window,radius:radius)
                            if halfCurtain {drawHalfCurtain(context,window:window,radius:radius)}
                        }
                    }
                    #if DEBUG
                    .onAppear {
                        if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") ||
                           NightSleeperRequestEvidence.requested {
                            SnowBedroomSmoke.shared.observeForeground(id:debugID)
                        }
                    }
                    .onDisappear {
                        if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") ||
                           NightSleeperRequestEvidence.requested {
                            SnowBedroomSmoke.shared.removeForeground(id:debugID)
                        }
                    }
                    #endif
                }
            }.frame(width:size.width,height:size.height).clipped()
            #if DEBUG
            .onChange(of:SnowBedroomSmoke.Mount(viewport:size,viewportFrame:geometry.frame(in:.global),
                                                composition:composition,opening:opening,quiet:quiet,
                                                halfCurtain:opening != nil && halfCurtain),initial:true) {_,value in
                if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") ||
                           NightSleeperRequestEvidence.requested {
                    SnowBedroomSmoke.shared.observeSurface(id:debugID,value:value)
                }
            }
            .onDisappear {
                if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") ||
                           NightSleeperRequestEvidence.requested {
                    SnowBedroomSmoke.shared.removeSurface(id:debugID)
                }
            }
            #endif
        }.ignoresSafeArea().accessibilityHidden(true).allowsHitTesting(false)
    }
    private func tone(_ r:Double,_ g:Double,_ b:Double)->Color {Color(red:r,green:g,blue:b)}

    /// Original compact rail sleeper wall, soft berth and metal glazing.
    /// A single static Canvas shares the existing scene's dimming layer.
    private func sleeperInterior(_ ctx:GraphicsContext,size:CGSize,window:CGRect,radius:CGFloat) {
        let w=size.width,h=size.height,depth:CGFloat=8
        let outer=window.insetBy(dx:-depth*1.65,dy:-depth*1.65)
        let inner=window.insetBy(dx:-depth*0.40,dy:-depth*0.40)
        // Quiet upholstered wall, with a shallow recess and rounded
        // transitions into the real window casing. Keep the complete
        // existing pane absolutely clear and the global dimmer unchanged.
        var wallPath=Path(CGRect(origin:.zero,size:size));wallPath.addRect(window)
        var wall=ctx;wall.clip(to:wallPath,style:FillStyle(eoFill:true))
        let sidePanels=[CGRect(x:0,y:0,width:max(0,outer.minX),height:h),
                        CGRect(x:outer.maxX,y:0,width:max(0,w-outer.maxX),height:h)]
        for side in sidePanels where side.width>0 {
            wall.fill(Path(side),with:.linearGradient(Gradient(colors:[
                tone(0.18,0.20,0.21),tone(0.14,0.15,0.16),tone(0.09,0.10,0.12)]),
                startPoint:CGPoint(x:side.midX,y:side.minY),
                endPoint:CGPoint(x:side.midX,y:side.maxY)))
            let edgeX=side.midX<window.midX ? side.maxX:side.minX
            wall.fill(Path(side),with:.linearGradient(Gradient(colors:[
                .clear,tone(0.09,0.105,0.12).opacity(0.55)]),
                startPoint:CGPoint(x:side.midX,y:side.midY),endPoint:CGPoint(x:edgeX,y:side.midY)))
        }
        let top=CGRect(x:0,y:0,width:w,height:max(0,outer.minY-depth))
        if top.height>depth {
            wall.fill(Path(top),with:.linearGradient(Gradient(colors:[
                tone(0.105,0.12,0.14),tone(0.19,0.20,0.20),tone(0.14,0.15,0.16)]),
                startPoint:CGPoint(x:top.midX,y:top.minY),endPoint:CGPoint(x:top.midX,y:top.maxY)))
            let ceilingSeam=Path {p in
                p.move(to:CGPoint(x:0,y:top.maxY-depth*0.45))
                p.addQuadCurve(to:CGPoint(x:w,y:top.maxY-depth*0.45),
                    control:CGPoint(x:w*0.5,y:top.maxY+depth*0.3))
            }
            wall.stroke(ceilingSeam,with:.color(.black.opacity(0.25)),lineWidth:1)
        }
        var frame=Path(roundedRect:outer,cornerRadius:radius+depth)
        frame.addPath(Path(roundedRect:window,cornerRadius:radius))
        ctx.fill(frame,with:.linearGradient(Gradient(colors:[tone(0.39,0.42,0.43),tone(0.20,0.23,0.25),tone(0.11,0.13,0.15)]),
            startPoint:outer.origin,endPoint:CGPoint(x:outer.minX,y:outer.maxY)),style:FillStyle(eoFill:true))
        ctx.stroke(Path(roundedRect:outer,cornerRadius:radius+depth),with:.linearGradient(
            Gradient(colors:[tone(0.48,0.45,0.39).opacity(0.35),.clear,.black.opacity(0.35)]),
            startPoint:outer.origin,endPoint:CGPoint(x:outer.maxX,y:outer.maxY)),lineWidth:1)
        ctx.stroke(Path(roundedRect:inner,cornerRadius:radius+2),with:.color(.black.opacity(0.55)),lineWidth:2)
        let lip=CGRect(x:outer.minX-5,y:outer.maxY-2,width:outer.width+10,height:8)
        ctx.fill(Path(roundedRect:lip,cornerRadius:3),with:.linearGradient(
            Gradient(colors:[tone(0.34,0.34,0.32),tone(0.21,0.23,0.24)]),
            startPoint:lip.origin,endPoint:CGPoint(x:lip.minX,y:lip.maxY)))
        // Reflect a faint warm cabin edge, not a separate luminous source.
        let strip=CGRect(x:outer.minX+4,y:outer.minY+1,width:outer.width-8,height:2)
        ctx.fill(Path(roundedRect:strip,cornerRadius:1),with:.color(tone(0.40,0.32,0.23).opacity(0.55)))
        // Berth only outside the pane. In landscape the sleeping bunk is
        // on the left, leaving the actual timer and Stop area to its right.
        let berthX=max(12,outer.minX-18)
        let berthWidth=min(w-berthX-12,composition == .windowBeside ? outer.width+32:w*0.78)
        let berthY=outer.maxY+14
        let berthHeight=min(88,h-berthY-8)
        guard berthWidth>80,berthHeight>28 else {return}
        let berth=CGRect(x:berthX,y:berthY,width:berthWidth,height:berthHeight)
        var outside=Path(CGRect(origin:.zero,size:size));outside.addRect(window)
        var room=ctx;room.clip(to:outside,style:FillStyle(eoFill:true))
        let base=Path(roundedRect:berth,cornerRadius:14)
        room.fill(base.applying(CGAffineTransform(translationX:0,y:3)),with:.color(.black.opacity(0.28)))
        room.fill(base,with:.linearGradient(Gradient(colors:[
            tone(0.25,0.27,0.29),tone(0.16,0.19,0.22),tone(0.105,0.125,0.15)]),
            startPoint:berth.origin,endPoint:CGPoint(x:berth.minX,y:berth.maxY)))
        let mattress=berth.insetBy(dx:4,dy:5)
        room.fill(Path(roundedRect:mattress,cornerRadius:11),with:.linearGradient(
            Gradient(colors:[tone(0.31,0.32,0.31),tone(0.23,0.25,0.26),tone(0.17,0.19,0.21)]),
            startPoint:mattress.origin,endPoint:CGPoint(x:mattress.minX,y:mattress.maxY)))
        room.stroke(Path(roundedRect:mattress,cornerRadius:11),
            with:.color(tone(0.48,0.45,0.40).opacity(0.22)),lineWidth:0.7)
        let pillow=CGRect(x:berth.minX+9,y:berth.minY+8,width:berth.width*0.23,height:berth.height*0.59)
        let cushion=Path(roundedRect:pillow,cornerRadius:9)
        room.fill(cushion.applying(CGAffineTransform(translationX:1,y:2)),with:.color(.black.opacity(0.25)))
        room.fill(cushion,with:.linearGradient(Gradient(colors:[
            tone(0.43,0.42,0.39),tone(0.35,0.36,0.35),tone(0.27,0.29,0.29)]),
            startPoint:pillow.origin,endPoint:CGPoint(x:pillow.maxX,y:pillow.maxY)))
        room.stroke(Path(roundedRect:pillow.insetBy(dx:2,dy:2),cornerRadius:7),
            with:.color(tone(0.51,0.49,0.44).opacity(0.22)),lineWidth:0.7)
        let fold=CGRect(x:pillow.maxX+8,y:berth.minY+7,width:berth.maxX-pillow.maxX-15,height:berth.height-14)
        guard fold.width>14,fold.height>14 else {return}
        let blanket=Path {p in
            p.move(to:CGPoint(x:fold.minX+8,y:fold.minY))
            p.addQuadCurve(to:CGPoint(x:fold.maxX-8,y:fold.minY+2),
                control:CGPoint(x:fold.midX,y:fold.minY-3))
            p.addQuadCurve(to:CGPoint(x:fold.maxX,y:fold.minY+11),
                control:CGPoint(x:fold.maxX,y:fold.minY+1))
            p.addLine(to:CGPoint(x:fold.maxX,y:fold.maxY-7))
            p.addQuadCurve(to:CGPoint(x:fold.maxX-9,y:fold.maxY),
                control:CGPoint(x:fold.maxX,y:fold.maxY))
            p.addQuadCurve(to:CGPoint(x:fold.minX+6,y:fold.maxY-1),
                control:CGPoint(x:fold.midX,y:fold.maxY-4))
            p.addQuadCurve(to:CGPoint(x:fold.minX,y:fold.maxY-10),
                control:CGPoint(x:fold.minX,y:fold.maxY-1))
            p.addQuadCurve(to:CGPoint(x:fold.minX+8,y:fold.minY),
                control:CGPoint(x:fold.minX-1,y:fold.minY+4))
            p.closeSubpath()
        }
        room.fill(blanket,with:.linearGradient(Gradient(colors:[
            tone(0.34,0.29,0.25),tone(0.28,0.25,0.23),tone(0.20,0.19,0.19)]),
            startPoint:fold.origin,endPoint:CGPoint(x:fold.maxX,y:fold.maxY)))
        var fabric=room;fabric.clip(to:blanket)
        let turnedEdge=Path {p in
            p.move(to:CGPoint(x:fold.minX,y:fold.minY+5))
            p.addQuadCurve(to:CGPoint(x:fold.minX+12,y:fold.maxY),
                control:CGPoint(x:fold.minX+15,y:fold.midY))
            p.addLine(to:CGPoint(x:fold.minX,y:fold.maxY))
            p.closeSubpath()
        }
        fabric.fill(turnedEdge,with:.linearGradient(Gradient(colors:[
            tone(0.39,0.35,0.30).opacity(0.70),tone(0.27,0.25,0.23).opacity(0.28)]),
            startPoint:CGPoint(x:fold.minX,y:fold.minY),endPoint:CGPoint(x:fold.minX+15,y:fold.midY)))
        let hem=Path {p in
            p.move(to:CGPoint(x:fold.minX+15,y:fold.maxY-5))
            p.addQuadCurve(to:CGPoint(x:fold.maxX,y:fold.maxY-6),
                control:CGPoint(x:fold.midX,y:fold.maxY-10))
        }
        fabric.stroke(hem,with:.color(tone(0.48,0.42,0.34).opacity(0.30)),lineWidth:0.8)
    }

    /// No animation, filter or additional decoded texture. Two static cloth
    /// folds mask only the side portions of the original rounded aperture.
    private func drawHalfCurtain(_ context:GraphicsContext,window:CGRect,radius:CGFloat) {
        let width=window.width*CGFloat(SnowHalfCurtainPolicy.sideFraction)
        guard width>2,window.height>2 else {return}
        var clipped=context
        clipped.clip(to:Path(roundedRect:window,cornerRadius:radius))
        for left in [true,false] {
            let edge=left ? window.minX:window.maxX
            let direction:CGFloat=left ? 1:-1
            func x(_ fraction:CGFloat)->CGFloat {edge+direction*width*fraction}
            var cloth=Path()
            cloth.move(to:CGPoint(x:edge,y:window.minY))
            cloth.addLine(to:CGPoint(x:x(0.95),y:window.minY))
            cloth.addCurve(to:CGPoint(x:x(1),y:window.maxY),
                           control1:CGPoint(x:x(0.87),y:window.minY+window.height*0.32),
                           control2:CGPoint(x:x(1.03),y:window.minY+window.height*0.71))
            cloth.addLine(to:CGPoint(x:edge,y:window.maxY));cloth.closeSubpath()
            clipped.fill(cloth,with:.linearGradient(Gradient(colors:[
                tone(0.14,0.105,0.085),tone(0.28,0.211,0.163),tone(0.17,0.125,0.101),
                tone(0.30,0.23,0.18),tone(0.19,0.145,0.115)]),
                startPoint:CGPoint(x:edge,y:0),endPoint:CGPoint(x:x(1),y:0)))
            var folds=clipped
            folds.clip(to:cloth)
            for index in 1...4 {
                let fraction=CGFloat(index)/5
                var fold=Path()
                fold.move(to:CGPoint(x:x(fraction),y:window.minY))
                fold.addQuadCurve(to:CGPoint(x:x(fraction+0.025),y:window.maxY),
                                  control:CGPoint(x:x(fraction-0.045),y:window.midY))
                folds.stroke(fold,with:.color(.black.opacity(0.25)),lineWidth:max(0.7,width*0.035))
            }
            // Inner seam lies within the chosen side band; center remains untouched.
            var seam=Path()
            seam.move(to:CGPoint(x:x(0.94),y:window.minY))
            seam.addCurve(to:CGPoint(x:x(0.99),y:window.maxY),
                          control1:CGPoint(x:x(0.86),y:window.minY+window.height*0.32),
                          control2:CGPoint(x:x(1.02),y:window.minY+window.height*0.71))
            folds.stroke(seam,with:.color(tone(0.48,0.36,0.26).opacity(0.32)),lineWidth:max(0.7,width*0.022))
        }
    }
    private func interior(_ context:GraphicsContext,size:CGSize,window: CGRect,radius:CGFloat) {
        let w=size.width,h=size.height
        let depth=min(14,max(5,window.width*0.023))
        let frame=window.insetBy(dx:-depth,dy:-depth)
        let shadow=frame.insetBy(dx:-depth*0.55,dy:-depth*0.65)
        func round(_ rect:CGRect,_ r:CGFloat)->Path {
            Path(roundedRect:rect,cornerRadius:r)
        }
        // Even-odd paths form a real recessed surround while leaving the
        // original picture unobstructed. All gradients are static material.
        func ring(_ outer:CGRect,_ inner:CGRect,_ r:CGFloat)->Path {
            var p=round(outer,r+depth)
            p.addPath(round(inner,r))
            return p
        }
        let exteriorShadow=ring(shadow,window,radius)
        context.fill(exteriorShadow,with:.color(.black.opacity(0.42)),style:FillStyle(eoFill:true))
        let recessed=ring(frame,window,radius)
        context.fill(recessed,with:.linearGradient(Gradient(colors:[
            tone(0.53,0.43,0.35),tone(0.31,0.25,0.22),tone(0.19,0.15,0.14),tone(0.39,0.32,0.26)]),
            startPoint:CGPoint(x:frame.minX,y:frame.minY),endPoint:CGPoint(x:frame.maxX,y:frame.maxY)),style:FillStyle(eoFill:true))
        let narrow=ring(window.insetBy(dx:-depth*0.39,dy:-depth*0.39),window,radius)
        context.fill(narrow,with:.linearGradient(Gradient(colors:[tone(0.14,0.12,0.12),tone(0.30,0.27,0.24),tone(0.15,0.13,0.12)]),
            startPoint:CGPoint(x:window.minX,y:window.minY),endPoint:CGPoint(x:window.minX,y:window.maxY)),style:FillStyle(eoFill:true))
        context.stroke(round(window,radius),with:.color(tone(0.64,0.55,0.44).opacity(0.36)),lineWidth:0.8)

        // Narrow off-center timber mullion and cold glass edge reflection.
        // No particles, no fake snow, and no second video.
        let mullion=max(1.2,depth*0.28),mx=window.minX+window.width*0.69
        let stile=CGRect(x:mx-mullion/2,y:window.minY,width:mullion,height:window.height)
        context.fill(Path(stile),with:.linearGradient(Gradient(colors:[tone(0.40,0.34,0.28).opacity(0.76),tone(0.19,0.16,0.15).opacity(0.78)]),
            startPoint:CGPoint(x:stile.minX,y:0),endPoint:CGPoint(x:stile.maxX,y:0)))
        var reflected=context
        reflected.clip(to:round(window,radius))
        reflected.fill(Path(CGRect(x:window.minX,y:window.minY,width:window.width,height:depth*0.70)),
            with:.linearGradient(Gradient(colors:[.white.opacity(0.10),.clear]),
            startPoint:CGPoint(x:0,y:window.minY),endPoint:CGPoint(x:0,y:window.minY+depth*0.70)))

        // A shallow, perspective sill and its contact shadow suggest a room
        // rather than a telephone-shaped border. It never covers the aperture.
        let y=frame.maxY,overhang=depth*1.10
        var sill=Path()
        sill.move(to:CGPoint(x:frame.minX,y:y-depth*0.08))
        sill.addLine(to:CGPoint(x:frame.maxX,y:y-depth*0.08))
        sill.addLine(to:CGPoint(x:frame.maxX+overhang,y:y+depth*0.92))
        sill.addLine(to:CGPoint(x:frame.minX-overhang,y:y+depth*0.92))
        sill.closeSubpath()
        context.fill(sill,with:.linearGradient(Gradient(colors:[tone(0.43,0.36,0.31),tone(0.28,0.23,0.20)]),
            startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:y+depth)))
        let lip=CGRect(x:frame.minX-overhang,y:y+depth*0.90,width:frame.width+overhang*2,height:depth*0.34)
        context.fill(Path(lip),with:.color(tone(0.18,0.15,0.14)))
        context.fill(Path(CGRect(x:lip.minX,y:lip.maxY,width:lip.width,height:depth*0.45)),
            with:.linearGradient(Gradient(colors:[.black.opacity(0.42),.clear]),startPoint:CGPoint(x:0,y:lip.maxY),
            endPoint:CGPoint(x:0,y:lip.maxY+depth*0.45)))

        // Soft pleated curtains outside the frame. Restrained opaque cloth
        // and a small warm reflected edge are completely static.
        for left in [true,false] {
            let edge=left ? max(0,frame.minX-depth*0.30):min(w,frame.maxX+depth*0.30)
            let availableWidth=left ? edge:w-edge
            let curtainWidth=composition == .windowBeside ? min(availableWidth,w*0.10):availableWidth
            guard curtainWidth>2 else {continue}
            let origin=left ? edge-curtainWidth:edge
            let length=min(h,lip.maxY+max(depth,h*0.015))
            let curtain=CGRect(x:origin,y:0,width:curtainWidth,height:length)
            context.fill(Path(curtain),with:.linearGradient(Gradient(colors:[
                tone(0.18,0.13,0.115),tone(0.25,0.20,0.17),tone(0.19,0.16,0.14),tone(0.125,0.095,0.075)]),
                startPoint:CGPoint(x:origin,y:0),endPoint:CGPoint(x:origin+curtainWidth,y:0)))
            for index in 0..<5 {
                let x=origin+curtainWidth*CGFloat(index+1)/6
                var fold=Path()
                fold.move(to:CGPoint(x:x,y:0))
                fold.addQuadCurve(to:CGPoint(x:x+(left ? -1.5:1.5),y:length),
                                  control:CGPoint(x:x+(left ? 2:-2),y:length*0.50))
                context.stroke(fold,with:.color(.black.opacity(0.18)),lineWidth:max(0.6,curtainWidth*0.035))
            }
        }
    }
}
