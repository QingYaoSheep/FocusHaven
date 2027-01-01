import SwiftUI
#if DEBUG
import OSLog
#endif

/// Scope this value to the home stage and utility content behind an immersive
/// cover, never to the presenter or the independently visible immersive view.
private struct WorkspaceReadoutVisibleKey:EnvironmentKey {
    static let defaultValue=true
}
extension EnvironmentValues {
    var workspaceReadoutVisible:Bool {
        get {self[WorkspaceReadoutVisibleKey.self]}
        set {self[WorkspaceReadoutVisibleKey.self]=newValue}
    }
}

/// Shared shell for both workspaces. Only the layout knows about device width;
/// timer/audio and planner domain state stay in their original stores.
struct WorkspaceColumns<Primary:View,Secondary:View>:View {
    let width:CGFloat
    let wide:Bool
    let primary:Primary
    let secondary:Secondary
    init(width:CGFloat,wide:Bool,@ViewBuilder primary:()->Primary,@ViewBuilder secondary:()->Secondary) {
        self.width=width;self.wide=wide
        self.primary=primary();self.secondary=secondary()
    }
    var body:some View {
        if wide {
            HStack(alignment:.top,spacing:22) {
                primary.frame(maxWidth:.infinity)
                secondary.frame(width:min(378,max(308,width*0.37)))
            }
        } else {
            VStack(spacing:12) {primary;secondary}
        }
    }
}

/// One native glass selector controls the workspace, never the running timers.
struct WorkspaceSwitcher:View {
    @Binding var mode:FocusWorkspaceMode
    let accent:Color
    let elaborate:Bool
    let focusRunning:Bool
    let sleepRunning:Bool
    @Namespace private var selection
    var body:some View {
        GlassEffectContainer(spacing:8) {
            HStack(spacing:5) {
                ForEach(FocusWorkspaceMode.allCases) {item in
                    Button {
                        withAnimation(elaborate ? .spring(response:0.42,dampingFraction:0.86):nil) {mode=item}
                    } label: {
                        HStack(spacing:9) {
                            Image(systemName:item.symbol).font(.title3.weight(.medium))
                                .foregroundStyle(item == mode ? accent:.secondary)
                            VStack(alignment:.leading,spacing:2) {
                                Text(item.title).font(.subheadline.weight(.semibold))
                                Text(item.subtitle).font(.caption2).foregroundStyle(.secondary)
                            }
                            Spacer(minLength:0)
                            if item==mode || (item == .focus ? focusRunning:sleepRunning) {
                                Circle().fill(accent).frame(width:6,height:6)
                                    .opacity(item==mode ? 1:0.62)
                                    .transition(.scale.combined(with:.opacity))
                            }
                        }.padding(.horizontal,12).padding(.vertical,9)
                            .frame(maxWidth:.infinity,minHeight:52,alignment:.leading)
                            .background {
                                if item == mode {
                                    if elaborate {
                                        RoundedRectangle(cornerRadius:16).fill(accent.opacity(0.15))
                                            .overlay {RoundedRectangle(cornerRadius:16).strokeBorder(accent.opacity(0.35),lineWidth:0.8)}
                                            .matchedGeometryEffect(id:"workspace-selection",in:selection)
                                    } else {
                                        RoundedRectangle(cornerRadius:16).fill(accent.opacity(0.15))
                                    }
                                }
                            }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                        .accessibilityLabel(item.title+"空间")
                        .accessibilityAddTraits(item==mode ? .isSelected:[])
                        .accessibilityValue((item == .focus ? focusRunning:sleepRunning) ? "进行中":"未运行")
                }
            }.padding(5)
                .glassEffect(.regular.interactive(),in:RoundedRectangle(cornerRadius:23))
        }
    }
}


/// Same opt-in control on both workspaces. This changes presentation only,
/// never begins playback, alters sound volume, or resets a deadline.
struct QuietWindowButton:View {
    @Binding var enabled:Bool
    let accent:Color
    var body:some View {
        Button { enabled.toggle() } label: {
            Image(systemName:enabled ? "headphones":"headphones.circle")
                .font(.system(size:18,weight:.semibold)).frame(width:44,height:44)
                .foregroundStyle(enabled ? accent:.white)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
            .accessibilityLabel(enabled ? "退出静听模式":"开启静听模式")
            .accessibilityValue(enabled ? "已开启":"已关闭")
    }
}


/// Shared native selection; no new AppStorage key or independent scene owner.
/// Update the covered still preference before releasing manual quiet so a
/// direct quiet-to-still selection cannot transiently request a video decoder.
enum WindowSceneSelection {
    static func binding(quiet: Binding<Bool>, still: Binding<Bool>) -> Binding<WindowSceneChoice> {
        Binding(get: {
            WindowScenePreference(quiet:quiet.wrappedValue,still:still.wrappedValue).choice
        }, set: { selected in
            let before=WindowScenePreference(quiet:quiet.wrappedValue,still:still.wrappedValue)
            let after=before.selecting(selected)
            var transaction=Transaction(animation:nil)
            transaction.disablesAnimations=true
            withTransaction(transaction) {
                if after.still != before.still {still.wrappedValue=after.still}
                if after.quiet != before.quiet {quiet.wrappedValue=after.quiet}
            }
        })
    }
}

struct WindowSceneMenuChoices: View {
    let selection: Binding<WindowSceneChoice>
    var body: some View {
        Picker("窗外画面",selection:selection) {
            ForEach(WindowSceneChoice.allCases) { choice in
                Label(choice.title,systemImage:choice.symbol).tag(choice)
            }
        }
    }
}

/// A single compact menu occupies the existing scene control's footprint.
struct WindowSceneModeMenu: View {
    let quiet: Binding<Bool>
    let still: Binding<Bool>
    let accent: Color
    private var selection: Binding<WindowSceneChoice> {WindowSceneSelection.binding(quiet:quiet,still:still)}
    var body: some View {
        Menu {
            WindowSceneMenuChoices(selection:selection)
        } label: {
            Image(systemName:selection.wrappedValue.symbol)
                .font(.headline).frame(width:44,height:44)
                .foregroundStyle(selection.wrappedValue == .dynamic ? .white:accent)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
            .accessibilityLabel("窗外画面模式")
            .accessibilityValue(selection.wrappedValue.title)
    }
}

/// The existing full-screen scene gallery has room for three visible choices.
struct WindowSceneModePicker: View {
    let quiet: Binding<Bool>
    let still: Binding<Bool>
    let accent: Color
    @Environment(\.dynamicTypeSize) private var dynamicType
    private var selection: Binding<WindowSceneChoice> {WindowSceneSelection.binding(quiet:quiet,still:still)}
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            if dynamicType.isAccessibilitySize {
                WindowSceneMenuChoices(selection:selection).pickerStyle(.menu)
            } else {
                Picker("窗外画面",selection:selection) {
                    ForEach(WindowSceneChoice.allCases) { choice in
                        Text(choice.title).tag(choice)
                    }
                }.pickerStyle(.segmented)
            }
            Text(selection.wrappedValue.detail+"，声音与计时不变。")
                .font(.caption).foregroundStyle(.secondary)
        }.tint(accent)
    }
}

// MARK: Windowline workspace

/// A continuous scene behind a genuine scroll area. The toolbar and music
/// strip occupy their own safe-area space, so neither can cover controls.
struct WindowlineWorkspaceShell<Backdrop:View,Toolbar:View,Content:View,Dock:View,Player:View,SidePanel:View>:View {
    let wide:Bool
    let shortWide:Bool
    let hasSidePanel:Bool
    let backdrop:Backdrop
    let toolbar:Toolbar
    let content:Content
    let dock:Dock
    let player:Player
    let sidePanel:(CGFloat)->SidePanel
    #if DEBUG
    @State private var landscapeVerified=false
    #endif

    init(wide:Bool,shortWide:Bool,hasSidePanel:Bool,@ViewBuilder backdrop:()->Backdrop,
         @ViewBuilder toolbar:()->Toolbar,@ViewBuilder content:()->Content,@ViewBuilder dock:()->Dock,
         @ViewBuilder player:()->Player,@ViewBuilder sidePanel:@escaping (CGFloat)->SidePanel) {
        self.wide=wide;self.shortWide=shortWide;self.hasSidePanel=hasSidePanel
        self.backdrop=backdrop();self.toolbar=toolbar();self.content=content()
        self.dock=dock();self.player=player();self.sidePanel=sidePanel
    }

    var body:some View {
        ZStack {
            ZStack {backdrop}
            VStack(spacing:0) {
                toolbar
                    .padding(.horizontal,shortWide ? 12:(wide ? 32:16))
                    .padding(.top,shortWide ? 3:7).padding(.bottom,shortWide ? 5:9)
                    .frame(maxWidth:1240).frame(maxWidth:.infinity)
                if shortWide {
                    GeometryReader { space in
                        let sideWidth=min(360,max(220,space.size.width*0.38))
                        HStack(alignment:.center,spacing:12) {
                            stage(horizontalPadding:6,verticalPadding:4)
                                .frame(maxWidth:.infinity,maxHeight:.infinity)
                                .landscapeEvidence(.stage)
                            VStack(spacing:7) {
                                if hasSidePanel {
                                    GeometryReader { available in
                                        sidePanel(available.size.height)
                                            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
                                            .clipped()
                                    }
                                }
                                dock
                                player
                            }
                            .frame(width:sideWidth)
                            .frame(maxHeight:.infinity,alignment:.center)
                            .landscapeEvidence(.side)
                        }
                        .padding(.horizontal,12).padding(.vertical,4)
                    }
                } else {
                    stage(horizontalPadding:wide ? 32:16,verticalPadding:12)
                    dock
                        .padding(.horizontal,wide ? 32:12)
                        .padding(.vertical,5)
                        .frame(maxWidth:580).frame(maxWidth:.infinity)
                    player
                        .padding(.horizontal,wide ? 32:16)
                        .padding(.top,3).padding(.bottom,4)
                        .frame(maxWidth:540).frame(maxWidth:.infinity)
                }
            }
        }
        .coordinateSpace(name:"windowline-landscape-viewport")
        #if DEBUG
        .onPreferenceChange(LandscapeEvidenceKey.self) { frames in
            Task { @MainActor in
                guard shortWide,!landscapeVerified,
                      ProcessInfo.processInfo.arguments.contains("--preview-rain-landscape"),
                      let stage=frames[.stage],let side=frames[.side],
                      let clock=frames[.clock],let primary=frames[.primary],
                      clock.height>=40,primary.height>=44,
                      stage.insetBy(dx:-1,dy:-1).contains(clock),
                      stage.insetBy(dx:-1,dy:-1).contains(primary),
                      !clock.intersects(primary),!side.intersects(clock),!side.intersects(primary) else {return}
                if ProcessInfo.processInfo.arguments.contains("--preview-train-window") {
                    guard let rail=frames[.rail],rail.height>=80,stage.insetBy(dx:-1,dy:-1).contains(rail),
                          !rail.intersects(clock),!rail.intersects(primary),!rail.intersects(side),
                          rail.midX<clock.midX else {return}
                    Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                        .notice("train landscape side rail clock and main action separated within viewport")
                    RainLandscapeReceipt.publish("landscape-train-safe-rail")
                }
                landscapeVerified=true
                Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                    .notice("rain landscape stage clock and primary action are within safe viewport: stageHeight=\(Int(stage.height)) clockHeight=\(Int(clock.height)) primaryHeight=\(Int(primary.height))")
                RainLandscapeReceipt.publish("landscape-safe-stage")
            }
        }
        #endif
    }

    private func stage(horizontalPadding:CGFloat,verticalPadding:CGFloat)->some View {
        GeometryReader { space in
            ScrollView {
                content
                    .padding(.horizontal,horizontalPadding)
                    .padding(.vertical,verticalPadding)
                    .frame(maxWidth:1100)
                    .frame(minHeight:max(0,space.size.height),alignment:.center)
                    .frame(maxWidth:.infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .clipped()
        }
    }
}

enum LandscapeEvidencePart:Hashable,Sendable {case stage,side,clock,primary,rail}
#if DEBUG
private struct LandscapeEvidenceKey:PreferenceKey {
    static let defaultValue:[LandscapeEvidencePart:CGRect]=[:]
    static func reduce(value:inout [LandscapeEvidencePart:CGRect],nextValue:()->[LandscapeEvidencePart:CGRect]) {
        value.merge(nextValue(),uniquingKeysWith:{_,latest in latest})
    }
}
#endif
extension View {
    @ViewBuilder func landscapeEvidence(_ part:LandscapeEvidencePart)->some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-rain-landscape") {
            self.background {
                GeometryReader { geometry in
                    Color.clear.preference(key:LandscapeEvidenceKey.self,
                        value:[part:geometry.frame(in:.named("windowline-landscape-viewport"))])
                }
            }
        } else {self}
        #else
        self
        #endif
    }
}

/// An inexpensive color-only scrim; all actual scenery still belongs to
/// SceneBackdrop. It never owns a raster, blur, video or animation.
struct WindowlineSceneScrim:View {
    let sleeping:Bool

    var body:some View {
        LinearGradient(stops:[
            .init(color:.black.opacity(sleeping ? 0.58:0.48),location:0),
            .init(color:.black.opacity(sleeping ? 0.32:0.18),location:0.21),
            .init(color:.black.opacity(sleeping ? 0.22:0.08),location:0.51),
            .init(color:.black.opacity(sleeping ? 0.72:0.65),location:1)
        ],startPoint:.top,endPoint:.bottom)
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct WindowlineHeroShade:View {
    var body:some View {
        RoundedRectangle(cornerRadius:24).fill(
            LinearGradient(colors:[.black.opacity(0.32),.clear,.black.opacity(0.31)],
                           startPoint:.top,endPoint:.bottom)
        ).allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct WindowlineEyebrow:View {
    let title:String
    let symbol:String

    var body:some View {
        Label(title,systemImage:symbol)
            .font(.caption.weight(.semibold))
            .tracking(2)
            .foregroundStyle(.white.opacity(0.76))
    }
}

struct WindowlineModeSwitch:View {
    @Binding var mode:FocusWorkspaceMode
    let accent:Color
    let elaborate:Bool
    let focusSignal:WorkspaceActivitySignal?
    let sleepSignal:WorkspaceActivitySignal?
    let reference:Date
    var onOtherActivityMounted:((FocusWorkspaceMode,WorkspaceActivitySignal)->Void)?=nil
    @Namespace private var selection
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body:some View {
        GlassEffectContainer(spacing:4) {
            HStack(spacing:4) {
                ForEach(FocusWorkspaceMode.allCases) { item in
                    let selected=mode == item
                    let activity=item == .focus ? focusSignal:sleepSignal
                    Button {select(item)} label: {
                        // Glass is applied to the label itself: a separate
                        // clear background effect obscured text in v0.47.
                        if selected && !reduceTransparency && elaborate {
                            modeLabel(item,selected:selected,activity:activity)
                                .glassEffect(.regular.tint(Color.black.opacity(0.28)).interactive(),in:Capsule())
                                .glassEffectID("workspace-selection",in:selection)
                        } else if selected && !reduceTransparency {
                            modeLabel(item,selected:selected,activity:activity)
                                .glassEffect(.regular.tint(Color.black.opacity(0.28)),in:Capsule())
                        } else {
                            modeLabel(item,selected:selected,activity:activity)
                                .background(selected ? Color(white:0.23):Color.clear,in:Capsule())
                        }
                    }.buttonStyle(.plain)
                        .accessibilityLabel(item.title+"空间")
                        .accessibilityValue(activity?.spoken(relativeTo:reference) ?? "未运行")
                        .accessibilityHint(selected ? "当前空间":"切换空间，不改变正在运行的计时或环境音")
                        .accessibilityAddTraits(selected ? .isSelected:[])
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if item == .focus,!selected,PausedStudyRestNativeSmoke.requested {
                                let displayed=mode
                                NativeControlMountProbe {id,view in
                                    PausedStudyRestNativeSmoke.shared.observe(id:id,view:view,part:.returnFocus) {
                                        guard mode==displayed else {return false}
                                        select(item);return true
                                    }
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                }
            }.padding(.horizontal,3)
                .background(reduceTransparency ? Color(white:0.12):Color.black.opacity(0.32),in:Capsule())
        }
    }

    private func select(_ item:FocusWorkspaceMode) {
        withAnimation(elaborate ? .spring(response:0.30,dampingFraction:0.94):nil) {mode=item}
    }
    private func modeLabel(_ item:FocusWorkspaceMode,selected:Bool,activity:WorkspaceActivitySignal?)->some View {
        HStack(spacing:5) {
            Image(systemName:item.symbol).font(.caption.weight(.semibold))
                .foregroundStyle(selected ? accent:.white.opacity(0.80))
            VStack(alignment:.leading,spacing:1) {
                HStack(spacing:4) {
                    Text(item.title).font(.subheadline.weight(.semibold)).fixedSize()
                        .foregroundStyle(.white.opacity(selected ? 1:0.79))
                    if activity != nil {Circle().fill(accent).frame(width:5,height:5)}
                }
                // Reuse the existing selector, not another panel or ticker.
                // Only the inactive running space displays extra text.
                if !selected,let activity,!dynamicType.isAccessibilitySize {
                    Text(activity.brief(relativeTo:reference))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(1)
                        .fixedSize(horizontal:true,vertical:false)
                        #if DEBUG
                        .onChange(of:activity,initial:true) { _, value in
                            onOtherActivityMounted?(item,value)
                        }
                        #endif
                }
            }
        }.padding(.horizontal,11).frame(minHeight:44).contentShape(Capsule())
    }
}

/// A disclosure unmounts its details when closed. On phones this keeps image
/// decoders and per-task timeline views idle until the person opens the lane.
struct WindowlineFold<Details:View,Accessory:View>:View {
    let title:String
    let summary:String
    let symbol:String
    let accent:Color
    let elaborate:Bool
    @State private var expanded:Bool
    private let accessory:()->Accessory
    private let details:()->Details

    init(title:String,summary:String,symbol:String,accent:Color,elaborate:Bool,
         initiallyExpanded:Bool=false,@ViewBuilder accessory:@escaping ()->Accessory,
         @ViewBuilder details:@escaping ()->Details) {
        self.title=title;self.summary=summary;self.symbol=symbol
        self.accent=accent;self.elaborate=elaborate
        _expanded=State(initialValue:initiallyExpanded)
        self.accessory=accessory;self.details=details
    }

    var body:some View {
        VStack(alignment:.leading,spacing:expanded ? 10:0) {
            HStack(spacing:8) {
                Button {
                    withAnimation(elaborate ? .easeInOut(duration:0.22):nil) {expanded.toggle()}
                } label: {
                    HStack(spacing:10) {
                        Image(systemName:symbol).font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.73)).frame(width:22)
                        VStack(alignment:.leading,spacing:3) {
                            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            if !summary.isEmpty {
                                Text(summary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        Spacer(minLength:4)
                        Image(systemName:expanded ? "chevron.up":"chevron.down")
                            .font(.caption2.weight(.semibold)).foregroundStyle(accent)
                    }.frame(minHeight:46).contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityLabel(title)
                    .accessibilityValue(expanded ? "已展开":"已折叠")
                accessory()
            }
            if expanded {details()}
        }.padding(.horizontal,13).padding(.vertical,5)
            .background(.black.opacity(0.32),in:RoundedRectangle(cornerRadius:19))
            .overlay {RoundedRectangle(cornerRadius:19).strokeBorder(.white.opacity(0.10),lineWidth:1).allowsHitTesting(false)}
    }
}

extension WindowlineFold where Accessory == EmptyView {
    init(title:String,summary:String,symbol:String,accent:Color,elaborate:Bool,
         initiallyExpanded:Bool=false,@ViewBuilder details:@escaping ()->Details) {
        self.init(title:title,summary:summary,symbol:symbol,accent:accent,elaborate:elaborate,
                  initiallyExpanded:initiallyExpanded,accessory:{EmptyView()},details:details)
    }
}


/// Shared fullscreen chrome. Exit/restore stay reachable with no overlay on a
/// video player or over the plan rail, even while the dock is hidden.
struct WindowlineImmersiveToolbar<Leading:View,Center:View,Trailing:View>:View {
    let leading:Leading
    let center:Center
    let trailing:Trailing
    private let stressCategory:String?
    @Environment(\.dynamicTypeSize) private var dynamicType

    init(stressCategory:String?=nil,@ViewBuilder leading:()->Leading,@ViewBuilder center:()->Center,@ViewBuilder trailing:()->Trailing) {
        self.leading=leading();self.center=center();self.trailing=trailing()
        self.stressCategory=stressCategory
    }

    var body:some View {
        GlassEffectContainer(spacing:5) {
            WindowlineToolbarLayout(stressCategory:dynamicType == .accessibility5 ? stressCategory:nil) {
                HStack(spacing:0) {leading}
                HStack(spacing:0) {center}
                HStack(spacing:0) {trailing}
            }
        }
    }
}

/// Intrinsic measurement, not a guessed text width. One Layout retains
/// the real menu, glass buttons and action identity during a width change.
/// The title/restore control gets its own row when it cannot fit naturally.
private struct WindowlineToolbarLayout:Layout {
    let stressCategory:String?
    private let gap:CGFloat=5
    private let minimumRow:CGFloat=46
    private struct Plan {
        let packing:ImmersiveToolbarPacking
        let sizes:[CGSize]
        let origins:[CGPoint]
        let size:CGSize
    }

    private func proposal(_ size:CGSize)->ProposedViewSize {
        ProposedViewSize(width:size.width,height:size.height)
    }

    private func plan(width offered:CGFloat?,subviews:Subviews)->Plan? {
        guard subviews.count==3 else {return nil}
        let left=subviews[0].sizeThatFits(.unspecified)
        let naturalCenter=subviews[1].sizeThatFits(.unspecified)
        let right=subviews[2].sizeThatFits(.unspecified)
        let idealWidth=left.width+naturalCenter.width+right.width+gap*2
        let width=offered.map {$0.isFinite ? max(0,$0):idealWidth} ?? idealWidth
        let packing=ImmersiveToolbarPacking.choose(width:Double(width),leading:Double(left.width),
            center:Double(naturalCenter.width),trailing:Double(right.width),gap:Double(gap))
        let center=packing == .inline ? naturalCenter:
            subviews[1].sizeThatFits(ProposedViewSize(width:width,height:nil))
        let sizes=[left,center,right]
        switch packing {
        case .inline:
            let row=max(minimumRow,left.height,center.height,right.height)
            let minCenter=left.width+gap
            let maxCenter=width-right.width-gap-center.width
            let cx=min(max((width-center.width)/2,minCenter),maxCenter)
            return Plan(packing:packing,sizes:sizes,origins:[
                CGPoint(x:0,y:(row-left.height)/2),
                CGPoint(x:cx,y:(row-center.height)/2),
                CGPoint(x:width-right.width,y:(row-right.height)/2)],
                size:CGSize(width:width,height:row))
        case .stacked:
            let top=max(minimumRow,left.height,right.height)
            let bottom=max(28,center.height)
            return Plan(packing:packing,sizes:sizes,origins:[
                CGPoint(x:0,y:(top-left.height)/2),
                CGPoint(x:(width-center.width)/2,y:top+gap+(bottom-center.height)/2),
                CGPoint(x:width-right.width,y:(top-right.height)/2)],
                size:CGSize(width:width,height:top+gap+bottom))
        case .splitControls:
            // A very narrow resizable window keeps the exit and complete
            // trailing group reachable, before a full-width readable label.
            let first=max(minimumRow,left.height)
            let second=max(minimumRow,right.height)
            let bottom=max(28,center.height)
            return Plan(packing:packing,sizes:sizes,origins:[
                CGPoint(x:0,y:(first-left.height)/2),
                CGPoint(x:(width-center.width)/2,y:first+gap+second+gap+(bottom-center.height)/2),
                CGPoint(x:max(0,width-right.width),y:first+gap+(second-right.height)/2)],
                size:CGSize(width:width,height:first+gap+second+gap+bottom))
        }
    }

    func makeCache(subviews:Subviews)->Bool {false}
    func sizeThatFits(proposal:ProposedViewSize,subviews:Subviews,cache:inout Bool)->CGSize {
        plan(width:proposal.width,subviews:subviews)?.size ?? .zero
    }
    func placeSubviews(in bounds:CGRect,proposal:ProposedViewSize,subviews:Subviews,cache:inout Bool) {
        guard let placement=plan(width:bounds.width,subviews:subviews) else {return}
        for index in 0..<3 {
            let origin=placement.origins[index]
            subviews[index].place(at:CGPoint(x:bounds.minX+origin.x,y:bounds.minY+origin.y),
                anchor:.topLeading,proposal:self.proposal(placement.sizes[index]))
        }
        #if DEBUG && targetEnvironment(simulator)
        // The live Layout itself measures and places the actual three
        // subviews; this is not a predicted/mock screenshot rectangle.
        if let stressCategory,!cache,placement.packing != .inline,
           bounds.width>200,bounds.width<=230.5 {
            let frames=(0..<3).map {index in
                CGRect(origin:placement.origins[index],size:placement.sizes[index])
            }
            let inside=frames.allSatisfy {rect in
                rect.minX>=(-0.5) && rect.minY>=(-0.5) &&
                    rect.maxX<=bounds.width+0.5 && rect.maxY<=bounds.height+0.5
            }
            let separated = !frames[0].intersects(frames[1]) &&
                !frames[0].intersects(frames[2]) && !frames[1].intersects(frames[2])
            if inside,separated,frames[0].height>=44,frames[2].height>=44,
               frames[0].width>=44,frames[2].width>=88,
               frames[1].width>0,frames[1].height>0,
               frames[1].minY>=max(frames[0].maxY,frames[2].maxY),
               bounds.height<200 {
                cache=true
                Logger(subsystem:"com.focushaven.study",category:stressCategory)
                    .notice("actual AX5 constrained toolbar placed all three groups without overlap")
                // No SwiftUI state write from Layout; the debug phase file
                // is sent once from the main actor after real placement.
                Task { @MainActor in
                    if let bridge=PureControlsCaptureBridge() {_=bridge.publish("toolbar-stress-layout")}
                }
            }
        }
        #endif
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Host and mounted SwiftUI actions exchange only per-launch, same-PID
/// evidence. Nothing is persisted or run in the shipped application.
@MainActor struct PureControlsCaptureBridge {
    static var requested:Bool {
        ProcessInfo.processInfo.arguments.contains("--pure-controls-token")
    }
    private let token:String
    private let directory:URL
    private let pid:Int32
    init?(argument:String="--pure-controls-token",directoryPrefix:String="pure-controls-") {
        let args=ProcessInfo.processInfo.arguments
        guard let i=args.firstIndex(of:argument),args.indices.contains(i+1),
              let uuid=UUID(uuidString:args[i+1]),uuid.uuidString.lowercased()==args[i+1] else {return nil}
        token=args[i+1]
        pid=ProcessInfo.processInfo.processIdentifier
        directory=FileManager.default.temporaryDirectory.appendingPathComponent(directoryPrefix+token,isDirectory:true)
        do {try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)}
        catch {return nil}
    }
    private func payload(_ phase:String)->String {"\(pid) \(token) \(phase)\n"}
    /// The host stages original native PNG bytes only for the existing rain
    /// portrait case; these are not generated views or app screenshots.
    var standaloneClockCaptureURLs:(URL,URL) {
        (directory.appendingPathComponent("actual-clock-first.png"),
         directory.appendingPathComponent("actual-clock-second.png"))
    }
    func publish(_ phase:String)->Bool {
        do {
            try Data(payload(phase).utf8).write(to:directory.appendingPathComponent(phase),options:.atomic)
            return true
        } catch {return false}
    }
    func received(_ phase:String)->Bool {
        (try? String(contentsOf:directory.appendingPathComponent(phase),encoding:.utf8)) == payload(phase)
    }
    func wait(seconds:TimeInterval,condition:()->Bool) async -> Bool {
        // Monotonic test timeout is not the focus or sleep deadline.
        let clock=ContinuousClock()
        let end=clock.now.advanced(by:.seconds(seconds))
        while !Task.isCancelled && clock.now<end {
            if condition() {return true}
            do {try await Task.sleep(for:.milliseconds(200))} catch {return false}
        }
        return false
    }
    /// Brief per-stage, non-private diagnostic; not a successful receipt.
    /// The host archives this only with the exact current PID/token header.
    func diagnostic(_ phase:String,_ details:String) {
        try? Data((payload(phase)+details+"\n").utf8)
            .write(to:directory.appendingPathComponent("diagnostic-"+phase),options:.atomic)
    }
    func fail(_ message:String,category:String) {
        Logger(subsystem:"com.focushaven.study",category:category)
            .error("native capture handshake failed: \(message,privacy:.public)")
        // Keep a same-PID/token generic diagnostic beside the phase flag.
        // The host may terminate promptly after a real rejected phase.
        try? Data((payload("failure")+message+"\n").utf8)
            .write(to:directory.appendingPathComponent("failure-detail"),options:.atomic)
        _=publish("failure")
    }
}
#endif

/// Local containment for interactive controls, not a second backdrop/decoder.
struct WindowlineImmersiveDock<Content:View>:View {
    let content:Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(@ViewBuilder content:()->Content) {self.content=content()}

    var body:some View {
        Group {
            if reduceTransparency {
                content.padding(8)
                    .background(Color(white:0.10),in:RoundedRectangle(cornerRadius:20))
            } else {
                content.padding(8)
                    .glassEffect(.regular,in:RoundedRectangle(cornerRadius:20))
            }
        }
    }
}
