import SwiftUI
#if DEBUG
import OSLog
import UIKit
#endif

#if DEBUG && targetEnvironment(simulator)
/// Read actual mounted values from the real menu label and clock Text,
/// never manufacture a preview counterpart or infer a screenshot from policy.
@MainActor private final class SleepPreparationSmoke {
    static let shared=SleepPreparationSmoke()
    private var clocks:[UUID:Int]=[:]
    private var menus:[UUID:Int]=[:]
    func clock(id:UUID,seconds:Int?) {clocks[id]=seconds}
    func menu(id:UUID,minutes:Int?) {menus[id]=minutes}
    func matches(minutes:Int)->Bool {
        clocks.values.contains(minutes*60) && menus.values.contains(minutes)
    }
}
#endif

/// Independent sleep workspace: an absolute audio cutoff plus a visual rest
/// space. It never modifies the study timer or Apple Music playback.
struct SleepStudioView:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let elaborate:Bool
    let compact:Bool
    let quiet:Bool
    let onPresets:()->Void
    var short=false
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @AppStorage("appearance.sleepDim") private var sleepDim=0.24
    @AppStorage("sleep.quietWindow") private var manualQuiet=false
    var body:some View {
        VStack(spacing:short ? 5:(compact ? 15:20)) {
            Text(sound.sleepTimer.isActive ? "静夜旅程":(sound.sleepCompletedAt != nil ? "下一次夜旅":"准备入夜"))
                .font(short ? .caption.weight(.semibold):.system(.title2,design:.rounded).weight(.medium))
                .foregroundStyle(scene.accent).accessibilityAddTraits(.isHeader)
            SleepClockFace(sound:sound,minutes:SleepRoutine.clampedMinutes(minutes),scene:scene,
                           breathing:breathing && sound.sleepCompletedAt == nil,elaborate:elaborate,
                           quiet:quiet,diameter:short ? 152:(compact ? 226:338),windowline:true)
                .frame(maxWidth:.infinity)
            if sound.isSleepNightWindowVisible && !manualQuiet {
                Button("本次恢复背景",systemImage:"photo") {sound.restoreSleepNightWindow()}
                    .font(.caption.weight(.medium)).buttonStyle(.glass).tint(scene.accent)
            }
            SleepSessionControls(sound:sound,scene:scene,compact:compact,elaborate:elaborate,
                                 showsOptions:false,showsDurationGlance:true)
                .frame(maxWidth:340)
        }.padding(.vertical,short ? 2:16).frame(maxWidth:700)
    }
}

/// The expanded night preparation lane is intentionally separate from the clock.
struct SleepSetupPanel:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let compact:Bool
    let elaborate:Bool
    @AppStorage("appearance.sleepDim") private var sleepDim=0.24
    var body:some View {
        VStack(spacing:14) {
            SleepSessionControls(sound:sound,scene:scene,compact:compact,elaborate:elaborate,showsPrimary:false)
            HStack {
                Image(systemName:"sun.min").foregroundStyle(.secondary)
                Slider(value:$sleepDim,in:0...0.65).tint(scene.accent).accessibilityLabel("助眠背景暗度")
                Image(systemName:"moon.fill").foregroundStyle(.secondary)
            }
            SleepWindDownSettings(sound:sound,accent:scene.accent)
            AmbientOutputStatusLine(readout:sound.outputReadout)
            if let deadline=sound.sleepTimer.deadline {
                SleepCancellationControl(sound:sound,deadline:deadline,accent:scene.accent)
            }
            Text("仅调暗应用内背景，到时停止环境音，不影响 Apple Music 或专注计时。")
                .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }
}

/// One-second deadline display; animated orbit is a separate lightweight layer.
struct SleepClockFace:View {
    @Bindable var sound:AmbientSound
    let minutes:Int
    let scene:AmbientScene
    let breathing:Bool
    let elaborate:Bool
    var quiet=false
    let diameter:CGFloat
    var windowline=false
    var pure=false
    @AppStorage("appearance.sleepDim") private var baseDim=0.24
    @AppStorage("sleep.dimFinal") private var finalDim=0.78
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimLead") private var lead=10
    @Environment(\.scenePhase) private var phase
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    @Environment(\.dynamicTypeSize) private var dynamicType
    #if DEBUG
    @State private var dimStatusSmokeID=UUID()
    #if targetEnvironment(simulator)
    @State private var preparationClockID=UUID()
    #endif
    #endif
    private var digitMotion:Bool {
        ReadoutRefreshPolicy.animatesReadout(elaborate:elaborate,quiet:quiet,pure:pure)
    }
    var body:some View {
        ZStack {
            if !quiet && (!windowline || breathing) {
                RestOrbit(accent:scene.accent,enabled:breathing,elaborate:elaborate)
                    .frame(width:diameter,height:diameter)
            }
            if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:readoutVisible,foreground:phase == .active,
                                                           needsTime:sound.sleepTimer.isActive) {
                TimelineView(.periodic(from:.now,by:1)) {time in
                    face(seconds:sound.sleepTimer.remaining(at:time.date),
                         remaining:sound.sleepTimer.remainingFraction(at:time.date))
                }
            } else if sound.sleepTimer.isActive {
                face(seconds:sound.sleepTimer.remaining(at:.now),
                     remaining:sound.sleepTimer.remainingFraction(at:.now))
            } else {
                face(seconds:sound.sleepCompletedAt != nil ? 0:Double(minutes*60),
                     remaining:sound.sleepCompletedAt != nil ? 0:1)
            }
        }.frame(width:diameter,height:dynamicType.isAccessibilitySize ? nil:diameter)
            .frame(minHeight:diameter)
            #if DEBUG
            .onChange(of:pure && !digitMotion && ReadoutRefreshPolicy.allowsPeriodicUpdates(
                visible:readoutVisible,foreground:phase == .active,needsTime:sound.sleepTimer.isActive),initial:true) {_,calmActive in
                if calmActive,ProcessInfo.processInfo.arguments.contains("--pure-controls-token") {
                    Logger(subsystem:"com.focushaven.study",category:"SleepWorkspaceSmoke")
                        .notice("actual pure active sleep readout requests one second with continuous motion disabled")
                    #if targetEnvironment(simulator)
                    Task { @MainActor in
                        if let bridge=PureControlsCaptureBridge() {_=bridge.publish("calm-sleep-readout")}
                    }
                    #endif
                }
            }
            #endif
    }
    private func face(seconds:Double,remaining:Double)->some View {
        let stage = SleepNightJourneyStage.resolve(active:sound.sleepTimer.isActive,
                                                   completed:sound.sleepCompletedAt != nil,
                                                   remaining:seconds,quiet:quiet,
                                                   dimming:SleepWindDownPolicy.isDimming(base:baseDim,final:finalDim,
                                                        enabled:autoDim,fadeMinutes:lead,remaining:seconds),
                                                   fadeSeconds:SleepRoutine.normalizedFade(sound.sleepFadeSeconds))
        let level=sound.masterLevel,output=sound.outputPresentation
        let status=stage.readoutStatus(quiet:quiet,output:output,master:level,remaining:seconds)
        // Reuse the existing clock's tick. No separate gain/readout polling
        // or measured acoustic output is implied. In short layouts a real
        // silent/awaiting/zero/due exception takes the single status line.
        let criticalAudio=sound.isAwaitingResume || (sound.sleepTimer.isActive &&
            (!sound.isPlaying || level.isZero || level.value==nil || seconds<=0))
        let endpoint=JourneyEndpoint.sleep(sound.sleepTimer)
        return ZStack {
            if !quiet && !windowline {
            Circle().stroke(.white.opacity(0.09),lineWidth:1.5)
            Circle().trim(from:0,to:remaining).stroke(
                AngularGradient(colors:[scene.accent.opacity(0.22),scene.accent.opacity(0.85),.white.opacity(0.72)],
                                center:.center,startAngle:.degrees(-90),endAngle:.degrees(270)),
                style:StrokeStyle(lineWidth:3,lineCap:.round))
                .rotationEffect(.degrees(-90))
                .animation(elaborate ? .easeInOut(duration:0.26):nil,value:remaining)
            }
            VStack(spacing:7) {
                Image(systemName:"moon.stars.fill").font(.system(size:25,weight:.light))
                    .foregroundStyle(scene.accent)
                Text(SleepRoutine.label(seconds:seconds))
                    #if DEBUG && targetEnvironment(simulator)
                    .onChange(of:!sound.sleepTimer.isActive && sound.sleepCompletedAt == nil && readoutVisible
                              ? SleepRoutine.displaySeconds(seconds):nil,initial:true) {_,value in
                        if ProcessInfo.processInfo.arguments.contains("--sleep-preparation-token") {
                            SleepPreparationSmoke.shared.clock(id:preparationClockID,seconds:value)
                        }
                    }
                    .onDisappear {SleepPreparationSmoke.shared.clock(id:preparationClockID,seconds:nil)}
                    #endif
                    .font(JourneyClockStyle.font(size:diameter*(windowline ? 0.33:0.22),compact:!windowline))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    .contentTransition(digitMotion ? .numericText(countsDown:true):.identity)
                    .animation(digitMotion ? .easeOut(duration:0.14):nil,value:SleepRoutine.displaySeconds(seconds))
                // Very short landscape windows have room for one secondary
                // line. Keep interruption status there; the spoken value still
                // includes both status and the absolute cutoff.
                let roomForBoth=diameter>=160 || dynamicType.isAccessibilitySize
                if roomForBoth || endpoint == nil || criticalAudio {
                    Text(status)
                        .font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                        #if DEBUG
                        .onChange(of:SleepEffectiveDimmingSmoke.ClockMount(deadline:sound.sleepTimer.deadline,stage:stage,status:status),initial:true) {_,value in
                            if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {
                                SleepEffectiveDimmingSmoke.shared.observeClock(id:dimStatusSmokeID,value:value)
                            }
                        }
                        .onDisappear {SleepEffectiveDimmingSmoke.shared.removeClock(id:dimStatusSmokeID)}
                        #endif
                }
                if let endpoint,roomForBoth || !criticalAudio {
                    JourneyDeadlineLabel(endpoint:endpoint,accent:scene.accent)
                }
            }.padding(18)
        }.frame(width:diameter-24,height:dynamicType.isAccessibilitySize ? nil:diameter-24)
            .frame(minHeight:diameter-24)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("助眠计时器")
            .accessibilityValue([TimerAccessibilityText.duration(seconds:SleepRoutine.displaySeconds(seconds)),status,
                                 endpoint?.label(relativeTo:.now)].compactMap{$0}.joined(separator:"，"))
    }
}

/// Rest motion is optional and isolated: animate only scale and opacity of
/// a few circles, with no video decoder, blur animation or layout invalidation.
private struct RestOrbit:View {
    let accent:Color
    let enabled:Bool
    let elaborate:Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    var body:some View {
        ZStack {
            Circle().fill(RadialGradient(colors:[accent.opacity(0.15),accent.opacity(0.03),.clear],
                                         center:.center,startRadius:4,endRadius:132))
            if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:readoutVisible,foreground:phase == .active,needsTime:enabled && elaborate) {
                TimelineView(.animation(minimumInterval:1.0/30.0)) {time in
                    let wave=(sin(time.date.timeIntervalSinceReferenceDate*2*Double.pi/8)+1)*0.5
                    Circle().stroke(accent.opacity(0.12+wave*0.10),lineWidth:1.4)
                        .scaleEffect(0.80+wave*0.18)
                    Circle().stroke(accent.opacity(0.06+wave*0.08),lineWidth:1)
                        .scaleEffect(0.90+wave*0.17)
                    Circle().trim(from:0.06,to:0.23)
                        .stroke(AngularGradient(colors:[accent.opacity(0.08),accent.opacity(0.40),.clear],center:.center),
                                style:StrokeStyle(lineWidth:1.5,lineCap:.round))
                        .rotationEffect(.degrees(time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:18)/18*360))
                        .scaleEffect(0.91+wave*0.07)
                }
            } else {
                Circle().stroke(accent.opacity(0.13),lineWidth:1)
                Circle().stroke(accent.opacity(0.055),lineWidth:1).scaleEffect(1.06)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Both menu and studio use the same two explicit actions. The immediate
/// stop is always available without a confirmation or new playback request.
@MainActor enum SleepControlActions {
    @discardableResult static func stopNow(_ sound:AmbientSound,intent:AmbientPlaybackControlIntent)->Bool {
        // A Stop/Cancel Recovery is always bound to the previous rendered
        // request; no fresh snapshot, no unconditional clear and no Play.
        guard intent.action != .start else {return false}
        return sound.performPlaybackControl(intent)
    }
    @discardableResult static func cancelOnly(_ sound:AmbientSound,deadline:Date)->Bool {
        sound.cancelSleepTimerKeepingSound(expectedDeadline:deadline)
    }
}

/// A secondary control in the already expanded night settings, not another
/// persistent control on the main stage. Explain the existing gain and quiet
/// behavior before the user chooses to remove the cutoff.
private struct SleepCancellationControl:View {
    let sound:AmbientSound
    let deadline:Date
    let accent:Color
    #if DEBUG && targetEnvironment(simulator)
    @State private var didRunControlPreview=false
    #endif

    private var explanation:String {
        if sound.isAwaitingResume {
            return "保留原恢复意图，不会立即播放；自动静听结束，手动静听不变。"
        }
        if sound.isPlaying {
            return "环境音继续，回到设定音量；自动静听结束，手动静听不变。"
        }
        return "不启动环境音；自动静听结束，手动静听不变。"
    }
    var body:some View {
        VStack(alignment:.leading,spacing:4) {
            Button {SleepControlActions.cancelOnly(sound,deadline:deadline)} label: {
                Label("仅取消定时",systemImage:"timer")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
            }.buttonStyle(.plain).foregroundStyle(accent)
                .accessibilityHint(explanation)
            Text(explanation).font(.caption2).foregroundStyle(.secondary)
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {
            guard ProcessInfo.processInfo.arguments.contains("--preview-night-timeline"),!didRunControlPreview,
                  !sound.previewNightControlsOriginalCompleted else {return}
            didRunControlPreview=true
            await verifyControlsAfterCapture()
        }
        #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyControlsAfterCapture() async {
        let args=ProcessInfo.processInfo.arguments
        guard let i=args.firstIndex(of:"--night-controls-token"),args.indices.contains(i+1),
              let uuid=UUID(uuidString:args[i+1]),uuid.uuidString.lowercased()==args[i+1] else {return}
        let token=args[i+1],pid=ProcessInfo.processInfo.processIdentifier
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("night-controls-"+token,isDirectory:true)
        let ack=folder.appendingPathComponent("captured")
        let log=Logger(subsystem:"com.focushaven.study",category:"SleepTimelineSmoke")
        do {try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)}
        catch {log.error("night controls capture directory unavailable");return}
        // Existing active timeline screenshot is captured and checked first.
        // Use the same PID/token, then invoke both visible action handlers.
        for _ in 0..<720 {
            guard !Task.isCancelled,sound.sleepTimer.deadline == deadline else {return}
            if (try? String(contentsOf:ack,encoding:.utf8)) == "\(pid) \(token) captured\n" {
                let oldTimedStop=sound.playbackControlIntent
                guard oldTimedStop.includesSchedule,oldTimedStop.action == .stop,
                      let before=sound.previewSleepControlAudio(),
                      let bridge=PureControlsCaptureBridge(argument:"--night-controls-token",directoryPrefix:"night-controls-"),
                      await verifyEffectiveDimmingAfterCapture(bridge:bridge,audio:before),
                      sound.previewSleepControlAudio()==before,
                      SleepControlActions.cancelOnly(sound,deadline:deadline),
                      !sound.sleepTimer.isActive,sound.sleepCompletedAt == nil,!sound.isSleepNightWindowVisible,
                      sound.previewSleepControlAudio() == before else {
                    log.error("cancel-only changed real sound or fabricated completion");return
                }
                log.notice("night controls cancel-only removed cutoff and retained both original playing sources")
                let oldUntimedStop=sound.playbackControlIntent
                guard !oldUntimedStop.includesSchedule,oldUntimedStop.action == .stop,
                      !SleepControlActions.stopNow(sound,intent:oldTimedStop),
                      !sound.sleepTimer.isActive,sound.previewSleepControlAudio()==before,
                      let source=before.source else {
                    log.error("old scheduled Stop changed original now-undated audio");return
                }
                let next=SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:30)
                guard sound.startSleepTimer(relative:next,scene:source),
                      let newDeadline=sound.sleepTimer.deadline,newDeadline != deadline,
                      sound.previewSleepControlAudio()==before else {
                    log.error("fresh real cutoff failed to attach to original players");return
                }
                let newTimer=sound.sleepTimer
                guard !SleepControlActions.stopNow(sound,intent:oldTimedStop),
                      !SleepControlActions.stopNow(sound,intent:oldUntimedStop),
                      sound.sleepTimer==newTimer,sound.previewSleepControlAudio()==before,
                      SleepControlActions.cancelOnly(sound,deadline:newDeadline),
                      !sound.sleepTimer.isActive,sound.previewSleepControlAudio()==before else {
                    log.error("old scheduled or untimed stop changed newly attached cutoff or original players");return
                }
                log.notice("actual old timed and untimed Stops rejected without disturbing a newer attached cutoff or either original player")
                let freshUntimedStop=sound.playbackControlIntent
                guard !freshUntimedStop.includesSchedule,
                      SleepControlActions.stopNow(sound,intent:freshUntimedStop),
                      sound.previewSleepControlStopped() else {
                    log.error("immediate stop retained sound, intent or timer");return
                }
                sound.previewNightControlsOriginalCompleted=true
                log.notice("night controls immediate stop released both players without false completion")
                return
            }
            try? await Task.sleep(for:.milliseconds(250))
        }
        log.error("night controls host capture was not acknowledged")
    }

    @MainActor private func verifyEffectiveDimmingAfterCapture(bridge:PureControlsCaptureBridge,
                                                                audio:AmbientSound.SleepControlAudioEvidence) async -> Bool {
        let category="SleepTimelineSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let defaults=UserDefaults.standard
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision
        let base=defaults.double(forKey:"appearance.sleepDim"),final=defaults.double(forKey:"sleep.dimFinal")
        let lead=defaults.integer(forKey:"sleep.dimLead")
        let enabled=defaults.bool(forKey:"sleep.autoDim")
        let otherKeys=["sleep.quietWindow","focus.quietWindow","focus.stillScene","sleep.stillScene",
                       "scene.v1","rain.useVideo","rain.useBilibili","rain.videoFilename","sleep.blankOnComplete"]
        let otherValues:[NSObject?]=otherKeys.map {defaults.object(forKey:$0) as? NSObject}
        let probe=SleepEffectiveDimmingSmoke.shared
        func currentProjection(base:Double,final:Double,lead:Int)->SleepTimelineProjection {
            SleepTimelineProjection(timer:sound.sleepTimer,completedAt:sound.sleepCompletedAt,
                draftMinutes:defaults.integer(forKey:"sleep.durationMinutes"),autoDim:enabled,dimLead:lead,
                quietLead:sound.sleepNightWindowMinutes,fadeSeconds:sound.sleepFadeSeconds,
                manualQuiet:defaults.bool(forKey:"sleep.quietWindow"),restored:sound.hasRestoredCurrentSleepWindow,
                baseDim:base,finalDim:final)
        }
        func unchanged()->Bool {
            let actualOther:[NSObject?]=otherKeys.map {defaults.object(forKey:$0) as? NSObject}
            return sound.sleepTimer==timer && sound.sleepScheduleRevision==revision &&
                sound.previewSleepControlAudio()==audio && sound.sleepCompletedAt==nil &&
                !sound.isSleepNightWindowVisible && defaults.bool(forKey:"sleep.autoDim")==enabled &&
                actualOther==otherValues
        }
        let normal=currentProjection(base:base,final:final,lead:lead)
        guard enabled,base==0.24,final==0.78,lead==10,unchanged(),
              normal.boundaries.flatMap(\.events)==[.start,.dim,.quiet,.fade,.stop],
              await bridge.wait(seconds:20,condition:{probe.matches(projection:normal,stage:.listening,periodicBranch:true,phase:.original)}) else {
            log.error("original utility dim evidence: \(probe.diagnostics(deadline:timer.deadline,stage:.listening),privacy:.public)")
            bridge.fail("original actual five-boundary dim schedule missing",category:category);return false
        }
        defer {
            // Only the test's explicitly chosen visual values are restored.
            // Never write the real audio state, timer or autoDim choice.
            defaults.set(base,forKey:"appearance.sleepDim")
            defaults.set(final,forKey:"sleep.dimFinal")
            defaults.set(lead,forKey:"sleep.dimLead")
        }
        // Same existing preference bindings as the user controls. No clock
        // injection: the real ~15-minute countdown is now within a 20-minute
        // visual dim interval. Verify the actual visible stage before changing
        // the range, not a policy result or a test-only rendering surrogate.
        defaults.set(20,forKey:"sleep.dimLead")
        let active=currentProjection(base:base,final:final,lead:20)
        guard await bridge.wait(seconds:25,condition:{probe.matches(projection:active,stage:.dimming,periodicBranch:true,phase:.positive)}),
              unchanged() else {
            log.error("positive utility dim evidence: \(probe.diagnostics(deadline:timer.deadline,stage:.dimming),privacy:.public)")
            bridge.fail("real positive dim interval did not mount correct stage",category:category);return false
        }
        log.notice("actual positive dim range entered the mounted dimming state without changing cutoff or audio")

        defaults.set(0.60,forKey:"appearance.sleepDim")
        defaults.set(0.50,forKey:"sleep.dimFinal")
        let steady=currentProjection(base:0.60,final:0.50,lead:20)
        func steadyReady()->Bool {
            probe.matches(projection:steady,stage:.listening,periodicBranch:false,phase:.constant) &&
                unchanged() && defaults.double(forKey:"appearance.sleepDim")==0.60 &&
                defaults.double(forKey:"sleep.dimFinal")==0.50 && defaults.integer(forKey:"sleep.dimLead")==20
        }
        guard steady.boundaries.flatMap(\.events)==[.start,.quiet,.fade,.stop],
              await bridge.wait(seconds:25,condition:{steadyReady()}),
              bridge.publish("dim-steady-ready"),
              await bridge.wait(seconds:90,condition:{bridge.received("dim-steady-captured")}),
              steadyReady() else {
            bridge.fail("constant dim range retained fake transition or captured wrong actual timeline",category:category);return false
        }
        log.notice("actual constant dim range removed periodic dimmer and false time axis event while user enabled choice and dual audio remained")

        defaults.set(base,forKey:"appearance.sleepDim")
        defaults.set(final,forKey:"sleep.dimFinal")
        defaults.set(lead,forKey:"sleep.dimLead")
        guard await bridge.wait(seconds:25,condition:{probe.matches(projection:normal,stage:.listening,periodicBranch:true,phase:.restored)}),
              unchanged(),defaults.double(forKey:"appearance.sleepDim")==base,
              defaults.double(forKey:"sleep.dimFinal")==final,defaults.integer(forKey:"sleep.dimLead")==lead else {
            bridge.fail("original actual dim schedule or settings failed to restore",category:category);return false
        }
        log.notice("actual original five-boundary dim timeline restored with exact deadline and original dual audio")
        return bridge.publish("dim-restored")
    }
    #endif
}

/// The existing relative duration becomes directly actionable on a quiet
/// preparation screen. Editing chooses a draft only, never starts a timer or
/// sound. Both surfaces use the same actual preset/custom/exact editor entry.
private struct SleepDurationPreparationControl:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    @Binding var minutes:Int
    let expanded:Bool
    @State private var custom=false
    @State private var exactPanel=false
    @State private var customDraft=30
    @State private var customRevision:UInt64?
    @State private var exactRevision:UInt64?
    @State private var rejected=false
    @State private var exampleReference=Date.now
    @Environment(\.scenePhase) private var scenePhase
    #if DEBUG && targetEnvironment(simulator)
    @State private var preparationMenuID=UUID()
    #endif

    private func permittedRevision(_ revision:UInt64)->Bool {
        SleepPreparedDurationChoice(revision:revision,minutes:SleepRoutine.clampedMinutes(minutes))
            .resolvedMinutes(currentRevision:sound.sleepScheduleRevision,timer:sound.sleepTimer) != nil
    }
    @discardableResult private func choose(_ value:Int,revision:UInt64)->Bool {
        guard let next=SleepPreparedDurationChoice(revision:revision,minutes:value)
            .resolvedMinutes(currentRevision:sound.sleepScheduleRevision,timer:sound.sleepTimer) else {
            rejected=true;return false
        }
        minutes=next
        rejected=false
        return true
    }

    var body:some View {
        let observedRevision=sound.sleepScheduleRevision
        let prepared=SleepRoutine.clampedMinutes(minutes)
        VStack(alignment:expanded ? .leading:.center,spacing:6) {
            Menu {
                Picker("助眠时长",selection:Binding(get:{prepared},set:{value in
                    _=choose(value,revision:observedRevision)
                })) {
                    ForEach(SleepRoutine.presets,id:\.self) {value in
                        Text("\(value) 分钟").tag(value)
                    }
                    if !SleepRoutine.presets.contains(prepared) {Text("自定义 \(prepared) 分钟").tag(prepared)}
                }
                Button("自定义助眠时长…",systemImage:"slider.horizontal.3") {
                    guard permittedRevision(observedRevision) else {rejected=true;return}
                    customDraft=prepared;customRevision=observedRevision;rejected=false;custom=true
                }
                Button("按具体时刻停止…",systemImage:"clock") {
                    guard permittedRevision(observedRevision) else {rejected=true;return}
                    exactRevision=observedRevision;exactPanel=true
                }
            } label: {
                HStack(spacing:8) {
                    Label("\(prepared) 分钟后停声",systemImage:"timer")
                        .font(.subheadline.weight(.medium))
                    if expanded {Spacer(minLength:0)}
                    Image(systemName:"chevron.down").font(.caption2)
                }.frame(maxWidth:expanded ? .infinity:nil,minHeight:44)
                #if DEBUG && targetEnvironment(simulator)
                .onAppear {
                    if !expanded,ProcessInfo.processInfo.arguments.contains("--sleep-preparation-token") {
                        SleepPreparationSmoke.shared.menu(id:preparationMenuID,minutes:prepared)
                    }
                }
                .onChange(of:prepared) {_,value in
                    if !expanded,ProcessInfo.processInfo.arguments.contains("--sleep-preparation-token") {
                        SleepPreparationSmoke.shared.menu(id:preparationMenuID,minutes:value)
                    }
                }
                .onDisappear {SleepPreparationSmoke.shared.menu(id:preparationMenuID,minutes:nil)}
                #endif
            }.buttonStyle(.glass)
                .accessibilityLabel("准备助眠时长或具体停止时刻")
                .accessibilityValue("\(prepared) 分钟，尚未开始定时")
                .accessibilityHint("选择时长不会开始；按具体时刻需明确开始助眠。")
            if expanded,let example=SleepRelativePreparation(minutes:prepared,reference:exampleReference) {
                Text(example.label()).font(.caption2).foregroundStyle(.secondary)
                    .frame(maxWidth:.infinity,alignment:.leading)
                    .fixedSize(horizontal:false,vertical:true)
            }
            if rejected {
                Text("当前声音或定时已变化，请重新选择。").font(.caption2).foregroundStyle(.secondary)
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {await verifyPreparation()}
        #endif
        .onAppear {exampleReference = .now}
        .onChange(of:minutes) {_,_ in exampleReference = .now}
        .onChange(of:scenePhase) {_,phase in if phase == .active {exampleReference = .now}}
        .sheet(isPresented:$exactPanel) {
            SleepExactCutoffSheet(sound:sound,scene:scene,revision:exactRevision)
        }
        .sheet(isPresented:$custom) {
            NavigationStack {
                Form {
                    Section("时长预览") {
                        Text("\(customDraft) 分钟").font(.largeTitle).monospacedDigit()
                        Slider(value:Binding(get:{Double(customDraft)},set:{customDraft=Int($0.rounded())}),
                               in:1...180,step:1).tint(scene.accent)
                        Stepper("精确调整",value:$customDraft,in:1...180)
                        Text("仅准备时长，不开始计时或播放。").font(.caption).foregroundStyle(.secondary)
                        if rejected || customRevision != sound.sleepScheduleRevision || sound.sleepTimer.isActive {
                            Text("当前定时已变化，未修改时长。请关闭后重新打开。").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }.navigationTitle("自定义助眠时长").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement:.cancellationAction) {Button("取消") {custom=false}}
                        ToolbarItem(placement:.confirmationAction) {
                            Button("完成") {
                                guard let customRevision,choose(customDraft,revision:customRevision) else {return}
                                custom=false
                            }.disabled(customRevision != sound.sleepScheduleRevision || sound.sleepTimer.isActive)
                        }
                    }
            }.presentationDetents([.medium,.large])
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyPreparation() async {
        guard !expanded,let bridge=PureControlsCaptureBridge(argument:"--sleep-preparation-token",directoryPrefix:"sleep-preparation-") else {return}
        let category="SleepPreparationSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        guard await bridge.wait(seconds:40,condition:{bridge.received("preparation-baseline")}),
              !sound.sleepTimer.isActive,sound.sleepCompletedAt==nil,(1...180).contains(minutes) else {
            bridge.fail("actual idle sleep preparation baseline unavailable",category:category);return
        }
        let original=minutes,revision=sound.sleepScheduleRevision,timer=sound.sleepTimer
        let playback=sound.playbackControlIntent,originalAudio=sound.previewSleepControlAudio()
        let probe=SleepPreparationSmoke.shared
        @MainActor func unchanged()->Bool {
            sound.sleepTimer==timer && sound.sleepScheduleRevision==revision &&
                sound.playbackControlIntent==playback && sound.previewSleepControlAudio()==originalAudio &&
                sound.sleepCompletedAt==nil
        }
        guard await bridge.wait(seconds:30,condition:{probe.matches(minutes:original) && unchanged()}),
              bridge.publish("preparation-ready"),
              await bridge.wait(seconds:120,condition:{bridge.received("preparation-captured")}),
              probe.matches(minutes:original),unchanged() else {
            bridge.fail("original actual ready menu and clock screenshot missing",category:category);return
        }
        let next=original == 45 ? 30:45
        // Exactly the real selection callback used by the menu, not an
        // assignment to the clock Text or a fake system audio notification.
        guard choose(next,revision:revision),unchanged(),
              await bridge.wait(seconds:25,condition:{probe.matches(minutes:next) && unchanged()}),
              !choose(original,revision:revision &+ 1),minutes==next,unchanged(),
              choose(original,revision:revision),
              await bridge.wait(seconds:25,condition:{probe.matches(minutes:original) && unchanged()}) else {
            bridge.fail("draft choice failed to update actual menu/clock or changed playback/timer",category:category);return
        }
        log.notice("actual preparation choice updated real ready menu and clock then restored without creating a cutoff or changing sound")
        guard bridge.publish("preparation-restored") else {
            bridge.fail("could not preserve actual restored preparation evidence",category:category);return
        }
    }
    #endif
}

/// Used by both the home sleep space and the full-screen sleep sanctuary.
/// Preferences are local; changing the duration does not start or reset audio.
struct SleepSessionControls:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let compact:Bool
    let elaborate:Bool
    var showsOptions=true
    var showsPrimary=true
    var showsDurationGlance=false
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @Environment(\.dynamicTypeSize) private var dynamicType
    var body:some View {
        // The visible action is fixed for this render. A stale Start cannot
        // change into Stop if a different window starts a schedule meanwhile.
        let displayedStop=sound.playbackControlIntent
        let presentation=SleepControlPresentation(intent:displayedStop,completed:sound.sleepCompletedAt != nil)
        let wasActive=displayedStop.includesSchedule
        let relativeStart=SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:SleepRoutine.clampedMinutes(minutes))
        VStack(spacing:11) {
            if !wasActive && (showsOptions || showsDurationGlance) {
                SleepDurationPreparationControl(sound:sound,scene:scene,minutes:$minutes,expanded:showsOptions)
            }
            if showsOptions {
            let arrangement = dynamicType.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing:8)):AnyLayout(HStackLayout(spacing:3))
            arrangement {
                Menu {
                    Picker("结束渐弱",selection:$sound.sleepFadeSeconds) {
                        ForEach(AmbientSound.supportedSleepFades,id:\.self) {v in
                            Text(v==0 ? "立即停止":"\(v) 秒").tag(v)
                        }
                    }
                } label: {
                    Label(sound.sleepFadeSeconds==0 ? "立即停止":"渐弱 \(sound.sleepFadeSeconds)s",systemImage:"waveform.path")
                        .font(.caption).padding(.horizontal,9).frame(minHeight:44)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
                if !dynamicType.isAccessibilitySize {Spacer(minLength:3)}
                Button {
                    withAnimation(elaborate ? .spring(response:0.32,dampingFraction:0.9):nil) {breathing.toggle()}
                } label: {
                    Label(breathing ? "呼吸光环开启":"呼吸光环",systemImage:"wind")
                        .font(.caption).foregroundStyle(breathing ? scene.accent:.white.opacity(0.8))
                        .padding(.horizontal,9).frame(minHeight:44)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
                    .accessibilityLabel("呼吸光环")
                    .accessibilityValue(breathing ? "开启":"关闭")
            }
            }
            if showsPrimary {
                let layout=dynamicType.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing:7)):AnyLayout(HStackLayout(spacing:7))
                layout {
                    Button {
                        if wasActive {SleepControlActions.stopNow(sound,intent:displayedStop)}
                        else {_=sound.startSleepTimer(relative:relativeStart,scene:scene)}
                    } label: {
                        FocusMomentLabel(title:presentation.primaryTitle,
                            symbol:wasActive ? "stop.fill":"moon.stars.fill",elaborate:elaborate)
                            .font(.headline).frame(maxWidth:.infinity,minHeight:44).padding(.vertical,8)
                    }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                        .accessibilityHint(presentation.primaryHint)
                    // Undated ambient audio must remain immediately stoppable,
                    // even after the user deliberately removes its cutoff.
                    if !wasActive && displayedStop.action != .start {
                        Button {_=SleepControlActions.stopNow(sound,intent:displayedStop)} label: {
                            Label(presentation.shortStopTitle,systemImage:"stop.fill")
                                .font(.caption.weight(.medium)).frame(minHeight:44)
                                .padding(.horizontal,6)
                        }.buttonStyle(.glass)
                            .accessibilityLabel(presentation.stopTitle)
                            .accessibilityHint("停止静屿环境音，不影响 Apple Music 或专注计时")
                    }
                }
            }
        }

    }
}

#if DEBUG && targetEnvironment(simulator)
/// A per-launch token and actual process ID bind host acknowledgements to the
/// real simulator UI session. These files never exist in a Release build.
@MainActor private struct WindDownCaptureBridge {
    let token:String
    let directory:URL
    let pid:Int32
    init?() {
        let args=ProcessInfo.processInfo.arguments
        guard let i=args.firstIndex(of:"--wind-down-token"),args.indices.contains(i+1),
              let uuid=UUID(uuidString:args[i+1]),uuid.uuidString.lowercased()==args[i+1] else {return nil}
        token=args[i+1]
        pid=ProcessInfo.processInfo.processIdentifier
        directory=FileManager.default.temporaryDirectory.appendingPathComponent("wind-down-\(token)",isDirectory:true)
        do {try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)}
        catch {return nil}
    }
    private func payload(_ phase:String)->String {"\(pid) \(token) \(phase)\n"}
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
        let end=Date.now.addingTimeInterval(seconds)
        while !Task.isCancelled && Date.now < end {
            if condition() {return true}
            do {try await Task.sleep(for:.milliseconds(200))} catch {return false}
        }
        return false
    }
    func fail(_ message:String) {
        Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke").error("capture handshake failed: \(message,privacy:.public)")
        _ = publish("failure")
    }
}
#endif

#if DEBUG
private struct SnowBedroomConditionalEvidence:ViewModifier {
    let enabled:Bool
    let part:SnowBedroomSmoke.Part
    @ViewBuilder func body(content:Content)->some View {
        if enabled,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
            content.modifier(SnowBedroomPartEvidence(part:part))
        } else {content}
    }
}
#endif

/// The full-screen sleep sanctuary shows only sleep state and optional controls.
/// No changes to system brightness, device settings or the focus timer.
struct SleepImmersiveView:View {
    @Bindable var sound:AmbientSound
    let presets:ScenePresetStore
    // Read-only independent focus evidence for the simulator, never an
    // action dependency of the sleep workspace.
    let focusSnapshot:@MainActor ()->FocusSession
    @State private var presetLibrary=false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    @AppStorage("scene.v1") private var sceneKey=AmbientScene.rain.rawValue
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @AppStorage("appearance.sleepDim") private var dim=0.24
    @AppStorage("sleep.blankOnComplete") private var blankOnComplete=false
    @AppStorage("sleep.quietWindow") private var manualQuiet=false
    @AppStorage("sleep.stillScene") private var still=false
    @AppStorage("appearance.sleepSnowBedroom") private var snowBedroom=false
    private var automaticNightWindow:Bool {sound.isSleepNightWindowVisible}
    private var quiet:Bool {manualQuiet || automaticNightWindow}
    private var curtainVisible:Bool {
        SleepWindDownPolicy.curtainVisible(enabled:blankOnComplete,completedAt:sound.sleepCompletedAt,dismissedAt:sound.dismissedSleepCurtainAt)
    }
    @AppStorage("appearance.economyRendering") private var economy=false
    @AppStorage("appearance.cinematicMotion") private var cinematic=true
    @State private var lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var chrome=true
    @State private var nightDetails=false
    #if DEBUG && targetEnvironment(simulator)
    @State private var windDownCurtainMounted=false
    @State private var windDownActiveReadoutMounted=false
    @State private var pureSleepMounted=false
    @State private var previewSleepDockIDs=Set<UUID>()
    private var previewSleepDockMounted:Bool {!previewSleepDockIDs.isEmpty}
    @State private var previewToolbarStress=false
    #endif
    private var scene:AmbientScene {AmbientScene(rawValue:sceneKey) ?? .rain}
    private var elaborate:Bool {!quiet && MotionPolicy.allowsElaborate(enabled:cinematic,reduceMotion:reduceMotion,economy:economy,lowPower:lowPower)}
    var body:some View {
        GeometryReader {geometry in
            let size=geometry.size
            let short=size.height<510
            let horizontal=size.width>size.height*1.15
            let room=SnowBedroomPolicy.composition(width:Double(size.width),height:Double(size.height),
                accessibility:dynamicType.isAccessibilitySize,
                enabled:SnowBedroomPolicy.enabled(sceneKey:scene.rawValue,sleep:true,selected:snowBedroom,quiet:quiet))
            let full=CGSize(width:size.width+geometry.safeAreaInsets.leading+geometry.safeAreaInsets.trailing,
                            height:size.height+geometry.safeAreaInsets.top+geometry.safeAreaInsets.bottom)
            let roomOpening=SnowBedroomPolicy.aperture(width:Double(full.width),height:Double(full.height),composition:room)
            let roomBottom=roomOpening.map {
                geometry.frame(in:.global).minY-geometry.safeAreaInsets.top+CGFloat($0.y+$0.height)+min(18,CGFloat($0.width)*0.05)
            }
            // Short landscape uses the same absolute opening plus safe
            // insets as the actual bedroom surface. A fixed percentage of
            // the inner content cannot ensure separation on asymmetric
            // safe-area/window geometry.
            let roomRight=roomOpening.map {
                geometry.frame(in:.global).minX-geometry.safeAreaInsets.leading+CGFloat($0.x+$0.width)
            }
            ZStack {
                SleepBedroomBackdrop(scene:scene,animate:sound.sleepCompletedAt == nil,quiet:quiet,still:still,composition:room)
                if !quiet {
                    WindowlineSceneScrim(sleeping:true)
                    SleepDimmingLayer(sound:sound)
                }
                VStack(spacing:short ? 5:10) {
                    sleepToolbar
                    sleepContent(size:size,wideAndShort:horizontal && short,room:room,roomBottom:roomBottom,roomRight:roomRight)
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if ProcessInfo.processInfo.arguments.contains("--preview-wind-down"),sound.sleepTimer.isActive {
                                Color.clear.allowsHitTesting(false).accessibilityHidden(true)
                                    .onAppear {windDownActiveReadoutMounted=true}
                                    .onDisappear {windDownActiveReadoutMounted=false}
                            }
                        }
                        #endif
                    NowPlayingBar(immersive:true,quiet:quiet,summaryOnly:!chrome)
                        .frame(maxWidth:500)
                }.padding(.horizontal,short ? 12:18).padding(.vertical,short ? 4:11)
                    .frame(maxWidth:1100,maxHeight:.infinity)
            }
        }.statusBarHidden(true)
            // The actual black curtain is modal to touch and assistive navigation.
            // Underlying sleep/music controls must not be activated through it.
            .accessibilityHidden(curtainVisible).allowsHitTesting(!curtainVisible)
            .overlay {
                if curtainVisible {
                    SleepCompletionCurtain {
                        withAnimation(elaborate ? .easeOut(duration:0.35):nil) {sound.dismissSleepCurtain()}
                    }.transition(.opacity)
                        .onAppear {
                            #if DEBUG && targetEnvironment(simulator)
                            if ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
                                windDownCurtainMounted=true
                                Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke").notice("sleep curtain appeared")
                            }
                            #endif
                        }
                        .onDisappear {
                            #if DEBUG && targetEnvironment(simulator)
                            windDownCurtainMounted=false
                            #endif
                        }
                }
            }
            .animation(elaborate ? .easeInOut(duration:0.8):nil,value:curtainVisible)
            #if DEBUG && targetEnvironment(simulator)
            .task {await runWindDownCapture()}
            .task {await runPureSleepCapture()}
            #endif
            .sheet(isPresented:$presetLibrary) {
                ScenePresetSheet(presets:presets,sound:sound,scene:scene,workspace:.sleep)
            }
            .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) {_ in
                lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
            }
            .alert("环境音",isPresented:Binding(get:{sound.errorMessage != nil},set:{if !$0 {sound.errorMessage=nil}})) {
                Button("好",role:.cancel) {sound.errorMessage=nil}
            } message: {Text(sound.errorMessage ?? "")}
    }
    #if DEBUG && targetEnvironment(simulator)
    /// The fixture changes only when the host confirms a verified capture.
    /// Time and audio still finish naturally on the existing SleepTimer.
    @MainActor private func runWindDownCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-wind-down"),
              let bridge=WindDownCaptureBridge() else {return}
        let log=Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke")
        guard bridge.publish("ready"),
              await bridge.wait(seconds:90,condition:{bridge.received("start")}) else {
            bridge.fail("harness start missing");return
        }
        blankOnComplete=true
        guard let deadline=sound.previewWindDown(scene:scene) else {
            bridge.fail("real start or original Play rejection missing");return
        }
        let oldStop=sound.playbackControlIntent
        guard oldStop.action == .stop,
              await bridge.wait(seconds:15,condition:{
                  windDownActiveReadoutMounted && sound.previewWindDownActive(deadline:deadline)
              }),
              bridge.publish("active-ready"),
              await bridge.wait(seconds:65,condition:{bridge.received("active-ack")}),
              windDownActiveReadoutMounted,sound.previewWindDownActive(deadline:deadline),!curtainVisible else {
            bridge.fail("active capture not acknowledged before real deadline");return
        }
        log.notice("active screenshot acknowledged while both players and original deadline active")
        guard bridge.publish("active-accepted"),
              await bridge.wait(seconds:90,condition:{
                  curtainVisible && windDownCurtainMounted && sound.previewWindDownCompleted(deadline:deadline)
              }) else {
            bridge.fail("real deadline or curtain state missing");return
        }
        let oldDismissedAt=sound.dismissedSleepCurtainAt
        let oldNightWindow=sound.isSleepNightWindowVisible
        // The previously offered Stop now runs through the production handler
        // against the naturally completed night. It must not restart playback
        // or erase either the cutoff receipt or the mounted completion curtain.
        guard !SleepControlActions.stopNow(sound,intent:oldStop),
              sound.previewWindDownCompleted(deadline:deadline),
              sound.dismissedSleepCurtainAt==oldDismissedAt,
              sound.isSleepNightWindowVisible==oldNightWindow,
              curtainVisible,windDownCurtainMounted,
              bridge.publish("curtain-ready") else {
            bridge.fail("old Stop changed completed night or curtain");return
        }
        log.notice("old Stop rejected after actual cutoff without restarting audio or clearing curtain")
        guard await bridge.wait(seconds:120,condition:{bridge.received("curtain-ack")}),
              curtainVisible,windDownCurtainMounted,sound.previewWindDownCompleted(deadline:deadline) else {
            // A bounded failed fixture can still be dismissed, never accepted.
            bridge.fail("curtain capture not acknowledged in real completed state")
            if curtainVisible {sound.dismissSleepCurtain()}
            return
        }
        log.notice("curtain screenshot acknowledged while original deadline completed")
        sound.dismissSleepCurtain()
        guard await bridge.wait(seconds:30,condition:{
            !curtainVisible && !windDownCurtainMounted && sound.dismissedSleepCurtainAt == deadline
                && sound.previewWindDownCompleted(deadline:deadline)
        }),bridge.publish("dismissed-ready") else {
            bridge.fail("real curtain dismissal missing");return
        }
        log.notice("sleep curtain dismissed")
        guard await bridge.wait(seconds:120,condition:{bridge.received("dismissed-ack")}),
              !curtainVisible,sound.dismissedSleepCurtainAt == deadline,
              sound.previewWindDownCompleted(deadline:deadline) else {
            bridge.fail("restored screen capture not acknowledged");return
        }
        log.notice("dismissed screenshot acknowledged with completed timer and stopped players")
        _ = bridge.publish("complete")
    }
    #endif

    private var toolbarStressCategory:String? {
        #if DEBUG && targetEnvironment(simulator)
        return previewToolbarStress ? "SleepWorkspaceSmoke":nil
        #else
        return nil
        #endif
    }
    private var sleepToolbar:some View {
        WindowlineImmersiveToolbar(stressCategory:toolbarStressCategory) {
            Button {dismiss()} label: {
                Image(systemName:"arrow.down.right.and.arrow.up.left").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel("退出助眠全屏")
        } center: {
            if automaticNightWindow {
                Button {sound.restoreSleepNightWindow()} label: {
                    Label(manualQuiet ? "结束自动静听":"本次恢复背景",systemImage:"photo")
                        .font(.caption.weight(.medium)).lineLimit(dynamicType.isAccessibilitySize ? 3:2)
                        .multilineTextAlignment(.center).frame(minHeight:44)
                }.buttonStyle(.glass).tint(scene.accent)
                    .accessibilityHint(manualQuiet ? "手动静听仍会保留":"只恢复本次背景，不改变音量或计时")
            } else if chrome {
                sleepSceneMenu
            } else {
                sleepSceneTitle
            }
        } trailing: {
            HStack(spacing:5) {
                if !chrome,!curtainVisible,let intent=sound.pureStopIntent {
                    pureSleepAction(intent)
                }
                if manualQuiet {
                    QuietWindowButton(enabled:$manualQuiet,accent:scene.accent)
                }
                Button {
                    withAnimation(elaborate ? .spring(response:0.36,dampingFraction:0.9):nil) {chrome.toggle()}
                } label: {
                    Image(systemName:chrome ? "eye.slash":"eye").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
                        .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel(chrome ? "隐藏助眠控件":"显示助眠控件")
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .environment(\.dynamicTypeSize,previewToolbarStress ? .accessibility5:dynamicType)
        .frame(width:previewToolbarStress ? 220:nil)
        #endif
    }

    private func pureSleepAction(_ intent:SleepPureStopIntent)->some View {
        Button {sound.performPureStop(intent)} label: {
            Image(systemName:"stop.fill").font(.system(size:18,weight:.semibold))
                .frame(width:44,height:44).foregroundStyle(scene.accent)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
            .accessibilityLabel(intent.includesSchedule ? "立即停止环境音与本次助眠计时":
                                (sound.isAwaitingResume ? "取消环境音自动恢复":"立即停止环境音"))
            .accessibilityHint("不影响专注计时或 Apple Music")
            #if DEBUG && targetEnvironment(simulator)
            .task {
                if PureControlsCaptureBridge.requested {pureSleepMounted=true}
            }
            .onDisappear {pureSleepMounted=false}
            #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifySnowBedroomCapture(bridge:PureControlsCaptureBridge,focus:FocusSession,sleep:SleepTimerState,
                                                       audio:AmbientSound.SleepControlAudioEvidence) async -> Bool {
        let category="SleepWorkspaceSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let probe=SnowBedroomSmoke.shared
        let defaults=UserDefaults.standard
        let keys=["appearance.photoScenes","appearance.liveSceneVideos","appearance.hdScenes","appearance.sceneDim",
                  "appearance.sleepDim","appearance.trainJourney","focus.stillScene","focus.quietWindow"]
        let sourceSettings:[NSObject?]=keys.map {defaults.object(forKey:$0) as? NSObject}
        func unchanged()->Bool {
            let currentSettings:[NSObject?]=keys.map {defaults.object(forKey:$0) as? NSObject}
            return scene == .snow && focusSnapshot()==focus && sound.sleepTimer==sleep &&
                sound.previewSleepControlAudio()==audio && chrome && !curtainVisible &&
                currentSettings==sourceSettings
        }
        guard !snowBedroom,!still,!quiet,unchanged(),probe.rememberOriginal() else {return false}
        defer {snowBedroom=false;still=false;manualQuiet=false}

        // The identical real action used by the visible snow-only menu.
        toggleSnowBedroom()
        guard await bridge.wait(seconds:30,condition:{probe.framedReady && probe.layoutReady(landscape:false)}),
              let position=probe.position,unchanged(),
              await bridge.wait(seconds:8,condition:{
                  if let next=probe.position {return abs(next-position)>0.06}
                  return false
              }),bridge.publish("snow-bedroom-dynamic-ready"),
              await bridge.wait(seconds:90,condition:{bridge.received("snow-bedroom-dynamic-captured")}),
              probe.framedReady,probe.layoutReady(landscape:false),unchanged(),snowBedroom,!still,!quiet else {return false}
        log.notice("bedroom snow actual original silent player and native window aperture progressed without replacing player")
        log.notice("bedroom portrait actual clock and primary control separated below native window")
        guard bridge.publish("snow-bedroom-portrait-accepted") else {return false}

        // Rotate the actual UIWindowScene, never an edited screenshot.
        // The original native exterior/player stays the same on both axes.
        guard let windowScene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}) else {return false}
        func requestOrientation(_ landscape:Bool) {
            for window in windowScene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                window.rootViewController?.presentedViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:landscape ? .landscape:.portrait)) {error in
                log.error("bedroom actual geometry request denied: \(error.localizedDescription,privacy:.public)")
            }
        }
        @MainActor func rejectLandscape(_ reason:String) async -> Bool {
            let actual=probe.captureDiagnostic(landscape:true)
            let orientation=windowScene.effectiveGeometry.interfaceOrientation.rawValue
            let state="orientation=\(orientation) bounds=\(windowScene.windows.map {$0.bounds}) unchanged=\(unchanged()) selected=\(snowBedroom) still=\(still) quiet=\(quiet) focusSame=\(focusSnapshot()==focus) sleepSame=\(sound.sleepTimer==sleep) audioSame=\(sound.previewSleepControlAudio()==audio)"
            bridge.fail("bedroom landscape \(reason); \(state); \(actual)",category:category)
            // Keep the real rejected stage mounted just for a bounded
            // diagnostic capture. This acknowledgment cannot pass a gate.
            _=await bridge.wait(seconds:22,condition:{bridge.received("snow-bedroom-diagnostic-captured")})
            return false
        }
        requestOrientation(true)
        guard await bridge.wait(seconds:35,condition:{
            windowScene.effectiveGeometry.interfaceOrientation.isLandscape &&
                probe.framedReady && probe.layoutReady(landscape:true)
        }) else {return await rejectLandscape("actual orientation/aperture/geometry not ready")}
        guard let landscapePosition=probe.position,unchanged() else {
            return await rejectLandscape("actual native player position or original independent state missing")
        }
        guard await bridge.wait(seconds:8,condition:{
            if let next=probe.position {return abs(next-landscapePosition)>0.06}
            return false
        }),bridge.publish("snow-bedroom-landscape-ready") else {
            return await rejectLandscape("original player did not demonstrably progress")
        }
        guard await bridge.wait(seconds:90,condition:{bridge.received("snow-bedroom-landscape-captured")}),
              windowScene.effectiveGeometry.interfaceOrientation.isLandscape,
              probe.framedReady,probe.layoutReady(landscape:true),unchanged() else {
            return await rejectLandscape("actual landscape capture acknowledgment or final unchanged state missing")
        }
        log.notice("bedroom landscape actual native window and separate clock and primary control kept original progressing player")
        guard bridge.publish("snow-bedroom-landscape-accepted") else {return false}
        requestOrientation(false)
        guard await bridge.wait(seconds:35,condition:{
            windowScene.effectiveGeometry.interfaceOrientation.isPortrait &&
                probe.framedReady && probe.layoutReady(landscape:false)
        }),unchanged() else {
            bridge.fail("bedroom portrait return lost original player, aperture or actual controls",category:category);return false
        }

        // The original still selection must release the AV layer and mount
        // the actual matched landscape photograph with no weather timeline.
        still=true
        guard await bridge.wait(seconds:30,condition:{probe.framedStillReady && probe.layoutReady(landscape:false)}),
              unchanged(),bridge.publish("snow-bedroom-still-ready"),
              await bridge.wait(seconds:120,condition:{bridge.received("snow-bedroom-still-captured")}),
              probe.framedStillReady,probe.layoutReady(landscape:false),unchanged(),snowBedroom,still,!quiet else {return false}
        log.notice("bedroom snow native still photograph mounted without video or weather timeline")
        guard bridge.publish("snow-bedroom-still-accepted") else {return false}

        // A real black-window branch removes both interior and exterior.
        manualQuiet=true
        guard await bridge.wait(seconds:25,condition:{probe.blackReady}),unchanged(),quiet else {return false}
        log.notice("bedroom snow quiet window removed the actual room and both media branches")
        guard bridge.publish("snow-bedroom-quiet-accepted") else {return false}
        // Explicitly return to original snow while keeping both clocks and
        // original dual natural players (no scene or audio change command).
        toggleSnowBedroom();still=false;manualQuiet=false
        guard await bridge.wait(seconds:30,condition:{probe.plainReady}),
              unchanged(),!snowBedroom,!still,!quiet else {return false}
        log.notice("bedroom snow returned to original native full scene with exact focus sleep audio and original visual settings")
        return bridge.publish("snow-bedroom-complete")
    }

    @MainActor private func runPureSleepCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-sleep-running"),
              let bridge=PureControlsCaptureBridge() else {return}
        let category="SleepWorkspaceSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let snowFixture=ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")
        if snowFixture {
            // The existing ordinary sanctuary screenshot remains a genuine
            // original snow scene, with no bedroom or static mode preselected.
            snowBedroom=false;still=false;manualQuiet=false
            guard scene == .snow,await bridge.wait(seconds:40,condition:{
                SnowBedroomSmoke.shared.plainReady && sound.sleepTimer.isActive && sound.previewSleepControlAudio() != nil
            }),bridge.publish("snow-original-ready") else {
                bridge.fail("ordinary actual snow scene or dual audio was not ready",category:category);return
            }
        }
        // Both actual old markers have independent same-process receipts
        // at their real production/visible Text origin. This is stronger
        // than querying a congested host log before the actual capture.
        func actualOriginalReady()->Bool {
            let focus=focusSnapshot()
            guard chrome,previewSleepDockMounted,!curtainVisible,focus.isRunning,
                  let deadline=sound.sleepTimer.deadline,let started=focus.startedAt,
                  sound.previewSleepControlAudio() != nil else {return false}
            return bridge.received("sleep-active-\(deadline.timeIntervalSinceReferenceDate)-\(started.timeIntervalSinceReferenceDate)") &&
                bridge.received("sleep-cutoff-\(deadline.timeIntervalSinceReferenceDate)")
        }
        guard await bridge.wait(seconds:60,condition:{actualOriginalReady()}),
              let audio=sound.previewSleepControlAudio() else {
            bridge.fail("actual original sleep start, mounted cutoff, normal dock or real dual audio missing",category:category);return
        }
        let originalFocus=focusSnapshot(),originalSleep=sound.sleepTimer
        let originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still
        guard bridge.publish("sleep-original-ready"),
              await bridge.wait(seconds:240,condition:{
                  if bridge.received("failure") {return false}
                  if bridge.received("original-retry-request"),!bridge.received("original-retry-ready") {
                      guard actualOriginalReady(),(!snowFixture || SnowBedroomSmoke.shared.plainReady),
                            focusSnapshot()==originalFocus,sound.sleepTimer==originalSleep,
                            sound.previewSleepControlAudio()==audio,sceneKey==originalScene,
                            manualQuiet==originalQuiet,still==originalStill else {
                          bridge.fail("original capture retry was not the same actual mounted night",category:category)
                          return false
                      }
                      guard bridge.publish("original-retry-ready") else {return false}
                  }
                  return bridge.received("original-captured")
              }),
              actualOriginalReady(),focusSnapshot()==originalFocus,sound.sleepTimer==originalSleep,
              sound.previewSleepControlAudio()==audio,sceneKey==originalScene,
              manualQuiet==originalQuiet,still==originalStill,
              bridge.publish("sleep-original-accepted") else {
            bridge.fail("original real sleep image acknowledgment changed session, audio or visible cutoff",category:category);return
        }
        log.notice("original sleep screenshot acknowledged with actual mounted cutoff and unchanged original two timers and players")
        func unchangedPreferences()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalScene &&
                manualQuiet==originalQuiet && still==originalStill &&
                sound.overrideScene==audio.overrideSource && sound.layerScene==audio.configuredLayer &&
                sound.volume==audio.volume && sound.blendFraction==audio.blend &&
                sound.sleepFadeSeconds==audio.fade && sound.sleepNightWindowMinutes==audio.nightLead
        }
        guard originalFocus.isRunning else {
            bridge.fail("independent actual focus interval missing",category:category);return
        }
        if snowFixture {
            guard await verifySnowBedroomCapture(bridge:bridge,focus:originalFocus,sleep:originalSleep,audio:audio),
                  unchangedPreferences() else {
                bridge.fail("bedroom did not preserve genuine focus and night state",category:category);return
            }
        }
        chrome=false
        guard await bridge.wait(seconds:25,condition:{
            !chrome && pureSleepMounted && !previewSleepDockMounted && bridge.received("calm-sleep-readout")
        }),sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio,
              unchangedPreferences(),!curtainVisible,bridge.publish("pure-ready") else {
            bridge.fail("actual pure night stop action not mounted",category:category);return
        }
        log.notice("pure sleep actual hidden dock and mounted stop preserve real active cutoff and both players")
        guard await bridge.wait(seconds:120,condition:{bridge.received("pure-captured")}),
              !chrome,pureSleepMounted,!previewSleepDockMounted,!curtainVisible,
              sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio,
              unchangedPreferences() else {
            bridge.fail("pure sleep screenshot did not preserve real active deadline",category:category);return
        }
        if ProcessInfo.processInfo.arguments.contains("--pure-toolbar-stress") {
            previewToolbarStress=true
            guard await bridge.wait(seconds:25,condition:{
                bridge.received("toolbar-stress-layout") && pureSleepMounted &&
                    !previewSleepDockMounted && !chrome
            }),sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio,
                  unchangedPreferences(),!curtainVisible,bridge.publish("stress-ready"),
                  await bridge.wait(seconds:120,condition:{bridge.received("stress-captured")}),
                  previewToolbarStress,pureSleepMounted,!curtainVisible,sound.sleepTimer==originalSleep,
                  sound.previewSleepControlAudio()==audio,unchangedPreferences() else {
                bridge.fail("sleep AX5 narrow toolbar capture was not real active stage",category:category);return
            }
            previewToolbarStress=false
            guard await bridge.wait(seconds:25,condition:{pureSleepMounted && !chrome}),
                  sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio,unchangedPreferences() else {
                bridge.fail("sleep normal size did not preserve active stage",category:category);return
            }
            log.notice("pure sleep AX5 constrained toolbar screenshot acknowledged without changing real night deadline")
            guard bridge.publish("sleep-stress-accepted") else {
                bridge.fail("could not preserve actual sleep AX5 evidence",category:category);return
            }
        }
        guard let intent=sound.pureStopIntent,
              sound.performPureStop(intent),sound.previewSleepControlStopped(),
              sound.pureStopIntent==nil,unchangedPreferences(),
              await bridge.wait(seconds:25,condition:{!pureSleepMounted && !chrome}) else {
            bridge.fail("actual pure night stop did not release both players or changed focus",category:category);return
        }
        chrome=true
        guard await bridge.wait(seconds:25,condition:{previewSleepDockMounted && !pureSleepMounted}),
              sound.previewSleepControlStopped(),unchangedPreferences(),!curtainVisible else {
            bridge.fail("restoring night controls changed focus or restarted audio",category:category);return
        }
        log.notice("pure sleep actual stop released both players without false completion and retained focus restored normal dock")
        guard bridge.publish("sleep-stop-accepted"),bridge.publish("complete") else {
            bridge.fail("could not preserve actual completed pure sleep evidence",category:category);return
        }
    }
    #endif

    private func toggleSnowBedroom() {snowBedroom.toggle()}

    private var sleepSceneTitle:some View {
        Label(quiet ? "静听模式":(still ? "静景":(scene == .snow && snowBedroom ? "卧室雪夜":scene.title)),
              systemImage:quiet ? "headphones":(still ? "photo":scene.symbol))
            .font(.subheadline.weight(.medium)).foregroundStyle(scene.accent)
            .lineLimit(dynamicType.isAccessibilitySize ? 3:2)
    }

    private var sleepSceneMenu:some View {
        Menu {
            if automaticNightWindow {
                // The actual night deadline still owns this automatic black
                // window. Its existing restore action remains separate.
                Button(manualQuiet ? "关闭手动静听":"开启手动静听",systemImage:"headphones") {manualQuiet.toggle()}
            } else {
                WindowSceneMenuChoices(selection:WindowSceneSelection.binding(quiet:$manualQuiet,still:$still))
            }
            SleepNightWindowPicker(sound:sound)
            if scene == .snow && !quiet {
                Button(snowBedroom ? "恢复雪夜全景":"卧室窗景",systemImage:snowBedroom ? "photo":"window.vertical.closed") {
                    toggleSnowBedroom()
                }
                .accessibilityHint("只更改画面，不影响原有声音或计时")
            }
            if !quiet {
                VisualOnlyWindowMenu(sound:sound,sceneKey:$sceneKey,owner:.sleep)
            }
            ForEach(AmbientScene.allCases) {item in
                Button(item.title,systemImage:item.symbol) {sceneKey=item.rawValue;sound.changeScene(item)}
            }
        } label: {
            HStack(spacing:4) {
                sleepSceneTitle
                Image(systemName:"chevron.down").font(.caption2).foregroundStyle(scene.accent)
            }.frame(minHeight:44)
        }.accessibilityLabel("助眠场景与画面模式")
    }

    @ViewBuilder private func sleepContent(size:CGSize,wideAndShort:Bool,room:SnowBedroomPolicy.Composition,roomBottom:CGFloat?,roomRight:CGFloat?)->some View {
        if room != .original && (!chrome || !nightDetails) {
            // The explicit bedroom's actual aperture gets the calm visual
            // priority. The clock/actions occupy a separate room surface.
            // Normal/quiet, accessibility and expanded settings keep the
            // established responsive scrolling path.
            GeometryReader {available in
                let area=available.size
                if room == .windowBeside {
                    let left=max(0,min(area.width,(roomRight ?? available.frame(in:.global).minX)-available.frame(in:.global).minX))
                    HStack(spacing:12) {
                        Color.clear.frame(width:left).accessibilityHidden(true)
                        VStack(spacing:4) {
                            sleepReadout(diameter:min(148,area.height*0.49,area.width*0.36),bedroom:true)
                            if chrome {sleepDock(maxHeight:max(74,area.height*0.48),bedroom:true)}
                        }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    }
                } else {
                    let top=max(0,min(area.height,max(0,(roomBottom ?? available.frame(in:.global).minY)-available.frame(in:.global).minY)))
                    let lower=max(1,area.height-top)
                    ScrollView {
                        VStack(spacing:6) {
                            sleepReadout(diameter:min(208,area.width*0.60,max(112,lower*0.57)),bedroom:true)
                            if chrome {sleepDock(maxHeight:nil,bedroom:true)}
                        }.frame(maxWidth:.infinity,minHeight:lower,alignment:.center)
                    }.scrollIndicators(.hidden).frame(height:lower).padding(.top,top)
                }
            }
            #if DEBUG
            .modifier(SnowBedroomConditionalEvidence(enabled:true,part:.content))
            #endif
        } else if wideAndShort && chrome && !dynamicType.isAccessibilitySize {
            HStack(spacing:12) {
                sleepReadout(diameter:min(248,size.height*0.52,size.width*0.48))
                    .frame(maxWidth:.infinity)
                sleepDock(maxHeight:size.height*0.67).frame(width:min(400,size.width*0.54))
            }
        } else if chrome {
            let diameter=dynamicType.isAccessibilitySize ? min(308,size.width*0.79):min(308,size.width*0.79,size.height*0.40)
            ViewThatFits(in:.vertical) {
                VStack(spacing:8) {
                    sleepReadout(diameter:diameter)
                    sleepDock(maxHeight:nil).frame(maxWidth:430)
                }
                ScrollView {
                    VStack(spacing:6) {
                        sleepReadout(diameter:diameter)
                        sleepDock(maxHeight:nil).frame(maxWidth:430)
                    }.frame(maxWidth:.infinity)
                }.scrollIndicators(.hidden)
            }
        } else if dynamicType.isAccessibilitySize {
            ScrollView {
                sleepReadout(diameter:min(364,size.width*0.84))
            }.scrollIndicators(.hidden)
        } else {
            sleepReadout(diameter:min(364,size.width*0.84,size.height*0.64))
        }
    }

    private func sleepReadout(diameter:CGFloat,bedroom:Bool=false)->some View {
        VStack(spacing:0) {
            if !bedroom {WindowlineEyebrow(title:"静夜旅程",symbol:"moon.stars")}
            SleepClockFace(sound:sound,minutes:SleepRoutine.clampedMinutes(minutes),scene:scene,
                breathing:breathing && sound.sleepCompletedAt == nil,
                elaborate:elaborate,quiet:quiet,diameter:max(112,diameter),windowline:true,pure:!chrome)
        }.frame(maxWidth:.infinity)
        #if DEBUG
        .modifier(SnowBedroomConditionalEvidence(enabled:bedroom,part:.readout))
        #endif
    }

    private func sleepDock(maxHeight:CGFloat?,bedroom:Bool=false)->some View {
        Group {
            if let maxHeight {
                ScrollView {sleepDockContents(bedroom:bedroom)}
                    .scrollIndicators(.hidden).frame(maxHeight:maxHeight)
            } else {
                sleepDockContents(bedroom:bedroom)
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .modifier(PreviewVisibleDockMount {id,mounted in
            guard PureControlsCaptureBridge.requested else {return}
            if mounted {previewSleepDockIDs.insert(id)}
            else {previewSleepDockIDs.remove(id)}
        })
        #endif
    }

    private func sleepDockContents(bedroom:Bool)->some View {
        VStack(spacing:8) {
            SleepSessionControls(sound:sound,scene:scene,compact:true,elaborate:elaborate,
                                 showsOptions:false,showsDurationGlance:true)
                .frame(maxWidth:340)
                #if DEBUG
                .modifier(SnowBedroomConditionalEvidence(enabled:bedroom,part:.primary))
                #endif
            Button {
                withAnimation(elaborate ? .spring(response:0.30,dampingFraction:0.94):nil) {nightDetails.toggle()}
            } label: {
                Label("夜旅与音景",systemImage:nightDetails ? "chevron.up":"moon.haze.fill")
                    .font(.caption.weight(.medium)).frame(minHeight:44)
            }.buttonStyle(.glass).accessibilityValue(nightDetails ? "已展开":"已折叠")
            if nightDetails {
                VStack(spacing:12) {
                    SleepSetupPanel(sound:sound,scene:scene,compact:true,elaborate:elaborate)
                    HStack(spacing:8) {
                        AmbientSourceControl(sound:sound,scene:scene)
                        Spacer(minLength:0)
                        Button {presetLibrary=true} label: {
                            Image(systemName:"bookmark").frame(width:44,height:44)
                        }.buttonStyle(.glass).accessibilityLabel("助眠音景收藏")
                    }
                    HStack(spacing:10) {
                        Image(systemName:"speaker.wave.2.fill").font(.caption).accessibilityHidden(true)
                        Slider(value:$sound.volume).tint(scene.accent)
                            .accessibilityLabel("助眠环境音设定音量").accessibilityValue(sound.masterLevel.percentageLabel)
                    }.foregroundStyle(.white.opacity(0.72))
                }
                .padding(10).background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:18))
            }
        }
    }
}
