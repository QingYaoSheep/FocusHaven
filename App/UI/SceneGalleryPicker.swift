import SwiftUI
import UIKit
import ImageIO

#if DEBUG && targetEnvironment(simulator)
/// Actual first-view decoded thumbnail branches and the native entry/close
/// controls. No test-only gallery, fake photo, or hidden button invocation.
@MainActor final class SceneGalleryFirstLookSmoke {
    static let shared=SceneGalleryFirstLookSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-window-glance")}
    private struct Photo {
        weak var view:UIView?
        let scene:AmbientScene
        let selected:Bool
    }
    private struct Action {
        weak var view:UIView?
        let action:@MainActor ()->Void
        var requestID:UUID?=nil
        var activeSleep=false
    }
    private var photos:[UUID:Photo]=[:]
    private var entries:[UUID:Action]=[:]
    private var closes:[UUID:Action]=[:]
    func photo(id:UUID,view:UIView?,scene:AmbientScene,selected:Bool) {
        if let view {photos[id]=Photo(view:view,scene:scene,selected:selected)}
        else {photos[id]=nil}
    }
    func entry(id:UUID,view:UIView?,requestID:UUID?=nil,activeSleep:Bool=false,action:@escaping @MainActor ()->Void) {
        if let view {entries[id]=Action(view:view,action:action,requestID:requestID,activeSleep:activeSleep)} else {entries[id]=nil}
    }
    func close(id:UUID,view:UIView?,action:@escaping @MainActor ()->Void) {
        if let view {closes[id]=Action(view:view,action:action)} else {closes[id]=nil}
    }
    private func visibleAction(_ actions:[UUID:Action])->(@MainActor ()->Void)? {
        guard actions.count==1,let item=actions.values.first,let view=item.view,
              view.window?.isKeyWindow==true,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.action
    }
    var openAction:(@MainActor ()->Void)? {visibleAction(entries)}
    var activeSleepOpenAction:(@MainActor ()->Void)? {
        guard entries.count==1,entries.values.first?.requestID != nil,entries.values.first?.activeSleep==true else {return nil}
        return visibleAction(entries)
    }
    var closeAction:(@MainActor ()->Void)? {visibleAction(closes)}
    var dismissed:Bool {photos.isEmpty && closes.isEmpty}
    var diagnostic:String {
        let cards=photos.values.map {item in
            item.scene.rawValue+":selected=\(item.selected) "+NativeSmokeScrollVisibility.describe(item.view)
        }.sorted().joined(separator:" | ")
        let closeDetails=closes.values.map{NativeSmokeScrollVisibility.describe($0.view)}.joined(separator:" | ")
        return "photos=\(photos.count) closeMounts=\(closes.count) closeVisible=\(closeAction != nil) [\(cards)] close=[\(closeDetails)]"
    }
    func cardsVisible(selected:AmbientScene,other:AmbientScene)->Bool {
        guard closeAction != nil else {return false}
        let visible=photos.values.filter {item in
            guard let view=item.view else {return false}
            return view.window?.isKeyWindow==true && NativeSmokeScrollVisibility.visible(view)
        }
        return visible.contains(where:{$0.scene==selected && $0.selected}) &&
            visible.contains(where:{$0.scene==other && !$0.selected})
    }
    var firstLookReady:Bool {
        guard closeAction != nil else {return false}
        let visible=photos.values.filter {item in
            guard let view=item.view else {return false}
            return view.window?.isKeyWindow==true && NativeSmokeScrollVisibility.visible(view)
        }
        return visible.contains(where:{$0.scene == .rain && $0.selected}) &&
            visible.contains(where:{$0.scene == .window && !$0.selected})
    }
}
#endif

#if DEBUG && targetEnvironment(simulator)
/// Real existing Dashboard utility and picker mounts for the new portrait
/// desk. The action reuses the identical production Picker binding.
@MainActor final class StudyDeskPerspectiveNativeSmoke {
    static let shared=StudyDeskPerspectiveNativeSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--cabin-tone-token")}
    enum Part:Hashable {case open,close,music,enter,leave,clock,goal,current,next,remaining,pause,coverMusic}
    private struct ActionMount {
        weak var view:UIView?
        let action:@MainActor ()->Bool
        var text:String?=nil
        var seconds:Int?=nil
        var intent:FocusPrimaryControlIntent?=nil
    }
    private struct ChoiceMount {
        weak var view:UIView?
        let displayed:TrainSeatPerspective
        let canDesk:Bool
        let action:@MainActor (TrainSeatPerspective)->Bool
    }
    private var mounts:[Part:[UUID:ActionMount]]=[:]
    private var choices:[UUID:ChoiceMount]=[:]
    func observe(_ part:Part,id:UUID,view:UIView?,text:String?=nil,seconds:Int?=nil,
                 intent:FocusPrimaryControlIntent?=nil,action:@escaping @MainActor ()->Bool) {
        if let view {mounts[part,default:[:]][id]=ActionMount(view:view,action:action,text:text,seconds:seconds,intent:intent)}
        else {mounts[part]?[id]=nil}
    }
    func choice(id:UUID,view:UIView?,displayed:TrainSeatPerspective,canDesk:Bool,
                action:@escaping @MainActor (TrainSeatPerspective)->Bool) {
        if let view {choices[id]=ChoiceMount(view:view,displayed:displayed,canDesk:canDesk,action:action)}
        else {choices[id]=nil}
    }
    private func owns(_ view:UIView,window:UIWindow,root:UIViewController)->Bool {
        guard view.window===window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              window.rootViewController===root,root.presentedViewController==nil,
              let rootView=root.viewIfLoaded,view.isDescendant(of:rootView) else {return false}
        return true
    }
    typealias Action = @MainActor ()->Bool
    typealias Choose = @MainActor (TrainSeatPerspective)->Bool
    func action(_ part:Part,window:UIWindow,root:UIViewController)->(UUID,Action)? {
        guard let entries=mounts[part],entries.count==1,let item=entries.first,
              let view=item.value.view,owns(view,window:window,root:root),
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return (item.key,item.value.action)
    }
    func choice(displayed:TrainSeatPerspective,window:UIWindow,root:UIViewController)->Choose? {
        guard choices.count==1,let item=choices.values.first,item.displayed==displayed,item.canDesk,
              let view=item.view,owns(view,window:window,root:root),
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.action
    }
    struct CoverMount {
        let id:UUID
        let rect:CGRect
        let text:String?
        let seconds:Int?
        let intent:FocusPrimaryControlIntent?
        let action:Action
    }
    func cover(_ part:Part,window:UIWindow,owner:UIViewController)->CoverMount? {
        guard window.isKeyWindow,!window.isHidden,window.windowScene?.activationState == .foregroundActive,
              window.rootViewController?.presentedViewController===owner,
              !owner.isBeingPresented,!owner.isBeingDismissed,owner.presentedViewController==nil,
              let root=owner.viewIfLoaded,root.window===window else {return nil}
        let entries=(mounts[part] ?? [:]).filter{_,entry in
            guard let view=entry.view else {return false}
            return view.window===window && view.isDescendant(of:root)
        }
        guard entries.count==1,let entry=entries.first,let view=entry.value.view else {return nil}
        let actual=view.convert(view.bounds,to:window)
        if [.clock,.goal,.current,.next].contains(part) {
            guard actual.width>=1,actual.height>=1,window.bounds.contains(actual),
                  !view.isHidden,view.alpha>0.01 else {return nil}
            var parent=view.superview
            while let item=parent {
                guard !item.isHidden,item.alpha>0.01 else {return nil}
                if item.clipsToBounds,!item.convert(item.bounds,to:window).contains(actual) {return nil}
                parent=item.superview
            }
        } else if !NativeSmokeScrollVisibility.visible(view) {return nil}
        return CoverMount(id:entry.key,rect:actual,text:entry.value.text,seconds:entry.value.seconds,
                          intent:entry.value.intent,action:entry.value.action)
    }
    var choiceAbsent:Bool {choices.isEmpty}
    var diagnostic:String {
        let actions=mounts.flatMap {part,entries in
            entries.values.map {"\(part):"+NativeSmokeScrollVisibility.describe($0.view)}
        }.sorted().joined(separator:"; ")
        return "choices=\(choices.count) "+NativeSmokeScrollVisibility.describe(choices.values.first?.view)+"; "+actions
    }
}
#endif

/// Existing, independently prepared portrait and landscape photographic
/// plates. The source is always the bundled, credited derivative, not a
/// remote video frame, an uncropped camera original or a running scene.
enum GalleryArtworkAspect:String,CaseIterable {
    case portrait,landscape
    var title:String {self == .portrait ? "竖幅":"横幅"}
}

private struct GalleryArtworkInspection {
    let id=UUID()
    let scene:AmbientScene
    let aspect:GalleryArtworkAspect
    let highDefinition:Bool
    let resource:String
    let sourcePixels:CGSize
    let image:UIImage

    static func resource(scene:AmbientScene,aspect:GalleryArtworkAspect,highDefinition:Bool)->String? {
        let normal="photo-\(scene.rawValue)-\(aspect.rawValue)"
        let preferred="photo-hd-\(scene.rawValue)-\(aspect.rawValue)"
        if highDefinition,Bundle.main.url(forResource:preferred,withExtension:"jpg") != nil {return preferred}
        return Bundle.main.url(forResource:normal,withExtension:"jpg") != nil ? normal:nil
    }
    @MainActor static func load(scene:AmbientScene,aspect:GalleryArtworkAspect,highDefinition:Bool)->Self? {
        guard let resource=Self.resource(scene:scene,aspect:aspect,highDefinition:highDefinition),
              let url=Bundle.main.url(forResource:resource,withExtension:"jpg"),
              let source=CGImageSourceCreateWithURL(url as CFURL,nil),
              let properties=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],
              let rawWidth=(properties[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let rawHeight=(properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              rawWidth.isFinite,rawHeight.isFinite,rawWidth>0,rawHeight>0 else {return nil}
        let orientation=(properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        guard (1...8).contains(orientation) else {return nil}
        let rotated=(5...8).contains(orientation)
        let pixels=CGSize(width:CGFloat(rotated ? rawHeight:rawWidth),height:CGFloat(rotated ? rawWidth:rawHeight))
        guard aspect == .portrait ? pixels.height>pixels.width:pixels.width>pixels.height else {return nil}
        // One bounded bitmap on explicit inspection, released on return.
        // This is not the live-photo cache or another media decoder.
        let options:[CFString:Any]=[
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceThumbnailMaxPixelSize:1536,
            kCGImageSourceShouldCacheImmediately:true
        ]
        guard let decoded=CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary),
              decoded.width>0,decoded.height>0,max(decoded.width,decoded.height)<=1536 else {return nil}
        let ratio=Double(decoded.width)/Double(decoded.height)
        let originalRatio=Double(pixels.width/pixels.height)
        guard abs(ratio/originalRatio-1)<0.005 else {return nil}
        return Self(scene:scene,aspect:aspect,highDefinition:highDefinition,resource:resource,
                    sourcePixels:pixels,image:UIImage(cgImage:decoded))
    }
    func fit(in viewport:CGSize)->CGSize {
        guard viewport.width>0,viewport.height>0,image.size.width>0,image.size.height>0 else {return .zero}
        let scale=min(viewport.width/image.size.width,viewport.height/image.size.height)
        return CGSize(width:image.size.width*scale,height:image.size.height*scale)
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Native evidence for the actual existing picker, independent of old
/// gallery first-look receipts. No preview renderer or fake image.
@MainActor final class GalleryArtworkSmoke {
    static let shared=GalleryArtworkSmoke()
    enum Part:Equatable {case inspect,select,portrait,landscape,back}
    private struct Action {
        let part:Part
        let scene:AmbientScene
        let snapshot:UUID?
        weak var view:UIView?
        let action:@MainActor ()->Void
    }
    private struct Picture {
        let snapshot:UUID
        let scene:AmbientScene
        let aspect:GalleryArtworkAspect
        let resource:String
        let source:CGSize
        let decoded:CGSize
        weak var view:UIView?
    }
    private struct Viewport {
        let snapshot:UUID
        weak var view:UIView?
    }
    private var actions:[UUID:Action]=[:]
    private var pictures:[UUID:Picture]=[:]
    private var viewports:[UUID:Viewport]=[:]
    func control(id:UUID,view:UIView?,part:Part,scene:AmbientScene,snapshot:UUID?=nil,
                 action:@escaping @MainActor ()->Void) {
        if let view {actions[id]=Action(part:part,scene:scene,snapshot:snapshot,view:view,action:action)}
        else {actions[id]=nil}
    }
    func picture(id:UUID,view:UIView?,snapshot:UUID,scene:AmbientScene,aspect:GalleryArtworkAspect,
                 resource:String,source:CGSize,decoded:CGSize) {
        if let view {pictures[id]=Picture(snapshot:snapshot,scene:scene,aspect:aspect,resource:resource,
                                            source:source,decoded:decoded,view:view)}
        else {pictures[id]=nil}
    }
    func viewport(id:UUID,view:UIView?,snapshot:UUID) {
        if let view {viewports[id]=Viewport(snapshot:snapshot,view:view)} else {viewports[id]=nil}
    }
    func action(_ part:Part,scene:AmbientScene,window:UIWindow,snapshot:UUID?=nil)->(@MainActor ()->Void)? {
        let matches=actions.values.filter {$0.part==part && $0.scene==scene && $0.snapshot==snapshot}
        guard matches.count==1,let match=matches.first,let view=match.view,view.window===window,
              window.isKeyWindow,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return match.action
    }
    func ready(scene:AmbientScene,aspect:GalleryArtworkAspect,window:UIWindow)->UUID? {
        guard pictures.count==1,viewports.count==1,let p=pictures.values.first,let v=viewports.values.first,
              p.snapshot==v.snapshot,p.scene==scene,p.aspect==aspect,
              p.resource=="photo-\(scene.rawValue)-\(aspect.rawValue)" ||
              p.resource=="photo-hd-\(scene.rawValue)-\(aspect.rawValue)",
              let photo=p.view,let area=v.view,photo.window===window,area.window===window,
              window.isKeyWindow,!window.isHidden,NativeSmokeScrollVisibility.visible(photo),
              p.source.width>0,p.source.height>0,p.decoded.width>0,p.decoded.height>0 else {return nil}
        let rect=photo.convert(photo.bounds,to:window),viewport=area.convert(area.bounds,to:window)
        guard window.bounds.contains(viewport),viewport.contains(rect),rect.width>70,rect.height>70,
              aspect == .portrait ? p.source.height>p.source.width:p.source.width>p.source.height else {return nil}
        let sourceRatio=p.source.width/p.source.height
        let decodedRatio=p.decoded.width/p.decoded.height
        guard abs(decodedRatio/sourceRatio-1)<0.005 else {return nil}
        let scale=min(viewport.width/p.decoded.width,viewport.height/p.decoded.height)
        guard abs(rect.width-p.decoded.width*scale)<1.5,abs(rect.height-p.decoded.height*scale)<1.5,
              abs(rect.midX-viewport.midX)<1.5,abs(rect.midY-viewport.midY)<1.5,
              action(.back,scene:scene,window:window,snapshot:p.snapshot) != nil else {return nil}
        return p.snapshot
    }
    var previewAbsent:Bool {
        pictures.isEmpty && viewports.isEmpty && actions.values.allSatisfy{$0.snapshot==nil}
    }
}
#endif

/// Small, verified photographic stills. Loading previews never starts a video decoder.
@MainActor enum SceneThumbnailCache {
    private static let cache: NSCache<NSString,UIImage> = {
        let c=NSCache<NSString,UIImage>()
        c.countLimit=9; c.totalCostLimit=5*1024*1024
        return c
    }()
    static func purge() { cache.removeAllObjects() }
    static func image(_ scene: AmbientScene,highDefinition:Bool) -> UIImage? {
        let name=highDefinition ? "preview-hd-\(scene.rawValue)":"preview-\(scene.rawValue)"
        let key=name as NSString
        if let cached=cache.object(forKey:key) { return cached }
        guard let url=Bundle.main.url(forResource:name,withExtension:"jpg") ?? Bundle.main.url(forResource:"preview-\(scene.rawValue)",withExtension:"jpg"),
              let image=UIImage(contentsOfFile:url.path) else { return nil }
        cache.setObject(image,forKey:key,cost:480*288*4)
        return image
    }
}

struct SceneThumbnailTile: View {
    let scene: AmbientScene
    let selected: Bool
    var compact = false
    var motion = true
    var selectionNamespace: Namespace.ID?
    var sleepGalleryEvidence=false
    var departureEntryEvidence=false
    @AppStorage("appearance.hdScenes") private var hdScenes=true
    @AppStorage("rain.bundledVideo") private var rainVideo=true
    private var hd:Bool {HDScenePolicy.photo(sceneKey:scene.rawValue,enabled:hdScenes,rainVideo:rainVideo)}
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            GeometryReader { geometry in
                let size=geometry.size
                if let photo=SceneThumbnailCache.image(scene,highDefinition:hd) {
                    Image(uiImage:photo).resizable().scaledToFill()
                        .frame(width:size.width,height:size.height).clipped()
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if compact,departureEntryEvidence,ProcessInfo.processInfo.arguments.contains("--departure-board-token") {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    RoutineDepartureWindowNativeSmoke.shared.photo(id:id,view:view,scene:scene,size:photo.size)
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                            if !compact,(SceneGalleryFirstLookSmoke.requested || (sleepGalleryEvidence &&
                                ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom"))) {
                                NativeControlMountProbe {id,view in
                                    SceneGalleryFirstLookSmoke.shared.photo(id:id,view:view,scene:scene,selected:selected)
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                } else {
                    LinearGradient(colors:[scene.accent.opacity(0.40),.black],startPoint:.top,endPoint:.bottom)
                }
            }
            LinearGradient(colors:[.black.opacity(compact ? 0.43 : 0.12),.clear,.black.opacity(0.82)],
                           startPoint:.top,endPoint:.bottom)
            HStack(spacing:compact ? 5:8) {
                Image(systemName:scene.symbol)
                Text(scene.title).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength:0)
                if selected {
                    Image(systemName:"checkmark.circle.fill")
                        .font(compact ? .caption2:.subheadline.weight(.semibold))
                        .foregroundStyle(scene.accent)
                        .contentTransition(motion ? .symbolEffect(.replace):.identity)
                }
            }.font(compact ? .caption.weight(.semibold):.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(compact ? 8:12)
        }
        .frame(height:compact ? 52:106)
        .overlay(alignment:.topTrailing) {
            if hd {
                Text(scene == .rain ? "高清":"4K")
                    .font(.system(size:compact ? 8:10,weight:.semibold,design:.rounded))
                    .padding(.horizontal,5).padding(.vertical,3)
                    .background(.black.opacity(0.45),in:Capsule()).foregroundStyle(.white)
                    .padding(5)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:compact ? 16:20))
        .overlay {
            let shape=RoundedRectangle(cornerRadius:compact ? 16:20)
            if selected {
                if motion,let selectionNamespace {
                    shape.strokeBorder(scene.accent.opacity(0.95),lineWidth:1.6)
                        .matchedGeometryEffect(id:"scene-selection-border",in:selectionNamespace)
                } else {
                    shape.strokeBorder(scene.accent.opacity(0.95),lineWidth:1.6)
                }
            } else {
                shape.strokeBorder(.white.opacity(0.12),lineWidth:0.8)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A separate, explicit choice in the existing scene picker. Normal scene
/// tiles keep their original audio-following behavior.
struct VisualOnlyWindowMenu:View {
    @Bindable var sound:AmbientSound
    @Binding var sceneKey:String
    let owner:FocusWorkspaceMode
    @Environment(\.scenePhase) private var scenePhase
    @State private var rejected=false

    var body:some View {
        let visual=AmbientScene(rawValue:sceneKey) ?? .rain
        if let request=sound.visualOnlyWindowRequest(owner:owner,visual:visual),
           let currentSource=AmbientScene(rawValue:request.intent.sourceKey) {
            Menu {
                Section(request.intent.awaitingResume ?
                        "保留待恢复的\(currentSource.title)；直到恢复跟随背景":
                        "保留\(currentSource.title)；直到恢复跟随背景") {
                    ForEach(AmbientScene.allCases.filter{request.intent.allowsTarget($0.rawValue)}) {item in
                        Button(item.title,systemImage:item.symbol) {
                            let currentVisual=AmbientScene(rawValue:sceneKey) ?? .rain
                            guard scenePhase == .active,
                                  sound.preserveSoundForWindow(request,owner:owner,visual:currentVisual,target:item) else {
                                rejected=true;return
                            }
                            // The same existing shared visual selection, not
                            // a new media-choice or audio-following action.
                            sceneKey=item.rawValue
                            rejected=false
                        }
                    }
                }
            } label: {
                Label("只换窗景 · 保持环境音",systemImage:"photo.on.rectangle")
                    .font(.caption.weight(.medium)).frame(minHeight:44)
            }
            .accessibilityHint("原环境声音保持独立，直到在音景选择恢复跟随背景。不启动或恢复声音。")
            if rejected {
                Text("当前声音或场景已变化，请重新选择。")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

/// The new persistent selection is still a local visual preference. Only
/// the currently mounted menu in the real foreground window can choose it.
@MainActor private final class TrainStudyDeskMenuOwner:ObservableObject {
    struct Lease:Equatable {
        let token:UUID
        let window:ObjectIdentifier
        let presenter:ObjectIdentifier
    }
    @Published private(set) var token:UUID?
    private weak var view:UIView?
    func attach(_ candidate:UIView) {
        if candidate.window != nil && (view !== candidate || token==nil) {view=candidate;token=UUID()}
    }
    func detach(_ candidate:UIView) {
        if view===candidate {view=nil;token=nil}
    }
    func current()->Lease? {
        guard let token,let view,let window=view.window,window.isKeyWindow,!window.isHidden,
              UIApplication.shared.applicationState == .active,
              window.windowScene?.activationState == .foregroundActive,
              var presenter=window.rootViewController else {return nil}
        while let next=presenter.presentedViewController {
            guard !next.isBeingDismissed,let root=next.viewIfLoaded,view.isDescendant(of:root) else {return nil}
            presenter=next
        }
        guard let root=presenter.viewIfLoaded,view.isDescendant(of:root) else {return nil}
        return Lease(token:token,window:ObjectIdentifier(window),presenter:ObjectIdentifier(presenter))
    }
    var canUseDesk:Bool {
        guard current() != nil,let window=view?.window,
              window.windowScene?.effectiveGeometry.interfaceOrientation.isPortrait==true else {return false}
        let defaults=UserDefaults.standard
        guard (defaults.string(forKey:"workspace.mode") ?? FocusWorkspaceMode.focus.rawValue)==FocusWorkspaceMode.focus.rawValue,
              (defaults.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue)==AmbientScene.rain.rawValue,
              !defaults.bool(forKey:"focus.quietWindow"),!defaults.bool(forKey:"rain.useVideo"),
              !defaults.bool(forKey:"rain.useBilibili"),
              (defaults.object(forKey:"appearance.trainJourney") as? Bool ?? true) else {return false}
        return TrainStudyDeskPolicy.region(width:Double(window.bounds.width),height:Double(window.bounds.height)) != nil
    }
}
@MainActor private struct TrainStudyDeskOwnerProbe:UIViewRepresentable {
    let owner:TrainStudyDeskMenuOwner
    final class Probe:UIView {
        weak var owner:TrainStudyDeskMenuOwner?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            Task { @MainActor [weak self] in
                guard let self else {return}
                if self.window != nil {self.owner?.attach(self)} else {self.owner?.detach(self)}
            }
        }
    }
    func makeUIView(context:Context)->Probe {
        let view=Probe();view.owner=owner;view.isUserInteractionEnabled=false;view.backgroundColor = .clear
        return view
    }
    func updateUIView(_ view:Probe,context:Context) {view.owner=owner}
    static func dismantleUIView(_ view:Probe,coordinator:()) {
        let owner=view.owner
        Task { @MainActor [weak view] in if let view {owner?.detach(view)} }
    }
}

/// One local train-interior choice shared by home and fullscreen gallery.
struct TrainSeatPerspectiveMenu:View {
    let scene:AmbientScene
    let hasLocal:Bool
    @AppStorage("appearance.trainJourney") private var trainJourney=true
    @AppStorage("appearance.trainSeatPerspective") private var perspectiveKey=TrainSeatPerspective.rightSeat.rawValue
    @AppStorage("rain.useVideo") private var localVideo=false
    @AppStorage("rain.useBilibili") private var onlineVideo=false
    @AppStorage("rain.localMoviePresentation") private var localPresentation=LocalMoviePresentation.complete.rawValue
    @StateObject private var deskOwner=TrainStudyDeskMenuOwner()
    @discardableResult private func choosePerspective(_ raw:String,displayed:TrainSeatPerspective,
                                                     lease:TrainStudyDeskMenuOwner.Lease?)->Bool {
        let target=TrainSeatPerspective(stored:raw)
        let actual=TrainSeatPerspective(stored:UserDefaults.standard.string(forKey:"appearance.trainSeatPerspective") ?? "")
        if target == .studyDesk || displayed == .studyDesk || actual == .studyDesk {
            guard let lease,deskOwner.current()==lease,actual==displayed,
                  target != .studyDesk || deskOwner.canUseDesk else {return false}
        }
        perspectiveKey=target.rawValue
        return true
    }
    var body:some View {
        let available=TrainJourneyPolicy.framesOfflineRain(enabled:trainJourney,quiet:false,sceneKey:scene.rawValue,
                                                            localVideo:localVideo,onlineVideo:onlineVideo) ||
            TrainJourneyPolicy.framesLocalRain(enabled:trainJourney,quiet:false,sceneKey:scene.rawValue,
                                                localVideo:localVideo,localFileExists:hasLocal,onlineVideo:onlineVideo,
                                                presentation:LocalMoviePresentation(stored:localPresentation))
        if available {
            let displayed=TrainSeatPerspective(stored:perspectiveKey),lease=deskOwner.current()
            let canDesk=deskOwner.canUseDesk
            let effective=displayed == .studyDesk && !canDesk ? (localVideo ? TrainSeatPerspective.rightSeat:.windowFirst):displayed
            let title=displayed == .studyDesk && !canDesk ? "靠窗书桌 · 当前"+effective.title:displayed.title
            Menu {
                Picker("车厢视角",selection:Binding(get:{effective.rawValue},
                                                     set:{_ = choosePerspective($0,displayed:displayed,lease:lease)})) {
                    ForEach(TrainSeatPerspective.allCases.filter{canDesk || $0 != .studyDesk},id:\.rawValue) {choice in
                        Text(choice == .studyDesk ? "靠窗书桌 · 适合竖屏":choice.title).tag(choice.rawValue)
                    }
                }
            } label: {
                Label("车厢视角 · "+title,systemImage:"tram")
                    .font(.caption.weight(.medium)).frame(minHeight:44)
            }.tint(scene.accent)
             .accessibilityLabel("车厢视角")
             .accessibilityValue(title)
             .accessibilityHint("仅更改车内视角，不改变窗外画幅、声音或计时；书桌在可用竖屏保留，横屏显示纯窗")
             .background {
                 TrainStudyDeskOwnerProbe(owner:deskOwner).allowsHitTesting(false).accessibilityHidden(true)
             }
             #if DEBUG && targetEnvironment(simulator)
             .background {
                 if StudyDeskPerspectiveNativeSmoke.requested {
                     NativeScrollableControlProbe {id,view in
                         StudyDeskPerspectiveNativeSmoke.shared.choice(id:id,view:view,displayed:displayed,canDesk:canDesk) {choice in
                             choosePerspective(choice.rawValue,displayed:displayed,lease:lease)
                         }
                     }.allowsHitTesting(false).accessibilityHidden(true)
                 }
             }
             #endif
        }
    }
}

/// The same single source strip is used in the ordinary utility and in
/// the immersive gallery. It describes selection, not actual media readiness.
struct WindowSourceStatusLine:View {
    let source:WindowSourcePresentation
    var localFraming:String?=nil
    var automaticQuiet=false
    private var label:String {
        let title=source.kind == .quiet && automaticQuiet ? "夜旅静听 · 不渲染窗景":source.title
        return title+(source.kind == .local ? (localFraming.map{" · "+$0} ?? ""):"")
    }
    var body:some View {
        Label(label,systemImage:source.kind == .quiet ? "headphones":"viewfinder")
            .font(.caption).foregroundStyle(.secondary)
            .fixedSize(horizontal:false,vertical:true)
            .accessibilityLabel("窗景来源与画面状态")
            .accessibilityValue(label)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-window-glance") ||
                    ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") {
                    NativeControlMountProbe(minimum:1) {id,view in
                        WindowSourceStatusSmoke.shared.observe(id:id,view:view,source:source)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
}

#if DEBUG && targetEnvironment(simulator)
@MainActor final class WindowSourceStatusSmoke {
    static let shared=WindowSourceStatusSmoke()
    private struct Entry {weak var view:UIView?;let source:WindowSourcePresentation}
    private var entries:[UUID:Entry]=[:]
    func observe(id:UUID,view:UIView?,source:WindowSourcePresentation) {
        if let view {entries[id]=Entry(view:view,source:source)} else {entries[id]=nil}
    }
    func matches(_ kind:WindowSourcePresentation.Kind,videoSuppressed:Bool?=nil,
                 animatedPhoto:Bool?=nil,titleIncludes:String?=nil)->Bool {
        let live=entries.values.filter {item in
            guard let view=item.view,let window=view.window else {return false}
            return window.isKeyWindow && !window.isHidden &&
                window.windowScene?.activationState == .foregroundActive && view.bounds.width>0 && view.bounds.height>0
        }
        guard live.count==1,let value=live.first?.source,value.kind==kind,value.unavailable == .none else {return false}
        guard videoSuppressed==nil || value.videoSuppressed==videoSuppressed else {return false}
        if let animatedPhoto,value.animatedPhoto != animatedPhoto {return false}
        if let titleIncludes,!value.title.contains(titleIncludes) {return false}
        return true
    }
}
#endif

struct SceneGalleryPicker: View {
    let selected: AmbientScene
    let online: Bool
    let hasLocal: Bool
    let hasBilibili: Bool
    let motion: Bool
    @Binding var quiet: Bool
    @Binding var still: Bool
    let select: (AmbientScene)->Void
    let offlineRain: ()->Void
    let highQualityRain: ()->Void
    let localRain: ()->Void
    let bilibiliRain: ()->Void
    var showsTrainChoice=false
    var visualOnlyMenu:VisualOnlyWindowMenu?=nil
    var onWindowGlance:(()->Void)?=nil
    var onDestinationOnly:(()->Bool)?=nil
    var readingLampOn:Bool?=nil
    var onReadingLamp:((Bool)->Void)?=nil
    var rainGlassOn:Bool?=nil
    var onRainGlass:((Bool)->Bool)?=nil
    var coastalWindowOn:Bool?=nil
    var onCoastalWindow:((Bool)->Bool)?=nil
    // Explicit inspection-first sleep variant. All original Focus callers
    // retain their existing complete gallery and direct-select behavior.
    var sleepIdleUse:((AmbientScene)->Bool)?=nil
    var sleepPreservedSource:String?=nil
    // Inspection remains in the existing departure board. The explicit
    // close must not dismiss the board with the prepared journey.
    var departureInspection=false
    var onInspectionClose:(()->Void)?=nil
    @AppStorage("appearance.trainJourney") private var trainJourney=true
    @Environment(\.dismiss) private var dismiss
    @Namespace private var selectionGlass
    @AppStorage("appearance.hdScenes") private var hdScenes=true
    @AppStorage("appearance.photoScenes") private var sourcePhotos=true
    @AppStorage("rain.bundledVideo") private var sourceBundledRain=true
    @AppStorage("appearance.liveSceneVideos") private var sourceLiveVideos=true
    @AppStorage("appearance.economyRendering") private var sourceEconomy=false
    @Environment(\.scenePhase) private var sourcePhase
    @Environment(\.accessibilityReduceMotion) private var sourceReduceMotion
    @State private var sourceLowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var sourceThermal=ProcessInfo.processInfo.thermalState
    @State private var artworkInspection:GalleryArtworkInspection?
    @Environment(\.dynamicTypeSize) private var artworkType
    @AppStorage("rain.localMoviePresentation") private var localMoviePresentationKey=LocalMoviePresentation.complete.rawValue
    @AppStorage("rain.useVideo") private var selectedLocalMovie=false
    @AppStorage("rain.useBilibili") private var selectedOnlineMovie=false
    @AppStorage(LocalMoviePairSelection.defaultsKey) private var inspectionPairRaw=""
    private var localMoviePresentation:LocalMoviePresentation {LocalMoviePresentation(stored:localMoviePresentationKey)}
    private var localPresentationChoice:Binding<String> {
        Binding(get:{(showsTrainChoice ? localMoviePresentation:localMoviePresentation.ordinary).rawValue},
            set:{ raw in
                let chosen=LocalMoviePresentation(stored:raw)
                if showsTrainChoice {
                    localMoviePresentationKey=chosen.rawValue
                    if chosen.wantsCabin {trainJourney=true}
                } else {
                    localMoviePresentationKey=(localMoviePresentation.wantsCabin ? chosen.inCabin:chosen.ordinary).rawValue
                }
            })
    }
    private var sourceStatus:WindowSourcePresentation {
        .resolve(sceneKey:selected.rawValue,quiet:quiet,still:still,localSelected:selectedLocalMovie,
                 localAvailable:hasLocal,onlineSelected:selectedOnlineMovie,onlineAvailable:hasBilibili,
                 photos:sourcePhotos,bundledRain:sourceBundledRain,liveVideos:sourceLiveVideos,snowBedroom:false,
                 nativeVideoAllowed:BackgroundRenderBudget.videoAllowed(active:sourcePhase == .active,
                    reduceMotion:sourceReduceMotion,economy:sourceEconomy,lowPower:sourceLowPower,
                    thermalPressure:sourceThermal == .serious || sourceThermal == .critical))
    }
    #if DEBUG && targetEnvironment(simulator)
    private var departureGalleryEvidence:Bool {
        departureInspection && ProcessInfo.processInfo.arguments.contains("--departure-board-token")
    }
    #endif
    private func closeGallery() {
        if let onInspectionClose {onInspectionClose()} else {dismiss()}
    }
    private func chooseGalleryScene(_ scene:AmbientScene) {
        if sleepIdleUse != nil {inspectArtwork(scene);return}
        withAnimation(motion ? .spring(response:0.40,dampingFraction:1) : nil) {select(scene)}
    }
    private func useSleepArtwork(_ displayed:GalleryArtworkInspection) {
        guard !quiet,artworkInspection?.id==displayed.id,let sleepIdleUse,
              sleepIdleUse(displayed.scene) else {return}
        artworkInspection=nil
    }
    private func artworkHD(_ scene:AmbientScene)->Bool {
        HDScenePolicy.photo(sceneKey:scene.rawValue,enabled:hdScenes,rainVideo:sourceBundledRain)
    }
    private func inspectArtwork(_ scene:AmbientScene) {
        guard !quiet,artworkInspection==nil else {return}
        artworkInspection=GalleryArtworkInspection.load(scene:scene,aspect:.portrait,highDefinition:artworkHD(scene))
    }
    private func changeArtwork(_ displayed:GalleryArtworkInspection,to aspect:GalleryArtworkAspect) {
        guard !quiet,artworkInspection?.id==displayed.id,displayed.aspect != aspect,
              let next=GalleryArtworkInspection.load(scene:displayed.scene,aspect:aspect,
                                                      highDefinition:displayed.highDefinition) else {return}
        artworkInspection=next
    }
    private func closeArtwork(_ displayed:GalleryArtworkInspection) {
        guard artworkInspection?.id==displayed.id else {return}
        artworkInspection=nil
    }
    private func artworkAspectButton(_ displayed:GalleryArtworkInspection,_ aspect:GalleryArtworkAspect)->some View {
        Button {changeArtwork(displayed,to:aspect)} label: {
            Text(aspect.title).font(.subheadline.weight(.medium))
                .frame(maxWidth:.infinity,minHeight:44)
        }.buttonStyle(.glass)
            .tint(displayed.aspect == aspect ? displayed.scene.accent:.secondary)
            .accessibilityAddTraits(displayed.aspect == aspect ? .isSelected:[])
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if SceneGalleryFirstLookSmoke.requested || departureGalleryEvidence || (sleepIdleUse != nil && ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")) {
                    NativeControlMountProbe {id,view in
                        GalleryArtworkSmoke.shared.control(id:id,view:view,
                            part:aspect == .portrait ? .portrait:.landscape,scene:displayed.scene,snapshot:displayed.id) {
                            changeArtwork(displayed,to:aspect)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
    private func artworkHeader(_ displayed:GalleryArtworkInspection)->some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:3) {
                Text(displayed.scene.title).font(.headline).accessibilityAddTraits(.isHeader)
                Text("内置摄影 · 静态原画幅").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength:6)
            Button {closeArtwork(displayed)} label: {
                Label("返回窗景",systemImage:"chevron.left")
                    .font(.subheadline.weight(.medium)).frame(minWidth:44,minHeight:44)
            }.buttonStyle(.glass)
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if SceneGalleryFirstLookSmoke.requested || departureGalleryEvidence || (sleepIdleUse != nil && ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")) {
                        NativeControlMountProbe {id,view in
                            GalleryArtworkSmoke.shared.control(id:id,view:view,part:.back,scene:displayed.scene,snapshot:displayed.id) {
                                closeArtwork(displayed)
                            }
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }
    }
    private func artworkImage(_ displayed:GalleryArtworkInspection)->some View {
        GeometryReader {geometry in
            let fitted=displayed.fit(in:geometry.size)
            ZStack {
                Color.black
                Image(uiImage:displayed.image).resizable()
                    .frame(width:fitted.width,height:fitted.height)
                    .accessibilityLabel(displayed.scene.title+"，"+displayed.aspect.title+"静态摄影")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if SceneGalleryFirstLookSmoke.requested || departureGalleryEvidence || (sleepIdleUse != nil && ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")) {
                            NativeControlMountProbe(minimum:1) {id,view in
                                GalleryArtworkSmoke.shared.picture(id:id,view:view,snapshot:displayed.id,
                                    scene:displayed.scene,aspect:displayed.aspect,resource:displayed.resource,
                                    source:displayed.sourcePixels,decoded:displayed.image.size)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            }.frame(width:geometry.size.width,height:geometry.size.height)
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if SceneGalleryFirstLookSmoke.requested || departureGalleryEvidence || (sleepIdleUse != nil && ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")) {
                        NativeControlMountProbe(minimum:1) {id,view in
                            GalleryArtworkSmoke.shared.viewport(id:id,view:view,snapshot:displayed.id)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }
    }
    @ViewBuilder private func sleepArtworkUse(_ displayed:GalleryArtworkInspection)->some View {
        if sleepIdleUse != nil {
            Button {useSleepArtwork(displayed)} label: {
                Label(sleepPreservedSource==nil ? "使用此窗景":"只换此窗景",systemImage:"checkmark")
                    .font(.subheadline.weight(.medium)).frame(maxWidth:.infinity,minHeight:44)
            }.buttonStyle(.glass).tint(displayed.scene.accent)
                .disabled(sleepPreservedSource != nil && displayed.scene == selected)
                .accessibilityHint(sleepPreservedSource.map{"保留"+$0+"及当前停声时刻，原声音将保持独立直到恢复跟随背景"} ?? "只选择窗景，不开始播放或计时")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if departureGalleryEvidence || ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                        NativeControlMountProbe {id,view in
                            GalleryArtworkSmoke.shared.control(id:id,view:view,part:.select,
                                scene:displayed.scene,snapshot:displayed.id) {useSleepArtwork(displayed)}
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }
    }
    private func artworkPage(_ displayed:GalleryArtworkInspection)->some View {
        GeometryReader {geometry in
            if artworkType.isAccessibilitySize || geometry.size.height<265 {
                ScrollView {
                    VStack(spacing:10) {
                        artworkHeader(displayed)
                        HStack {artworkAspectButton(displayed,.portrait);artworkAspectButton(displayed,.landscape)}
                        artworkImage(displayed).frame(height:max(150,geometry.size.height-(sleepIdleUse == nil ? 136:188)))
                        sleepArtworkUse(displayed)
                        Text(sleepPreservedSource.map{"保留 "+$0+"；声音独立直到恢复跟随。预览不改变停声时刻。"} ??
                             (sleepIdleUse == nil ? "只看照片，不切换背景或环境音。":"预览不切换窗景；明确使用后才选择。")).font(.caption).foregroundStyle(.secondary)
                    }.padding(12)
                }
            } else {
                VStack(spacing:8) {
                    artworkHeader(displayed)
                    HStack {artworkAspectButton(displayed,.portrait);artworkAspectButton(displayed,.landscape)}
                    artworkImage(displayed)
                    sleepArtworkUse(displayed)
                    Text(sleepPreservedSource.map{"保留 "+$0+"；声音独立直到恢复跟随。预览不改变停声时刻。"} ??
                             (sleepIdleUse == nil ? "只看照片，不切换背景或环境音。":"预览不切换窗景；明确使用后才选择。")).font(.caption).foregroundStyle(.secondary)
                }.padding(12)
            }
        }.toolbar(.hidden,for:.navigationBar)
    }
    private var sceneChoiceGrid:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("选择窗景").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                if sleepIdleUse == nil {
                    Button {hdScenes.toggle()} label: {
                        Label(hdScenes ? "高清已开启":"标准画质",systemImage:hdScenes ? "4k.tv.fill":"tv")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal,8).frame(minHeight:44)
                    }.buttonStyle(.glass).accessibilityLabel("切换场景高清画质")
                }
            }
            Text(sleepPreservedSource.map{"先看原画幅，再只换窗景。保持 "+$0+"，不改变停声时刻。"} ??
                 (sleepIdleUse == nil ? "点照片选择窗景；点展开图标只看原画幅。":"先看摄影原画幅，再明确选择使用。不自动播放。"))
                .font(.caption).foregroundStyle(.secondary)
            GlassEffectContainer(spacing:10) {
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10) {
                    ForEach(AmbientScene.allCases) { scene in
                        ZStack(alignment:.topLeading) {
                        Button {chooseGalleryScene(scene)
                        } label: {
                            SceneThumbnailTile(scene:scene,selected:selected==scene,motion:motion,
                                               selectionNamespace:selectionGlass,sleepGalleryEvidence:sleepIdleUse != nil)
                        }.buttonStyle(.plain).accessibilityLabel(scene.title)
                            .accessibilityHint(sleepIdleUse == nil ? "选择窗景":"先看原画幅，再明确使用")
                            .accessibilityAddTraits(selected==scene ? .isSelected:[])
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if SceneGalleryFirstLookSmoke.requested || departureGalleryEvidence || (sleepIdleUse != nil && ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")) {
                                    NativeControlMountProbe {id,view in
                                        GalleryArtworkSmoke.shared.control(id:id,view:view,
                                            part:sleepIdleUse == nil ? .select:.inspect,scene:scene) {
                                            chooseGalleryScene(scene)
                                        }
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                                if sleepIdleUse == nil,GalleryArtworkInspection.resource(scene:scene,aspect:.portrait,
                                                                     highDefinition:artworkHD(scene)) != nil {
                                    Button {inspectArtwork(scene)} label: {
                                        Image(systemName:"arrow.up.left.and.arrow.down.right")
                                            .font(.system(size:15,weight:.medium)).frame(width:44,height:44)
                                            .contentShape(Rectangle())
                                    }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                                        .accessibilityLabel("查看"+scene.title+"摄影原画幅")
                                        .accessibilityHint("只预览，不切换窗景或声音")
                                        #if DEBUG && targetEnvironment(simulator)
                                        .background {
                                            if SceneGalleryFirstLookSmoke.requested || departureGalleryEvidence || (sleepIdleUse != nil && ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")) {
                                                NativeControlMountProbe {id,view in
                                                    GalleryArtworkSmoke.shared.control(id:id,view:view,part:.inspect,scene:scene) {
                                                        inspectArtwork(scene)
                                                    }
                                                }.allowsHitTesting(false).accessibilityHidden(true)
                                            }
                                        }
                                        #endif
                                }
                            }
                        .accessibilityElement(children:.contain)
                    }
                }
            }
        }
    }
    private var galleryHeader:some View {
        HStack(spacing:12) {
            Text(departureInspection ? "出发窗景":(sleepIdleUse == nil ? "沉浸场景":"助眠窗景")).font(.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength:8)
            Button {closeGallery()} label: {
                Text("完成").font(.subheadline.weight(.semibold))
                    .frame(minWidth:44,minHeight:44).contentShape(Rectangle())
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if SceneGalleryFirstLookSmoke.requested || departureGalleryEvidence || (sleepIdleUse != nil && ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")) {
                        NativeControlMountProbe {id,view in
                            SceneGalleryFirstLookSmoke.shared.close(id:id,view:view,action:{closeGallery()})
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }.padding(.horizontal,16).padding(.vertical,4)
    }

    var body: some View {
        NavigationStack {
            if let inspection=artworkInspection,!quiet {
                artworkPage(inspection)
            } else {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    if sleepIdleUse != nil {
                        sceneChoiceGrid
                    } else {
                    WindowSceneModePicker(quiet:$quiet,still:$still,accent:selected.accent)
                    WindowSourceStatusLine(source:sourceStatus,localFraming:localMoviePresentation.title(cabinAvailable:showsTrainChoice && trainJourney))
                    if selected == .rain && hasLocal && selectedLocalMovie && !selectedOnlineMovie && inspectionPairRaw.isEmpty &&
                        !quiet && !still {
                        LocalMovieInspectionEntry(workspace:showsTrainChoice ? .focus:.sleep,eligible:true,accent:selected.accent)
                    }
                    if quiet {
                        ForEach(AmbientScene.allCases) { scene in
                            Button {select(scene)} label: {
                                HStack {
                                    Label(scene.title,systemImage:scene.symbol)
                                    Spacer()
                                    if selected == scene {Image(systemName:"checkmark").foregroundStyle(selected.accent)}
                                }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,7)
                            }.buttonStyle(.glass)
                        }
                    } else {
                    sceneChoiceGrid
                    if showsTrainChoice {
                        Text("车厢与专注显示").font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
                    }
                    if showsTrainChoice,let readingLampOn,let onReadingLamp {
                        Button {onReadingLamp(readingLampOn)} label: {
                            Label(readingLampOn ? "关闭车内夜读灯":"开启车内夜读灯",
                                  systemImage:readingLampOn ? "lamp.desk.fill":"lamp.desk")
                                .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
                        }.buttonStyle(.glass).tint(selected.accent)
                            .accessibilityLabel("车内夜读灯")
                            .accessibilityValue(readingLampOn ? "已开启":"已关闭")
                            .accessibilityHint("仅本次全屏车内暖光，不改变窗外、声音或计时")
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
                                    NativeScrollableControlProbe {id,view in
                                        CabinReadingLampNativeSmoke.shared.observe(id:id,on:readingLampOn,view:view,action:onReadingLamp)
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                    }
                    if showsTrainChoice,let rainGlassOn,let onRainGlass {
                        Button {_=onRainGlass(rainGlassOn)} label: {
                            Label(rainGlassOn ? "擦净车窗":"玻璃雨痕 · 近景",
                                  systemImage:rainGlassOn ? "drop.triangle.fill":"drop")
                                .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
                        }.buttonStyle(.glass).tint(selected.accent)
                            .accessibilityLabel("玻璃雨痕")
                            .accessibilityValue(rainGlassOn ? "已开启":"已关闭")
                            .accessibilityHint("仅本次车窗的静态水痕，不改变窗外原画、声音或计时")
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
                                    NativeScrollableControlProbe {id,view in
                                        CabinRainGlassNativeSmoke.shared.observe(id:id,on:rainGlassOn,view:view,action:onRainGlass)
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                    }
                    if showsTrainChoice,let coastalWindowOn,let onCoastalWindow {
                        Button {_=onCoastalWindow(coastalWindowOn)} label: {
                            Label(selected == .snow ? (coastalWindowOn ? "恢复雪夜全景":"雪夜侧窗 · 完整画幅"):
                                  (selected == .window ? (coastalWindowOn ? "恢复窗雨全景":"雨滴车窗 · 完整画幅"):
                                   (coastalWindowOn ? "恢复夜海全景":"沿海车窗 · 夜海")),
                                  systemImage:selected == .snow ? "window.vertical.closed":"window.horizontal")
                                .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
                        }.buttonStyle(.glass)
                            .accessibilityValue(coastalWindowOn ? "已开启":"已关闭")
                            .accessibilityHint(selected == .snow ?
                                "竖向侧窗完整显示已有雪景画幅，只改变取景，不改来源、计时或声音":
                                (selected == .window ?
                                 "横向窗洞保留当前窗雨原画幅，不改变画质、来源、计时或声音":
                                 "横向窗洞保留已选夜海构图，只改变取景，不改当前画面来源、计时或声音"))
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") ||
                                   ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window") ||
                                   ProcessInfo.processInfo.arguments.contains("--preview-rain-pane") {
                                    NativeScrollableControlProbe {id,view in
                                        CoastalWindowNativeSmoke.shared.observe(id:id,on:coastalWindowOn,view:view,action:onCoastalWindow)
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                    }
                    if let visualOnlyMenu {visualOnlyMenu}
                    if showsTrainChoice {
                        Toggle(isOn:$trainJourney) {
                            Label("列车窗景与竖直旅途",systemImage:"tram.fill")
                                .font(.subheadline.weight(.medium))
                        }.tint(selected.accent)
                        TrainSeatPerspectiveMenu(scene:selected,hasLocal:hasLocal)
                        if let onWindowGlance {
                            Button(action:onWindowGlance) {
                                Label("望窗时刻 · 小钟",systemImage:"window.horizontal")
                                    .font(.caption.weight(.medium)).frame(minHeight:44)
                            }.buttonStyle(.glass)
                             .accessibilityHint("保留真实时钟和目标，暂时收起原控制区，恢复后原布局不变")
                             #if DEBUG && targetEnvironment(simulator)
                             .background {
                                 if selected == .ocean,CoastalGlanceNativeSmoke.requested {
                                     NativeScrollableControlProbe {id,view in
                                         CoastalGlanceNativeSmoke.shared.observe(id:id,part:.entry,view:view,action:onWindowGlance)
                                     }.allowsHitTesting(false).accessibilityHidden(true)
                                 }
                                 if selected == .rain,RouteWaitingGlanceSmoke.requested {
                                     NativeScrollableControlProbe {id,view in
                                         RouteWaitingGlanceSmoke.shared.entry(id:id,view:view,action:onWindowGlance)
                                     }.allowsHitTesting(false).accessibilityHidden(true)
                                 }
                             }
                             #endif
                        }
                        if let onDestinationOnly {
                            Button { _=onDestinationOnly() } label: {
                                Label("只看目的地",systemImage:"scope")
                                    .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
                            }.buttonStyle(.glass)
                             .accessibilityHint("不显示数字和实时进度，原计时继续，暂停或到站恢复")
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
                                    NativeScrollableControlProbe {id,view in
                                        DestinationOnlyNativeSmoke.shared.observe(id:id,view:view,action:onDestinationOnly)
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                        }
                    }
                    if still {
                        Text("静景保留原来源及画幅：已选本地影片用真实单帧，读取或不可用时使用内置静态照片；关闭即可恢复。")
                            .font(.caption2).foregroundStyle(.secondary)
                    } else {
                    VStack(alignment:.leading,spacing:9) {
                        Text("雨林视频来源").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Button { offlineRain() } label: {
                            Label("热带雨林 · 摄影＋动态雨雾",systemImage:"leaf")
                                .frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,7)
                        }.buttonStyle(.glass)
                        Button {highQualityRain()} label: {
                            Label("高清雨林摄影 · 实时雨雾",systemImage:"cloud.rain")
                                .frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,7)
                        }.buttonStyle(.glass)
                        if hasLocal {
                            Button { localRain() } label: {
                                Label("已导入的本地视频",systemImage:"play.rectangle")
                                    .frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,7)
                            }.buttonStyle(.glass)
                            Picker("本地视频画幅",selection:localPresentationChoice) {
                                ForEach(LocalMoviePresentation.allCases.filter{showsTrainChoice || !$0.wantsCabin}) { presentation in
                                    Text(presentation.title).tag(presentation.rawValue)
                                }
                            }.pickerStyle(.menu)
                            Text((localMoviePresentation.wantsCabin && showsTrainChoice && !trainJourney ? "列车窗景关闭，当前仍为全景。" : "")+localMoviePresentation.explanation)
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        if hasBilibili {
                            Button { bilibiliRain() } label: {
                                Label("已添加的 B 站视频",systemImage:"link")
                                    .frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,7)
                            }.buttonStyle(.glass)
                        }
                        Text(online ? "当前使用B站官方播放器。计时与助眠截止不变。" : "切换背景保留当前专注计时和助眠截止。")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    }
                    }
                    }
                }.padding(16)
            }.scrollIndicators(.hidden)
                // Keep the original one explicit dismiss action in a real
                // fixed header, outside the scrollable photograph choices.
                // The simulator showed all four native cards but the
                // system toolbar had no mounted 44pt close-control probe.
                .safeAreaInset(edge:.top,spacing:0) {galleryHeader}
                .toolbar(.hidden,for:.navigationBar)
            }
        }.frame(idealWidth:460,idealHeight:550)
        .onChange(of:quiet) {_,value in if value {artworkInspection=nil}}
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) {_ in
            sourceLowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onReceive(NotificationCenter.default.publisher(for:ProcessInfo.thermalStateDidChangeNotification)) {_ in
            sourceThermal=ProcessInfo.processInfo.thermalState
        }
    }
}
