import SwiftUI
import UIKit
#if DEBUG
import OSLog
#if targetEnvironment(simulator)
import AVFoundation

/// Actual mounted controls, opacity render and original decoded exterior.
/// No observer creates a clock, photo, video or audio request.
@MainActor final class SleepFinalDimPreviewSmoke {
    static let shared=SleepFinalDimPreviewSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--wind-down-token")}
    var fixtureOpening=false
    enum Part:Hashable {case details,preview}
    private struct Control {
        let part:Part
        let displayed:Bool
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private struct Shade {
        let visual:SleepWindDownVisual
        let preview:Bool
        weak var view:UIView?
    }
    private struct Photo {
        let scene:AmbientScene
        let source:String
        let image:ObjectIdentifier
        weak var view:UIView?
    }
    private struct Film {
        let name:String
        weak var view:UIView?
        weak var layer:AVPlayerLayer?
        weak var player:AVQueuePlayer?
    }
    enum LayoutPart:Hashable {case clock,start,viewport}
    private struct LayoutMount {
        let part:LayoutPart
        weak var view:UIView?
        let seconds:Int?
        let text:String?
        let preparation:SleepDisplayedPreparation?
        let intent:AmbientPlaybackControlIntent?
        let lowLight:Bool
    }
    struct LayoutProof {
        let clockID:UUID
        let startID:UUID
        let viewportID:UUID
        let scrollID:ObjectIdentifier
        let detailsID:UUID
        let frames:[CGRect]
        func sameFixed(as other:LayoutProof)->Bool {
            guard clockID==other.clockID,startID==other.startID,viewportID==other.viewportID,
                  scrollID==other.scrollID,detailsID==other.detailsID,frames.count==other.frames.count else {return false}
            return zip(frames,other.frames).allSatisfy {first,second in
                abs(first.minX-second.minX)<=2 && abs(first.minY-second.minY)<=2 &&
                    abs(first.width-second.width)<=2 && abs(first.height-second.height)<=2
            }
        }
    }
    private var layouts:[UUID:LayoutMount]=[:]
    func layout(_ part:LayoutPart,id:UUID,view:UIView?,seconds:Int?=nil,text:String?=nil,
                preparation:SleepDisplayedPreparation?=nil,intent:AmbientPlaybackControlIntent?=nil,lowLight:Bool=false) {
        if let view {
            layouts[id]=LayoutMount(part:part,view:view,seconds:seconds,text:text,
                preparation:preparation,intent:intent,lowLight:lowLight)
        } else {layouts[id]=nil}
    }
    struct Source:Equatable {
        let name:String
        let nativeView:ObjectIdentifier
        let content:ObjectIdentifier
        let player:ObjectIdentifier?
    }
    private var controls:[UUID:Control]=[:]
    private var shades:[UUID:Shade]=[:]
    private var photos:[UUID:Photo]=[:]
    private var films:[ObjectIdentifier:Film]=[:]
    func control(_ part:Part,id:UUID,view:UIView?,displayed:Bool,action:@escaping @MainActor ()->Bool) {
        if let view {controls[id]=Control(part:part,displayed:displayed,view:view,action:action)}
        else {controls[id]=nil}
    }
    func shade(id:UUID,view:UIView?,visual:SleepWindDownVisual,preview:Bool) {
        if let view {shades[id]=Shade(visual:visual,preview:preview,view:view)}
        else {shades[id]=nil}
    }
    func photo(id:UUID,view:UIView?,scene:AmbientScene,source:String,image:ObjectIdentifier) {
        if let view {photos[id]=Photo(scene:scene,source:source,image:image,view:view)}
        else {photos[id]=nil}
    }
    func video(name:String,view:UIView,layer:AVPlayerLayer,player:AVQueuePlayer) {
        films[ObjectIdentifier(layer)]=Film(name:name,view:view,layer:layer,player:player)
    }
    func removeVideo(layer:AVPlayerLayer) {films[ObjectIdentifier(layer)]=nil}
    var diagnostic:String {
        let controlsDetail=controls.values.map{"\($0.part) displayed=\($0.displayed):"+NativeSmokeScrollVisibility.describe($0.view)}.sorted().joined(separator:"; ")
        let shadeDetail=shades.values.map{"preview=\($0.preview):"+NativeSmokeScrollVisibility.describe($0.view)}.sorted().joined(separator:"; ")
        let layoutDetail=layouts.values.map{"\($0.part) lowLight=\($0.lowLight):"+NativeSmokeScrollVisibility.describe($0.view)}.sorted().joined(separator:"; ")
        return "controls=\(controls.count) "+controlsDetail+" shades=\(shades.count) "+shadeDetail+" photos=\(photos.count) films=\(films.count) layout=\(layouts.count) "+layoutDetail
    }
    private func owned(_ view:UIView?,window:UIWindow,cover:UIViewController)->Bool {
        guard let view,let root=cover.viewIfLoaded else {return false}
        return view.window===window && view.isDescendant(of:root) && window.isKeyWindow &&
            !window.isHidden && window.windowScene?.activationState == .foregroundActive &&
            window.rootViewController?.presentedViewController===cover && cover.presentedViewController==nil &&
            !cover.isBeingPresented && !cover.isBeingDismissed
    }
    func action(_ part:Part,displayed:Bool,window:UIWindow,cover:UIViewController,
                reveal:Bool=true)->(@MainActor ()->Bool)? {
        let matches=controls.values.filter{$0.part==part && owned($0.view,window:window,cover:cover)}
        guard matches.count==1,let value=matches.first,value.displayed==displayed,let view=value.view,
              (!reveal || NativeSmokeScrollVisibility.reveal(view)),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return value.action
    }
    func fixedLayoutAbsent(window:UIWindow,cover:UIViewController)->Bool {
        !layouts.values.contains{owned($0.view,window:window,cover:cover)}
    }
    /// Measure actual native text (not a fabricated 44pt text frame), and
    /// require all fixed controls to remain fully visible outside the one
    /// settings scroll viewport. The preview button must actually be in it.
    func actualLayout(preparation:SleepDisplayedPreparation,intent:AmbientPlaybackControlIntent,
                      preview:Bool,window:UIWindow,cover:UIViewController)->LayoutProof? {
        let ownedLayouts=layouts.filter{owned($0.value.view,window:window,cover:cover)}
        func unique(_ part:LayoutPart)->(UUID,LayoutMount)? {
            let values=ownedLayouts.filter{$0.value.part==part}
            guard values.count==1,let value=values.first else {return nil}
            return (value.key,value.value)
        }
        let details=controls.filter{$0.value.part == .details && owned($0.value.view,window:window,cover:cover)}
        let previews=controls.filter{$0.value.part == .preview && owned($0.value.view,window:window,cover:cover)}
        guard ownedLayouts.count==3,details.count==1,previews.count==1,
              let detail=details.first,detail.value.displayed,let detailView=detail.value.view,
              let previewControl=previews.first,previewControl.value.displayed==preview,let previewView=previewControl.value.view,
              let clock=unique(.clock),let clockView=clock.1.view,
              let start=unique(.start),let startView=start.1.view,
              let viewport=unique(.viewport),let viewportView=viewport.1.view,
              clock.1.seconds==preparation.minutes*60,
              clock.1.text==SleepRoutine.label(seconds:Double(preparation.minutes*60)),
              start.1.preparation==preparation,start.1.intent==intent,!intent.includesSchedule,intent.action == .start,
              start.1.lowLight==preview,
              NativeSmokeScrollVisibility.visible(startView),NativeSmokeScrollVisibility.visible(detailView),
              NativeSmokeScrollVisibility.visible(viewportView),NativeSmokeScrollVisibility.visible(previewView) else {return nil}
        let clockRect=clockView.convert(clockView.bounds,to:window)
        guard clockView.bounds.width>=98,clockView.bounds.height>=38,
              window.bounds.insetBy(dx:-1,dy:-1).contains(clockRect) else {return nil}
        var ancestor:UIView?=clockView
        while let view=ancestor {
            guard !view.isHidden,view.alpha>0.01,
                  !view.clipsToBounds || view.convert(view.bounds,to:window).insetBy(dx:-1,dy:-1).contains(clockRect) else {return nil}
            ancestor=view.superview
        }
        var parent=previewView.superview
        while let view=parent,!(view is UIScrollView) {parent=view.superview}
        guard let scroll=parent as? UIScrollView,
              !clockView.isDescendant(of:scroll),!startView.isDescendant(of:scroll),
              !detailView.isDescendant(of:scroll) else {return nil}
        let startRect=startView.convert(startView.bounds,to:window)
        let detailRect=detailView.convert(detailView.bounds,to:window)
        let viewportRect=viewportView.convert(viewportView.bounds,to:window)
        let scrollRect=scroll.convert(scroll.bounds,to:window)
        let previewRect=previewView.convert(previewView.bounds,to:window)
        guard startRect.width>=44,startRect.height>=44,detailRect.width>=44,detailRect.height>=44,
              viewportRect.height>=139,
              clockRect.maxY<=startRect.minY+1,startRect.maxY<=detailRect.minY+1,
              detailRect.maxY<=viewportRect.minY+1,
              scrollRect.insetBy(dx:-2,dy:-2).contains(viewportRect),
              viewportRect.insetBy(dx:-2,dy:-2).contains(scrollRect),
              viewportRect.insetBy(dx:-1,dy:-1).contains(previewRect) else {return nil}
        return LayoutProof(clockID:clock.0,startID:start.0,viewportID:viewport.0,
            scrollID:ObjectIdentifier(scroll),detailsID:detail.key,
            frames:[clockRect,startRect,detailRect,viewportRect])
    }
    func actualShade(_ visual:SleepWindDownVisual,preview:Bool,window:UIWindow,cover:UIViewController)->UUID? {
        let matches=shades.filter{owned($0.value.view,window:window,cover:cover)}
        guard matches.count==1,let (id,value)=matches.first,value.visual==visual,value.preview==preview,
              let view=value.view,NativeSmokeScrollVisibility.visible(view) else {return nil}
        let rect=view.convert(view.bounds,to:window)
        guard rect.width>=window.bounds.width*0.9,rect.height>=window.bounds.height*0.9 else {return nil}
        return id
    }
    func source(scene:AmbientScene,window:UIWindow,cover:UIViewController)->Source? {
        let visiblePhotos=photos.values.filter{owned($0.view,window:window,cover:cover)}
        let visibleFilms=films.values.filter{owned($0.view,window:window,cover:cover)}
        if visiblePhotos.count==1,visibleFilms.isEmpty,let photo=visiblePhotos.first,
           photo.scene==scene,let view=photo.view,NativeSmokeScrollVisibility.visible(view) {
            return Source(name:photo.source,nativeView:ObjectIdentifier(view),content:photo.image,player:nil)
        }
        guard visiblePhotos.isEmpty,visibleFilms.count==1,let video=visibleFilms.first,
              let view=video.view,let layer=video.layer,let player=video.player,
              layer.player===player,layer.isReadyForDisplay,layer.opacity>=0.99,player.rate>0,
              player.isMuted,player.volume==0,NativeSmokeScrollVisibility.visible(view),
              video.name=="\(scene.rawValue)-live-loop.mp4" ||
                (scene == .rain && ["rain-live-loop.mp4","rain-portrait-live-loop.mp4"].contains(video.name)) else {return nil}
        return Source(name:video.name,nativeView:ObjectIdentifier(view),content:ObjectIdentifier(layer),player:ObjectIdentifier(player))
    }
}
#endif

/// Mounted actual dimmer branches, actual readout and actual status Text.
/// No observer creates a timer, changes a model, or pretends a policy
/// calculation alone is a rendered timeline/clock.
@MainActor final class SleepEffectiveDimmingSmoke {
    static let shared=SleepEffectiveDimmingSmoke()
    struct ClockMount:Equatable {
        let deadline:Date?
        let stage:SleepNightJourneyStage
        let status:String
    }
    private var periodic:[UUID:Date]=[:]
    private var steady:[UUID:Date]=[:]
    private var timelines:[UUID:SleepTimelineProjection]=[:]
    private var clocks:[UUID:ClockMount]=[:]
    private var adjustmentMenus:[UUID:[Date]]=[:]
    func observeAdjustmentMenu(id:UUID,targets:[Date]) {adjustmentMenus[id]=targets.isEmpty ? nil:targets}
    func adjustmentMenuContains(_ target:Date)->Bool {adjustmentMenus.values.contains(where:{$0.contains(target)})}
    func adjustmentTimelineMatches(projection:SleepTimelineProjection,periodicBranch:Bool)->Bool {
        guard let deadline=projection.deadline,timelines.values.contains(projection) else {return false}
        return dimMatches(deadline:deadline,periodicBranch:periodicBranch)
    }
    func observeDim(id:UUID,deadline:Date?,periodicBranch:Bool) {
        if periodicBranch {periodic[id]=deadline}
        else {steady[id]=deadline}
    }
    func removeDim(id:UUID,periodicBranch:Bool) {
        if periodicBranch {periodic[id]=nil}
        else {steady[id]=nil}
    }
    func observeTimeline(id:UUID,value:SleepTimelineProjection) {timelines[id]=value}
    func removeTimeline(id:UUID) {timelines[id]=nil}
    func observeClock(id:UUID,value:ClockMount) {clocks[id]=value}
    func removeClock(id:UUID) {clocks[id]=nil}
    enum Phase:Hashable {case original,positive,constant,restored}
    private var verifiedMainClocks:[Phase:ClockMount]=[:]
    private func expectedClock(deadline:Date,stage:SleepNightJourneyStage)->ClockMount {
        // The independent fixture has actual positive-gain dual playback.
        // Expected strings are the normal active main readout for these
        // ordered listening/dimming phases, not substitute mounted evidence.
        ClockMount(deadline:deadline,stage:stage,status:stage == .listening ? "夜旅进行中":stage.subtitle)
    }
    private func dimMatches(deadline:Date,periodicBranch:Bool)->Bool {
        if periodicBranch {return periodic.values.contains(deadline) && steady.isEmpty}
        return steady.values.contains(deadline) && periodic.isEmpty
    }
    func diagnostics(deadline:Date?,stage:SleepNightJourneyStage)->String {
        "timelineCount=\(timelines.count) clockCount=\(clocks.count) periodicCount=\(periodic.count) steadyCount=\(steady.count) verifiedMainPhases=\(verifiedMainClocks.count) matchingClock=\(clocks.values.contains(where:{$0.deadline==deadline && $0.stage==stage})) matchingPeriodicDeadline=\(deadline.map{periodic.values.contains($0)} ?? false) matchingSteadyDeadline=\(deadline.map{steady.values.contains($0)} ?? false)"
    }
    func matches(projection:SleepTimelineProjection,stage:SleepNightJourneyStage,
                 periodicBranch:Bool,phase:Phase)->Bool {
        // On compact portrait Dashboard intentionally REPLACES the main
        // clock with its utility. Preserve the actual same-deadline main
        // Text/branch proof from the preceding ordered real display phases;
        // now require the actual mounted utility timeline and dim branch.
        guard let deadline=projection.deadline,timelines.values.contains(projection),
              verifiedMainClocks[phase]==expectedClock(deadline:deadline,stage:stage) else {return false}
        return dimMatches(deadline:deadline,periodicBranch:periodicBranch)
    }
    #if targetEnvironment(simulator)
    func verifyMainClockPhases(sound:AmbientSound,bridge:PureControlsCaptureBridge,
                               unchanged:()->Bool) async -> Bool {
        let category="SleepTimelineSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let defaults=UserDefaults.standard
        guard let deadline=sound.sleepTimer.deadline,
              defaults.double(forKey:"appearance.sleepDim")==0.24,
              defaults.double(forKey:"sleep.dimFinal")==0.78,
              defaults.bool(forKey:"sleep.autoDim"),defaults.integer(forKey:"sleep.dimLead")==10,
              unchanged() else {bridge.fail("main dim clock initial state missing",category:category);return false}
        verifiedMainClocks.removeAll()
        defer {
            defaults.set(0.24,forKey:"appearance.sleepDim")
            defaults.set(0.78,forKey:"sleep.dimFinal")
            defaults.set(10,forKey:"sleep.dimLead")
        }
        func verify(_ phase:Phase,stage:SleepNightJourneyStage,periodicBranch:Bool,
                    base:Double,final:Double,lead:Int) async -> Bool {
            let wanted=expectedClock(deadline:deadline,stage:stage)
            guard await bridge.wait(seconds:20,condition:{
                self.clocks.values.contains(wanted) && self.dimMatches(deadline:deadline,periodicBranch:periodicBranch) &&
                    defaults.double(forKey:"appearance.sleepDim")==base &&
                    defaults.double(forKey:"sleep.dimFinal")==final && defaults.integer(forKey:"sleep.dimLead")==lead &&
                    defaults.bool(forKey:"sleep.autoDim") && unchanged()
            }) else {
                let exactClock=self.clocks.values.contains(wanted)
                let exactDim=self.dimMatches(deadline:deadline,periodicBranch:periodicBranch)
                let choicesMatch=defaults.double(forKey:"appearance.sleepDim")==base &&
                    defaults.double(forKey:"sleep.dimFinal")==final && defaults.integer(forKey:"sleep.dimLead")==lead &&
                    defaults.bool(forKey:"sleep.autoDim")
                // OSLog interpolation uses an escaping autoclosure. Read
                // the nonescaping predicate synchronously on its actor first.
                let independentState=unchanged()
                let diagnostics=self.diagnostics(deadline:deadline,stage:stage)
                log.error("actual main dim evidence: \(diagnostics,privacy:.public) exactClock=\(exactClock) exactDim=\(exactDim) choicesMatch=\(choicesMatch) independentState=\(independentState)")
                bridge.fail("ordered main clock or actual dim branch missing",category:category);return false
            }
            // Record only the actual matching mounted Text, never an inferred
            // stage or a value from an unmounted policy/view.
            guard let observed=clocks.values.first(where:{$0==wanted}) else {return false}
            verifiedMainClocks[phase]=observed
            return true
        }
        guard await verify(.original,stage:.listening,periodicBranch:true,base:0.24,final:0.78,lead:10) else {return false}
        defaults.set(20,forKey:"sleep.dimLead")
        guard await verify(.positive,stage:.dimming,periodicBranch:true,base:0.24,final:0.78,lead:20) else {return false}
        defaults.set(0.60,forKey:"appearance.sleepDim")
        defaults.set(0.50,forKey:"sleep.dimFinal")
        guard await verify(.constant,stage:.listening,periodicBranch:false,base:0.60,final:0.50,lead:20) else {return false}
        defaults.set(0.24,forKey:"appearance.sleepDim")
        defaults.set(0.78,forKey:"sleep.dimFinal")
        defaults.set(10,forKey:"sleep.dimLead")
        guard await verify(.restored,stage:.listening,periodicBranch:true,base:0.24,final:0.78,lead:10) else {return false}
        log.notice("actual main clock and dimmer verified all four ordered visual phases before compact utility")
        return true
    }
    #endif
}
#endif

#if DEBUG && targetEnvironment(simulator)
/// Actual native shade and sill gradient measurements. Only the existing
/// dim schedule produces samples; this observer creates no clock or view.
@MainActor final class SnowSillDimSmoke {
    static let shared=SnowSillDimSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-snow-sill")}
    private struct Shade {
        weak var view:UIView?
        let visual:SleepWindDownVisual
    }
    private struct Sill {
        weak var view:UIView?
        let region:SnowBedroomPolicy.SillRegion
        let attenuation:Double
    }
    private var shades:[UUID:Shade]=[:]
    private var sills:[UUID:Sill]=[:]
    func shade(id:UUID,view:UIView?,visual:SleepWindDownVisual) {
        if let view {shades[id]=Shade(view:view,visual:visual)} else {shades[id]=nil}
    }
    func sill(id:UUID,view:UIView?,region:SnowBedroomPolicy.SillRegion,attenuation:Double) {
        if let view {sills[id]=Sill(view:view,region:region,attenuation:attenuation)} else {sills[id]=nil}
    }
    private func frame(_ view:UIView)->CGRect? {
        guard let window=view.window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              view.bounds.width>0,view.bounds.height>0 else {return nil}
        return view.convert(view.bounds,to:window)
    }
    private func sameFrame(_ a:CGRect,_ b:CGRect)->Bool {
        abs(a.minX-b.minX)<=2.5 && abs(a.minY-b.minY)<=2.5 &&
            abs(a.width-b.width)<=2.5 && abs(a.height-b.height)<=2.5
    }
    func sample(viewport:CGRect,opening:SnowBedroomPolicy.Aperture,
                composition:SnowBedroomPolicy.Composition,enabled:Bool,base:Double,final:Double)->Bool {
        guard shades.count==1,let shade=shades.values.first,let shadeView=shade.view,
              let shadeFrame=frame(shadeView),sameFrame(shadeFrame,viewport) else {return false}
        if !enabled {
            return shade.visual.stage == .resting && abs(shade.visual.dim-base)<0.001 && sills.isEmpty
        }
        guard shade.visual.stage == .dimming,sills.count==1,let sill=sills.values.first,
              let view=sill.view,let actual=frame(view),
              let expected=SnowBedroomPolicy.sillRegion(width:Double(viewport.width),height:Double(viewport.height),composition:composition),
              sill.region==expected else {return false}
        let target=CGRect(x:viewport.minX+CGFloat(expected.x),y:viewport.minY+CGFloat(expected.y),
                          width:CGFloat(expected.width),height:CGFloat(expected.height))
        let exterior=CGRect(x:viewport.minX+CGFloat(opening.x),y:viewport.minY+CGFloat(opening.y),
                            width:CGFloat(opening.width),height:CGFloat(opening.height))
        let alpha=SleepWindDownPolicy.sillAttenuation(visual:shade.visual,base:base,final:final,enabled:enabled,eligible:true)
        return alpha>=0.10 && abs(sill.attenuation-alpha)<0.001 && sameFrame(actual,target) &&
            actual.minY>exterior.maxY && !actual.intersects(exterior)
    }
    var diagnostic:String {
        "shades=\(shades.count) visual=\(String(describing:shades.values.first?.visual)) sills=\(sills.count) region=\(String(describing:sills.values.first?.region)) alpha=\(String(describing:sills.values.first?.attenuation))"
    }
}
#endif

/// The background gradually darkens from the one shared sound deadline.
/// No UIScreen brightness change, system settings or separate wake timer.
struct SleepDimmingLayer:View {
    @Bindable var sound:AmbientSound
    var bedroomSillComposition:SnowBedroomPolicy.Composition?=nil
    var finalDimPreview:SleepWindDownVisual?=nil
    @AppStorage("appearance.sleepDim") private var base=0.24
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimFinal") private var final=0.78
    @AppStorage("sleep.dimLead") private var lead=10
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @AppStorage("appearance.economyRendering") private var economy=false
    @AppStorage("appearance.cinematicMotion") private var cinematic=true
    #if DEBUG
    @State private var dimmerSmokeID=UUID()
    #endif
    var body:some View {
        Group {
            if let start=SleepWindDownPolicy.firstDimmingUpdate(deadline:sound.sleepTimer.deadline,now:.now,
                           enabled:autoDim,foreground:phase == .active,fadeMinutes:lead,base:base,final:final) {
                // A future periodic schedule draws once now and starts regular
                // updates only at the actual visual fade boundary.
                TimelineView(.periodic(from:start,by:1)) {time in
                    shade(remaining:sound.sleepTimer.remaining(at:time.date),completed:false)
                }
                #if DEBUG
                .onAppear {
                    if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {
                        SleepEffectiveDimmingSmoke.shared.observeDim(id:dimmerSmokeID,deadline:sound.sleepTimer.deadline,periodicBranch:true)
                    }
                }
                .onChange(of:sound.sleepTimer.deadline) {_,deadline in
                    // The real scheduled branch may stay mounted when a
                    // relative cutoff is replaced by the explicit exact one
                    // within one UI update. Observe its current real deadline.
                    if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {
                        SleepEffectiveDimmingSmoke.shared.observeDim(id:dimmerSmokeID,deadline:deadline,periodicBranch:true)
                    }
                }
                .onDisappear {SleepEffectiveDimmingSmoke.shared.removeDim(id:dimmerSmokeID,periodicBranch:true)}
                #endif
            } else {
                shade(remaining:sound.sleepTimer.isActive ? sound.sleepTimer.remaining(at:.now):nil,
                      completed:sound.sleepCompletedAt != nil)
                #if DEBUG
                .onAppear {
                    if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {
                        SleepEffectiveDimmingSmoke.shared.observeDim(id:dimmerSmokeID,deadline:sound.sleepTimer.deadline,periodicBranch:false)
                    }
                }
                .onChange(of:sound.sleepTimer.deadline) {_,deadline in
                    if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {
                        SleepEffectiveDimmingSmoke.shared.observeDim(id:dimmerSmokeID,deadline:deadline,periodicBranch:false)
                    }
                }
                .onDisappear {SleepEffectiveDimmingSmoke.shared.removeDim(id:dimmerSmokeID,periodicBranch:false)}
                #endif
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
    private func shade(remaining:Double?,completed:Bool)->some View {
        let original=SleepWindDownPolicy.visual(base:base,final:final,enabled:autoDim,fadeMinutes:lead,
                                               remaining:remaining,completed:completed)
        let preview=phase == .active && sound.sleepTimer.deadline==nil && !sound.hasPlaybackRequest &&
            sound.sleepCompletedAt==nil ? finalDimPreview:nil
        let visual=preview ?? original
        let local=SleepWindDownPolicy.sillAttenuation(visual:visual,base:base,final:final,enabled:autoDim,
            eligible:bedroomSillComposition != nil && phase == .active && !reduceMotion && !economy &&
                cinematic && !ProcessInfo.processInfo.isLowPowerModeEnabled)
        return ZStack {
            // Preserve the existing global darkness and its exact animation.
            Color.black.opacity(visual.dim)
                .animation(MotionPolicy.allowsElaborate(enabled:cinematic,reduceMotion:reduceMotion,economy:economy,
                                                        lowPower:ProcessInfo.processInfo.isLowPowerModeEnabled)
                           ? .easeInOut(duration:0.8):nil,value:visual.dim)
                .animation(nil,value:preview != nil)
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if SleepFinalDimPreviewSmoke.requested {
                        NativeControlMountProbe(minimum:1) {id,view in
                            SleepFinalDimPreviewSmoke.shared.shade(id:id,view:view,visual:visual,preview:preview != nil)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if SnowSillDimSmoke.requested {
                        NativeControlMountProbe(minimum:1) {id,view in
                            SnowSillDimSmoke.shared.shade(id:id,view:view,visual:visual)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
            if let composition=bedroomSillComposition,local>0 {
                SnowBedroomSillShade(composition:composition,attenuation:local)
            }
        }
    }
}

/// The existing dimmer owns this tiny, noninteractive gradient. Its
/// geometry is entirely inside the physical sill, never the exterior.
private struct SnowBedroomSillShade:View {
    let composition:SnowBedroomPolicy.Composition
    let attenuation:Double
    var body:some View {
        GeometryReader {geometry in
            if let region=SnowBedroomPolicy.sillRegion(width:Double(geometry.size.width),
                                                       height:Double(geometry.size.height),composition:composition) {
                LinearGradient(stops:[.init(color:.clear,location:0),
                                      .init(color:.black.opacity(attenuation),location:0.20),
                                      .init(color:.black.opacity(attenuation),location:0.80),
                                      .init(color:.clear,location:1)],
                               startPoint:.top,endPoint:.bottom)
                    .frame(width:CGFloat(region.width),height:CGFloat(region.height))
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if SnowSillDimSmoke.requested {
                            NativeControlMountProbe(minimum:1) {id,view in
                                SnowSillDimSmoke.shared.sill(id:id,view:view,region:region,attenuation:attenuation)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                    .position(x:CGFloat(region.x+region.width/2),y:CGFloat(region.y+region.height/2))
                    .transition(.identity)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct SleepWindDownSettings:View {
    let sound:AmbientSound
    let accent:Color
    var finalDimPreviewDisclosure:UUID?=nil
    var finalDimPreviewAction:(@MainActor (UUID)->Bool)?=nil
    var onFinalDimPreviewDismiss:((UUID)->Void)?=nil
    @State private var disclosureID=UUID()
    private var finalDimPreviewActive:Bool {finalDimPreviewDisclosure==disclosureID}
    @AppStorage("appearance.sleepDim") private var base=0.24
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimFinal") private var final=0.78
    @AppStorage("sleep.dimLead") private var lead=10
    @AppStorage("sleep.blankOnComplete") private var blank=false
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.quietWindow") private var manualQuiet=false
    @State private var expanded=false

    private var projection:SleepTimelineProjection {
        SleepTimelineProjection(timer:sound.sleepTimer,completedAt:sound.sleepCompletedAt,draftMinutes:minutes,
            autoDim:autoDim,dimLead:lead,quietLead:sound.sleepNightWindowMinutes,fadeSeconds:sound.sleepFadeSeconds,
            manualQuiet:manualQuiet,restored:sound.hasRestoredCurrentSleepWindow,baseDim:base,finalDim:final)
    }

    var body:some View {
        DisclosureGroup(isExpanded:$expanded) {
            VStack(alignment:.leading,spacing:10) {
                SleepTimelineReadout(projection:projection,accent:accent)
                    #if DEBUG
                    .onAppear {
                        guard ProcessInfo.processInfo.arguments.contains("--preview-night-timeline"),
                              projection.context == .active,let deadline=sound.sleepTimer.deadline,
                              projection.deadline == deadline,projection.duration == sound.sleepTimer.duration,
                              projection.boundaries.last?.date == deadline,
                              projection.boundaries.flatMap(\.events) == [.start,.dim,.quiet,.fade,.stop],
                              sound.isPlaying else {return}
                        Logger(subsystem:"com.focushaven.study",category:"SleepTimelineSmoke")
                            .notice("night timeline mounted with actual deadline and five ordered boundaries")
                    }
                    #endif
                Toggle("助眠最后阶段自动渐暗",isOn:$autoDim).tint(accent)
                if autoDim {
                    Picker("最后阶段",selection:$lead) {
                        ForEach(SleepWindDownPolicy.fadeOptions,id:\.self) {v in Text("\(v) 分钟").tag(v)}
                    }
                    HStack {
                        Text("最终暗度").font(.caption)
                        Slider(value:$final,in:0.5...0.85).tint(accent).accessibilityLabel("助眠最终背景暗度")
                        Text("\(Int(final*100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    if let action=finalDimPreviewAction,
                       finalDimPreviewDisclosure==nil || finalDimPreviewActive {
                        let apply: @MainActor ()->Bool = {action(disclosureID)}
                        Button {_=apply()} label: {
                            Label(finalDimPreviewActive ? "恢复原背景亮度":"预览最终暗度",
                                  systemImage:finalDimPreviewActive ? "arrow.uturn.backward":"moon.haze.fill")
                                .font(.caption.weight(.medium)).frame(maxWidth:.infinity,minHeight:44)
                        }.buttonStyle(.glass).tint(accent)
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if SleepFinalDimPreviewSmoke.requested {
                                    NativeScrollableControlProbe {id,view in
                                        SleepFinalDimPreviewSmoke.shared.control(.preview,id:id,view:view,
                                            displayed:finalDimPreviewActive,action:apply)
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                        if finalDimPreviewActive {
                            Text("亮度预览 · 尚未开始助眠").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    if !SleepWindDownPolicy.hasEffectiveDimming(base:base,final:final,enabled:autoDim) {
                        Text("当前暗度不低于最终暗度，背景保持当前亮度。")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
                SleepNightWindowPicker(sound:sound).tint(accent)
                Toggle("结束时进入纯黑屏",isOn:$blank).tint(accent)
                Text("自动静听只关画面，声音继续；结束纯黑仅限助眠全屏，轻触恢复。")
                    .font(.caption2).foregroundStyle(.secondary)
            }.padding(.top,7)
        } label: {
            Label("渐暗与结束方式",systemImage:"moon.haze.fill")
                .font(.subheadline.weight(.medium))
        }.tint(accent)
        .onChange(of:expanded) {_,visible in if !visible {onFinalDimPreviewDismiss?(disclosureID)}}
        .onDisappear {onFinalDimPreviewDismiss?(disclosureID)}
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {expanded=true}
            #if targetEnvironment(simulator)
            if SleepFinalDimPreviewSmoke.requested,SleepFinalDimPreviewSmoke.shared.fixtureOpening {expanded=true}
            #endif
        }
        #endif
    }
}

/// A tiny schedule inside the expanded settings only. Absolute local times
/// remain valid without another periodic timeline, timer or background wake.
private struct SleepTimelineReadout:View {
    let projection:SleepTimelineProjection
    let accent:Color
    @Environment(\.dynamicTypeSize) private var dynamicType
    #if DEBUG
    @State private var timelineSmokeID=UUID()
    #endif

    var body:some View {
        VStack(alignment:.leading,spacing:5) {
            Text(projection.heading).font(.caption.weight(.semibold)).foregroundStyle(accent)
                .accessibilityHint(Text(projection.scheduleExplanation))
                #if DEBUG
                .onChange(of:projection.heading,initial:true) {_,title in
                    if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline"),
                       projection.context == .active,projection.deadline != nil,
                       title=="本次夜旅 · 当前安排" {
                        Logger(subsystem:"com.focushaven.study",category:"SleepTimelineSmoke")
                            .notice("actual timeline Text presents current arrangement not recorded history")
                    }
                }
                #endif
            GeometryReader {geometry in
                let inset=min(5,geometry.size.width/2)
                let span=max(0,geometry.size.width-2*inset)
                ZStack {
                    Capsule().fill(.white.opacity(0.15)).frame(height:2)
                    ForEach(projection.boundaries) {point in
                        Circle().fill(accent.opacity(point.events.contains(.stop) ? 1:0.65))
                            .frame(width:point.events.contains(.stop) ? 8:6,height:point.events.contains(.stop) ? 8:6)
                            .position(x:inset+span*CGFloat(point.fraction),y:geometry.size.height/2)
                    }
                }
            }.frame(height:14).accessibilityHidden(true)
            ForEach(projection.boundaries) {point in
                let layout=dynamicType.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading,spacing:2)):
                    AnyLayout(HStackLayout(alignment:.firstTextBaseline,spacing:6))
                layout {
                    Text(projection.boundaryTitle(point)).font(.caption.weight(.medium))
                        #if DEBUG
                        .onChange(of:projection.boundaryTitle(point),initial:true) {_,title in
                            if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline"),
                               projection.context == .active,point.events.contains(.stop),
                               let deadline=projection.deadline,point.date==deadline,title=="停声截止" {
                                Logger(subsystem:"com.focushaven.study",category:"SleepTimelineSmoke")
                                    .notice("actual timeline cutoff row labels the same absolute deadline not a completed event")
                            }
                        }
                        #endif
                    if !dynamicType.isAccessibilitySize {Spacer(minLength:2)}
                    Text(timeLabel(point)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }.accessibilityElement(children:.combine)
            }
            if projection.restored {
                Text("已为本次恢复背景，本次不再自动静听。")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            if projection.manualQuiet {
                Text("手动静听已隐藏画面，自动安排仍独立。")
                    .font(.caption2).foregroundStyle(.secondary)
            } else if projection.dimMayBeHidden {
                Text("自动静听后的渐暗不会显示；声音仍按原时间渐弱。")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.bottom,4)
        .accessibilityElement(children:.contain)
        .accessibilityLabel("夜旅时间线")
        #if DEBUG
        .onChange(of:projection,initial:true) {_,value in
            if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {
                SleepEffectiveDimmingSmoke.shared.observeTimeline(id:timelineSmokeID,value:value)
            }
        }
        .onDisappear {SleepEffectiveDimmingSmoke.shared.removeTimeline(id:timelineSmokeID)}
        #endif
    }
    private func timeLabel(_ point:SleepTimelineProjection.Boundary)->String {
        if let date=point.date {
            return JourneyEndpoint.timeLabel(date,relativeTo:projection.start ?? date)
        }
        if point.offset==0 {return "开始时"}
        let seconds=Int(point.offset),minutes=seconds/60,remainder=seconds%60
        if minutes==0 {return "开始后 \(remainder) 秒"}
        return remainder==0 ? "开始后 \(minutes) 分钟":"开始后 \(minutes) 分 \(remainder) 秒"
    }
}

struct SleepNightWindowPicker:View {
    let sound:AmbientSound
    var body:some View {
        Picker("夜旅自动静听",selection:Binding(get:{sound.sleepNightWindowMinutes},
                                                   set:{sound.setSleepNightWindowMinutes($0)})) {
            ForEach(SleepNightWindowState.leadOptions,id:\.self) { minutes in
                Text(minutes == 0 ? "关闭": "最后 \(minutes) 分钟").tag(minutes)
            }
        }
    }
}

/// An automatic window can be dismissed for this deadline without writing
/// the manual quiet preference or changing playback.
struct SleepNightWindowRestoreButton:View {
    let sound:AmbientSound
    let accent:Color
    var body:some View {
        Button {sound.restoreSleepNightWindow()} label: {
            Image(systemName:"photo").font(.headline).frame(width:42,height:42)
                .foregroundStyle(accent)
        }.buttonStyle(.glass)
            .accessibilityLabel("本次恢复背景")
    }
}

struct SleepWindDownQuickMenu:View {
    let accent:Color
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimLead") private var lead=10
    @AppStorage("sleep.blankOnComplete") private var blank=false
    var body:some View {
        Menu {
            Toggle("自动渐暗",isOn:$autoDim)
            Picker("渐暗阶段",selection:$lead) {
                ForEach(SleepWindDownPolicy.fadeOptions,id:\.self) {v in Text("\(v) 分钟").tag(v)}
            }
            Toggle("结束时纯黑屏",isOn:$blank)
        } label: {
            Image(systemName:"moon.haze.fill").font(.caption)
                .foregroundStyle(autoDim ? accent:.white.opacity(0.65)).padding(8)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
            .accessibilityLabel("渐暗与结束方式")
    }
}

/// Explicit opt-in. The black app screen is only shown for a naturally
/// completed deadline, and a single touch dismisses that exact event.
#if DEBUG && targetEnvironment(simulator)
/// The genuine mounted 44pt inspection / close / restore controls in the
/// production curtain. No alternate fixture view or simulated clock.
@MainActor final class SleepStopReceiptSmoke {
    static let shared=SleepStopReceiptSmoke()
    enum Part:Hashable {case inspect,close,restore}
    private struct Mount {
        let part:Part
        let receipt:SleepStopReceipt
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,view:UIView?,part:Part,receipt:SleepStopReceipt,
                 action:@escaping @MainActor ()->Bool) {
        if let view {mounts[id]=Mount(part:part,receipt:receipt,view:view,action:action)}
        else {mounts[id]=nil}
    }
    func action(_ part:Part,receipt:SleepStopReceipt)->(@MainActor ()->Bool)? {
        let candidates=mounts.values.filter{$0.part==part}
        guard candidates.count==1,let item=candidates.first,item.receipt==receipt,
              let view=item.view,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.action
    }
    private struct Fields {
        let receipt:SleepStopReceipt
        weak var view:UIView?
    }
    private var fields:[UUID:Fields]=[:]
    func observeFields(id:UUID,view:UIView?,receipt:SleepStopReceipt) {
        if let view {fields[id]=Fields(receipt:receipt,view:view)} else {fields[id]=nil}
    }
    func fieldsVisible(receipt:SleepStopReceipt)->Bool {
        guard fields.count==1,let item=fields.values.first,item.receipt==receipt,
              let view=item.view else {return false}
        return NativeSmokeScrollVisibility.visible(view)
    }
    var fieldsAbsent:Bool {fields.isEmpty}
    var absent:Bool {mounts.isEmpty && fieldsAbsent}
}
#endif

struct SleepCompletionCurtain:View {
    let receipt:SleepStopReceipt?
    let currentReceipt:@MainActor ()->SleepStopReceipt?
    let dismiss:@MainActor ()->Void
    @Environment(\.scenePhase) private var phase
    @State private var selected:SleepStopReceipt?
    @State private var generation=UUID()
    @State private var mounted=false

    private var visibleReceipt:SleepStopReceipt? {
        guard phase == .active,let selected,selected==receipt else {return nil}
        return selected
    }

    @MainActor @discardableResult private func inspect(_ displayed:SleepStopReceipt,generation token:UUID)->Bool {
        guard mounted,generation==token,phase == .active,selected==nil,currentReceipt()==displayed else {return false}
        selected=displayed
        return true
    }
    @MainActor @discardableResult private func close(_ displayed:SleepStopReceipt,generation token:UUID,restore:Bool)->Bool {
        guard mounted,generation==token,phase == .active,selected==displayed,currentReceipt()==displayed else {return false}
        selected=nil
        generation=UUID()
        if restore {dismiss()}
        return true
    }
    private func invalidateInspection() {
        selected=nil
        generation=UUID()
    }

    var body:some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let displayed=visibleReceipt {
                receiptPage(displayed,generation:generation)
            } else {
                // Preserve the original single-touch restoration by default.
                Button(action:dismiss) {
                    Color.black.ignoresSafeArea().overlay {
                        Text("轻触恢复").font(.caption2).foregroundStyle(.white.opacity(0.15))
                    }
                }.buttonStyle(.plain).ignoresSafeArea()
                    .accessibilityLabel("助眠已结束，恢复界面")
                    .accessibilityHint("仅恢复显示，不会重新播放环境音")
                    .accessibilityAddTraits(.isButton)
                if let displayed=receipt,phase == .active {
                    VStack {
                        Spacer()
                        inspectButton(displayed,generation:generation)
                    }.padding(.bottom,24)
                }
            }
        }
        .accessibilityElement(children:.contain)
        .accessibilityAddTraits(.isModal)
        .onAppear {mounted=true}
        .onDisappear {mounted=false;invalidateInspection()}
        .onChange(of:receipt) {_,_ in invalidateInspection()}
        .onChange(of:phase) {_,value in if value != .active {invalidateInspection()}}
        .onReceive(NotificationCenter.default.publisher(for:UIWindow.didResignKeyNotification)) {_ in invalidateInspection()}
        .transaction {$0.animation=nil}
    }

    private func inspectButton(_ value:SleepStopReceipt,generation token:UUID)->some View {
        Button {inspect(value,generation:token)} label: {
            Text("查看停声回执")
                .font(.system(.subheadline,design:.rounded))
                .foregroundStyle(.white.opacity(0.48))
                .padding(.horizontal,16).frame(minWidth:44,minHeight:44)
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityHint("保持黑屏，仅查看原定停声时刻与当前环境音状态")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
                    NativeControlMountProbe {id,view in
                        SleepStopReceiptSmoke.shared.observe(id:id,view:view,part:.inspect,receipt:value) {
                            inspect(value,generation:token)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }

    private func receiptPage(_ value:SleepStopReceipt,generation token:UUID)->some View {
        GeometryReader {geometry in
            ScrollView {
                VStack(spacing:16) {
                    Image(systemName:"moon.stars").font(.system(size:22))
                        .foregroundStyle(.white.opacity(0.48)).accessibilityHidden(true)
                    Text("今夜已停声")
                        .font(.system(.title2,design:.rounded).weight(.medium))
                        .foregroundStyle(.white.opacity(0.70))
                    VStack(spacing:5) {
                        Text("原定停声时刻")
                            .font(.system(.subheadline,design:.rounded))
                            .foregroundStyle(.white.opacity(0.48))
                        Text(value.scheduledCutoff,format:.dateTime.month().day().hour().minute())
                            .font(.system(.title3,design:.rounded).weight(.medium))
                            .foregroundStyle(.white.opacity(0.68))
                        Text("当前环境音已停止")
                            .font(.system(.footnote,design:.rounded))
                            .foregroundStyle(.white.opacity(0.48))
                    }.accessibilityElement(children:.combine)
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
                            NativeControlMountProbe(minimum:1) {id,view in
                                SleepStopReceiptSmoke.shared.observeFields(id:id,view:view,receipt:value)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                    receiptButton(value,generation:token,restore:false)
                    receiptButton(value,generation:token,restore:true)
                }.multilineTextAlignment(.center)
                    .padding(24).frame(maxWidth:.infinity)
                    .frame(minHeight:geometry.size.height)
            }.scrollIndicators(.hidden)
        }
    }

    private func receiptButton(_ value:SleepStopReceipt,generation token:UUID,restore:Bool)->some View {
        Button {close(value,generation:token,restore:restore)} label: {
            Text(restore ? "恢复界面":"继续黑屏")
                .font(.system(.body,design:.rounded))
                .foregroundStyle(.white.opacity(restore ? 0.50:0.72))
                .padding(.horizontal,24).frame(minWidth:44,minHeight:44)
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityHint(restore ? "仅恢复显示，不会重新播放环境音":"关闭回执，不恢复窗景")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
                    NativeControlMountProbe {id,view in
                        SleepStopReceiptSmoke.shared.observe(id:id,view:view,part:restore ? .restore:.close,receipt:value) {
                            close(value,generation:token,restore:restore)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
}
