import Foundation
@main struct FocusSessionChecks {
    static func checkPrivateLiveActivity(at base:Date) {
        var timer=FocusSession()
        assertEqual(FocusActivitySnapshot(session:timer,arrival:nil,now:base),nil,"idle activity never manufactured")
        let goal="不应公开的学习目标-测试"
        let task=UUID()
        let plan=FocusRoutePlan(goal:goal,studyMinutes:[1,2],stopMinutes:1)!
        timer.selectTask(task,at:base)
        assertEqual(timer.startRoute(plan,at:base),true,"private route setup")
        let running=FocusActivitySnapshot(session:timer,arrival:nil,now:base)!
        assertEqual(running.phase,.journey,"generic route title only")
        assertEqual(running.status,.running,"actual ongoing phase")
        assertEqual(running.deadline,timer.deadline,"actual existing deadline")
        assertEqual(running.canCreate,true,"existing opt-in only may create on active interval")
        assertEqual(String(reflecting:running).contains(goal),false,"no private goal in system projection")
        assertEqual(String(reflecting:running).contains(task.uuidString),false,"no task ID in system projection")
        timer.pause(at:base.addingTimeInterval(10))
        let paused=FocusActivitySnapshot(session:timer,arrival:nil,now:base.addingTimeInterval(20))
        assertEqual(paused?.status,.paused,"true pause")
        assertEqual(paused?.deadline,nil,"no stale running cutoff while paused")
        assertEqual(paused?.canCreate,false,"do not create an activity for a paused interval")
        timer.start(at:base.addingTimeInterval(30))
        let actualDeadline=timer.deadline!
        let late=FocusActivitySnapshot(session:timer,arrival:nil,now:actualDeadline)
        assertEqual(late?.status,.running,"unreconciled cutoff is not a fake arrival")
        assertEqual(late?.canCreate,false,"never start a new system surface for an expired interval")
        assertEqual(late?.rangeStart,timer.startedAt,"range uses current real resume start")
        assertEqual(timer.reconcile(at:actualDeadline),true,"natural first station ended")
        let waiting=FocusActivitySnapshot(session:timer,arrival:nil,now:actualDeadline)
        assertEqual(waiting?.status,.waiting,"actual intermediate route retained for a waiting existing activity")
        assertEqual(waiting?.deadline,nil,"waiting does not invent future cutoff")
        assertEqual(waiting?.canCreate,false,"waiting may retain surface but not create one")
        timer.start(at:actualDeadline.addingTimeInterval(1))
        let stop=FocusActivitySnapshot(session:timer,arrival:nil,now:actualDeadline.addingTimeInterval(1))
        assertEqual(stop?.phase,.stopover,"real generic stopover type")
        assertEqual(stop?.status,.running,"explicit actual stop")
        timer.reset(at:actualDeadline.addingTimeInterval(2))
        assertEqual(FocusActivitySnapshot(session:timer,arrival:nil,now:actualDeadline.addingTimeInterval(2)),nil,"reset removes obsolete activity")

        var pomodoro=FocusSession()
        pomodoro.configure(focus:1,rest:1,countdown:1,at:base)
        pomodoro.configurePomodoro(longBreak:1,rounds:2,autoAdvance:false)
        pomodoro.start(at:base)
        let prior=pomodoro
        _=pomodoro.reconcile(at:base.addingTimeInterval(60))
        let receipt=FocusArrivalSnapshot(before:prior,after:pomodoro,at:base.addingTimeInterval(60),
            intention:goal,taskTitle:"私密作业")
        let next=FocusActivitySnapshot(session:pomodoro,arrival:receipt,now:base.addingTimeInterval(60))
        assertEqual(next?.phase,.shortRest,"actual next rest, generic")
        assertEqual(next?.status,.waiting,"actual completed phase awaiting user action")
        assertEqual(next?.canCreate,false,"no unattended new Activity")
        assertEqual(FocusActivitySnapshot(session:pomodoro,arrival:nil,now:base.addingTimeInterval(60)),nil,"unverified rest draft does not fabricate activity")
        let liveReturn=FocusShortcutRequest(action:.showLiveActivity,issuedAt:base)
        assertEqual(liveReturn.decision(for:timer,now:base),.keepCurrent,"even stale visual context opens current focus without planning")
        assertEqual(liveReturn.decision(for:pomodoro,now:base.addingTimeInterval(60)),.keepCurrent,"waiting phase returns current state")
        assertEqual(liveReturn.decision(for:pomodoro,now:base.addingTimeInterval(121)),nil,"stale navigation request expires")
    }

    static func checkWorkspaceActivitySignal(at base:Date) {
        var focus=FocusSession()
        var sleep=SleepTimerState()
        assertEqual(WorkspaceActivitySignal.focus(focus,at:base),nil,"idle focus no other workspace signal")
        assertEqual(WorkspaceActivitySignal.sleep(sleep,at:base),nil,"idle sleep no signal")
        focus.changeMode(.stopwatch,at:base)
        focus.start(at:base)
        assertEqual(WorkspaceActivitySignal.focus(focus,at:base),.stopwatch,"real stopwatch without invented endpoint")
        focus.pause(at:base.addingTimeInterval(10))
        assertEqual(WorkspaceActivitySignal.focus(focus,at:base.addingTimeInterval(11)),nil,"paused focus no active signal")
        let plan=FocusRoutePlan(goal:"独立测试",studyMinutes:[1,2],stopMinutes:1)!
        assertEqual(focus.startRoute(plan,at:base),true,"real route for workspace status")
        sleep.start(minutes:15,at:base)
        let focusBefore=focus,sleepBefore=sleep
        let end=focus.deadline!,sleepEnd=sleep.deadline!
        assertEqual(WorkspaceActivitySignal.focus(focus,at:base),.timed(JourneyEndpoint(kind:.station,date:end)),"real current station, not entire trip deadline")
        assertEqual(WorkspaceActivitySignal.sleep(sleep,at:base),.timed(JourneyEndpoint(kind:.sleep,date:sleepEnd)),"independent exact sleep cutoff")
        assertEqual(WorkspaceActivitySignal.focus(focus,at:end),nil,"unreconciled expired station is not active")
        assertEqual(WorkspaceActivitySignal.sleep(sleep,at:sleepEnd),nil,"unreconciled expired sleep is not active")
        assertEqual(focus,focusBefore,"reading focus signal cannot modify timer")
        assertEqual(sleep,sleepBefore,"reading sleep signal cannot modify timer")
        _=focus.reconcile(at:end)
        assertEqual(WorkspaceActivitySignal.focus(focus,at:end),nil,"waiting route has no predicted future cutoff")
        focus.start(at:end.addingTimeInterval(5))
        assertEqual(WorkspaceActivitySignal.focus(focus,at:end.addingTimeInterval(6)),
                    .timed(JourneyEndpoint(kind:.stopover,date:focus.deadline!)),"actual stopover not mislabeled as study")
        var pomodoro=FocusSession()
        pomodoro.configure(focus:1,rest:1,countdown:1,at:base)
        pomodoro.start(at:base)
        _=pomodoro.reconcile(at:base.addingTimeInterval(60))
        pomodoro.start(at:base.addingTimeInterval(65))
        assertEqual(WorkspaceActivitySignal.focus(pomodoro,at:base.addingTimeInterval(66)),
                    .timed(JourneyEndpoint(kind:.rest,date:pomodoro.deadline!)),"Pomodoro rest separate from actual focus")
        sleep.cancel()
        assertEqual(WorkspaceActivitySignal.sleep(sleep,at:base),nil,"cancelled sleep is not an active cutoff")
    }

    static func checkRelativeSleepPreparationAndStart() {
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone=TimeZone(secondsFromGMT:8*3600)!
        let reference=calendar.date(from:DateComponents(year:2026,month:12,day:27,hour:23,minute:50))!
        guard let example=SleepRelativePreparation(minutes:30,reference:reference) else {fatalError("valid preparation missing")}
        assertEqual(example.minutes,30,"example respects selected duration")
        assertEqual(example.exampleStop,reference.addingTimeInterval(1800),"example is conditional clock arithmetic")
        assertEqual(calendar.isDate(reference,inSameDayAs:example.exampleStop),false,"example crosses actual midnight")
        assertEqual(example.label(calendar:calendar).contains("若"),true,"example is explicitly conditional")
        assertEqual(example.label(calendar:calendar).contains("12月28日 00:20"),true,"cross-day example explicitly shows next date")
        assertEqual(SleepRelativePreparation(minutes:0,reference:reference)?.minutes,1,"old invalid stored duration clamped for display")
        assertEqual(SleepBreathingCuePolicy.framesPerSecond,15,"visual cue reuses a lower requested Timeline cadence")
        assertEqual(SleepBreathingCuePolicy.sample(referenceSeconds:0),SleepBreathingCuePolicy.Sample(phase:.inhale,expansion:0),"visual cue starts at calm minimum")
        assertEqual(SleepBreathingCuePolicy.sample(referenceSeconds:2),SleepBreathingCuePolicy.Sample(phase:.inhale,expansion:0.5),"four-second gentle expansion midpoint")
        assertEqual(SleepBreathingCuePolicy.sample(referenceSeconds:4),SleepBreathingCuePolicy.Sample(phase:.exhale,expansion:1),"release begins without scale jump")
        assertEqual(SleepBreathingCuePolicy.sample(referenceSeconds:7),SleepBreathingCuePolicy.Sample(phase:.exhale,expansion:0.5),"six-second gentle release midpoint")
        assertEqual(SleepBreathingCuePolicy.sample(referenceSeconds:10),SleepBreathingCuePolicy.Sample(phase:.inhale,expansion:0),"continuous next visual phase")
        assertEqual(SleepBreathingCuePolicy.sample(referenceSeconds:-3),SleepBreathingCuePolicy.Sample(phase:.exhale,expansion:0.5),"negative reference time normalizes safely")
        assertEqual(SleepBreathingCuePolicy.sample(referenceSeconds:.nan),nil,"invalid sample is not a fake phase")
        assertEqual(SleepBreathingCuePolicy.sample(referenceSeconds:.infinity),nil,"nonfinite visual sample")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:true,elaborate:true,visible:true,foreground:true,quiet:false,pure:false,accessibility:false,thermalPressure:false,diameter:226),true,"eligible explicit calm visual cue")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:false,elaborate:true,visible:true,foreground:true,quiet:false,pure:false,accessibility:false,thermalPressure:false,diameter:226),false,"default opt-in remains off")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:true,elaborate:false,visible:true,foreground:true,quiet:false,pure:false,accessibility:false,thermalPressure:false,diameter:226),false,"Reduce Motion/economy/low power deny motion")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:true,elaborate:true,visible:false,foreground:true,quiet:false,pure:false,accessibility:false,thermalPressure:false,diameter:226),false,"covered or hidden cue removed")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:true,elaborate:true,visible:true,foreground:false,quiet:false,pure:false,accessibility:false,thermalPressure:false,diameter:226),false,"background no animation")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:true,elaborate:true,visible:true,foreground:true,quiet:true,pure:false,accessibility:false,thermalPressure:false,diameter:226),false,"night or manual quiet no animation")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:true,elaborate:true,visible:true,foreground:true,quiet:false,pure:true,accessibility:false,thermalPressure:false,diameter:226),false,"pure presentation no cue")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:true,elaborate:true,visible:true,foreground:true,quiet:false,pure:false,accessibility:true,thermalPressure:false,diameter:226),false,"large accessibility text static")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:true,elaborate:true,visible:true,foreground:true,quiet:false,pure:false,accessibility:false,thermalPressure:true,diameter:226),false,"serious or critical heat static")
        assertEqual(SleepBreathingCuePolicy.permitsAnimation(enabled:true,elaborate:true,visible:true,foreground:true,quiet:false,pure:false,accessibility:false,thermalPressure:false,diameter:152),false,"short native readout spacing remains clear")
        assertEqual(SleepRelativePreparation(minutes:30,reference:Date(timeIntervalSinceReferenceDate:.infinity)),nil,"nonfinite example rejected")
        var timer=SleepTimerState()
        let draft=SleepRelativeStartDraft(revision:4,minutes:30)
        let actualTap=reference.addingTimeInterval(47)
        let actualDeadline=actualTap.addingTimeInterval(1800)
        assertEqual(timer.deadline,nil,"preparation never starts a timer")
        assertEqual(draft.resolvedDeadline(currentRevision:4,timer:timer,now:actualTap),actualDeadline,"actual relative deadline derives from explicit tap, not prior example")
        assertEqual(draft.resolvedDeadline(currentRevision:5,timer:timer,now:actualTap),nil,"stale idle draft cannot restart")
        assertEqual(SleepRelativeStartDraft(revision:4,minutes:0).resolvedDeadline(currentRevision:4,timer:timer,now:actualTap),nil,"out of range relative duration refused")
        assertEqual(SleepRelativeStartDraft(revision:4,minutes:181).resolvedDeadline(currentRevision:4,timer:timer,now:actualTap),nil,"over three hours relative duration refused")
        assertEqual(timer.start(until:actualDeadline,at:actualTap),true,"same existing real absolute timer installed")
        let before=timer
        assertEqual(draft.resolvedDeadline(currentRevision:4,timer:timer,now:actualTap),nil,"active relative draft cannot silently replace actual cutoff")
        assertEqual(draft.resolvedDeadline(currentRevision:4,timer:timer,now:actualDeadline),nil,"due timer must reconcile, not restart via stale start")
        assertEqual(timer,before,"relative draft cannot mutate active clock")
        timer.cancel()
        assertEqual(draft.resolvedDeadline(currentRevision:6,timer:timer,now:actualTap),nil,"intervening cancel invalidates old menu even idle")
        let fresh=SleepRelativeStartDraft(revision:6,minutes:1)
        assertEqual(fresh.resolvedDeadline(currentRevision:6,timer:timer,now:actualTap),actualTap.addingTimeInterval(60),"new explicit start after cancel")
        assertEqual(timer.deadline,nil,"no second actual timer")
    }

    static func checkExactSleepCutoff() {
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone=TimeZone(secondsFromGMT:8*3600)!
        let late=calendar.date(from:DateComponents(year:2026,month:12,day:26,hour:23,minute:49,second:30))!
        let nextMorning=calendar.date(from:DateComponents(year:2026,month:12,day:27,hour:0,minute:15))!
        var idle=SleepTimerState()
        let draft=SleepExactCutoffDraft(revision:7,selected:nextMorning)
        assertEqual(draft.resolvedDeadline(currentRevision:7,timer:idle,now:late,calendar:calendar),nextMorning,"explicit next date crosses midnight")
        assertEqual(draft.resolvedDeadline(currentRevision:8,timer:idle,now:late,calendar:calendar),nil,"intervening start/stop invalidates editor even if idle again")
        assertEqual(draft.resolvedDeadline(currentRevision:7,timer:idle,now:nextMorning,calendar:calendar),nil,"passed draft never silently moves to tomorrow")
        assertEqual(SleepExactCutoffDraft(revision:7,selected:late.addingTimeInterval(60)).resolvedDeadline(currentRevision:7,timer:idle,now:late,calendar:calendar),nil,"rounded selected minute under one minute rejected")
        assertEqual(SleepExactCutoffDraft(revision:7,selected:late.addingTimeInterval(181*60)).resolvedDeadline(currentRevision:7,timer:idle,now:late,calendar:calendar),nil,"above three hours rejected")
        let before=idle
        assertEqual(idle.start(until:late.addingTimeInterval(59),at:late),false,"strict core lower boundary")
        assertEqual(idle.start(until:late.addingTimeInterval(10801),at:late),false,"strict core upper boundary")
        assertEqual(idle,before,"invalid absolute starts cannot change idle or create deadline")
        assertEqual(idle.start(until:nextMorning,at:late),true,"real absolute cutoff start")
        assertEqual(idle.deadline,nextMorning,"no rounding beyond user's selected concrete date")
        assertEqual(idle.duration,nextMorning.timeIntervalSince(late),"exact duration derived from real absolute date")
        let active=idle
        assertEqual(idle.start(until:nextMorning.addingTimeInterval(60),at:late),false,"active schedule never replaced by exact start")
        assertEqual(idle,active,"active exact request cannot change deadline")
        assertEqual(draft.resolvedDeadline(currentRevision:7,timer:idle,now:late,calendar:calendar),nil,"active draft refused even with same revision")
        assertEqual(idle.completionDeadline(at:nextMorning),nextMorning,"normal natural cutoff at exact selected date")
        assertEqual(idle.gain(at:nextMorning,fadeSeconds:30),0,"normal gain stops exactly")
        idle.cancel()
        assertEqual(idle.start(until:late.addingTimeInterval(60),at:late),true,"one minute accepted")
        idle.cancel()
        assertEqual(idle.start(until:late.addingTimeInterval(10800),at:late),true,"180 minutes accepted")

        // Repeated wall-clock hour is two distinct Dates. A native picker
        // supplies the chosen Date, not an ambiguous string or recurrence.
        calendar.timeZone=TimeZone(identifier:"America/New_York")!
        let utc=ISO8601DateFormatter()
        let first=utc.date(from:"2026-11-01T05:30:00Z")!
        let repeated=utc.date(from:"2026-11-01T06:30:00Z")!
        assertEqual(calendar.component(.hour,from:first),calendar.component(.hour,from:repeated),"actual repeated DST hour")
        idle.cancel()
        let repeatedDraft=SleepExactCutoffDraft(revision:9,selected:repeated)
        assertEqual(repeatedDraft.resolvedDeadline(currentRevision:9,timer:idle,now:first,calendar:calendar),repeated,"explicit repeated-hour absolute choice preserved")
    }

    static func checkGentleSleepOnset(at base:Date) {
        var timer=SleepTimerState();timer.start(minutes:30,at:base)
        let cutoff=timer.deadline!
        let midpoint=base.addingTimeInterval(4),end=base.addingTimeInterval(8)
        assertEqual(SleepGentleOnsetPolicy.remaining(timer:timer,now:base),8,"real phase starts at original departure")
        assertEqual(SleepGentleOnsetPolicy.gain(timer:timer,at:base),0,"silent initial envelope")
        assertEqual(SleepGentleOnsetPolicy.gain(timer:timer,at:midpoint),0.5,"smooth real midpoint")
        assertEqual(SleepGentleOnsetPolicy.gain(timer:timer,at:end),1,"real entry end returns master scale")
        assertEqual(SleepGentleOnsetPolicy.remaining(timer:timer,now:end),nil,"no continuing entry phase")
        assertEqual(SleepGentleOnsetPolicy.wakeDelay(timer:timer,now:base),1,"existing worker early contribution")
        assertEqual(SleepGentleOnsetPolicy.wakeDelay(timer:timer,now:end.addingTimeInterval(-0.25)),0.25,"entry final wake at real phase boundary")
        assertEqual(SleepGentleOnsetPolicy.wakeDelay(timer:timer,now:end),nil,"original wake schedule resumes")
        assertEqual(SleepGentleOnsetPolicy.remaining(timer:timer,now:base.addingTimeInterval(-1)),nil,"backward clock invalidates entry")
        let disabled=SleepGainRampPlan.resolve(timer:timer,now:base,fadeSeconds:30,requestedDuration:0.8)
        assertEqual(disabled,SleepGainRampPlan(targetGain:1,duration:0.8),"default off preserves original actual gain")
        let first=SleepGainRampPlan.resolve(timer:timer,now:base,fadeSeconds:30,requestedDuration:0.8,scheduledTick:true,gentleOnset:true)
        assertEqual(first.duration,1,"same existing early scheduler ramp")
        assertEqual(first.targetGain,SleepGentleOnsetPolicy.gain(timer:timer,at:base.addingTimeInterval(1)),"actual ramp targets real future envelope")
        let final=SleepGainRampPlan.resolve(timer:timer,now:end.addingTimeInterval(-0.25),fadeSeconds:30,
                                            requestedDuration:0.8,scheduledTick:true,gentleOnset:true)
        assertEqual(final,SleepGainRampPlan(targetGain:1,duration:0.25),"entry ramp cannot overshoot actual boundary")
        let late=SleepGainRampPlan.resolve(timer:timer,now:end.addingTimeInterval(1),fadeSeconds:30,requestedDuration:0.8,gentleOnset:true)
        assertEqual(late,disabled,"late preparation follows original standard ramp")
        let zero=SleepGainRampPlan.resolve(timer:timer,now:cutoff,fadeSeconds:0,requestedDuration:1,gentleOnset:true)
        assertEqual(zero,SleepGainRampPlan(targetGain:0,duration:0),"original hard cutoff never shifts")
        var short=SleepTimerState();short.start(minutes:1,at:base)
        let overlap=SleepGainRampPlan.resolve(timer:short,now:midpoint,fadeSeconds:120,
                                              requestedDuration:1,scheduledTick:true,gentleOnset:true)
        let rampEnd=midpoint.addingTimeInterval(overlap.duration)
        assertEqual(overlap.targetGain,min(SleepGentleOnsetPolicy.gain(timer:short,at:rampEnd),
                                          short.gain(at:rampEnd,fadeSeconds:120)),"overlapping entry never overdrives original exit")
        let muted=AmbientMixGains.make(master:0,blend:0.4,sleepGain:first.targetGain,hasDistinctSecondary:true)
        assertEqual(muted.primary,0,"zero master remains zero during entry")
        assertEqual(muted.secondary,0,"zero second layer remains zero")
        var shifted=SleepTimerState()
        assertEqual(shifted.start(until:cutoff.addingTimeInterval(300),at:base),true,"existing adjustment preserves genuine original start")
        assertEqual(SleepGentleOnsetPolicy.gain(timer:shifted,at:midpoint),0.5,"same departure never restarts entry")
        assertEqual(SleepGentleOnsetPolicy.wakeDelay(timer:SleepTimerState(),now:base),nil,"no schedule means no wake")
    }

    static func checkSleepCutoffAdjustment(at base:Date) {
        func settings(fade:Int=30,dim:Bool=true,lead:Int=10,quiet:Int=5,
                      manual:Bool=false,automatic:Bool=false,restored:Bool=false)->SleepCutoffAdjustmentSettings {
            SleepCutoffAdjustmentSettings(fadeSeconds:fade,dimEnabled:dim,dimLead:lead,
                baseDim:0.24,finalDim:0.78,quietLead:quiet,manualQuiet:manual,
                automaticQuiet:automatic,restoredAutomaticQuiet:restored)
        }
        let normal=settings(),now=base.addingTimeInterval(120)
        var timer=SleepTimerState();timer.start(minutes:30,at:base)
        let original=timer
        let extend=SleepCutoffAdjustmentDraft(timer:timer,revision:7,settings:normal,delta:5,at:now)!
        let adjusted=extend.resolvedTimer(current:timer,currentRevision:7,currentSettings:normal,at:now)!
        assertEqual(adjusted.deadline,base.addingTimeInterval(2100),"shift original absolute cutoff, not tap time")
        assertEqual(adjusted.duration,2100,"total duration preserves original departure")
        assertEqual(adjusted.deadline!.addingTimeInterval(-adjusted.duration),base,"same genuine departure")
        assertEqual(adjusted.remainingFraction(at:now),1980.0/2100.0,"already elapsed time is not reset")
        assertEqual(timer,original,"value projection does not mutate original timer")
        assertEqual(extend.resolvedTimer(current:adjusted,currentRevision:8,currentSettings:normal,at:now),nil,"old delta cannot repeat")
        assertEqual(extend.resolvedTimer(current:timer,currentRevision:8,currentSettings:normal,at:now),nil,"same deadline still rejects old revision")
        assertEqual(extend.resolvedTimer(current:timer,currentRevision:7,currentSettings:settings(lead:20),at:now),nil,"changed wind-down choices reject old menu")
        let back=SleepCutoffAdjustmentDraft(timer:adjusted,revision:8,settings:normal,delta:-5,at:now)!
        assertEqual(back.resolvedTimer(current:adjusted,currentRevision:8,currentSettings:normal,at:now),original,"explicit reverse uses same real original departure")
        let restored=back.resolvedTimer(current:adjusted,currentRevision:8,currentSettings:normal,at:now)!
        assertEqual(SleepScheduleChoice.cancel(timer:restored,expectedDeadline:original.deadline!,now:now,
                                               currentRevision:9,expectedRevision:7),.unavailable,
                    "old cancel-only cannot remove an equal cutoff restored by a newer revision")
        assertEqual(SleepScheduleChoice.cancel(timer:restored,expectedDeadline:original.deadline!,now:now,
                                               currentRevision:9,expectedRevision:9),.cancelKeepingPlayback,
                    "fresh cancel-only may still remove the actual restored schedule")
        assertEqual(SleepScheduleChoice.cancel(timer:restored,expectedDeadline:original.deadline!,now:original.deadline!,
                                               currentRevision:9,expectedRevision:9),.completeDue,
                    "fresh current cancellation at cutoff is still natural completion")
        assertEqual(extend.resolvedTimer(current:timer,currentRevision:7,currentSettings:normal,at:timer.deadline!),nil,"due original naturally wins")
        assertEqual(SleepCutoffAdjustmentDraft(timer:timer,revision:7,settings:normal,delta:5,at:base.addingTimeInterval(1200)),nil,"exact dim boundary cannot be extended")
        assertEqual(SleepCutoffAdjustmentDraft(timer:timer,revision:7,settings:normal,delta:-5,at:base.addingTimeInterval(1080)),nil,"shorter cutoff would enter dimming immediately")
        let fadeOnly=settings(fade:120,dim:false,quiet:0)
        assertEqual(SleepCutoffAdjustmentDraft(timer:timer,revision:7,settings:fadeOnly,delta:5,at:base.addingTimeInterval(1680)),nil,"exact fade boundary rejects")
        let quietOnly=settings(fade:0,dim:false,quiet:15)
        assertEqual(SleepCutoffAdjustmentDraft(timer:timer,revision:7,settings:quietOnly,delta:5,at:base.addingTimeInterval(900)),nil,"automatic black boundary rejects")
        for blocked in [settings(manual:true),settings(automatic:true),settings(restored:true)] {
            assertEqual(SleepCutoffAdjustmentDraft(timer:timer,revision:7,settings:blocked,delta:5,at:now),nil,"black or previously restored window not adjusted")
        }
        let noTransition=settings(fade:0,dim:false,quiet:0)
        assertEqual(SleepCutoffAdjustmentDraft(timer:timer,revision:7,settings:noTransition,delta:-5,at:base.addingTimeInterval(1441)),nil,"new cutoff must leave at least one real minute")
        assertEqual(SleepCutoffAdjustmentDraft(timer:timer,revision:7,settings:noTransition,delta:1,at:now),nil,"only explicit offered delta allowed")
        var maximal=SleepTimerState();maximal.start(minutes:180,at:base)
        assertEqual(SleepCutoffAdjustmentDraft(timer:maximal,revision:7,settings:normal,delta:5,at:now),nil,"180-minute total remains upper boundary from original departure")
        var minimal=SleepTimerState();minimal.start(minutes:1,at:base)
        assertEqual(SleepCutoffAdjustmentDraft(timer:minimal,revision:7,settings:noTransition,delta:-5,at:base),nil,"one-minute minimum cannot become negative")
        assertEqual(SleepCutoffAdjustmentDraft(timer:SleepTimerState(),revision:7,settings:normal,delta:5,at:now),nil,"no actual timer cannot be created by adjustment")
    }

    static func checkSleepCancellation(at base:Date) {
        var timer=SleepTimerState()
        assertEqual(SleepScheduleChoice.cancel(timer:timer,expectedDeadline:base,now:base),.unavailable,"no inactive cutoff to cancel")
        timer.start(minutes:1,at:base)
        let deadline=timer.deadline!
        let original=timer
        assertEqual(SleepScheduleChoice.cancel(timer:timer,expectedDeadline:deadline,now:base.addingTimeInterval(1)),
                    .cancelKeepingPlayback,"only still-current, future cutoff may be removed")
        assertEqual(SleepScheduleChoice.cancel(timer:timer,expectedDeadline:deadline,now:deadline),.completeDue,
                    "exact deadline wins over cancel-only, no unexpected continued sound")
        assertEqual(SleepScheduleChoice.cancel(timer:timer,expectedDeadline:deadline,now:deadline.addingTimeInterval(20)),
                    .completeDue,"late timer wake still completes naturally")
        assertEqual(timer,original,"cancellation decision does not itself change real timer")
        timer.start(minutes:2,at:base.addingTimeInterval(1))
        assertEqual(SleepScheduleChoice.cancel(timer:timer,expectedDeadline:deadline,now:base.addingTimeInterval(3)),
                    .unavailable,"stale visible action cannot remove a replacement cutoff")
        let current=timer.deadline!
        assertEqual(SleepScheduleChoice.cancel(timer:timer,expectedDeadline:current,now:base.addingTimeInterval(4)),
                    .cancelKeepingPlayback,"current replacement choice may cancel")
        timer.cancel()
        assertEqual(timer.isActive,false,"cancel only removes deadline")
        assertEqual(timer.gain(at:base.addingTimeInterval(5),fadeSeconds:30),1,"cancelled schedule restores selected master gain")
        assertEqual(timer.completionDeadline(at:base.addingTimeInterval(500)),nil,"manual cancellation cannot fabricate a completion")
    }

    static func checkResetProtection(at base:Date) {
        var session=FocusSession()
        session.changeMode(.countdown,at:base)
        session.configure(focus:25,rest:5,countdown:1,at:base)
        let idle=FocusResetIntent(session:session)
        assertEqual(idle.requiresConfirmation,false,"idle reset needs no extra dialog")
        assertEqual(idle.permitsReset(current:session,confirmed:false),true,"idle direct reset is valid")
        session.start(at:base)
        let running=FocusResetIntent(session:session)
        assertEqual(running.protection,.interval,"running countdown protected")
        assertEqual(running.permitsReset(current:session,confirmed:false),false,"never reset running session without confirmation")
        assertEqual(running.permitsReset(current:session,confirmed:true),true,"same session can explicitly reset")
        assertEqual(idle.permitsReset(current:session,confirmed:true),false,"old idle intent cannot reset a running replacement")
        let unchanged=session
        _=running.permitsReset(current:session,confirmed:false)
        assertEqual(session,unchanged,"cancelling has no state effect")
        session.pause(at:base.addingTimeInterval(20))
        let paused=FocusResetIntent(session:session)
        assertEqual(paused.protection,.interval,"paused real time protected")
        assertEqual(running.permitsReset(current:session,confirmed:true),false,"pause invalidates old confirmation")
        assertEqual(paused.permitsReset(current:session,confirmed:true),true,"explicit paused reset allowed")
        session.start(at:base.addingTimeInterval(30))
        let beforeArrival=FocusResetIntent(session:session)
        assertEqual(session.reconcile(at:base.addingTimeInterval(70)),true,"actual endpoint while dialog open")
        assertEqual(beforeArrival.permitsReset(current:session,confirmed:true),false,"natural arrival cannot be reset by stale confirmation")
        assertEqual(FocusResetIntent(session:session).requiresConfirmation,false,"completed ordinary interval not protected")
        assertEqual(session.history?.reduce(0){$0+$1.end.timeIntervalSince($1.start)},60,"all real completed study retained")

        var route=FocusSession()
        let plan=FocusRoutePlan(goal:"数学",studyMinutes:[1,2],stopMinutes:1)!
        assertEqual(route.startRoute(plan,at:base),true,"actual multi-route")
        assertEqual(FocusResetIntent(session:route).protection,.route,"running route protection")
        _=route.reconcile(at:base.addingTimeInterval(60))
        let waiting=FocusResetIntent(session:route)
        assertEqual(waiting.protection,.route,"intermediate completed station still protects future route")
        assertEqual(waiting.permitsReset(current:route,confirmed:false),false,"waiting route cannot be reset accidentally")
        route.start(at:base.addingTimeInterval(65))
        assertEqual(waiting.permitsReset(current:route,confirmed:true),false,"new actual stop invalidates older request")
        let stop=FocusResetIntent(session:route)
        let history=route.history
        assertEqual(stop.permitsReset(current:route,confirmed:true),true,"explicit route stop can end")
        route.reset(at:base.addingTimeInterval(75))
        assertEqual(route.history,history,"actual rest is never counted as focus on reset")
        assertEqual(route.activeRoute,nil,"confirmed end clears old route")

        var free=FocusSession()
        free.changeMode(.stopwatch,at:base)
        free.start(at:base)
        assertEqual(FocusResetIntent(session:free).protection,.interval,"running stopwatch protected")
        free.pause(at:base.addingTimeInterval(15))
        assertEqual(FocusResetIntent(session:free).protection,.interval,"paused stopwatch protected")
        let beforeReset=free.history
        free.reset(at:base.addingTimeInterval(25))
        assertEqual(free.history,beforeReset,"reset keeps already recorded stopwatch time")

        // Dialog evidence is fixed at opening, but the actual confirmed
        // operation retains study until confirmation, not the displayed estimate.
        var early=FocusSession()
        early.changeMode(.countdown,at:base)
        early.configure(focus:1,rest:1,countdown:1,at:base)
        early.start(at:base)
        early.pause(at:base.addingTimeInterval(10))
        early.start(at:base.addingTimeInterval(30))
        let earlyRequest=FocusResetIntent(session:early,at:base.addingTimeInterval(41))
        assertEqual(earlyRequest.observedFocusSeconds,21,"only current actual study across pauses")
        assertEqual(earlyRequest.message.contains("21 秒"),true,"opened dialog shows observed time")
        assertEqual(earlyRequest.message.contains("提前结束不会视为自然完成"),true,"honest early-end wording")
        assertEqual(earlyRequest.permitsReset(current:early,confirmed:true),true,"clock progress alone keeps exact intent")
        early.reset(at:base.addingTimeInterval(45))
        assertEqual(early.history?.reduce(0){$0+$1.end.timeIntervalSince($1.start)},25,"confirmed early end retains study through confirmation")
        assertEqual(early.completedFocusSessions,0,"no completion fabricated")
        assertEqual(early.finishedCountdown,false,"no fake terminal receipt")

        var due=FocusSession()
        due.changeMode(.countdown,at:base)
        due.configure(focus:1,rest:1,countdown:1,at:base)
        due.start(at:base)
        let dueRequest=FocusResetIntent(session:due,at:base.addingTimeInterval(60))
        assertEqual(dueRequest.observedFocusSeconds,nil,"expired unreconciled snapshot not called early")
        assertEqual(dueRequest.message.contains("会先处理实际到期"),true,"deadline reconciliation clearly stated")
        assertEqual(due.reconcile(at:base.addingTimeInterval(60)),true,"actual due boundary")
        assertEqual(dueRequest.permitsReset(current:due,confirmed:true),false,"stale dialog cannot erase natural completion")

        var staged=FocusSession()
        assertEqual(staged.startRoute(plan,at:base),true,"actual route for end explanation")
        let first=FocusResetIntent(session:staged,at:base.addingTimeInterval(17))
        assertEqual(first.observedFocusSeconds,17,"actual current station only, never planned route total")
        assertEqual(first.message.contains("未完成的站点不会视为抵达"),true,"partial route is not arrival")
        _=staged.reconcile(at:base.addingTimeInterval(60))
        let atStop=FocusResetIntent(session:staged,at:base.addingTimeInterval(63))
        assertEqual(atStop.observedFocusSeconds,nil,"waiting is not another study segment")
        assertEqual(atStop.message.contains("本站已完成"),true,"preserve actual intermediate arrival")
        staged.start(at:base.addingTimeInterval(65))
        let resting=FocusResetIntent(session:staged,at:base.addingTimeInterval(78))
        assertEqual(resting.observedFocusSeconds,nil,"stopover seconds never shown as focus")
        assertEqual(resting.message.contains("停靠时间不计入专注"),true,"stopover-specific wording")
        let stagedHistory=staged.history
        staged.reset(at:base.addingTimeInterval(80))
        assertEqual(staged.history,stagedHistory,"ending actual stop keeps only previous study")

        var stopwatch=FocusSession()
        stopwatch.changeMode(.stopwatch,at:base)
        stopwatch.start(at:base)
        let watch=FocusResetIntent(session:stopwatch,at:base.addingTimeInterval(65))
        assertEqual(watch.observedFocusSeconds,65,"real stopwatch elapsed")
        assertEqual(watch.message.contains("1 分 5 秒"),true,"stopwatch duration")
        assertEqual(watch.message.contains("没有预设抵达时刻"),true,"stopwatch has no fake endpoint")

        var restTimer=FocusSession()
        restTimer.configure(focus:1,rest:1,countdown:1,at:base)
        restTimer.start(at:base)
        _=restTimer.reconcile(at:base.addingTimeInterval(60))
        restTimer.start(at:base.addingTimeInterval(65))
        let restRequest=FocusResetIntent(session:restTimer,at:base.addingTimeInterval(80))
        assertEqual(restRequest.observedFocusSeconds,nil,"Pomodoro rest never presented as study")
        assertEqual(restRequest.message.contains("休息时间不计入专注"),true,"Pomodoro rest distinct")
        restTimer.reset(at:base.addingTimeInterval(90))
        assertEqual(restTimer.completedFocusSessions,1,"early rest reset cannot add a focus round")
    }

    static func checkRoutePlanningPreview() {
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone=TimeZone(secondsFromGMT:8*3600)!
        let departure=calendar.date(from:DateComponents(year:2026,month:12,day:26,hour:23,minute:40))!
        let plan=FocusRoutePlan(goal:"练习",studyMinutes:[25,20],stopMinutes:5)!
        let savedPlan=plan
        let summary=FocusRoutePlanningSummary(plan:plan,referenceDeparture:departure)!
        assertEqual(summary.studyMinutes,45,"only actual planned study segments")
        assertEqual(summary.stopMinutes,5,"actual planned non-study stop")
        assertEqual(summary.totalMinutes,50,"plan total includes only finite scheduled segments")
        assertEqual(summary.earliestArrival,departure.addingTimeInterval(3000),"conditional arithmetic only")
        assertEqual(calendar.isDate(summary.earliestArrival,inSameDayAs:departure),false,"earliest estimate actually crosses midnight")
        assertEqual(summary.conditionalArrivalLabel(calendar:calendar).contains("手动续程"),true,"conditional immediate continuation is explicit")
        assertEqual(summary.conditionalArrivalLabel(calendar:calendar).contains("最早约"),true,"display labels estimate, not a running deadline")
        assertEqual(plan,savedPlan,"planning summary cannot alter the draft")
        let noStops=FocusRoutePlanningSummary(plan:FocusRoutePlan(goal:"",studyMinutes:[1,2],stopMinutes:0)!,referenceDeparture:departure)!
        assertEqual(noStops.stopMinutes,0,"zero planned stop stays zero")
        assertEqual(noStops.totalMinutes,3,"no invented stopover")
        let maximum=FocusRoutePlanningSummary(plan:FocusRoutePlan(goal:"",studyMinutes:[180,180,180,180],stopMinutes:30)!,referenceDeparture:departure)!
        assertEqual(maximum.studyMinutes,720,"maximum four valid study legs")
        assertEqual(maximum.stopMinutes,90,"only three real intervening stops")
        assertEqual(maximum.totalMinutes,810,"maximum plan budget")
        assertEqual(FocusRoutePlanningSummary(plan:plan,referenceDeparture:Date(timeIntervalSinceReferenceDate:.infinity)),nil,"nonfinite departure cannot show estimate")
        var live=FocusSession()
        assertEqual(live.deadline,nil,"planning does not start a real session")
        assertEqual(live.startRoute(plan,at:departure),true,"explicit start owns real session")
        assertEqual(live.deadline,departure.addingTimeInterval(25*60),"only actual first leg installs cutoff")
        assertEqual(live.deadline == summary.earliestArrival,false,"estimate never used as actual deadline")
        _=live.reconcile(at:departure.addingTimeInterval(25*60))
        assertEqual(live.deadline,nil,"actual waiting route has no additional predicted deadline")
        assertEqual(live.completedFocusSessions,0,"planning creates no completion or history credit")
    }

    static func checkLocalMovieTransactions() throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent("focushaven-movie-check-" + UUID().uuidString)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: root) } // Test-only directory, created above.
        let source = root.appendingPathComponent("original.mp4")
        let original = Data([1, 7, 3, 9, 4, 2])
        try original.write(to: source)
        let directory = root.appendingPathComponent("BackgroundMovies")
        let files = LocalMovieFileTransaction(directory: directory)
        assertEqual(files.existingURL(for: "rain-not-a-valid-identity.mp4"), nil, "invalid lookup")
        assertEqual(manager.fileExists(atPath: directory.path), false, "read-only lookup creates no directory")
        let first = try files.prepareCopy(from: source, expectedBytes: original.count, fileExtension: "mp4")
        guard let prior = files.existingURL(for: first) else { fatalError("actual first app copy missing") }
        assertEqual(LocalMovieFileTransaction.ownsFilename(first), true, "generated legacy-compatible identity")
        assertEqual(try Data(contentsOf: prior), original, "exact first copied bytes")
        assertEqual(try Data(contentsOf: source), original, "user original unchanged")
        let originalNames = try manager.contentsOfDirectory(atPath: directory.path)
        assertEqual(originalNames, [first], "no staging orphan after success")

        do {
            _ = try files.prepareCopy(from: source, expectedBytes: original.count + 1, fileExtension: "mp4")
            fatalError("size mismatch accepted")
        } catch {}
        assertEqual(try manager.contentsOfDirectory(atPath: directory.path), [first], "failed copy leaves prior only")
        assertEqual(try Data(contentsOf: prior), original, "failed copy preserves selected old bytes")

        // Exercise cancellation before copying, after creating the staging
        // file, and just after the atomic final move.
        enum TestCancellation: Error { case cancelled }
        for cancelledAt in 1...3 {
            var calls = 0
            do {
                _ = try files.prepareCopy(from: source, expectedBytes: original.count, fileExtension: "mp4",
                                          checkCancellation: {
                    calls += 1
                    if calls == cancelledAt { throw TestCancellation.cancelled }
                })
                fatalError("cancelled copy accepted")
            } catch TestCancellation.cancelled {}
            assertEqual(try manager.contentsOfDirectory(atPath: directory.path), [first], "cancellation cleans only this candidate")
            assertEqual(try Data(contentsOf: prior), original, "cancellation preserves old file")
        }

        let second = try files.prepareCopy(from: source, expectedBytes: original.count, fileExtension: "mov")
        guard let replacement = files.existingURL(for: second) else { fatalError("replacement copy missing") }
        assertEqual(first == second, false, "replacement never overwrites old path")
        assertEqual(try Data(contentsOf: replacement), original, "new candidate validated")
        assertEqual(try Data(contentsOf: prior), original, "old remains until selected commit")

        let horizontalMovie=LocalMovieOrientedFormat(width:1920,height:1080)
        let verticalMovie=LocalMovieOrientedFormat(width:1080,height:1920)
        let squareMovie=LocalMovieOrientedFormat(width:1080,height:1080)
        assertEqual(horizontalMovie.orientation,.landscape,"real oriented horizontal track")
        assertEqual(verticalMovie.orientation,.portrait,"real oriented vertical track")
        assertEqual(squareMovie.orientation,nil,"square is not silently classified")
        assertEqual(LocalMovieOrientedFormat(width:.nan,height:1080).orientation,nil,"invalid track dimensions rejected")
        let companionPair=LocalMoviePairSelection(primary:first,companion:second,
            primaryFormat:horizontalMovie,companionFormat:verticalMovie)
        guard let pairRaw=companionPair.encoded() else {fatalError("valid complementary association missing")}
        assertEqual(LocalMoviePairSelection.decode(pairRaw,primary:first),companionPair,"atomic compatible association")
        assertEqual(LocalMoviePairSelection.decode(pairRaw,primary:second),nil,"stale main identity cannot resolve companion")
        assertEqual(LocalMoviePairSelection.decode("corrupted",primary:first),nil,"malformed pairing never names a file")
        assertEqual(LocalMoviePairSelection.decode(" "+pairRaw,primary:first),nil,"noncanonical damaged association cannot authorize deletion")
        assertEqual(companionPair.filename(width:400,height:800),second,"actual tall aperture gets portrait")
        assertEqual(companionPair.filename(width:800,height:400),first,"actual wide aperture gets landscape")
        assertEqual(companionPair.filename(width:600,height:600),first,"square aperture uses original")
        assertEqual(LocalMoviePairSelection(primary:first,companion:first,
                    primaryFormat:horizontalMovie,companionFormat:verticalMovie).encoded(),nil,"pair cannot name primary twice")
        assertEqual(LocalMoviePairSelection(primary:first,companion:second,
                    primaryFormat:horizontalMovie,companionFormat:horizontalMovie).encoded(),nil,"same native direction rejected")
        assertEqual(LocalMoviePairSelection(primary:first,companion:"../original.mp4",
                    primaryFormat:horizontalMovie,companionFormat:verticalMovie).encoded(),nil,"no arbitrary companion path")
        let cap=LocalMovieFileTransaction.maximumBytes
        assertEqual(LocalMoviePairSelection.withinBudget(primaryBytes:cap-1,companionBytes:1),true,"combined 300MB boundary")
        assertEqual(LocalMoviePairSelection.withinBudget(primaryBytes:cap,companionBytes:1),false,"both files cannot exceed original cap")
        assertEqual(LocalMoviePairSelection.withinBudget(primaryBytes:1,companionBytes:Int.max),false,"malformed size cannot overflow")
        assertEqual(files.existingSize(for:first),original.count,"actual copied primary size")

        // Stale confirmation and concurrent windows are rejected before any
        // removal or committing an obsolete pointer.
        var lease = LocalMovieTransactionLease()
        assertEqual(lease.begin(expected: first, actual: second), nil, "stale selection cannot begin")
        guard let token = lease.begin(expected: first, actual: first) else { fatalError("valid lease missing") }
        assertEqual(lease.isBusy, true, "shared owner busy")
        assertEqual(lease.begin(expected: first, actual: first), nil, "second window excluded")
        assertEqual(lease.permitsCommit(token, actual: second), false, "changed selection blocks old commit")
        lease.finish(UUID())
        assertEqual(lease.isBusy, true, "foreign completion cannot release lease")
        assertEqual(lease.permitsCommit(token, actual: first), true, "exact unchanged pointer permits commit")
        // Simulate the caller assigning the verified second copy before
        // explicit old removal. Never let preparation remove it itself.
        var selected = first
        if lease.permitsCommit(token, actual: selected) {
            selected = second
            try files.removeOwnedCopy(first)
        }
        lease.finish(token)
        assertEqual(selected, second, "new pointer selected before old removal")
        assertEqual(files.existingURL(for: first), nil, "only explicitly retired old copy removed")
        assertEqual(try Data(contentsOf: replacement), original, "new selected copy survives")
        assertEqual(lease.isBusy, false, "owner released")

        let linkName = "rain-" + UUID().uuidString + ".mp4"
        let link = directory.appendingPathComponent(linkName)
        try manager.createSymbolicLink(at: link, withDestinationURL: source)
        assertEqual(files.existingURL(for: linkName), nil, "symlink is never an owned regular copy")
        do { try files.removeOwnedCopy(linkName); fatalError("symbolic link accepted") } catch {}
        do { try files.removeOwnedCopy("../original.mp4"); fatalError("traversal accepted") } catch {}
        assertEqual(try Data(contentsOf: source), original, "forbidden deletion cannot affect original")
        assertEqual(manager.fileExists(atPath: link.path), true, "unknown symlink untouched")
        try files.removeOwnedCopy(second)
        assertEqual(files.existingURL(for: second), nil, "explicit valid copy removal")
        assertEqual(try Data(contentsOf: source), original, "original survives explicit copy removal")
        assertEqual(try manager.contentsOfDirectory(atPath: directory.path), [linkName], "no unrequested deletion")
    }

    static func checkLocalMovieImportIntent() {
        // An isolated defaults domain, not the app's original preferences.
        let suite="focushaven-file-intent-"+UUID().uuidString
        guard let defaults=UserDefaults(suiteName:suite) else {fatalError("no isolated defaults")}
        defer {defaults.removePersistentDomain(forName:suite)}
        let original=LocalMovieSelectionSnapshot.capture(defaults:defaults)
        assertEqual(original.workspace,"focus","original focus default")
        assertEqual(original.scene,"rain","original rainy scene default")
        assertEqual(original.framing,"complete","original complete-frame default")
        assertEqual(original.selectedSpaceQuietOrStill,false,"dynamic default")
        assertEqual(LocalMovieInspectionRequest(selection:original,owner:.focus),nil,"no selected authorized single movie")
        defaults.set("rain-"+UUID().uuidString.lowercased()+".mp4",forKey:"rain.videoFilename")
        defaults.set(true,forKey:"rain.useVideo")
        let inspectSnapshot=LocalMovieSelectionSnapshot.capture(defaults:defaults)
        let inspection=LocalMovieInspectionRequest(selection:inspectSnapshot,owner:.focus)!
        assertEqual(inspection.permits(current:inspectSnapshot,activeID:inspection.id,owner:.focus,visible:true),true,"explicit exact current inspection")
        assertEqual(inspection.permits(current:inspectSnapshot,activeID:nil,owner:.focus,visible:true),false,"closed inspection cannot publish")
        assertEqual(inspection.permits(current:inspectSnapshot,activeID:inspection.id,owner:.sleep,visible:true),false,"other window owner refused")
        defaults.set(true,forKey:"focus.quietWindow")
        let hiddenInspection=LocalMovieSelectionSnapshot.capture(defaults:defaults)
        assertEqual(LocalMovieInspectionRequest(selection:hiddenInspection,owner:.focus),nil,"quiet never opens metadata")
        assertEqual(inspection.permits(current:hiddenInspection,activeID:inspection.id,owner:.focus,visible:true),false,"late result rejected in quiet")
        defaults.removeObject(forKey:"focus.quietWindow")
        defaults.set("fill",forKey:"rain.localMoviePresentation")
        assertEqual(inspection.permits(current:.capture(defaults:defaults),activeID:inspection.id,owner:.focus,visible:true),false,"changed framing rejects old result")
        defaults.removeObject(forKey:"rain.localMoviePresentation")
        defaults.set("not-an-owned-pair",forKey:LocalMoviePairSelection.defaultsKey)
        assertEqual(LocalMovieInspectionRequest(selection:.capture(defaults:defaults),owner:.focus),nil,"initial inspector never opens an unverified pair")
        defaults.removeObject(forKey:LocalMoviePairSelection.defaultsKey)
        defaults.removeObject(forKey:"rain.videoFilename")
        defaults.removeObject(forKey:"rain.useVideo")
        assertEqual(LocalMovieSelectionSnapshot.capture(defaults:defaults),original,"inspection checks leave original isolated defaults unchanged")
        let changes:[(String,Any)]=[
            ("workspace.mode","sleep"),("scene.v1","snow"),("rain.videoFilename","new"),
            ("rain.bilibiliURL","https://example.invalid"),("rain.useVideo",true),("rain.useBilibili",true),
            ("rain.localMoviePresentation","fill"),("appearance.photoScenes",false),("rain.bundledVideo",false),
            ("appearance.liveSceneVideos",false),("appearance.hdScenes",false),("appearance.trainJourney",false),
            ("appearance.rainLighting","night"),("rain.intensity",2),("focus.quietWindow",true),
            ("sleep.quietWindow",true),("focus.stillScene",true),("sleep.stillScene",true)
        ]
        for (key,value) in changes {
            var intent=LocalMovieImportIntent(snapshot:original,replacing:false)
            let id=intent.id
            assertEqual(intent.beginCopy(id:id,current:original,eligible:true),true,"explicit new copy")
            defaults.set(value,forKey:key)
            let changed=LocalMovieSelectionSnapshot.capture(defaults:defaults)
            assertEqual(changed==original,false,"changed shared choice observed: "+key)
            assertEqual(intent.permits(id:id,phase:.copy,current:changed,eligible:true),false,"changed scope rejected: "+key)
            assertEqual(intent.reconcile(activeID:id,current:changed,eligible:true),false,"observe actual change revokes request")
            defaults.removeObject(forKey:key)
            assertEqual(LocalMovieSelectionSnapshot.capture(defaults:defaults),original,"original shared choice restored")
            assertEqual(intent.permits(id:id,phase:.copy,current:original,eligible:true),false,"changed then restored cannot revive")
        }
        var replacement=LocalMovieImportIntent(snapshot:original,replacing:true)
        let id=replacement.id
        assertEqual(replacement.removeConfirmed,false,"opening old-copy warning grants no removal")
        assertEqual(replacement.beginCopy(id:id,current:original,eligible:true),false,"replace copy cannot skip confirmation")
        assertEqual(replacement.confirm(id:UUID(),current:original,eligible:true),false,"different request cannot confirm")
        assertEqual(replacement.confirm(id:id,current:original,eligible:false),false,"ineligible owner cannot confirm")
        assertEqual(replacement.confirm(id:id,current:original,eligible:true),true,"explicit confirmation accepted")
        assertEqual(replacement.removeConfirmed,true,"old copy retirement only after confirmation")
        assertEqual(replacement.confirm(id:id,current:original,eligible:true),false,"confirmation cannot be replayed")
        assertEqual(replacement.beginCopy(id:id,current:original,eligible:true),true,"approved picker begins actual copy")
        assertEqual(replacement.beginCopy(id:id,current:original,eligible:true),false,"copy cannot be started twice")
        assertEqual(replacement.permits(id:id,phase:.copy,current:original,eligible:true),true,"current copy may complete")
        assertEqual(replacement.permits(id:id,phase:.copy,current:original,eligible:false),false,"quiet or lost real owner rejects late copy")
        replacement.invalidate()
        assertEqual(replacement.permits(id:id,phase:.copy,current:original,eligible:true),false,"revoked copy remains rejected")
        let newer=LocalMovieImportIntent(snapshot:original,replacing:false)
        assertEqual(newer.permits(id:id,phase:.picker,current:original,eligible:true),false,"new editor cannot inherit older callback")
        var superseded=LocalMovieImportIntent(snapshot:original,replacing:false)
        assertEqual(superseded.reconcile(activeID:newer.id,current:original,eligible:true),false,"same choice in another editor revokes old")
        assertEqual(superseded.reconcile(activeID:superseded.id,current:original,eligible:true),false,"old editor ID never revived")
        let filename="rain-"+UUID().uuidString+".mp4"
        defaults.set(filename,forKey:"rain.videoFilename")
        defaults.set(true,forKey:"rain.useVideo")
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),nil,"dynamic choice never extracts static image")
        defaults.set(true,forKey:"focus.stillScene")
        let still=LocalMovieStillIdentity(workspace:.focus,filename:filename)
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),still,"actual current local still source selected")
        defaults.set("cabinFill",forKey:"rain.localMoviePresentation")
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),still,"fit/fill changes geometry not frame identity")
        defaults.set(true,forKey:"focus.quietWindow")
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),nil,"quiet wins over current still selection")
        defaults.removeObject(forKey:"focus.quietWindow")
        defaults.set(true,forKey:"rain.useBilibili")
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),nil,"external reference never extracted")
        defaults.removeObject(forKey:"rain.useBilibili")
        defaults.set("snow",forKey:"scene.v1")
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),nil,"unrelated scene cannot inspect old local source")
        defaults.removeObject(forKey:"scene.v1")
        defaults.set("../original.mp4",forKey:"rain.videoFilename")
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),nil,"only app-owned filename eligible")
        defaults.set(filename,forKey:"rain.videoFilename")
        defaults.set("sleep",forKey:"workspace.mode")
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),nil,"old focus still never applies to current sleep owner")
        defaults.set(true,forKey:"sleep.stillScene")
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),LocalMovieStillIdentity(workspace:.sleep,filename:filename),"explicit same valid local source in sleep has distinct identity")
        defaults.set(true,forKey:"sleep.quietWindow")
        assertEqual(LocalMovieStillIdentity.capture(defaults:defaults),nil,"sleep black excludes still decoding")
    }

    static func checkLocalMovieFraming() {
        assertEqual(LocalMoviePresentation(stored:"invalid"),.complete,"unknown or old preference defaults to entire source")
        assertEqual(LocalMoviePresentation(stored:"fill"),.fill,"explicit fill remains available")
        assertEqual(LocalMoviePresentation.cabinComplete.fitsOriginal,true,"explicit cabin preserves complete source")
        assertEqual(LocalMoviePresentation.cabinFill.fitsOriginal,false,"explicit cabin may fill by choice")
        assertEqual(LocalMoviePresentation.cabinComplete.ordinary,.complete,"sleep ordinary fit can preserve intent")
        assertEqual(LocalMoviePresentation.fill.inCabin,.cabinFill,"same single shared preference preserves cabin intent")
        assertEqual(TrainJourneyPolicy.framesLocalRain(enabled:true,quiet:false,sceneKey:"rain",localVideo:true,localFileExists:true,onlineVideo:false,presentation:.cabinComplete),true,"explicit available local clip enters focus cabin")
        assertEqual(TrainJourneyPolicy.framesLocalRain(enabled:true,quiet:false,sceneKey:"rain",localVideo:true,localFileExists:true,onlineVideo:false,presentation:.complete),false,"default local full scene never becomes cabin")
        assertEqual(TrainJourneyPolicy.framesLocalRain(enabled:false,quiet:false,sceneKey:"rain",localVideo:true,localFileExists:true,onlineVideo:false,presentation:.cabinFill),false,"global train off overrides local framing")
        assertEqual(TrainJourneyPolicy.framesLocalRain(enabled:true,quiet:true,sceneKey:"rain",localVideo:true,localFileExists:true,onlineVideo:false,presentation:.cabinComplete),false,"quiet never mounts train")
        assertEqual(TrainJourneyPolicy.framesLocalRain(enabled:true,quiet:false,sceneKey:"rain",localVideo:true,localFileExists:false,onlineVideo:false,presentation:.cabinComplete),false,"missing local file never creates cabin")
        assertEqual(TrainJourneyPolicy.framesLocalRain(enabled:true,quiet:false,sceneKey:"rain",localVideo:true,localFileExists:true,onlineVideo:true,presentation:.cabinComplete),false,"official online player not framed")
        assertEqual(TrainJourneyPolicy.framesLocalRain(enabled:true,quiet:false,sceneKey:"snow",localVideo:true,localFileExists:true,onlineVideo:false,presentation:.cabinComplete),false,"not another selected environment")
        let complete=LocalMoviePresentation.complete.frame(width:400,height:800,sourceWidth:1920,sourceHeight:1080)!
        assertEqual(complete,LocalMovieFrame(x:0,y:287.5,width:400,height:225),"landscape original retained in tall viewport")
        let reverse=LocalMoviePresentation.complete.frame(width:800,height:400,sourceWidth:1080,sourceHeight:1920)!
        assertEqual(reverse,LocalMovieFrame(x:287.5,y:0,width:225,height:400),"portrait original retained in wide viewport")
        let filled=LocalMoviePresentation.fill.frame(width:400,height:800,sourceWidth:1920,sourceHeight:1080)!
        assertEqual(abs(filled.width/filled.height-1920.0/1080.0)<0.0001,true,"explicit fill is never stretched")
        assertEqual(filled.width>400 && abs(filled.midX-200)<0.0001,true,"explicit fill crops equally around center")
        assertEqual(LocalMoviePresentation.complete.frame(width:0,height:800,sourceWidth:1920,sourceHeight:1080),nil,"invalid viewport rejected")
        assertEqual(LocalMoviePresentation.complete.frame(width:400,height:800,sourceWidth:.nan,sourceHeight:1080),nil,"invalid media geometry rejected")
        let inspectFormat=LocalMovieOrientedFormat(width:1920,height:1080)
        let inspectPortrait=LocalMovieInspectionGeometry(format:inspectFormat,width:9,height:16)!
        assertEqual(abs(inspectPortrait.fit.width-9)<0.000001,true,"inspect portrait retains actual width")
        assertEqual(abs(inspectPortrait.fit.height-5.0625)<0.000001,true,"inspect original 16:9")
        assertEqual(abs(inspectPortrait.retainedArea-0.31640625)<0.000001,true,"inspect geometric visible source area only")
        let inspectLandscape=LocalMovieInspectionGeometry(format:inspectFormat,width:16,height:9)!
        assertEqual(inspectLandscape.retainedArea,1,"matching viewport retains original area")
        assertEqual(LocalMovieInspectionGeometry(format:inspectFormat,width:.nan,height:9),nil,"inspection rejects invalid geometry")
        assertEqual(LocalMovieInspectionGeometry(format:LocalMovieOrientedFormat(width:1080,height:1080),width:9,height:16),nil,"ambiguous original direction stays unverified")
        assertEqual(LocalMovieStillBudget.pixelBand(width:400,height:800,scale:3,efficient:false),
                    PhotoDecodePolicy.cacheMaxPixel(width:400,height:800,scale:3,efficient:false),"reuse actual viewport photo budget")
        assertEqual(LocalMovieStillBudget.pixelBand(width:900,height:1500,scale:3,efficient:true),2200,"efficient single-frame cap")
        assertEqual(LocalMovieStillBudget.pixelBand(width:900,height:1500,scale:3,efficient:false),4096,"normal existing maximum")
        assertEqual(LocalMovieStillBudget.pixelBand(width:0,height:800,scale:3,efficient:false),nil,"invalid viewport no decode")
        assertEqual(LocalMovieStillBudget.pixelBand(width:400,height:800,scale:.nan,efficient:false),nil,"invalid scale no decode")
        assertEqual(LocalMovieStillBudget.sourceLimit(pixelBand:2200,nativeWidth:1080,nativeHeight:1920),1920,"no upscale of native portrait")
        assertEqual(LocalMovieStillBudget.sourceLimit(pixelBand:2200,nativeWidth:3840,nativeHeight:2160),2200,"large landscape bounded")
        assertEqual(LocalMovieStillBudget.sourceLimit(pixelBand:9000,nativeWidth:4000,nativeHeight:2000),nil,"unbounded request rejected")
        assertEqual(LocalMovieStillBudget.sourceLimit(pixelBand:2200,nativeWidth:.infinity,nativeHeight:1920),nil,"invalid source geometry rejected")
    }

    static func checkTrainJourney(at base:Date) {
        do {
            var trainStop=FocusSession()
            let stopPlan=FocusRoutePlan(goal:"",studyMinutes:[1,2],stopMinutes:1)!
            assertEqual(trainStop.startRoute(stopPlan,at:base),true,"lounge actual route starts")
            func reserve(_ value:FocusSession,at time:Date,owner:Bool=true,train:Bool=true,
                         width:Double=400,height:Double=700)->Double? {
                FocusStopoverLoungePolicy.reservesWindow(session:value,at:time,train:train,owner:owner,width:width,height:height)
            }
            assertEqual(reserve(trainStop,at:base),nil,"running study retains old readout")
            _=trainStop.reconcile(at:base.addingTimeInterval(60))
            assertEqual(reserve(trainStop,at:base.addingTimeInterval(60)),nil,"waiting station is not running stop")
            trainStop.start(at:base.addingTimeInterval(61))
            let originalStop=trainStop
            assertEqual(abs((reserve(trainStop,at:base.addingTimeInterval(62)) ?? 0)-196)<0.001,true,"real running stop reserves window")
            assertEqual(reserve(trainStop,at:base.addingTimeInterval(62),owner:false),nil,"lost owner fallback")
            assertEqual(reserve(trainStop,at:base.addingTimeInterval(62),train:false),nil,"no cabin fallback")
            assertEqual(reserve(trainStop,at:base.addingTimeInterval(62),width:359),nil,"compact width fallback")
            assertEqual(reserve(trainStop,at:base.addingTimeInterval(62),height:589),nil,"short height fallback")
            assertEqual(reserve(trainStop,at:base.addingTimeInterval(62),width:900,height:600),nil,"landscape fallback")
            assertEqual(reserve(trainStop,at:base.addingTimeInterval(62),width:.nan),nil,"invalid measurement fallback")
            assertEqual(reserve(trainStop,at:base.addingTimeInterval(121)),nil,"actual due stop restores original")
            var pausedStop=trainStop
            pausedStop.pause(at:base.addingTimeInterval(62))
            assertEqual(reserve(pausedStop,at:base.addingTimeInterval(63)),nil,"paused stop restores original")
            assertEqual(trainStop,originalStop,"rest composition never changes the sole session")
            var threeStationStop=FocusSession()
            let threePlan=FocusRoutePlan(goal:"",studyMinutes:[1,2,3],stopMinutes:1)!
            assertEqual(threeStationStop.startRoute(threePlan,at:base),true,"three stations remain original layout")
            _=threeStationStop.reconcile(at:base.addingTimeInterval(60))
            threeStationStop.start(at:base.addingTimeInterval(61))
            assertEqual(reserve(threeStationStop,at:base.addingTimeInterval(62)),nil,"complex editable future route retains stable original controls")
        }
        var glanceTimer=FocusSession()
        assertEqual(FocusWindowGlancePolicy.eligible(session:glanceTimer,at:base,train:true,quiet:false,
                    sceneKey:"rain",localVideo:false,onlineVideo:false,accessibility:false),false,"idle does not acquire hidden departure")
        glanceTimer.changeMode(.countdown,at:base);glanceTimer.configure(focus:25,rest:5,countdown:1,at:base)
        glanceTimer.start(at:base)
        let unchangedGlance=glanceTimer
        assertEqual(FocusWindowGlancePolicy.eligible(session:glanceTimer,at:base,train:true,quiet:false,
                    sceneKey:"rain",localVideo:false,onlineVideo:false,accessibility:false),true,"actual focus in original train window")
        assertEqual(FocusWindowGlancePolicy.eligible(session:glanceTimer,at:base,train:true,quiet:true,
                    sceneKey:"rain",localVideo:false,onlineVideo:false,accessibility:false),false,"quiet retains original readout")
        assertEqual(FocusWindowGlancePolicy.eligible(session:glanceTimer,at:base,train:true,quiet:false,
                    sceneKey:"rain",localVideo:false,onlineVideo:false,accessibility:true),false,"large accessibility retains full controls")
        assertEqual(FocusWindowGlancePolicy.eligible(session:glanceTimer,at:base,train:true,quiet:false,
                    sceneKey:"rain",localVideo:true,onlineVideo:false,accessibility:false),false,"no imported film authority in original glance")
        assertEqual(FocusWindowGlancePolicy.eligible(session:glanceTimer,at:base,train:true,quiet:false,
                    sceneKey:"rain",localVideo:false,onlineVideo:true,accessibility:false),false,"official online player stays separate")
        assertEqual(FocusWindowGlancePolicy.eligible(session:glanceTimer,at:base.addingTimeInterval(60),train:true,quiet:false,
                    sceneKey:"rain",localVideo:false,onlineVideo:false,accessibility:false),false,"real due deadline cannot hide arrival")
        assertEqual(FocusDestinationOnlyPolicy.eligible(session:glanceTimer,at:base,glanceEligible:true,owner:true),true,"number-free only real running finite study")
        assertEqual(FocusDestinationOnlyPolicy.eligible(session:glanceTimer,at:base.addingTimeInterval(60),glanceEligible:true,owner:true),false,"due deadline reveals original arrival")
        assertEqual(FocusDestinationOnlyPolicy.eligible(session:glanceTimer,at:base,glanceEligible:false,owner:true),false,"quiet/accessibility/external scene cannot select destination")
        assertEqual(FocusDestinationOnlyPolicy.eligible(session:glanceTimer,at:base,glanceEligible:true,owner:false),false,"lost foreground owner cannot retain presentation")
        var destinationPaused=glanceTimer
        destinationPaused.pause(at:base.addingTimeInterval(10))
        assertEqual(FocusDestinationOnlyPolicy.eligible(session:destinationPaused,at:base.addingTimeInterval(11),glanceEligible:true,owner:true),false,"pause always restores actual clock")
        var destinationStopwatch=FocusSession()
        destinationStopwatch.changeMode(.stopwatch,at:base)
        destinationStopwatch.start(at:base)
        assertEqual(FocusDestinationOnlyPolicy.eligible(session:destinationStopwatch,at:base,glanceEligible:true,owner:true),false,"stopwatch has no promised destination")
        var destinationRest=FocusSession()
        destinationRest.configure(focus:1,rest:1,countdown:1,at:base)
        destinationRest.start(at:base)
        _=destinationRest.reconcile(at:base.addingTimeInterval(60))
        destinationRest.start(at:base.addingTimeInterval(61))
        assertEqual(destinationRest.isStudyPhase,false,"actual rest phase exists")
        assertEqual(FocusDestinationOnlyPolicy.eligible(session:destinationRest,at:base.addingTimeInterval(62),glanceEligible:true,owner:true),false,"actual rest keeps its ordinary deadline display")
        assertEqual(FocusSeatAwayPolicy.eligible(session:glanceTimer,at:base,glanceEligible:true,owner:true),false,"running clock never enters paused seat")
        assertEqual(FocusSeatAwayPolicy.eligible(session:destinationPaused,at:base.addingTimeInterval(11),glanceEligible:true,owner:true),true,"real paused single study may leave seat")
        assertEqual(FocusSeatAwayPolicy.eligible(session:destinationPaused,at:base.addingTimeInterval(11),glanceEligible:false,owner:true),false,"quiet or unavailable cabin cannot enter another mode")
        assertEqual(FocusSeatAwayPolicy.eligible(session:destinationPaused,at:base.addingTimeInterval(11),glanceEligible:true,owner:false),false,"lost current owner")
        var seatAwayPausedRest=destinationRest
        seatAwayPausedRest.pause(at:base.addingTimeInterval(62))
        assertEqual(seatAwayPausedRest.isRunning,false,"actual paused rest sample")
        assertEqual(FocusSeatAwayPolicy.eligible(session:seatAwayPausedRest,at:base.addingTimeInterval(63),glanceEligible:true,owner:true),false,"rest is not a paused study")
        var seatAwayRoute=FocusSession()
        let seatAwayPlan=FocusRoutePlan(goal:"",studyMinutes:[1,1],stopMinutes:0)!
        assertEqual(seatAwayRoute.startRoute(seatAwayPlan,at:base),true,"actual route safety exclusion")
        seatAwayRoute.pause(at:base.addingTimeInterval(10))
        assertEqual(FocusSeatAwayPolicy.eligible(session:seatAwayRoute,at:base.addingTimeInterval(11),glanceEligible:true,owner:true),false,"paused multi-route not eligible in initial independent scope")
        assertEqual(FocusSeatAwayPolicy.eligible(session:destinationStopwatch,at:base.addingTimeInterval(11),glanceEligible:true,owner:true),false,"untimed stopwatch is not a finite seat")
        assertEqual(glanceTimer,unchangedGlance,"glance policy never changes real timer")
        glanceTimer.pause(at:base.addingTimeInterval(10))
        assertEqual(FocusWindowGlancePolicy.eligible(session:glanceTimer,at:base.addingTimeInterval(11),train:true,quiet:false,
                    sceneKey:"rain",localVideo:false,onlineVideo:false,accessibility:false),true,"actual paused protected focus")
        glanceTimer.start(at:base.addingTimeInterval(11))
        _=glanceTimer.reconcile(at:base.addingTimeInterval(61))
        assertEqual(FocusWindowGlancePolicy.eligible(session:glanceTimer,at:base.addingTimeInterval(61),train:true,quiet:false,
                    sceneKey:"rain",localVideo:false,onlineVideo:false,accessibility:false),false,"real natural receipt restores original layout")
        assertEqual(TrainSeatPerspective(stored:"invalid-future-value"),.rightSeat,"invalid cabin setting preserves original default")
        assertEqual(TrainSeatPerspective(stored:"rightSeat").foregroundScale,1,"original right seat composition")
        assertEqual(TrainSeatPerspective(stored:"leftSeat").foregroundScale,-1,"mirror the foreground without reflecting exterior")
        assertEqual(TrainSeatPerspective.windowFirst.foregroundScale,1,"seat-free window keeps original molding")
        assertEqual(TrainSeatPerspective.rightSeat.showsSeat,true,"original cabin seat")
        assertEqual(TrainSeatPerspective.leftSeat.showsSeat,true,"alternate cabin seat")
        assertEqual(TrainSeatPerspective.windowFirst.showsSeat,false,"seat-free cabin only omits the static seat")
        assertEqual(TrainSeatPerspective(stored:"studyDesk"),.studyDesk,"existing shared preference can select the desk")
        assertEqual(TrainSeatPerspective.studyDesk.showsSeat,false,"desk replaces the seat foreground")
        assertEqual(TrainSeatPerspective.studyDesk.foregroundScale,1,"desk never reflects original exterior")
        assertEqual(TrainSeatPerspective.studyDesk.forOfflineRain(false),.rightSeat,"unrelated scenes retain original seat")
        let recipeDesk=TrainStudyDeskPolicy.region(width:440,height:956)!
        let recipeDeskWindow=TrainJourneyPolicy.aperture(width:440,height:956)!
        assertEqual(recipeDesk.y>recipeDeskWindow.y+recipeDeskWindow.height,true,"desk entirely below original aperture and sill")
        assertEqual(recipeDesk.x>=0 && recipeDesk.x+recipeDesk.width<=440 && recipeDesk.y+recipeDesk.height<=956,true,"desk within real viewport")
        assertEqual(TrainStudyDeskPolicy.effective(.studyDesk,width:440,height:956),.studyDesk,"eligible original portrait")
        assertEqual(TrainStudyDeskPolicy.effective(.studyDesk,width:956,height:440),.windowFirst,"landscape shows existing seat-free window")
        assertEqual(TrainStudyDeskPolicy.effective(.studyDesk,width:390,height:844),.windowFirst,"small viewport cannot force table")
        assertEqual(TrainStudyDeskPolicy.region(width:.nan,height:956),nil,"no invalid geometry")
        assertEqual(TrainStudyDeskPolicy.effective(.leftSeat,width:956,height:440),.leftSeat,"old seat choices unchanged")
        let fullStudyDesk=TrainStudyDeskPolicy.cabin(width:440,height:956,top:62,bottom:34,leading:0,trailing:0)!
        assertEqual(fullStudyDesk.aperture.width*16,fullStudyDesk.aperture.height*9,"complete native 9:16 portrait")
        assertEqual(fullStudyDesk.desk.y>fullStudyDesk.aperture.y+fullStudyDesk.aperture.height,true,"actual table outside aperture")
        assertEqual(fullStudyDesk.controlsTop>=fullStudyDesk.desk.y+fullStudyDesk.desk.height+10,true,"separate lower instrument region")
        assertEqual(fullStudyDesk.controlsTop+292<=956-34,true,"reserved original controls and music")
        assertEqual(TrainStudyDeskPolicy.cabin(width:390,height:844,top:62,bottom:34,leading:0,trailing:0),nil,"small viewport retains original")
        assertEqual(TrainStudyDeskPolicy.cabin(width:956,height:440,top:21,bottom:21,leading:62,trailing:62),nil,"landscape retains original")
        assertEqual(TrainStudyDeskPolicy.cabin(width:440,height:956,top:100,bottom:34,leading:0,trailing:0),nil,"insufficient safe region")
        assertEqual(TrainStudyDeskPolicy.cabin(width:.infinity,height:956,top:62,bottom:34,leading:0,trailing:0),nil,"invalid viewport")
        let routeStudyDesk=TrainStudyDeskPolicy.cabin(width:440,height:956,top:62,bottom:34,leading:0,trailing:0,route:true)!
        assertEqual(routeStudyDesk.aperture.width*16,routeStudyDesk.aperture.height*9,"route also keeps full native portrait")
        assertEqual(routeStudyDesk.controlsTop+328<=956-34,true,"route next station and remaining action reserve actual additional region")
        assertEqual(routeStudyDesk.aperture.height<fullStudyDesk.aperture.height,true,"never gain route context by covering window")
        let portraitSleeper=SleepNightSleeperPolicy.layout(width:440,height:956,top:62,bottom:34,leading:0,trailing:0)!
        assertEqual(portraitSleeper.composition,.windowAbove,"true tall independent portrait sleeper")
        assertEqual(portraitSleeper.opening.width*16,portraitSleeper.opening.height*9,"complete 9:16 photograph")
        assertEqual(portraitSleeper.opening.y+portraitSleeper.opening.height+370<=956-34,true,"reserve original controls")
        let landscapeSleeper=SleepNightSleeperPolicy.layout(width:956,height:440,top:0,bottom:21,leading:62,trailing:62)!
        assertEqual(landscapeSleeper.composition,.windowBeside,"true landscape film to side")
        assertEqual(abs(landscapeSleeper.opening.width*9-landscapeSleeper.opening.height*16)<0.001,true,"complete 16:9 film")
        assertEqual(landscapeSleeper.opening.x>=74,true,"physical left safe margin")
        assertEqual(landscapeSleeper.opening.x+landscapeSleeper.opening.width+365<=956-62,true,"original right controls area")
        assertEqual(SleepNightSleeperPolicy.layout(width:320,height:680,top:20,bottom:0,leading:0,trailing:0),nil,"small sleeper fallback")
        assertEqual(SleepNightSleeperPolicy.layout(width:956,height:440,top:100,bottom:21,leading:62,trailing:62),nil,"unusable landscape region")
        assertEqual(SleepNightSleeperPolicy.layout(width:440,height:.nan,top:62,bottom:34,leading:0,trailing:0),nil,"invalid night pane")
        do {
            let origin=Date(timeIntervalSinceReferenceDate:900000)
            var stopwatch=FocusSession()
            stopwatch.changeMode(.stopwatch,at:origin)
            let subject=UUID();stopwatch.selectTask(subject,at:origin)
            stopwatch.start(at:origin)
            assertEqual(FocusStopwatchNextJourneyIntent(session:stopwatch,at:origin.addingTimeInterval(61)),nil,"live stopwatch cannot prepare")
            stopwatch.pause(at:origin.addingTimeInterval(61))
            let paused=stopwatch
            let request=FocusStopwatchNextJourneyIntent(session:paused,at:origin.addingTimeInterval(62))!
            var otherTask=paused;otherTask.selectTask(UUID(),at:origin.addingTimeInterval(62))
            assertEqual(FocusStopwatchNextJourneyIntent(session:otherTask,at:origin.addingTimeInterval(62)),nil,"unrecorded newly selected task is not the paused record owner")
            if let raw=try? JSONEncoder().encode(paused),
               var object=(try? JSONSerialization.jsonObject(with:raw)) as? [String:Any],
               let saved=object["history"] as? [[String:Any]],let last=saved.last {
                object["history"]=saved+[last]
                if let bytes=try? JSONSerialization.data(withJSONObject:object),
                   let duplicate=try? JSONDecoder().decode(FocusSession.self,from:bytes) {
                    assertEqual(FocusStopwatchNextJourneyIntent(session:duplicate,at:origin.addingTimeInterval(62)),nil,"duplicate older coverage cannot match exact tail")
                } else {fatalError("duplicate actual history fixture decode")}
                object.removeValue(forKey:"history")
                if let bytes=try? JSONSerialization.data(withJSONObject:object),
                   let missing=try? JSONDecoder().decode(FocusSession.self,from:bytes) {
                    assertEqual(FocusStopwatchNextJourneyIntent(session:missing,at:origin.addingTimeInterval(62)),nil,"elapsed without real history cannot prepare")
                } else {fatalError("missing history fixture decode")}
            } else {fatalError("original actual stopwatch record fixture encode")}
            var earlier=FocusSession();earlier.changeMode(.stopwatch,at:origin);earlier.start(at:origin)
            earlier.pause(at:origin.addingTimeInterval(30));earlier.reset(at:origin.addingTimeInterval(40))
            earlier.start(at:origin.addingTimeInterval(50));earlier.pause(at:origin.addingTimeInterval(111))
            assertEqual(FocusStopwatchNextJourneyIntent(session:earlier,at:origin.addingTimeInterval(112))?.seconds,61,"unrelated disjoint earlier history is not reused")
            assertEqual(request.seconds,61,"real stored pause")
            assertEqual(request.minutes,2,"round displayed whole seconds upward")
            assertEqual(stopwatch.prepareNextJourneyFromStopwatch(request,confirmed:false,at:origin.addingTimeInterval(62)),false,"explicit confirmation required")
            assertEqual(stopwatch,paused,"no mutation before confirmation")
            assertEqual(stopwatch.prepareNextJourneyFromStopwatch(request,confirmed:true,at:origin.addingTimeInterval(62)),true,"prepare exact next countdown")
            assertEqual(stopwatch.history,paused.history,"no duplicate actual record")
            assertEqual(stopwatch.selectedTaskID,subject,"same actual linked task")
            assertEqual(stopwatch.deadline,nil,"no automatic second clock")
            assertEqual(stopwatch.countdownMinutes,2,"prepared actual minutes")
            assertEqual(stopwatch.prepareNextJourneyFromStopwatch(request,confirmed:true,at:origin.addingTimeInterval(62)),false,"old action rejected")
            stopwatch.start(at:origin.addingTimeInterval(70))
            assertEqual(stopwatch.deadline,origin.addingTimeInterval(190),"only explicit departure creates deadline")
            var oversized=FocusSession();oversized.changeMode(.stopwatch,at:origin);oversized.start(at:origin)
            oversized.pause(at:origin.addingTimeInterval(14401))
            assertEqual(FocusStopwatchNextJourneyIntent(session:oversized,at:origin.addingTimeInterval(14402)),nil,"never clamp long actual interval")
        }
        assertEqual(TrainReadingLampPolicy.eligible(train:true,quiet:false,sceneKey:"rain",localVideo:false,onlineVideo:false),true,"temporary light only on real built-in cabin")
        assertEqual(TrainReadingLampPolicy.eligible(train:true,quiet:true,sceneKey:"rain",localVideo:false,onlineVideo:false),false,"quiet takes priority over lamp")
        assertEqual(TrainReadingLampPolicy.eligible(train:false,quiet:false,sceneKey:"rain",localVideo:false,onlineVideo:false),false,"unframed scene never shows lamp")
        assertEqual(TrainReadingLampPolicy.eligible(train:true,quiet:false,sceneKey:"snow",localVideo:false,onlineVideo:false),false,"sleep and non-train scenes unchanged")
        assertEqual(TrainReadingLampPolicy.eligible(train:true,quiet:false,sceneKey:"rain",localVideo:true,onlineVideo:false),false,"user local movie never graded")
        assertEqual(TrainReadingLampPolicy.eligible(train:true,quiet:false,sceneKey:"rain",localVideo:false,onlineVideo:true),false,"online movie never graded")
        assertEqual(TrainReadingLampPolicy.strength(dim:.nan),TrainReadingLampPolicy.strength(dim:0.05),"invalid dim uses existing default")
        assertEqual(TrainReadingLampPolicy.strength(dim:8),TrainReadingLampPolicy.strength(dim:0.40),"reading light respects actual bounded scene dim")
        assertEqual(TrainReadingLampPolicy.strength(dim:0.40)<TrainReadingLampPolicy.strength(dim:0.05),true,"subdued relative material under original dim")
        assertEqual(TrainRainGlassPolicy.eligible(train:true,quiet:false,sceneKey:"rain",localVideo:false,onlineVideo:false),true,"only built-in offline cabin water marks")
        assertEqual(TrainRainGlassPolicy.eligible(train:true,quiet:true,sceneKey:"rain",localVideo:false,onlineVideo:false),false,"quiet removes entire glass surface")
        assertEqual(TrainRainGlassPolicy.eligible(train:false,quiet:false,sceneKey:"rain",localVideo:false,onlineVideo:false),false,"ordinary rain outside cabin remains unchanged")
        assertEqual(TrainRainGlassPolicy.eligible(train:true,quiet:false,sceneKey:"snow",localVideo:false,onlineVideo:false),false,"bedroom and other scenes unchanged")
        assertEqual(TrainRainGlassPolicy.eligible(train:true,quiet:false,sceneKey:"rain",localVideo:true,onlineVideo:false),false,"authorized original local film unchanged")
        assertEqual(TrainRainGlassPolicy.eligible(train:true,quiet:false,sceneKey:"rain",localVideo:false,onlineVideo:true),false,"online embed unchanged")
        assertEqual(TrainRainGlassPolicy.marks.count,24,"bounded static marks")
        assertEqual(TrainRainGlassPolicy.marks.filter{$0.x<0.5}.count,12,"both aperture sides")
        assertEqual(TrainRainGlassPolicy.marks.allSatisfy{mark in
            (mark.x<0.21 || mark.x>0.79) && mark.x>0.1 && mark.x<0.9 &&
            mark.y>0.15 && mark.y<0.42 && mark.radius>=1 && mark.radius<=3 &&
            mark.length>=5 && mark.length<=11 &&
            abs(mark.drawingX(mirrored:true)+mark.x-1)<0.00001 &&
            mark.drawingDrift(mirrored:true)==(-mark.drift)
        },true,"clear centre, sparse bounded geometry, unchanged physical perspective")
        assertEqual(TrainJourneyPolicy.allowsCoastalWindow(enabled:true,quiet:false,still:false,sceneKey:"ocean",localVideo:false,onlineVideo:false),true,"explicit existing night-ocean cabin eligible")
        assertEqual(TrainJourneyPolicy.allowsCoastalWindow(enabled:true,quiet:true,still:false,sceneKey:"ocean",localVideo:false,onlineVideo:false),false,"quiet removes optional coastal window")
        assertEqual(TrainJourneyPolicy.allowsCoastalWindow(enabled:true,quiet:false,still:true,sceneKey:"ocean",localVideo:false,onlineVideo:false),false,"static selection keeps existing scene")
        assertEqual(TrainJourneyPolicy.allowsCoastalWindow(enabled:true,quiet:false,still:false,sceneKey:"rain",localVideo:false,onlineVideo:false),false,"original rain cabin never uses ocean geometry")
        assertEqual(TrainJourneyPolicy.allowsCoastalWindow(enabled:true,quiet:false,still:false,sceneKey:"ocean",localVideo:false,onlineVideo:true),false,"external media never enters coastal wrapper")
        assertEqual(TrainJourneyPolicy.allowsCoastalWindow(enabled:false,quiet:false,still:false,sceneKey:"ocean",localVideo:false,onlineVideo:false),false,"train preference disables coast")
        let coastTall=TrainJourneyPolicy.coastalAperture(width:440,height:956)!
        let coastWide=TrainJourneyPolicy.coastalAperture(width:956,height:440)!
        assertEqual(coastTall.portrait,true,"vertical device retains panoramic ocean opening")
        assertEqual(coastWide.portrait,false,"horizontal device retains panoramic ocean opening")
        assertEqual(abs(coastTall.width/coastTall.height-16.0/9.0)<0.001,true,"entire 1080p source aspect in portrait")
        assertEqual(abs(coastWide.width/coastWide.height-16.0/9.0)<0.001,true,"entire 1080p source aspect in landscape")
        assertEqual(coastTall.x>=0 && coastTall.y>=0 && coastTall.x+coastTall.width<=440 && coastTall.y+coastTall.height<=956,true,"portrait opening within viewport")
        assertEqual(coastWide.x>=0 && coastWide.y>=0 && coastWide.x+coastWide.width<=956 && coastWide.y+coastWide.height<=440,true,"landscape opening within viewport")
        assertEqual(TrainJourneyPolicy.coastalAperture(width:.nan,height:900),nil,"invalid coast viewport rejected")
        do {
            let origin=Date(timeIntervalSinceReferenceDate:1000)
            var activeGalleryTimer=SleepTimerState()
            _=activeGalleryTimer.start(until:origin.addingTimeInterval(1800),at:origin)
            func gallerySettings(manual:Bool=false,automatic:Bool=false,restored:Bool=false)->SleepCutoffAdjustmentSettings {
                SleepCutoffAdjustmentSettings(fadeSeconds:30,dimEnabled:true,dimLead:10,baseDim:0.24,finalDim:0.78,
                    quietLead:5,manualQuiet:manual,automaticQuiet:automatic,restoredAutomaticQuiet:restored)
            }
            assertEqual(SleepActiveGalleryPolicy.permits(timer:activeGalleryTimer,settings:gallerySettings(),at:origin),true,"real steady active before earliest boundary")
            assertEqual(SleepActiveGalleryPolicy.permits(timer:activeGalleryTimer,settings:gallerySettings(),at:origin.addingTimeInterval(1200)),false,"exact dim boundary veto")
            assertEqual(SleepActiveGalleryPolicy.permits(timer:activeGalleryTimer,settings:gallerySettings(),at:origin.addingTimeInterval(1800)),false,"actual cutoff veto")
            assertEqual(SleepActiveGalleryPolicy.permits(timer:activeGalleryTimer,settings:gallerySettings(manual:true),at:origin),false,"manual quiet veto")
            assertEqual(SleepActiveGalleryPolicy.permits(timer:activeGalleryTimer,settings:gallerySettings(automatic:true),at:origin),false,"automatic quiet veto")
            assertEqual(SleepActiveGalleryPolicy.permits(timer:activeGalleryTimer,settings:gallerySettings(restored:true),at:origin),false,"restored automatic curtain veto")
            assertEqual(SleepActiveGalleryPolicy.permits(timer:SleepTimerState(),settings:gallerySettings(),at:origin),false,"idle keeps separate original gallery")
            assertEqual(SleepActiveGalleryPolicy.permits(timer:activeGalleryTimer,settings:gallerySettings(),at:origin.addingTimeInterval(-1)),false,"future departure cannot be active")
            let timedSittingControl=AmbientPlaybackControlIntent(revision:19,timer:activeGalleryTimer,playing:true,awaitingResume:false)
            func timedSittingAllowed(at now:Date?=nil,steady:Bool=true,settings:SleepCutoffAdjustmentSettings?=nil,
                                    control:AmbientPlaybackControlIntent?=nil,timer:SleepTimerState?=nil,revision:UInt64=19)->Bool {
                SleepTimedSittingPolicy.permits(timer:timer ?? activeGalleryTimer,settings:settings ?? gallerySettings(),
                    control:control ?? timedSittingControl,revision:revision,steady:steady,at:now ?? origin)
            }
            assertEqual(timedSittingAllowed(),true,"steady real scheduled pair may offer explicit no-cutoff sitting")
            assertEqual(timedSittingAllowed(revision:20),false,"changed schedule revision vetoes even same original deadline")
            assertEqual(timedSittingAllowed(steady:false),false,"unstable or muted player pair vetoes timed sitting")
            assertEqual(timedSittingAllowed(at:origin.addingTimeInterval(1200)),false,"dim boundary vetoes timed sitting")
            assertEqual(timedSittingAllowed(at:origin.addingTimeInterval(1800)),false,"actual due cutoff must win")
            assertEqual(timedSittingAllowed(settings:gallerySettings(manual:true)),false,"quiet cannot offer timed sitting")
            assertEqual(timedSittingAllowed(control:AmbientPlaybackControlIntent(revision:19,timer:activeGalleryTimer,playing:false,awaitingResume:true)),false,"held cannot offer timed sitting")
            assertEqual(timedSittingAllowed(control:AmbientPlaybackControlIntent(revision:19,timer:SleepTimerState(),playing:true,awaitingResume:false)),false,"already untimed has separate original entry")
            assertEqual(timedSittingAllowed(timer:SleepTimerState()),false,"no original deadline cannot offer timed sitting")
        }
        do {
            func rainPaneEligible(enabled:Bool=true,quiet:Bool=false,still:Bool=false,scene:String="window",
                                  photos:Bool=true,videos:Bool=true,local:Bool=false,online:Bool=false)->Bool {
                TrainJourneyPolicy.allowsRainPane(enabled:enabled,quiet:quiet,still:still,sceneKey:scene,
                    photos:photos,videos:videos,localVideo:local,onlineVideo:online)
            }
            assertEqual(rainPaneEligible(),true,"explicit original normal window source allows frame")
            assertEqual(rainPaneEligible(enabled:false),false,"disabled train")
            assertEqual(rainPaneEligible(quiet:true),false,"quiet never retains rain pane")
            assertEqual(rainPaneEligible(still:true),false,"still never forces media")
            assertEqual(rainPaneEligible(scene:"rain"),false,"rain forest cabin remains independent")
            assertEqual(rainPaneEligible(scene:"ocean"),false,"coast remains independent")
            assertEqual(rainPaneEligible(photos:false),false,"do not force photography")
            assertEqual(rainPaneEligible(videos:false),false,"do not force video")
            assertEqual(rainPaneEligible(local:true),false,"authorized local remains independent")
            assertEqual(rainPaneEligible(online:true),false,"online remains independent")
        }
        do {
            assertEqual(TrainJourneyPolicy.allowsSnowWindow(enabled:true,quiet:false,still:false,sceneKey:"snow",localVideo:false,onlineVideo:false),true,"selected bundled snow side window")
            assertEqual(TrainJourneyPolicy.allowsSnowWindow(enabled:true,quiet:true,still:false,sceneKey:"snow",localVideo:false,onlineVideo:false),false,"quiet removes snow pane")
            assertEqual(TrainJourneyPolicy.allowsSnowWindow(enabled:true,quiet:false,still:true,sceneKey:"snow",localVideo:false,onlineVideo:false),false,"still removes temporary snow pane")
            assertEqual(TrainJourneyPolicy.allowsSnowWindow(enabled:false,quiet:false,still:false,sceneKey:"snow",localVideo:false,onlineVideo:false),false,"existing train preference owns pane")
            assertEqual(TrainJourneyPolicy.allowsSnowWindow(enabled:true,quiet:false,still:false,sceneKey:"ocean",localVideo:false,onlineVideo:false),false,"coastal panorama distinct")
            assertEqual(TrainJourneyPolicy.allowsSnowWindow(enabled:true,quiet:false,still:false,sceneKey:"rain",localVideo:false,onlineVideo:false),false,"rain cabin distinct")
            assertEqual(TrainJourneyPolicy.allowsSnowWindow(enabled:true,quiet:false,still:false,sceneKey:"snow",localVideo:true,onlineVideo:false),false,"local movie not snow pane")
            assertEqual(TrainJourneyPolicy.allowsSnowWindow(enabled:true,quiet:false,still:false,sceneKey:"snow",localVideo:false,onlineVideo:true),false,"online movie not snow pane")
            for (width,height) in [(440.0,956.0),(956.0,440.0),(320.0,568.0),(568.0,320.0)] {
                guard let pane=TrainJourneyPolicy.snowWindowAperture(width:width,height:height),
                      let fit=LocalMoviePresentation.complete.frame(width:pane.width,height:pane.height,
                                                                   sourceWidth:1080,sourceHeight:1920) else {
                    fatalError("snow side pane geometry missing")
                }
                assertEqual(abs(pane.width/pane.height-9.0/16.0)<0.001,true,"source-shaped snow even in a wide device")
                assertEqual(pane.x>=0 && pane.y>=0 && pane.x+pane.width<=width && pane.y+pane.height<=height,true,"snow pane remains inside actual viewport")
                assertEqual(abs(fit.width-pane.width)<0.001 && abs(fit.height-pane.height)<0.001 &&
                    abs(fit.x)<0.001 && abs(fit.y)<0.001,true,"entire actual portrait source fits without crop or stretch")
            }
            assertEqual(TrainJourneyPolicy.snowWindowAperture(width:.nan,height:900),nil,"invalid snow viewport rejected")
            let bands=TrainJourneyPolicy.snowCabinSideBands(width:956,height:440,leading:62,trailing:62,top:0,bottom:21,horizontalPadding:12)!
            let opening=TrainJourneyPolicy.snowWindowAperture(width:956,height:440)!
            assertEqual(abs(62+12+bands.left+12-opening.x)<0.001,true,"left controls reserve the existing unmodified snow pane")
            assertEqual(abs(956-62-12-bands.right-12-opening.x-opening.width)<0.001,true,"right controls reserve the existing unmodified snow pane")
            assertEqual(TrainJourneyPolicy.snowCabinSideBands(width:440,height:956,leading:0,trailing:0,top:60,bottom:20,horizontalPadding:12),nil,"portrait keeps the old layout")
            assertEqual(TrainJourneyPolicy.snowCabinSideBands(width:844,height:390,leading:62,trailing:62,top:0,bottom:21,horizontalPadding:12),nil,"narrow side region keeps the old layout")
            assertEqual(TrainJourneyPolicy.snowCabinSideBands(width:956,height:440,leading:105,trailing:62,top:0,bottom:21,horizontalPadding:12),nil,"asymmetric safe area cannot intrude on the pane")
            assertEqual(TrainJourneyPolicy.snowCabinSideBands(width:956,height:440,leading:62,trailing:62,top:60,bottom:60,horizontalPadding:12),nil,"short safe area keeps ordinary scroll layout")
            assertEqual(TrainJourneyPolicy.snowCabinSideBands(width:956,height:440,leading:.nan,trailing:62,top:0,bottom:21,horizontalPadding:12),nil,"invalid safe area rejected")
        }
        do {
            let now=Date(timeIntervalSinceReferenceDate:1000)
            var focus=FocusSession()
            focus.changeMode(.countdown,at:now)
            focus.configure(focus:25,rest:5,countdown:25,at:now)
            focus.start(at:now)
            let original=focus
            let reference=now.addingTimeInterval(1)
            func eligible(_ current:FocusSession,selected:Bool=true,train:Bool=true,quiet:Bool=false,still:Bool=false,
                          scene:String="ocean",local:Bool=false,online:Bool=false,accessibility:Bool=false,
                          width:Double=440,height:Double=956,at:Date?=nil)->Bool {
                FocusWindowGlancePolicy.coastalEligible(session:current,at:at ?? reference,selected:selected,train:train,quiet:quiet,
                    still:still,sceneKey:scene,localVideo:local,onlineVideo:online,accessibility:accessibility,width:width,height:height)
            }
            assertEqual(eligible(focus),true,"actual selected coastal portrait may use original compact clock")
            assertEqual(eligible(focus,selected:false),false,"unframed ocean retains original readout")
            assertEqual(eligible(focus,train:false),false,"train preference clears coastal compact")
            assertEqual(eligible(focus,quiet:true),false,"quiet supersedes coastal compact")
            assertEqual(eligible(focus,still:true),false,"still supersedes temporary coastal compact")
            assertEqual(eligible(focus,scene:"rain"),false,"rain has its independent original compact policy")
            assertEqual(eligible(focus,local:true),false,"local movie never enters coastal compact")
            assertEqual(eligible(focus,online:true),false,"online movie never enters coastal compact")
            assertEqual(eligible(focus,accessibility:true),false,"large AX keeps original flexible controls")
            assertEqual(eligible(focus,width:956,height:440),false,"wide window returns original layout")
            assertEqual(eligible(focus,width:280,height:450),false,"too narrow portrait keeps original layout")
            assertEqual(eligible(focus,width:300,height:500),false,"lower scene and existing music controls need a safe reserve")
            assertEqual(eligible(focus,width:.nan),false,"invalid geometry fails closed")
            assertEqual(eligible(focus,at:now.addingTimeInterval(1500)),false,"actual natural expiry removes compact eligibility")
            assertEqual(focus,original,"read-only eligibility changes no timer or records")
            focus.pause(at:now.addingTimeInterval(3))
            assertEqual(eligible(focus),false,"paused coastal readout restores ordinary resume")
        }
        assertEqual(TrainJourneyPolicy.framesOfflineRain(enabled:true,quiet:false,sceneKey:"rain",localVideo:false,onlineVideo:false),true,"default offline rain train cabin")
        assertEqual(TrainJourneyPolicy.framesOfflineRain(enabled:false,quiet:false,sceneKey:"rain",localVideo:false,onlineVideo:false),false,"user can return to original scene")
        assertEqual(SnowBedroomPolicy.enabled(sceneKey:"snow",sleep:true,selected:false,quiet:false),false,"original snow by default")
        assertEqual(SnowBedroomPolicy.enabled(sceneKey:"snow",sleep:true,selected:true,quiet:false),true,"explicit bedroom only around original snow")
        assertEqual(SnowBedroomPolicy.enabled(sceneKey:"snow",sleep:false,selected:true,quiet:false),false,"focus remains untouched")
        assertEqual(SnowBedroomPolicy.enabled(sceneKey:"rain",sleep:true,selected:true,quiet:false),false,"another chosen scene retains its original presentation")
        assertEqual(SnowBedroomPolicy.enabled(sceneKey:"snow",sleep:true,selected:true,quiet:true),false,"quiet removes both room and exterior")
        assertEqual(SnowHalfCurtainPolicy.sideFraction,0.18,"half curtain preserves central 64 percent of opening")
        assertEqual(SnowHalfCurtainPolicy.eligible(sceneKey:"snow",bedroom:true,quiet:false,normal:true,owner:true),true,"explicit bedroom can half close")
        assertEqual(SnowHalfCurtainPolicy.eligible(sceneKey:"snow",bedroom:false,quiet:false,normal:true,owner:true),false,"ordinary snow stays full")
        assertEqual(SnowHalfCurtainPolicy.eligible(sceneKey:"rain",bedroom:true,quiet:false,normal:true,owner:true),false,"other scenes never draw bedroom curtain")
        assertEqual(SnowHalfCurtainPolicy.eligible(sceneKey:"snow",bedroom:true,quiet:true,normal:true,owner:true),false,"quiet takes priority")
        assertEqual(SnowHalfCurtainPolicy.eligible(sceneKey:"snow",bedroom:true,quiet:false,normal:false,owner:true),false,"blackout, closed eyes or large accessibility clears temporary curtain")
        assertEqual(SnowHalfCurtainPolicy.eligible(sceneKey:"snow",bedroom:true,quiet:false,normal:true,owner:false),false,"lost native owner")
        assertEqual(SnowBedroomPolicy.aperture(width:0,height:960),nil,"invalid bedroom geometry")
        assertEqual(SnowBedroomPolicy.composition(width:440,height:850,accessibility:false,enabled:true),.windowAbove,"tall portrait uses independent lower readout")
        assertEqual(SnowBedroomPolicy.detailsClockDiameter,160,"expanded clock retains status and cutoff threshold")
        assertEqual(SnowBedroomPolicy.detailsMinimumScrollHeight,96,"expanded choices retain useful actual scroll viewport")
        assertEqual(SnowBedroomPolicy.canKeepDetailsBelowWindow(width:404,lower:410,diameter:160),true,"normal lower bedroom room can offer measured details")
        assertEqual(SnowBedroomPolicy.canKeepDetailsBelowWindow(width:404,lower:379,diameter:160),false,"short room does not compress fixed controls or scroll")
        assertEqual(SnowBedroomPolicy.canKeepDetailsBelowWindow(width:319,lower:410,diameter:160),false,"narrow bedroom preserves ordinary layout")
        assertEqual(SnowBedroomPolicy.canKeepDetailsBelowWindow(width:404,lower:410,diameter:159),false,"do not shrink the expanded clock below its status and cutoff threshold")
        assertEqual(SnowBedroomPolicy.canKeepDetailsBelowWindow(width:404,lower:410,diameter:208),false,"collapsed diameter is not the expanded details composition")
        assertEqual(SnowBedroomPolicy.canKeepDetailsBelowWindow(width:404,lower:.nan,diameter:160),false,"invalid measured lower region rejected")
        assertEqual(SnowBedroomPolicy.composition(width:900,height:380,accessibility:false,enabled:true),.windowBeside,"short landscape reserves independent side readout")
        assertEqual(SnowBedroomPolicy.composition(width:900,height:380,accessibility:true,enabled:true),.original,"accessibility uses original flexible layout")
        assertEqual(SnowBedroomPolicy.composition(width:440,height:850,accessibility:false,enabled:false),.original,"ordinary sleep untouched")
        assertEqual(SnowBedroomPolicy.composition(width:820,height:1080,accessibility:false,enabled:true),.original,"wide iPad keeps original geometry")
        let highWindow=SnowBedroomPolicy.aperture(width:440,height:956,composition:.windowAbove)!
        assertEqual(abs(highWindow.width/highWindow.height-1.28)<0.0001,true,"portrait retains a substantial native landscape picture")
        assertEqual((highWindow.y+highWindow.height)/956<0.46,true,"portrait sill safely above the lower surface")
        let sideWindow=SnowBedroomPolicy.aperture(width:956,height:440,composition:.windowBeside)!
        assertEqual(abs(sideWindow.width/sideWindow.height-1.62)<0.0001,true,"short landscape retains original source proportions")
        assertEqual((sideWindow.x+sideWindow.width)/956<0.49,true,"short landscape opening stays left of real controls")
        for (w,h) in [(440.0,956.0),(956.0,440.0),(1024.0,1366.0),(260.0,780.0)] {
            guard let opening=SnowBedroomPolicy.aperture(width:w,height:h) else {fatalError("missing snow window")}
            assertEqual(abs(opening.width/opening.height-1.62)<0.0001,true,"bedroom preserves wide source proportions across orientation")
            assertEqual(opening.x>0 && opening.y>0 && opening.x+opening.width<w && opening.y+opening.height<h,true,"bedroom aperture remains fully inside viewport")
        }
        assertEqual(TrainJourneyPolicy.framesOfflineRain(enabled:true,quiet:true,sceneKey:"rain",localVideo:false,onlineVideo:false),false,"quiet removes cabin and exterior")
        assertEqual(TrainJourneyPolicy.framesOfflineRain(enabled:true,quiet:false,sceneKey:"rain",localVideo:true,onlineVideo:false),false,"imported source stays original")
        assertEqual(TrainJourneyPolicy.framesOfflineRain(enabled:true,quiet:false,sceneKey:"rain",localVideo:false,onlineVideo:true),false,"official online player stays original")
        assertEqual(TrainJourneyPolicy.framesOfflineRain(enabled:true,quiet:false,sceneKey:"fireplace",localVideo:false,onlineVideo:false),false,"interior scene is not misrepresented as train exterior")
        assertEqual(TrainJourneyPolicy.aperture(width:.nan,height:844),nil,"invalid viewport no camera geometry")
        for (w,h) in [(440.0,956.0),(768,1024),(390,844),(330,920),(600,800),(956,440),(1024,768),(1300,600)] {
            guard let aperture=TrainJourneyPolicy.aperture(width:w,height:h) else {fatalError("valid aperture missing")}
            assertEqual(aperture.x>=0 && aperture.y>=0 && aperture.x+aperture.width<=w && aperture.y+aperture.height<=h,true,"window remains within real viewport")
            assertEqual(aperture.portrait,w<=h,"real window orientation")
            let native=aperture.portrait ? 9.0/16.0:RainViewportMediaPolicy.landscapeSourceAspect
            assertEqual(RainViewportMediaPolicy.fillsWithoutHeavyCrop(width:aperture.width,height:aperture.height,sourceAspect:native),true,"window preserves known native source ratio")
        }
        let opticalRainOuter=TrainJourneyPolicy.aperture(width:440,height:956)!
        let opticalRainSource=1908.0/3392.0
        let opticalRainInner=RainViewportMediaPolicy.completePortraitPhoto(width:opticalRainOuter.width,
            height:opticalRainOuter.height,sourceAspect:opticalRainSource)!
        assertEqual(abs(opticalRainInner.width/opticalRainInner.height-opticalRainSource)<0.0001,true,"complete original rain portrait without stretching")
        assertEqual(opticalRainInner.height,opticalRainOuter.height,"old frame and clock vertical separation stays exact")
        assertEqual(opticalRainInner.width<opticalRainOuter.width && opticalRainInner.width>=opticalRainOuter.width*0.90,true,"only narrow inner gasket")
        assertEqual(RainViewportMediaPolicy.completePortraitPhoto(width:956,height:440,sourceAspect:opticalRainSource),nil,"no landscape change")
        assertEqual(RainViewportMediaPolicy.completePortraitPhoto(width:378,height:620,sourceAspect:16.0/9.0),nil,"wrong source must not pretend full portrait")
        assertEqual(RainViewportMediaPolicy.completePortraitPhoto(width:500,height:620,sourceAspect:opticalRainSource),nil,"unsafe wide bars fallback")
        assertEqual(RainViewportMediaPolicy.completePortraitPhoto(width:.nan,height:620,sourceAspect:opticalRainSource),nil,"invalid viewport")
        var session=FocusSession()
        let route=FocusRoutePlan(goal:"目标",studyMinutes:[25,20,15],stopMinutes:5)!
        _=session.startRoute(route,at:base)
        let running=FocusJourney(session:session,intention:nil,taskTitle:nil,at:base.addingTimeInterval(600))
        assertEqual(TrainJourneyPolicy.verticalRail(enabled:true,quiet:false,journeyStyle:true,hasProgress:running.progress != nil,largeAccessibility:false),true,"running multistation vertical route")
        let first=running.routePresentation.legs.first!
        assertEqual(first.start,0,"real departure")
        assertEqual(first.end,25.0/70.0,"actual planned proportion")
        assertEqual(running.routePresentation.legs[1].kind,.stop,"real stopover segment")
        assertEqual(running.routePresentation.legs.last?.end,1,"actual terminal marker")
        session.pause(at:base.addingTimeInterval(600))
        let paused=FocusJourney(session:session,intention:nil,taskTitle:nil,at:base.addingTimeInterval(1000))
        assertEqual(paused.progress,running.progress,"vertical rail pause does not move")
        assertEqual(TrainJourneyPolicy.verticalRail(enabled:true,quiet:true,journeyStyle:true,hasProgress:true,largeAccessibility:false),false,"quiet remains existing plain route")
        assertEqual(TrainJourneyPolicy.verticalRail(enabled:true,quiet:false,journeyStyle:true,hasProgress:true,largeAccessibility:true),false,"large type uses accessible existing route")
        session.changeMode(.stopwatch,at:base.addingTimeInterval(1000))
        session.start(at:base.addingTimeInterval(1000))
        let free=FocusJourney(session:session,intention:nil,taskTitle:nil,at:base.addingTimeInterval(1020))
        assertEqual(free.progress,nil,"stopwatch never fabricates station progress")
        assertEqual(TrainJourneyPolicy.verticalRail(enabled:true,quiet:false,journeyStyle:true,hasProgress:free.progress != nil,largeAccessibility:false),false,"no false vertical destination for stopwatch")
    }

    static func checkContinuationCue(at base:Date) throws {
        let secret="private-local-cue"
        var session=FocusSession()
        let idle=session
        assertEqual(session.updateContinuationCue(secret,ifUnchanged:idle),false,"idle note not created")
        session.changeMode(.countdown,at:base)
        session.configure(focus:25,rest:5,countdown:1,at:base)
        session.start(at:base)
        let running=session
        assertEqual(session.updateContinuationCue(secret,ifUnchanged:running),false,"running cannot acquire a cue")
        session.pause(at:base.addingTimeInterval(12))
        let paused=session
        assertEqual(session.canEditContinuationCue,true,"actual study pause permits optional cue")
        assertEqual(session.updateContinuationCue("  "+secret+"\n下一题  ",ifUnchanged:paused),true,"explicit paused cue")
        assertEqual(session.continuationCue,secret+" 下一题","clean short one-line cue")
        assertEqual(session.hasSameTimerState(as:paused),true,"cue is the only state difference")
        assertEqual(session.history,paused.history,"no fabricated focus record")
        assertEqual(session.updateContinuationCue("迟到的旧输入",ifUnchanged:paused),false,"older editor cannot replace a new cue")
        let local=try JSONDecoder().decode(FocusSession.self,from:JSONEncoder().encode(session))
        assertEqual(local,session,"local same-session persistence retains paused cue")
        let legacy=try JSONDecoder().decode(FocusSession.self,from:JSONEncoder().encode(paused))
        assertEqual(legacy.continuationCue,nil,"legacy optional field decodes absent")
        assertEqual(FocusActivitySnapshot(session:session,arrival:nil,now:base.addingTimeInterval(12)),
                    FocusActivitySnapshot(session:paused,arrival:nil,now:base.addingTimeInterval(12)),"private cue never changes system activity projection")
        var backup=StudyBackup(session:session,tasks:[],dailyGoalMinutes:120,at:base.addingTimeInterval(12))
        assertEqual(backup.session.continuationCue,nil,"backup snapshot intentionally excludes temporary cue")
        backup.session=session // even if caller injects a private local snapshot
        let exported=try backup.encoded()
        assertEqual(String(decoding:exported,as:UTF8.self).contains("continuationCue"),false,"encoded backup never contains cue key")
        assertEqual(String(decoding:exported,as:UTF8.self).contains(secret),false,"encoded backup never contains private cue")
        let injected=try JSONEncoder().encode(backup)
        let restored=try StudyBackup.decode(injected)
        assertEqual(restored.session.continuationCue,nil,"import discards injected temporary cue")
        assertEqual(String(decoding:backup.studyCSV(now:base),as:UTF8.self).contains(secret),false,"CSV excludes private cue")

        let withCue=session
        assertEqual(session.updateContinuationCue(nil,ifUnchanged:withCue),true,"explicit delete")
        assertEqual(session.continuationCue,nil,"cleared cue")
        let clean=session
        assertEqual(session.updateContinuationCue(String(repeating:"字",count:99),ifUnchanged:clean),true,"bounded local input")
        assertEqual(session.continuationCue?.count,FocusSession.continuationCueLimit,"Unicode grapheme bound")
        let beforeResume=session
        session.start(at:base.addingTimeInterval(20))
        assertEqual(session.continuationCue,nil,"explicit continuation consumes cue")
        assertEqual(session.deadline,base.addingTimeInterval(68),"same remaining time after cue and pause")
        assertEqual(session.updateContinuationCue(secret,ifUnchanged:beforeResume),false,"stale editor cannot attach to running replacement")
        _=session.reconcile(at:base.addingTimeInterval(68))
        assertEqual(session.canEditContinuationCue,false,"natural terminal receipt has no pause bookmark")
        assertEqual(session.history?.reduce(0){$0+$1.end.timeIntervalSince($1.start)},60,"only actual study counted")

        var route=FocusSession()
        let plan=FocusRoutePlan(goal:"数学",studyMinutes:[1,2],stopMinutes:1)!
        _=route.startRoute(plan,at:base)
        _=route.reconcile(at:base.addingTimeInterval(60))
        let waiting=route
        assertEqual(route.canEditContinuationCue,true,"genuine intermediate waiting permits next-action cue")
        assertEqual(route.updateContinuationCue("停靠前整理书页",ifUnchanged:waiting),true,"waiting cue")
        assertEqual(route.hasSameTimerState(as:waiting),true,"route and history untouched")
        route.start(at:base.addingTimeInterval(61))
        assertEqual(route.continuationCue,nil,"actual next stop consumes this one cue")
        assertEqual(route.isStudyPhase,false,"stop remains rest")
        route.pause(at:base.addingTimeInterval(70))
        assertEqual(route.canEditContinuationCue,false,"paused rest is not a study pause")
        route.start(at:base.addingTimeInterval(71))
        _=route.reconcile(at:base.addingTimeInterval(122))
        let afterRest=route
        assertEqual(route.updateContinuationCue(secret,ifUnchanged:afterRest),true,"actual next study waiting cue")
        route.reset(at:base.addingTimeInterval(123))
        assertEqual(route.continuationCue,nil,"manual route end clears cue")

        var free=FocusSession()
        free.changeMode(.stopwatch,at:base)
        free.start(at:base);free.pause(at:base.addingTimeInterval(5))
        let freePause=free
        assertEqual(free.updateContinuationCue(secret,ifUnchanged:freePause),true,"stopwatch actual pause valid")
        free.selectTask(UUID(),at:base.addingTimeInterval(6))
        assertEqual(free.continuationCue,nil,"new task context clears old cue")
        assertEqual(free.elapsed,5,"task change does not reset paused work")
    }

    static func checkActualEndpoints(at base:Date) {
        var focus=FocusSession()
        focus.changeMode(.countdown,at:base)
        focus.configure(focus:25,rest:5,countdown:1,at:base)
        assertEqual(JourneyEndpoint.focus(focus),nil,"unstarted focus has no fake arrival time")
        focus.start(at:base)
        assertEqual(JourneyEndpoint.focus(focus),JourneyEndpoint(kind:.focus,date:base.addingTimeInterval(60)),"single actual deadline")
        focus.pause(at:base.addingTimeInterval(10))
        assertEqual(JourneyEndpoint.focus(focus),nil,"paused deadline removed")
        focus.start(at:base.addingTimeInterval(30))
        assertEqual(JourneyEndpoint.focus(focus)?.date,base.addingTimeInterval(80),"resume shifts to actual remaining interval")
        let before=focus
        let near=FocusJourney(session:focus,intention:nil,taskTitle:nil,at:base.addingTimeInterval(80))
        assertEqual(near.endpoint?.date,focus.deadline,"unreconciled zero still labels cutoff")
        assertEqual(near.stage,.traveling,"no fake arrival")
        assertEqual(focus,before,"readout does not mutate session")
        _=focus.reconcile(at:base.addingTimeInterval(80))
        assertEqual(JourneyEndpoint.focus(focus),nil,"completed endpoint no stale running label")
        focus.changeMode(.stopwatch,at:base.addingTimeInterval(90))
        focus.start(at:base.addingTimeInterval(90))
        assertEqual(JourneyEndpoint.focus(focus),nil,"stopwatch has no fabricated end time")

        var route=FocusSession()
        let plan=FocusRoutePlan(goal:"物理",studyMinutes:[1,2],stopMinutes:1)!
        assertEqual(route.startRoute(plan,at:base),true,"actual first route station")
        assertEqual(JourneyEndpoint.focus(route)?.kind,.station,"only current station, not entire route ETA")
        assertEqual(JourneyEndpoint.focus(route)?.date,base.addingTimeInterval(60),"first actual deadline")
        _=route.reconcile(at:base.addingTimeInterval(60))
        assertEqual(JourneyEndpoint.focus(route),nil,"waiting station no future estimated time")
        route.start(at:base.addingTimeInterval(70))
        assertEqual(JourneyEndpoint.focus(route),JourneyEndpoint(kind:.stopover,date:base.addingTimeInterval(130)),"actual stopover cutoff")
        _=route.reconcile(at:base.addingTimeInterval(130))
        assertEqual(JourneyEndpoint.focus(route),nil,"waiting after stop is not a clock")
        route.start(at:base.addingTimeInterval(150))
        assertEqual(JourneyEndpoint.focus(route),JourneyEndpoint(kind:.terminal,date:base.addingTimeInterval(270)),"only final running leg has actual terminal deadline")

        var sleep=SleepTimerState()
        assertEqual(JourneyEndpoint.sleep(sleep),nil,"unstarted sleep has no fabricated endpoint")
        sleep.start(minutes:15,at:base)
        assertEqual(JourneyEndpoint.sleep(sleep),JourneyEndpoint(kind:.sleep,date:base.addingTimeInterval(900)),"independent actual sleep cutoff")
        let original=sleep
        _=JourneyEndpoint.sleep(sleep)
        assertEqual(sleep,original,"sleep projection is read only")
        sleep.cancel()
        assertEqual(JourneyEndpoint.sleep(sleep),nil,"stopped sleep does not show stale time")
        let positiveMaster=AmbientMasterLevel(0.36),zeroMaster=AmbientMasterLevel(0)
        let playingOutput=AmbientOutputPresentation.playing(.builtInSpeaker)
        assertEqual(SleepNightJourneyStage.fading.readoutStatus(quiet:true,output:playingOutput,master:positiveMaster,remaining:10),"静听 · 环境音渐弱","both true states remain visible")
        assertEqual(SleepNightJourneyStage.fading.readoutStatus(quiet:true,output:.awaitingSystem,master:positiveMaster,remaining:10),"静听 · 等待系统恢复建议","interrupted audio not described as playing")
        assertEqual(SleepNightJourneyStage.finished.readoutStatus(quiet:true,output:.awaitingSystem,master:positiveMaster,remaining:0),"夜旅已结束","completion supersedes interrupted state")
        assertEqual(SleepNightJourneyStage.fading.readoutStatus(quiet:false,output:playingOutput,master:zeroMaster,remaining:10),"播放中 · 音量设为0%","zero master is not an audible fade or a stop")
        assertEqual(SleepNightJourneyStage.fading.readoutStatus(quiet:true,output:.silent,master:positiveMaster,remaining:10),"静听 · 环境音未播放","active cutoff with no output is not a playing fade")
        assertEqual(SleepNightJourneyStage.fading.readoutStatus(quiet:false,output:playingOutput,master:positiveMaster,remaining:0),"到点 · 等待状态同步","due unsynchronized cutoff never described as still fading or completed")
        assertEqual(SleepNightJourneyStage.ready.readoutStatus(quiet:false,output:playingOutput,master:zeroMaster,remaining:30),"播放中 · 音量0% · 无定时","zero volume untimed playback remains an actual request")
        assertEqual(SleepOrdinaryReadout.resolve(active:false,completed:false,allowsStatus:true,playing:true,awaitingResume:false),.untimed,"an actual undated playing request does not display a countdown")
        assertEqual(SleepOrdinaryReadout.resolve(active:false,completed:false,allowsStatus:true,playing:false,awaitingResume:true),.awaiting,"undated held sound does not imply playback or countdown")
        assertEqual(SleepOrdinaryReadout.resolve(active:false,completed:false,allowsStatus:true,playing:false,awaitingResume:false),.numeric,"silent preparation retains its actual chosen minutes")
        assertEqual(SleepOrdinaryReadout.resolve(active:true,completed:false,allowsStatus:true,playing:true,awaitingResume:false),.numeric,"active real cutoff retains numeric stage")
        assertEqual(SleepOrdinaryReadout.resolve(active:true,completed:false,allowsStatus:true,playing:false,awaitingResume:true),.numeric,"held active cutoff retains truthful timer")
        assertEqual(SleepOrdinaryReadout.resolve(active:false,completed:true,allowsStatus:true,playing:false,awaitingResume:true),.numeric,"real completion keeps original zero face")
        assertEqual(SleepOrdinaryReadout.resolve(active:false,completed:false,allowsStatus:false,playing:true,awaitingResume:false),.numeric,"explicit one-off short rest draft retains its numeric preparation")
        assertEqual(SleepNightJourneyStage.ready.readoutStatus(quiet:false,output:.silent,master:zeroMaster,remaining:30),"尚未开始定时","silent zero configuration does not start a request")
        assertEqual(SleepNightJourneyStage.ready.readoutStatus(quiet:false,output:.awaitingSystem,master:zeroMaster,remaining:30),"等待系统建议 · 音量0% · 无定时","pending zero remains pending without claiming playback")
        assertEqual(SleepNightJourneyStage.resolve(active:true,completed:false,remaining:0,quiet:false,dimming:false,fadeSeconds:30),.listening,"due state not a continuing fade")
        assertEqual(AmbientMasterLevel(0.005).percentageLabel,"<1%","small positive volume is not rounded down to zero")
        assertEqual(AmbientMasterLevel(0.005).isZero,false,"positive gain setting not represented as muted")
        assertEqual(AmbientMasterLevel(.nan).percentageLabel,"未知","invalid master never fabricates a number")
        assertEqual(AmbientMasterLevel(.nan).isZero,false,"unknown not presented as deliberately muted")
        assertEqual(AmbientMasterLevel(1).percentageLabel,"100%","maximum configured value")
        assertEqual(AmbientOutputReadout(status:playingOutput,master:zeroMaster).title,
                    "静屿环境音 · 播放中 · 设备扬声器 · 音量设为0%","actual player status and zero setting are both retained")
        assertEqual(AmbientOutputReadout(status:.awaitingSystem,master:zeroMaster).title,
                    "静屿环境音 · 已暂停，等待系统恢复建议 · 音量设为0%","actual pending request with zero setting differs from playing")
        assertEqual(AmbientOutputReadout(status:.silent,master:zeroMaster).title,
                    "静屿环境音 · 未播放 · 音量设为0%","zero setting alone does not suggest sound is playing")
        let zeroSafety=AmbientSafetyStopNotice(cause:.systemResumeNotPermitted,cancelledSleepSchedule:true)
        assertEqual(AmbientOutputReadout(status:.safetyStopped(zeroSafety),master:zeroMaster).title,zeroSafety.title,"actual safety reason remains intact instead of a zero-volume explanation")
        let fadingZero=AmbientMixGains.make(master:0,blend:0.35,sleepGain:0.4,hasDistinctSecondary:true)
        assertEqual(fadingZero.primary,0,"zero actual configured gain still applies throughout original fade")
        assertEqual(fadingZero.secondary,0,"zero setting applies to both real layers")
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone=TimeZone(secondsFromGMT:0)!
        let midnight=Date(timeIntervalSince1970:86400)
        assertEqual(JourneyEndpoint.hasDifferentDay(midnight,relativeTo:midnight.addingTimeInterval(-1),calendar:calendar),true,"midnight includes date")
        assertEqual(JourneyEndpoint.hasDifferentDay(midnight.addingTimeInterval(600),relativeTo:midnight,calendar:calendar),false,"same-day time remains compact")
    }

    static func checkSleepTimeline(at base:Date) {
        let empty=SleepTimerState()
        let draft=SleepTimelineProjection(timer:empty,completedAt:nil,draftMinutes:30,
            autoDim:true,dimLead:10,quietLead:5,fadeSeconds:30,manualQuiet:false,restored:false)
        assertEqual(draft.context,.preview,"draft is not an active sleep session")
        assertEqual(draft.heading,"夜旅安排 · 设置预览","relative preview is not a real deadline")
        assertEqual(draft.boundaries.map{draft.boundaryTitle($0)},["开始","渐暗","自动静听","环境音渐弱","环境音停止"],"draft rows remain relative schedule")
        assertEqual(draft.boundaries.map(\.offset),[0,1200,1500,1770,1800],"draft actual relative settings")
        assertEqual(draft.boundaries.allSatisfy{$0.date==nil},true,"no invented draft time")
        var live=SleepTimerState()
        live.start(minutes:30,at:base)
        let original=live
        let projection=SleepTimelineProjection(timer:live,completedAt:nil,draftMinutes:1,
            autoDim:true,dimLead:10,quietLead:5,fadeSeconds:30,manualQuiet:false,restored:false)
        assertEqual(projection.context,.active,"existing real deadline is active")
        assertEqual(projection.start,base,"actual timer duration, not current draft")
        assertEqual(projection.deadline,live.deadline,"single actual cutoff")
        assertEqual(projection.boundaries.map(\.date),[0,1200,1500,1770,1800].map{Optional(base.addingTimeInterval(Double($0)))},"actual boundary dates")
        assertEqual(projection.boundaries.first?.fraction,0,"start fraction")
        assertEqual(projection.boundaries.last?.fraction,1,"stop fraction")
        assertEqual(projection.heading,"本次夜旅 · 当前安排","active dates are the current arrangement, not a history")
        assertEqual(projection.scheduleExplanation.contains("不是已发生的记录"),true,"spoken schedule never claims completed visual/audio transitions")
        assertEqual(projection.boundaries.map{projection.boundaryTitle($0)},["定时开始","渐暗","自动静听","环境音渐弱","停声截止"],"real schedule start and absolute stop cutoff are distinct from playback events")
        let changedPlan=SleepTimelineProjection(timer:live,completedAt:nil,draftMinutes:5,
            autoDim:true,dimLead:20,quietLead:15,fadeSeconds:60,manualQuiet:false,restored:false)
        assertEqual(changedPlan.deadline,projection.deadline,"editing the arrangement cannot replace the real cutoff")
        assertEqual(changedPlan.start,projection.start,"editing settings does not change when the timer began")
        assertEqual(changedPlan.boundaries.map(\.date),[0,600,900,1740,1800].map{Optional(base.addingTimeInterval(Double($0)))},
                    "current settings can move earlier computed boundaries, which are not an event history")
        assertEqual(changedPlan.heading,projection.heading,"changed settings still labelled current arrangement")
        assertEqual(changedPlan.boundaries.map{changedPlan.boundaryTitle($0)},projection.boundaries.map{projection.boundaryTitle($0)},
                    "moving the plan cannot invent a new recorded event")
        assertEqual(live,original,"timeline is a pure projection")
        let restored=SleepTimelineProjection(timer:live,completedAt:nil,draftMinutes:30,
            autoDim:true,dimLead:10,quietLead:5,fadeSeconds:0,manualQuiet:true,restored:true)
        assertEqual(restored.boundaries.flatMap(\.events),[.start,.dim,.stop],"restored quiet omitted, instant stop no phantom fade")
        assertEqual(restored.restored,true,"current restoration preserved")
        assertEqual(restored.dimMayBeHidden,true,"manual quiet may hide scheduled dim")
        let overlap=SleepTimelineProjection(timer:empty,completedAt:nil,draftMinutes:1,
            autoDim:true,dimLead:10,quietLead:15,fadeSeconds:120,manualQuiet:false,restored:false)
        assertEqual(overlap.boundaries.map(\.offset),[0,60],"short session clamps lead to actual beginning")
        assertEqual(overlap.boundaries.first?.events,[.start,.dim,.quiet,.fade],"simultaneous boundaries grouped")
        var shortLive=SleepTimerState()
        shortLive.start(minutes:1,at:base)
        let groupedActive=SleepTimelineProjection(timer:shortLive,completedAt:nil,draftMinutes:30,
            autoDim:true,dimLead:10,quietLead:15,fadeSeconds:120,manualQuiet:false,restored:false)
        let groupedTitles=groupedActive.boundaries.map{groupedActive.boundaryTitle($0)}
        assertEqual(groupedTitles,["定时开始 · 渐暗 · 自动静听 · 环境音渐弱","停声截止"],"grouped schedule labels do not imply the audio started at the timer origin")
        assertEqual(groupedActive.boundaries.last?.date,shortLive.deadline,"grouped schedule preserves original hard cutoff")
        assertEqual(overlap.dimMayBeHidden,true,"auto quiet at or before dim hides it")
        let disabled=SleepTimelineProjection(timer:empty,completedAt:base,draftMinutes:15,
            autoDim:false,dimLead:10,quietLead:0,fadeSeconds:0,manualQuiet:false,restored:true)
        assertEqual(disabled.context,.nextPreview,"completed timer next preview, not fabricated history")
        assertEqual(disabled.heading,"上次已结束 · 下次设置预览","finished state labels a fresh preview")
        assertEqual(disabled.boundaries.map{disabled.boundaryTitle($0)},["开始","环境音停止"],"completed timer does not pretend the next preview already happened")
        assertEqual(disabled.deadline,nil,"next preview cannot inherit previous real cutoff")
        assertEqual(disabled.boundaries.flatMap(\.events),[.start,.stop],"disabled features create no markers")
        assertEqual(disabled.restored,false,"past restore cannot affect next session")
        let invalid=SleepTimelineProjection(timer:empty,completedAt:nil,draftMinutes:0,
            autoDim:true,dimLead:999,quietLead:99,fadeSeconds:99,manualQuiet:false,restored:false)
        assertEqual(invalid.boundaries.map(\.offset),[0,30,60],"same normalized preferences")
    }

    static func assertEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String) {
        guard actual == expected else { fatalError("\(message): got \(actual), expected \(expected)") }
    }
    /// Callback-controlled transport: notification work is asynchronous, so
    /// tests explicitly interleave generation changes and late add completions.
    final class ControlledNotificationTransport: @unchecked Sendable {
        private let lock = NSLock()
        private var log: [String] = []
        private var callbacks: [String: @Sendable (String?) -> Void] = [:]
        private var instant: Date
        init(now: Date) { instant = now }
        func now() -> Date { lock.lock(); defer { lock.unlock() }; return instant }
        func advance(to date: Date) { lock.lock(); instant = date; lock.unlock() }
        func remove() { lock.lock(); log.append("remove"); lock.unlock() }
        func add(_ title: String, _ seconds: TimeInterval, _ callback: @escaping @Sendable (String?) -> Void) {
            lock.lock(); defer { lock.unlock() }
            log.append("add:\(title):\(Int(seconds))")
            callbacks[title] = callback
        }
        func finish(_ title: String, error: String? = nil) {
            lock.lock()
            let callback = callbacks.removeValue(forKey: title)
            lock.unlock()
            guard let callback else { fatalError("missing fake notification callback: \(title)") }
            callback(error)
        }
        func record(_ title: String, _ result: TimerNotificationResult) {
            lock.lock(); defer { lock.unlock() }
            switch result {
            case .scheduled: log.append("scheduled:\(title)")
            case .expired: log.append("expired:\(title)")
            case .failed(let message): log.append("failed:\(title):\(message)")
            }
        }
        func events() -> [String] { lock.lock(); defer { lock.unlock() }; return log }
    }

    static func flush(_ worker: TimerNotificationWorker) {
        let drained = DispatchSemaphore(value: 0)
        worker.perform { drained.signal() }
        assertEqual(drained.wait(timeout: .now() + 3), .success, "notification test queue drained")
    }

    static func checkNotificationRaces(at base: Date) {
        let transport = ControlledNotificationTransport(now: base)
        let worker = TimerNotificationWorker(now: { transport.now() },
            remove: { transport.remove() }, add: { transport.add($0, $1, $2) })
        func schedule(_ generation: Int, _ title: String, _ offset: TimeInterval) {
            worker.schedule(.init(generation: generation, deadline: base.addingTimeInterval(offset), title: title)) {
                transport.record(title, $0)
            }
        }
        // First process reconciliation clears a possible legacy request even
        // with no local tracked deadline. Known-empty repeated cancels skip IPC.
        worker.cancel(generation: 1); flush(worker)
        worker.cancel(generation: 2); flush(worker)
        assertEqual(transport.events(), ["remove"], "idle repeated cancel coalesced")

        schedule(3, "old", 20); flush(worker)
        worker.cancel(generation: 4); flush(worker)
        schedule(5, "expires", 30); flush(worker)
        assertEqual(transport.events(), ["remove", "add:old:20", "remove"],
                    "cancel promptly; newer add waits for actual older callback")
        transport.advance(to: base.addingTimeInterval(40))
        transport.finish("old"); flush(worker)
        assertEqual(transport.events(), ["remove", "add:old:20", "remove", "remove", "expired:expires"],
                    "late old successful add cleared; no expired replacement or stale success")

        schedule(6, "old-fails", 70); flush(worker)
        schedule(7, "new", 90); flush(worker)
        transport.advance(to: base.addingTimeInterval(50))
        transport.finish("old-fails", error: "late"); flush(worker)
        assertEqual(Array(transport.events().suffix(4)),
                    ["add:old-fails:30", "remove", "remove", "add:new:40"],
                    "old failure does not escape; newest request uses actual remaining time")
        transport.finish("new"); flush(worker)
        assertEqual(transport.events().last, "scheduled:new", "current success only")
        worker.cancel(generation: 6); flush(worker)
        assertEqual(transport.events().last, "scheduled:new", "older generation cannot cancel newest")
        worker.cancel(generation: 8); flush(worker)
        worker.cancel(generation: 9); flush(worker)
        assertEqual(Array(transport.events().suffix(2)), ["scheduled:new", "remove"], "remove latest once")

        schedule(10, "current-fails", 100); flush(worker)
        transport.finish("current-fails", error: "denied"); flush(worker)
        assertEqual(transport.events().last, "failed:current-fails:denied", "current failure remains visible")
        worker.cancel(generation: 11); flush(worker)
        assertEqual(transport.events().last, "remove", "failure still permits conservative cleanup")
    }

    static func checkCompleteRouteReceipt() throws {
        let base=Date(timeIntervalSinceReferenceDate:700000000)
        let plan=FocusRoutePlan(goal:"两站实际旅途",studyMinutes:[1,1],stopMinutes:1,stationNames:["基础","复盘"])!
        var journey=FocusSession()
        assertEqual(journey.startRoute(plan,at:base),true,"real first route departure")
        guard var proof=FocusRouteTraversalProof(session:journey,at:base) else {fatalError("missing live route proof")}
        // A real pause and resume split study records but never add paused time.
        journey.pause(at:base.addingTimeInterval(20))
        journey.start(at:base.addingTimeInterval(35))
        let first=journey,firstEnd=base.addingTimeInterval(75)
        assertEqual(journey.advanceIfDue(at:firstEnd,inForeground:false),true,"natural first arrival")
        let firstReceipt=FocusArrivalSnapshot(before:first,after:journey,at:firstEnd,intention:nil,taskTitle:nil)!
        assertEqual(proof.recordNatural(before:first,after:journey,arrival:firstReceipt),true,"actual record durations and natural receipt")
        var repeated=proof
        assertEqual(repeated.recordNatural(before:first,after:journey,arrival:firstReceipt),false,"duplicate leg rejected")
        assertEqual(proof.completed(session:journey,arrival:firstReceipt),nil,"intermediate not a full journey")
        let beforeStop=journey,stopStart=firstEnd.addingTimeInterval(8)
        journey.start(at:stopStart)
        assertEqual(proof.beginFollowing(before:beforeStop,after:journey,at:stopStart),true,"explicit actual stop")
        let stopEnd=stopStart.addingTimeInterval(4)
        let beforeEarly=journey
        let stopAction=FocusStopoverAdvanceIntent(session:journey,at:stopEnd)!
        assertEqual(journey.endStopoverEarly(ifUnchanged:stopAction,confirmed:true,at:stopEnd),true,"real shortened stop")
        assertEqual(proof.recordEarlyStop(before:beforeEarly,after:journey,at:stopEnd),true,"actual four seconds, not planned minute")
        assertEqual(FocusRouteTraversalProof(session:journey,at:stopEnd)==nil,true,"mid-route restart cannot invent earlier steps")
        let beforeFinal=journey,finalEnd=stopEnd.addingTimeInterval(60)
        assertEqual(journey.advanceIfDue(at:finalEnd,inForeground:false),true,"natural final arrival")
        let finalReceipt=FocusArrivalSnapshot(before:beforeFinal,after:journey,at:finalEnd,intention:nil,taskTitle:nil)!
        assertEqual(proof.recordNatural(before:beforeFinal,after:journey,arrival:finalReceipt),true,"actual final record")
        guard let completed=proof.completed(session:journey,arrival:finalReceipt) else {fatalError("missing actual complete receipt")}
        assertEqual(completed.legs.map{$0.kind},[.study,.shortenedStop,.study],"only actual consecutive phases")
        assertEqual(completed.studySeconds,120,"study history sum excluding true pause/stop/wait")
        assertEqual(completed.stopSeconds,4,"actual early stop not planned duration")
        assertEqual(completed.stations,2,"completed natural study stages")
        assertEqual(completed.arrival.durationSeconds,60,"old final receipt remains last study only")
        assertEqual(completed.matches(session:journey,arrival:finalReceipt),true,"same final receipt")
        assertEqual(completed.matches(session:journey,arrival:firstReceipt),false,"old nonterminal receipt rejected")
        assertEqual(journey.history?.count,3,"actual split learning records unchanged")
        do {
            let exactCompletedPlan=journey
            let plannedTicket=CompletedRoutePlanTicketIntent(session:journey,arrival:finalReceipt,receipt:completed,tickets:[])!
            assertEqual(plannedTicket.plan,plan,"actual current plan, not a history-derived itinerary")
            assertEqual(plannedTicket.plan.stopMinutes,1,"four real shortened seconds do not change the next planned minute")
            let savedPlans=plannedTicket.savedCollection(current:journey,arrival:finalReceipt,completed:completed,tickets:[])!
            assertEqual(savedPlans,[plannedTicket.ticket],"only one exact local planned ticket")
            assertEqual(plannedTicket.savedCollection(current:journey,arrival:finalReceipt,completed:completed,tickets:savedPlans),nil,"duplicate or stale save rejected")
            assertEqual(plannedTicket.undoneCollection(current:journey,arrival:finalReceipt,completed:completed,tickets:savedPlans),[],"only exact just-saved ticket can be undone")
            assertEqual(plannedTicket.undoneCollection(current:journey,arrival:finalReceipt,completed:completed,tickets:[]),nil,"stale Undo after removal")
            assertEqual(plannedTicket.savedCollection(current:journey,arrival:finalReceipt,completed:nil,tickets:[]),nil,"actual complete traversal proof required")
            assertEqual(plannedTicket.savedCollection(current:journey,arrival:firstReceipt,completed:completed,tickets:[]),nil,"old intermediate receipt refuses collection")
            assertEqual(CompletedRoutePlanTicketIntent(session:journey,arrival:finalReceipt,receipt:completed,tickets:savedPlans),nil,"already collected same plan")
            let otherPlans=(2...4).map {minutes in
                FocusRouteTicket(title:"独立票",plan:FocusRoutePlan(goal:"复习",studyMinutes:[minutes,1],stopMinutes:1)!)!
            }
            assertEqual(CompletedRoutePlanTicketIntent(session:journey,arrival:finalReceipt,receipt:completed,tickets:otherPlans),nil,"existing three-ticket cap")
            assertEqual(plannedTicket.undoneCollection(current:journey,arrival:finalReceipt,completed:completed,tickets:savedPlans+[otherPlans[0]]),nil,"newer collection cannot be overwritten")
            var nextJourney=journey;nextJourney.start(at:finalEnd.addingTimeInterval(10))
            assertEqual(plannedTicket.savedCollection(current:nextJourney,arrival:finalReceipt,completed:completed,tickets:[]),nil,"new real departure invalidates old plan Save")
            assertEqual(journey,exactCompletedPlan,"local preview/save plan arithmetic writes no focus records")
        }
        let actualHistory=journey.history
        journey.start(at:finalEnd.addingTimeInterval(10))
        assertEqual(completed.matches(session:journey,arrival:finalReceipt),false,"old final no longer current after genuine next departure")
        assertEqual(journey.history,actualHistory,"reading the receipt did not change old real history")

        // A future duration edit is legal only before that stage. The
        // earlier observed legs and true current stop remain unchanged.
        var edited=FocusSession()
        _=edited.startRoute(plan,at:base)
        var editedProof=FocusRouteTraversalProof(session:edited,at:base)!
        let oldFirst=edited
        _=edited.advanceIfDue(at:base.addingTimeInterval(60),inForeground:false)
        let actualFirst=FocusArrivalSnapshot(before:oldFirst,after:edited,at:base.addingTimeInterval(60),intention:nil,taskTitle:nil)!
        assertEqual(editedProof.recordNatural(before:oldFirst,after:edited,arrival:actualFirst),true,"actual original first")
        let oldWaiting=edited
        edited.start(at:base.addingTimeInterval(61))
        assertEqual(editedProof.beginFollowing(before:oldWaiting,after:edited,at:base.addingTimeInterval(61)),true,"actual stop begins")
        let oldEdit=edited,editTime=base.addingTimeInterval(62)
        let edit=FocusNextStudyAdjustmentIntent(session:edited,at:editTime)!
        assertEqual(edited.adjustNextStudy(ifUnchanged:edit,minutes:6,at:editTime),true,"fresh future stage edit")
        assertEqual(editedProof.acceptUpcomingEdit(before:oldEdit,after:edited),true,"same prior actual proof survives legal future edit")
        assertEqual(editedProof.legs.count,1,"future edit cannot manufacture completion")
        let beforeNaturalStop=edited,stopCutoff=base.addingTimeInterval(121)
        _=edited.advanceIfDue(at:stopCutoff,inForeground:false)
        let naturalStop=FocusArrivalSnapshot(before:beforeNaturalStop,after:edited,at:stopCutoff,intention:nil,taskTitle:nil)!
        assertEqual(editedProof.recordNatural(before:beforeNaturalStop,after:edited,arrival:naturalStop),true,"actual naturally completed stop")
        assertEqual(editedProof.legs.map{$0.seconds},[60,60],"actual study and natural stop distinct")
        assertEqual(editedProof.completed(session:edited,arrival:naturalStop),nil,"no false journey end")
        do {
            let beforeEditedFinal=edited,editedStart=stopCutoff.addingTimeInterval(2)
            edited.start(at:editedStart)
            assertEqual(editedProof.beginFollowing(before:beforeEditedFinal,after:edited,at:editedStart),true,"explicit following updated station")
            let editedRunning=edited,editedCutoff=editedStart.addingTimeInterval(360)
            assertEqual(edited.advanceIfDue(at:editedCutoff,inForeground:false),true,"real edited final study completes")
            let editedArrival=FocusArrivalSnapshot(before:editedRunning,after:edited,at:editedCutoff,intention:nil,taskTitle:nil)!
            assertEqual(editedProof.recordNatural(before:editedRunning,after:edited,arrival:editedArrival),true,"edited actual final record")
            let editedComplete=editedProof.completed(session:edited,arrival:editedArrival)!
            let editedTicket=CompletedRoutePlanTicketIntent(session:edited,arrival:editedArrival,receipt:editedComplete,tickets:[])!
            assertEqual(editedTicket.plan.studyMinutes,[1,6],"collect real legally edited final plan")
            assertEqual(plan.studyMinutes,[1,1],"old template remains unchanged")
        }
    }

    static func checkDayTrace() throws {
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone=TimeZone(secondsFromGMT:0)!
        let utc=ISO8601DateFormatter()
        let day=utc.date(from:"2026-12-27T00:00:00Z")!
        let start=day.addingTimeInterval(-45),pause=day.addingTimeInterval(15)
        let resume=day.addingTimeInterval(30),reference=day.addingTimeInterval(60)
        var session=FocusSession()
        session.changeMode(.countdown,at:start)
        session.configure(focus:25,rest:5,countdown:3,at:start)
        session.start(at:start)
        session.pause(at:pause)
        session.start(at:resume)
        let original=session
        guard let trace=session.dayTrace(at:reference,calendar:calendar) else {fatalError("missing actual day trace")}
        assertEqual(trace.day.start,day,"real local day")
        assertEqual(trace.day.duration,86400,"actual normal day duration")
        assertEqual(trace.reference,reference,"one captured snapshot time")
        assertEqual(trace.segments.map{$0.kind},[.recorded,.current],"recorded and real current prefix distinct")
        assertEqual(trace.segments[0].start,day,"actual prior-day interval clipped")
        assertEqual(trace.segments[0].end,pause,"recorded actual pause boundary")
        assertEqual(trace.segments[1].start,resume,"unrecorded gap is not fabricated")
        assertEqual(trace.segments[1].end,reference,"no future active time")
        assertEqual(trace.recordedSeconds,15,"true clipped recorded seconds")
        assertEqual(trace.currentSeconds,30,"true active prefix only")
        assertEqual(trace.coverageSeconds,45,"actual union")
        assertEqual(trace.overlappingRecords,false,"normal records do not claim overlap")
        assertEqual(session.focusSeconds(on:day,asOf:reference,calendar:calendar),45,"existing statistic unchanged")
        assertEqual(session,original,"snapshot cannot change timer, record or history")
        let dueTrace=session.dayTrace(at:day.addingTimeInterval(300),calendar:calendar)!
        assertEqual(dueTrace.segments.last?.end,session.deadline,"unreconciled due current stops at real deadline")
        assertEqual(dueTrace.currentSeconds,120,"no unearned time after true cutoff")
        assertEqual(session,original,"unreconciled projection is not a tick")
        var paused=session;paused.pause(at:reference)
        assertEqual(paused.dayTrace(at:reference.addingTimeInterval(30),calendar:calendar)?.currentSeconds,0,"paused interval is recorded, no live prefix")
        var route=FocusSession()
        let plan=FocusRoutePlan(goal:"真实停靠",studyMinutes:[1,1],stopMinutes:2)!
        assertEqual(route.startRoute(plan,at:day),true,"real first stage")
        assertEqual(route.advanceIfDue(at:reference,inForeground:true),true,"real first study cutoff")
        route.start(at:reference)
        let duringStop=route.dayTrace(at:reference.addingTimeInterval(20),calendar:calendar)!
        assertEqual(duringStop.recordedSeconds,60,"actual saved study only")
        assertEqual(duringStop.currentSeconds,0,"actual stopover never counted")
        let empty=FocusSession().dayTrace(at:reference,calendar:calendar)!
        assertEqual(empty.segments.isEmpty,true,"no invented timeline")
        do {
            var split=FocusSession()
            split.changeMode(.countdown,at:day)
            split.configure(focus:25,rest:5,countdown:3,at:day)
            split.start(at:day)
            let originalDeadline=split.deadline,newTaskID=UUID()
            split.selectTask(newTaskID,at:day.addingTimeInterval(20))
            let untouched=split
            let splitTrace=split.dayTrace(at:day.addingTimeInterval(30),calendar:calendar)!
            assertEqual(splitTrace.recordedSeconds,20,"real task attribution boundary records the original interval")
            assertEqual(splitTrace.currentSeconds,10,"current task prefix only, no duplicate prior attribution")
            assertEqual(splitTrace.coverageSeconds,30,"one real continuous coverage across task switch")
            assertEqual(split.deadline,originalDeadline,"task split and projection preserve true deadline")
            assertEqual(split,untouched,"trace never reassigns a task or persists current record")
        }
        // Decode real-shaped legacy/imported records with deliberately
        // overlapping and future/invalid examples. The projection must
        // neither rewrite them nor claim double covered time.
        var legacy=try JSONSerialization.jsonObject(with:JSONEncoder().encode(session)) as! [String:Any]
        let added=[FocusRecord(start:day.addingTimeInterval(5),end:day.addingTimeInterval(40),mode:.countdown,taskID:nil),
                   FocusRecord(start:day.addingTimeInterval(45),end:day.addingTimeInterval(80),mode:.countdown,taskID:nil),
                   FocusRecord(start:day.addingTimeInterval(63),end:day.addingTimeInterval(70),mode:.countdown,taskID:nil),
                   FocusRecord(start:day.addingTimeInterval(55),end:day.addingTimeInterval(50),mode:.countdown,taskID:nil)]
        legacy["history"]=try JSONSerialization.jsonObject(with:JSONEncoder().encode((session.history ?? [])+added))
        let imported=try JSONDecoder().decode(FocusSession.self,from:JSONSerialization.data(withJSONObject:legacy))
        let importedTrace=imported.dayTrace(at:reference,calendar:calendar)!
        assertEqual(importedTrace.overlappingRecords,true,"overlap explicitly signaled")
        assertEqual(importedTrace.recordedSeconds,55,"recorded union clipped at actual reference")
        assertEqual(importedTrace.currentSeconds,5,"current prefix only its uncovered portion")
        assertEqual(importedTrace.coverageSeconds,60,"overlap cannot double coverage")
        assertEqual(importedTrace.segments.map{$0.kind},[.recorded,.current,.recorded],"real saved and uncovered live segments")
        assertEqual(importedTrace.segments[1].start,day.addingTimeInterval(40),"deduct preceding recorded overlap")
        assertEqual(importedTrace.segments[1].end,day.addingTimeInterval(45),"deduct following recorded overlap")
        assertEqual(imported.history,Optional((session.history ?? [])+added),"read-only projection preserves every legacy record")
        assertEqual(imported.dayTrace(at:Date(timeIntervalSinceReferenceDate:.nan),calendar:calendar),nil,"invalid reference rejected")
        // Test unequal-day placement and repeated local labels, not a
        // 24-hour assumption under a local clock transition.
        calendar.timeZone=TimeZone(identifier:"America/New_York")!
        let repeatedA=utc.date(from:"2026-11-01T05:30:00Z")!
        let repeatedB=utc.date(from:"2026-11-01T06:30:00Z")!
        let autumn=FocusSession().dayTrace(at:repeatedB,calendar:calendar)!
        assertEqual(autumn.day.duration,25*3600,"actual fall-back day")
        assertEqual(autumn.timeLabel(repeatedA)==autumn.timeLabel(repeatedB),false,"repeated local hour distinguished")
        assertEqual(autumn.fraction(autumn.day.end),1,"true absolute day-end geometry")
        let spring=FocusSession().dayTrace(at:utc.date(from:"2026-03-08T16:00:00Z")!,calendar:calendar)!
        assertEqual(spring.day.duration,23*3600,"actual spring-forward day")
    }

    static func checkShortOnwardDeparture(at base:Date) throws {
        let task=StudyTask(title:"复习题"),other=StudyTask(title:"另一任务")
        var session=FocusSession()
        session.changeMode(.countdown,at:base)
        session.configure(focus:25,rest:5,countdown:1,at:base)
        session.selectTask(task.id,at:base)
        session.start(at:base)
        let running=session,end=base.addingTimeInterval(60)
        assertEqual(session.reconcile(at:end),true,"actual first countdown completes")
        let receipt=FocusArrivalSnapshot(before:running,after:session,at:end,intention:"复习第一章",taskTitle:task.title)!
        let terminal=session,history=terminal.history
        do {
            let timer=SleepTimerState(),revision:UInt64=19
            let idle=AmbientPlaybackControlIntent(revision:revision,timer:timer,playing:false,awaitingResume:false)
            let playing=AmbientPlaybackControlIntent(revision:revision,timer:timer,playing:true,awaitingResume:false)
            let awaiting=AmbientPlaybackControlIntent(revision:revision,timer:timer,playing:false,awaitingResume:true)
            func make(_ minutes:Int,_ audio:AmbientPlaybackControlIntent,builtIn:Bool=true,
                      state:SleepTimerState=SleepTimerState())->FocusArrivalRestIntent? {
                FocusArrivalRestIntent(receipt:receipt,session:terminal,minutes:minutes,sceneKey:"rain",
                    defaultMinutes:30,timer:state,revision:revision,playback:audio,builtIn:builtIn)
            }
            for minutes in [5,10,15] {
                assertEqual(make(minutes,idle) != nil,true,"actual terminal silence may prepare, not play")
                assertEqual(make(minutes,playing) != nil,true,"actual terminal untimed sound may prepare")
            }
            assertEqual(make(4,idle),nil,"only explicit short choices")
            assertEqual(make(10,awaiting),nil,"waiting audio stays with original homeward")
            assertEqual(make(10,idle,builtIn:false),nil,"external media never offered")
            var activeTimer=timer;activeTimer.start(minutes:30,at:end)
            let active=AmbientPlaybackControlIntent(revision:revision,timer:activeTimer,playing:true,awaitingResume:false)
            assertEqual(make(10,active,state:activeTimer),nil,"existing night keeps original navigation")
            let preparation=make(10,playing)!
            func matches(current:FocusSession?=nil,hasReceipt:Bool=true,scene:String="rain",
                         defaultMinutes:Int=30,currentRevision:UInt64?=nil,
                         audio:AmbientPlaybackControlIntent?=nil,builtIn:Bool=true)->Bool {
                preparation.matches(current:current ?? terminal,arrival:hasReceipt ? receipt:nil,
                    sceneKey:scene,defaultMinutes:defaultMinutes,timer:timer,
                    revision:currentRevision ?? revision,playback:audio ?? playing,builtIn:builtIn)
            }
            assertEqual(matches(),true,"exact current preparation")
            assertEqual(matches(hasReceipt:false),false,"missing current receipt")
            var replaced=terminal;replaced.start(at:end)
            assertEqual(matches(current:replaced),false,"fresh departure rejects the old rest")
            assertEqual(matches(scene:"snow"),false,"changed visual rejects old rest")
            assertEqual(matches(defaultMinutes:45),false,"changed saved default rejects old rest")
            assertEqual(matches(currentRevision:revision+1),false,"new schedule revision")
            assertEqual(matches(audio:idle),false,"different actual playback request")
            assertEqual(matches(builtIn:false),false,"external media choice revoked")
            assertEqual(preparation.startDraft(at:end.addingTimeInterval(-1)),nil,"cannot start before genuine arrival")
            let relative=preparation.startDraft(at:end)!
            assertEqual(relative.resolvedDeadline(currentRevision:revision,timer:timer,now:end),
                        end.addingTimeInterval(600),"one existing relative timer only on explicit Start")
            assertEqual(relative.resolvedDeadline(currentRevision:revision+1,timer:timer,now:end),nil,"stale Start rejected")
            assertEqual(terminal.history,history,"preparation never changes study record")
        }
        do {
            let restTimer=SleepTimerState(),restRevision:UInt64=29
            let restIdle=AmbientPlaybackControlIntent(revision:restRevision,timer:restTimer,playing:false,awaitingResume:false)
            let restPlaying=AmbientPlaybackControlIntent(revision:restRevision,timer:restTimer,playing:true,awaitingResume:false)
            let restHeld=AmbientPlaybackControlIntent(revision:restRevision,timer:restTimer,playing:false,awaitingResume:true)
            var pausedStudyFixture=running
            pausedStudyFixture.pause(at:base.addingTimeInterval(7))
            let exactPausedStudy=pausedStudyFixture
            func pausedIntent(current:FocusSession,arrival:FocusArrivalSnapshot?=nil,
                              playback:AmbientPlaybackControlIntent,scene:String="rain",
                              defaultMinutes:Int=30,timer:SleepTimerState=SleepTimerState(),
                              revision:UInt64=29,builtIn:Bool=true)->PausedStudyRestIntent? {
                PausedStudyRestIntent(session:current,arrival:arrival,sceneKey:scene,defaultMinutes:defaultMinutes,
                    timer:timer,revision:revision,playback:playback,builtIn:builtIn)
            }
            let pausedRestIntent=pausedIntent(current:exactPausedStudy,playback:restPlaying)!
            assertEqual(pausedIntent(current:exactPausedStudy,playback:restIdle) != nil,true,"silent paused study prepares without starting audio")
            assertEqual(pausedIntent(current:running,playback:restPlaying),nil,"running interval cannot prepare a paused break")
            assertEqual(pausedIntent(current:terminal,arrival:receipt,playback:restPlaying),nil,"actual arrival is not a paused rest")
            assertEqual(pausedIntent(current:exactPausedStudy,arrival:receipt,playback:restPlaying),nil,"no fabricated arrival")
            assertEqual(pausedIntent(current:exactPausedStudy,playback:restHeld),nil,"pending audio recovery remains independent")
            assertEqual(pausedIntent(current:exactPausedStudy,playback:restPlaying,builtIn:false),nil,"unknown external media ineligible")
            var activeRestTimer=restTimer;activeRestTimer.start(minutes:30,at:end)
            let restActive=AmbientPlaybackControlIntent(revision:restRevision,timer:activeRestTimer,playing:true,awaitingResume:false)
            assertEqual(pausedIntent(current:exactPausedStudy,playback:restActive,timer:activeRestTimer),nil,"existing independent cutoff cannot be replaced")
            assertEqual(pausedRestIntent.matches(current:exactPausedStudy,arrival:nil,sceneKey:"rain",
                defaultMinutes:30,timer:restTimer,revision:restRevision,playback:restPlaying,builtIn:true),true,"exact current paused context")
            assertEqual(pausedRestIntent.matches(current:exactPausedStudy,arrival:nil,sceneKey:"snow",
                defaultMinutes:30,timer:restTimer,revision:restRevision,playback:restPlaying,builtIn:true),false,"changed scene invalidates old preparation")
            assertEqual(pausedRestIntent.matches(current:exactPausedStudy,arrival:nil,sceneKey:"rain",
                defaultMinutes:45,timer:restTimer,revision:restRevision,playback:restPlaying,builtIn:true),false,"changed default is not overwritten")
            var resumedStudy=exactPausedStudy;resumedStudy.start(at:end)
            assertEqual(pausedRestIntent.matches(current:resumedStudy,arrival:nil,sceneKey:"rain",
                defaultMinutes:30,timer:restTimer,revision:restRevision,playback:restPlaying,builtIn:true),false,"old Start may not affect resumed focus")
            let breakDraft=pausedRestIntent.startDraft(at:end)!
            assertEqual(breakDraft.resolvedDeadline(currentRevision:restRevision,timer:restTimer,now:end),
                end.addingTimeInterval(300),"only explicit original five-minute relative sleep deadline")
            assertEqual(breakDraft.resolvedDeadline(currentRevision:restRevision+1,timer:restTimer,now:end),nil,"newer sleep revision refuses old start")
            assertEqual(pausedStudyFixture,exactPausedStudy,"preparation keeps original paused study and records")
        }
        let request=FocusOnwardDepartureIntent(receipt:receipt,session:terminal,minutes:5,tasks:[task,other])!
        assertEqual(request.departure.draft.taskSelection,FocusDepartureTaskSelection(task:task),"same actual unfinished arrival task")
        assertEqual(request.departure.draft.intention,"复习第一章","actual explicit old intention")
        assertEqual(request.departure.draft.withSound,false,"never initiates audio")
        for minutes in [5,10,15] {
            assertEqual(FocusOnwardDepartureIntent(receipt:receipt,session:terminal,minutes:minutes,tasks:[task]) != nil,true,"explicit offered onward duration")
        }
        assertEqual(FocusOnwardDepartureIntent(receipt:receipt,session:terminal,minutes:4,tasks:[task]),nil,"no other short durations are implicit")
        assertEqual(request.permits(current:terminal,arrival:receipt,tasks:[task],at:end),true,"fresh terminal request")
        assertEqual(request.permits(current:terminal,arrival:nil,tasks:[task],at:end),false,"no genuine current receipt")
        assertEqual(request.permits(current:terminal,arrival:receipt,tasks:[],at:end),false,"deleted task cannot silently unlink")
        var renamed=task;renamed.title="变更后"
        assertEqual(request.permits(current:terminal,arrival:receipt,tasks:[renamed],at:end),false,"stale title cannot be reused")
        assertEqual(FocusOnwardDepartureIntent(receipt:receipt,session:terminal,minutes:5,tasks:[renamed]),nil,"new presentation cannot invent renamed arrival task")
        var completed=task;completed.toggleCompletion(at:end)
        assertEqual(FocusOnwardDepartureIntent(receipt:receipt,session:terminal,minutes:5,tasks:[completed]),nil,"completed task needs new destination")
        var changed=terminal;changed.selectTask(other.id,at:end)
        assertEqual(request.permits(current:changed,arrival:receipt,tasks:[task,other],at:end),false,"another current association refuses old action")
        do {
            let action=FocusArrivalTaskCompletionIntent(receipt:receipt,session:terminal,tasks:[task,other])!
            assertEqual(action.task,task,"exact incomplete original associated task")
            assertEqual(action.permits(current:terminal,arrival:receipt,tasks:[task,other],at:end),true,"fresh genuine terminal explicit checkoff")
            assertEqual(action.permits(current:terminal,arrival:nil,tasks:[task,other],at:end),false,"no ephemeral receipt cannot offer checkoff")
            assertEqual(action.permits(current:terminal,arrival:receipt,tasks:[task],at:end.addingTimeInterval(-1)),false,"no action before genuine completion")
            assertEqual(action.permits(current:terminal,arrival:receipt,tasks:[renamed,other],at:end),false,"renamed actual task revokes old native action")
            assertEqual(action.permits(current:terminal,arrival:receipt,tasks:[other],at:end),false,"deleted task cannot be marked")
            assertEqual(action.permits(current:terminal,arrival:receipt,tasks:[completed,other],at:end),false,"already completed task cannot be toggled back")
            assertEqual(action.permits(current:changed,arrival:receipt,tasks:[task,other],at:end),false,"different actual current task rejects old request")
            assertEqual(FocusArrivalTaskCompletionIntent(receipt:receipt,session:terminal,tasks:[task,task]),nil,"duplicate identity cannot be checked")
            var editedTask=task;editedTask.notes="另一个实际快照"
            assertEqual(action.permits(current:terminal,arrival:receipt,tasks:[editedTask,other],at:end),false,"changed task snapshot refuses old request")
            var unlinked=terminal;unlinked.selectTask(nil,at:end)
            assertEqual(action.permits(current:unlinked,arrival:receipt,tasks:[completed,other],at:end),false,"actual completed and unlinked action revoked")
            assertEqual(unlinked.history,terminal.history,"terminal checkoff never records another study")
            assertEqual(unlinked.completedFocusSessions,terminal.completedFocusSessions,"no invented round")
            assertEqual(receipt.permitsHomeward(for:unlinked),true,"original actual arrival remains current after legitimate unlink")
            assertEqual(FocusArrivalTicket(receipt:receipt,session:unlinked),FocusArrivalTicket(receipt:receipt,session:terminal),"anonymous true arrival ticket unchanged")
        }
        var next=terminal
        assertEqual(request.departure.draft.taskSelection.apply(to:&next,at:end),true,"original actual task remains")
        guard case .single(let single)=request.departure.draft.destination else {fatalError("expected single onward departure")}
        assertEqual(single.start(&next,at:end),true,"explicit same-clock new departure")
        assertEqual(next.deadline,end.addingTimeInterval(300),"actual next five-minute absolute deadline")
        assertEqual(next.history,history,"the captured old actual history is unchanged")
        assertEqual(next.selectedTaskID,task.id,"actual attribution retained")
        assertEqual(next.completedFocusSessions,terminal.completedFocusSessions,"no fake completion")
        assertEqual(request.permits(current:next,arrival:receipt,tasks:[task],at:end),false,"old action cannot restart new running interval")
        let backup=StudyBackup(session:terminal,tasks:[task],dailyGoalMinutes:120,at:end)
        let restored=try StudyBackup.decode(backup.encoded())
        assertEqual(request.permits(current:restored.session,arrival:nil,tasks:restored.tasks,at:end),false,
                    "restoring a finished session does not restore an ephemeral action receipt")

        var route=FocusSession()
        let plan=FocusRoutePlan(goal:"物理两组练习",studyMinutes:[1,1],stopMinutes:0,stationNames:["先读题","核算"])!
        assertEqual(route.startRoute(plan,at:base),true,"actual named route")
        let first=route
        assertEqual(route.reconcile(at:end),true,"first actual intermediate station end")
        let waiting=FocusArrivalSnapshot(before:first,after:route,at:end,intention:nil,taskTitle:nil)!
        assertEqual(FocusOnwardDepartureIntent(receipt:waiting,session:route,minutes:5,tasks:[]),nil,"intermediate station cannot replace route")
        assertEqual(FocusArrivalTaskCompletionIntent(receipt:waiting,session:route,tasks:[task]),nil,"intermediate station cannot complete homework")
        do {
            let timer=SleepTimerState()
            let playback=AmbientPlaybackControlIntent(revision:0,timer:timer,playing:false,awaitingResume:false)
            assertEqual(FocusArrivalRestIntent(receipt:waiting,session:route,minutes:5,sceneKey:"rain",defaultMinutes:30,
                timer:timer,revision:0,playback:playback,builtIn:true),nil,"intermediate station cannot prepare terminal rest")
        }
        route.start(at:end.addingTimeInterval(1))
        let last=route,lastEnd=end.addingTimeInterval(61)
        assertEqual(route.reconcile(at:lastEnd),true,"actual final station end")
        let arrived=FocusArrivalSnapshot(before:last,after:route,at:lastEnd,intention:nil,taskTitle:nil)!
        assertEqual(FocusArrivalTaskCompletionIntent(receipt:arrived,session:route,tasks:[task]),nil,"multi-stop terminal has no single-task checkoff shortcut")
        do {
            let timer=SleepTimerState()
            let playback=AmbientPlaybackControlIntent(revision:0,timer:timer,playing:false,awaitingResume:false)
            assertEqual(FocusArrivalRestIntent(receipt:arrived,session:route,minutes:15,sceneKey:"rain",defaultMinutes:30,
                timer:timer,revision:0,playback:playback,builtIn:true) != nil,true,"actual final named station may prepare rest")
        }
        let onward=FocusOnwardDepartureIntent(receipt:arrived,session:route,minutes:15,tasks:[])!
        assertEqual(onward.departure.draft.intention,plan.goal,"original named route goal, not last station name")
        assertEqual(onward.departure.draft.taskSelection,.unlinked,"actual original unlinked continuation")
        let oldRouteHistory=route.history
        guard case .single(let singleFromRoute)=onward.departure.draft.destination else {fatalError("expected new single")}
        assertEqual(singleFromRoute.start(&route,at:lastEnd),true,"terminal route may explicitly start a single interval")
        assertEqual(route.activeRoute,nil,"does not restart obsolete multi-station route")
        assertEqual(route.deadline,lastEnd.addingTimeInterval(900),"new 15-minute actual cutoff")
        assertEqual(route.history,oldRouteHistory,"old route study records unchanged")
    }

    static func checkNamedRouteStages(at base:Date) throws {
        let legacy=try JSONDecoder().decode(FocusRoutePlan.self,from:Data(#"{"goal":"数学","studyMinutes":[1,2],"stopMinutes":1}"#.utf8))
        assertEqual(legacy.isValid,true,"old route without names stays valid")
        assertEqual(legacy.stationNames,nil,"missing optional field decodes as nil")
        assertEqual(FocusRoutePlan(goal:"数学",studyMinutes:[1,2],stopMinutes:1,stationNames:[" ",""]),legacy,
                    "all empty names canonicalize to no names")
        let named=FocusRoutePlan(goal:"数学",studyMinutes:[1,2],stopMinutes:1,stationNames:[" 基础题 ","错题复盘"])!
        assertEqual(named.stationNames,["基础题","错题复盘"],"optional names normalize whitespace")
        assertEqual(named.stationName(at:0),nil,"no zero study station")
        assertEqual(named.stationName(at:3),nil,"no invented next station")
        assertEqual(named.segments,legacy.segments,"names never create or change real segments")
        assertEqual(named.checkpointPositions,legacy.checkpointPositions,"same planned route geometry")
        assertEqual(named.totalMinutes,legacy.totalMinutes,"same planned total")
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[1,2],stopMinutes:1,stationNames:["仅一站"]),nil,"invalid station name count")
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[1,2],stopMinutes:1,stationNames:[String(repeating:"字",count:25),""]),nil,"overlong name rejected")
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[1,2],stopMinutes:1,stationNames:["两\n行",""]),nil,"multiline rejected")
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[1,2],stopMinutes:1,stationNames:["a\u{0000}b",""]),nil,"control rejected")
        let combining="a"+String(repeating:"\u{0301}",count:150)
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[1,2],stopMinutes:1,stationNames:[combining,""]),nil,"single huge grapheme rejected")
        let malformed=try JSONDecoder().decode(FocusRoutePlan.self,from:Data(#"{"goal":"数学","studyMinutes":[1,2],"stopMinutes":1,"stationNames":["一站"]}"#.utf8))
        assertEqual(malformed.isValid,false,"invalid decoded optional metadata fails validation")
        assertEqual(try JSONDecoder().decode(FocusRoutePlan.self,from:JSONEncoder().encode(named)),named,"named local round trip")
        var session=FocusSession(),ordinary=FocusSession()
        assertEqual(session.startRoute(named,at:base),true,"explicit named departure")
        assertEqual(ordinary.startRoute(legacy,at:base),true,"equivalent original unnamed departure")
        assertEqual(session.deadline,ordinary.deadline,"same actual first deadline")
        assertEqual(FocusActivitySnapshot(session:session,arrival:nil,now:base),
                    FocusActivitySnapshot(session:ordinary,arrival:nil,now:base),"no name in lock screen projection")
        let first=FocusRoutePresentation(session:session)
        assertEqual(first.glance?.compactCurrentTitle,"第1/2站 · 基础题","actual current name with original number")
        assertEqual(first.glance?.compactNextTitle,"下一步 · 停靠","next actual stop remains next")
        assertEqual(first.hasNamedStations,true,"named route chooses concise glance")
        let backup=StudyBackup(session:session,tasks:[],dailyGoalMinutes:120,at:base.addingTimeInterval(10))
        let restored=try StudyBackup.decode(backup.encoded())
        assertEqual(restored.session.activeRoute?.plan,named,"explicit local backup safely retains names")
        assertEqual(restored.session.isRunning,false,"local backup never starts timer")
        guard let namedRouteCSV=String(data:restored.studyCSV(now:base),encoding:.utf8) else {fatalError("named route CSV must be valid UTF-8")}
        assertEqual(namedRouteCSV.contains("基础题"),false,"station names excluded from CSV")
        assertEqual(namedRouteCSV.contains("错题复盘"),false,"second private station name excluded from CSV")
        var badBackup=try JSONSerialization.jsonObject(with:backup.encoded()) as! [String:Any]
        var badSession=badBackup["session"] as! [String:Any]
        var badRoute=badSession["activeRoute"] as! [String:Any]
        let badPlan=try JSONSerialization.jsonObject(with:JSONEncoder().encode(malformed))
        badRoute["plan"]=badPlan;badSession["activeRoute"]=badRoute;badBackup["session"]=badSession
        let invalidData=try JSONSerialization.data(withJSONObject:badBackup)
        assertEqual((try? StudyBackup.decode(invalidData)),nil,"malformed station metadata rejects entire backup before mutation")
        let firstEnd=base.addingTimeInterval(60)
        assertEqual(session.reconcile(at:firstEnd),true,"real first end only")
        let waiting=FocusRoutePresentation(session:session)
        assertEqual(waiting.glance?.compactCurrentTitle,"第1/2站完成 · 基础题","waiting stays on actual completed named station")
        session.start(at:firstEnd.addingTimeInterval(1))
        let stop=FocusRoutePresentation(session:session)
        assertEqual(stop.glance?.compactCurrentTitle,"第1站停靠 · 基础题","actual stop follows same named station")
        assertEqual(stop.glance?.compactNextTitle,"下一站 · 第2站 · 错题复盘","actual next name distinct from stop")
        let stopEnd=firstEnd.addingTimeInterval(61)
        assertEqual(session.reconcile(at:stopEnd),true,"actual stop ends")
        session.start(at:stopEnd.addingTimeInterval(1))
        let lastEnd=stopEnd.addingTimeInterval(121)
        assertEqual(session.deadline,lastEnd,"actual final station unchanged")
        assertEqual(session.reconcile(at:lastEnd),true,"natural final end")
        let arrived=FocusRoutePresentation(session:session)
        assertEqual(arrived.glance?.compactCurrentTitle,"第2/2站 · 已抵达 · 错题复盘","terminal preserves actual last station name")
        assertEqual(arrived.glance?.compactNextTitle,nil,"no invented destination after arrival")
        assertEqual(session.history?.reduce(0){$0+$1.end.timeIntervalSince($1.start)},180,"only original genuine study duration")
    }

    static func checkUpcomingStationSwap(at base:Date) throws {
        let plan=FocusRoutePlan(goal:"自习",studyMinutes:[1,7,3],stopMinutes:4,
                                stationNames:["基础题","错题","总结"])!
        var route=FocusSession()
        let linked=StudyTask(title:"复习")
        route.selectTask(linked.id,at:base)
        assertEqual(route.startRoute(plan,at:base),true,"actual original departure")
        var proof=FocusRouteTraversalProof(session:route,at:base)!
        assertEqual(FocusUpcomingStationSwapIntent(session:route,at:base),nil,"cannot swap a running study")
        let first=route,firstEnd=base.addingTimeInterval(60)
        assertEqual(route.advanceIfDue(at:firstEnd,inForeground:false),true,"real original first receipt")
        let firstArrival=FocusArrivalSnapshot(before:first,after:route,at:firstEnd,intention:nil,taskTitle:nil)!
        assertEqual(proof.recordNatural(before:first,after:route,arrival:firstArrival),true,"actual first history")
        assertEqual(FocusUpcomingStationSwapIntent(session:route,at:firstEnd),nil,"waiting stop must first explicitly begin")
        let waiting=route
        route.start(at:firstEnd)
        assertEqual(proof.beginFollowing(before:waiting,after:route,at:firstEnd),true,"actual first stop")
        let before=route,at=firstEnd.addingTimeInterval(2)
        let intent=FocusUpcomingStationSwapIntent(session:before,at:at)!
        let originalLegs=proof.legs
        assertEqual(intent.nextName,"错题","first untouched real name")
        assertEqual(intent.laterMinutes,3,"other real planned minutes")
        assertEqual(route.swapUpcomingStations(ifUnchanged:intent,at:at),true,"explicit swap")
        assertEqual(route.activeRoute?.plan.studyMinutes,[1,3,7],"durations move with the actual names")
        assertEqual(route.activeRoute?.plan.stationNames,["基础题","总结","错题"],"real names move as a pair")
        assertEqual(route.activeRoute?.plan.totalMinutes,plan.totalMinutes,"total plan unchanged")
        assertEqual(route.activeRoute?.current,before.activeRoute?.current,"same real current stop")
        assertEqual(route.deadline,before.deadline,"actual current absolute cutoff unchanged")
        assertEqual(route.startedAt,before.startedAt,"no timer restart")
        assertEqual(route.history,before.history,"actual records untouched")
        assertEqual(route.selectedTaskID,linked.id,"actual linked task unchanged")
        assertEqual(route.completedFocusSessions,before.completedFocusSessions,"no fabricated completion")
        assertEqual(proof.acceptUpcomingStationSwap(before:before,after:route,request:intent,at:at),true,"existing real proof accurately rebinds")
        assertEqual(proof.legs,originalLegs,"never relabel a completed station")
        assertEqual(route.swapUpcomingStations(ifUnchanged:intent,at:at),false,"old rendered swap cannot toggle back")
        let changed=route
        var frozen=changed
        frozen.pause(at:at)
        assertEqual(FocusUpcomingStationSwapIntent(session:frozen,at:at),nil,"paused stop cannot swap")
        assertEqual(FocusUpcomingStationSwapIntent(session:changed,at:changed.deadline!),nil,"real due stop wins")
        let advance=FocusStopoverAdvanceIntent(session:changed,at:at)!
        assertEqual(route.endStopoverEarly(ifUnchanged:advance,confirmed:true,at:at),true,"only explicit next departure starts study")
        assertEqual(route.deadline,at.addingTimeInterval(180),"new first planned name carries its own actual duration")
        assertEqual(route.activeRoute?.plan.stationName(at:2),"总结","actual next study matches reordered plan")
        assertEqual(proof.recordEarlyStop(before:changed,after:route,at:at),true,"original real traversal retains current stop evidence")

        // The native fixture follows a previous real study. Preserve its
        // record, and test both the once-overlapping and corrected timelines.
        var priorRoute=FocusSession()
        priorRoute.changeMode(.countdown,at:base.addingTimeInterval(-20))
        priorRoute.start(at:base.addingTimeInterval(-20))
        priorRoute.pause(at:base)
        let priorRecords=priorRoute.history ?? []
        assertEqual(priorRecords.count,1,"actual preceding study was recorded")
        var overlapping=priorRoute
        let overlappingDeparture=base.addingTimeInterval(-10)
        assertEqual(overlapping.startRoute(plan,at:overlappingDeparture),true,"model can be supplied an imported overlapping range")
        var overlappingProof=FocusRouteTraversalProof(session:overlapping,at:overlappingDeparture)!
        let overlappingBefore=overlapping,overlappingEnd=overlappingDeparture.addingTimeInterval(60)
        assertEqual(overlapping.reconcile(at:overlappingEnd),true,"overlapping fixture reaches its own deadline")
        let overlappingArrival=FocusArrivalSnapshot(before:overlappingBefore,after:overlapping,at:overlappingEnd,intention:nil,taskTitle:nil)!
        assertEqual(overlappingProof.recordNatural(before:overlappingBefore,after:overlapping,arrival:overlappingArrival),false,"strict proof refuses overlapping prior actual record")

        var contiguous=priorRoute
        assertEqual(contiguous.startRoute(plan,at:base),true,"new departure exactly follows existing record")
        var contiguousProof=FocusRouteTraversalProof(session:contiguous,at:base)!
        let contiguousBefore=contiguous,contiguousEnd=base.addingTimeInterval(60)
        assertEqual(contiguous.reconcile(at:contiguousEnd),true,"first independent minute naturally reaches deadline")
        assertEqual(Array((contiguous.history ?? []).dropLast()),priorRecords,"all preceding records retained")
        let contiguousArrival=FocusArrivalSnapshot(before:contiguousBefore,after:contiguous,at:contiguousEnd,intention:nil,taskTitle:nil)!
        assertEqual(contiguousProof.recordNatural(before:contiguousBefore,after:contiguous,arrival:contiguousArrival),true,"nonoverlapping prior history retains full proof")
        let contiguousWaiting=contiguous
        contiguous.start(at:contiguousEnd)
        assertEqual(contiguousProof.beginFollowing(before:contiguousWaiting,after:contiguous,at:contiguousEnd),true,"original proof survives entering the genuine stop")
        let contiguousOriginal=contiguous,contiguousIntent=FocusUpcomingStationSwapIntent(session:contiguous,at:contiguousEnd)!
        assertEqual(contiguous.swapUpcomingStations(ifUnchanged:contiguousIntent,at:contiguousEnd),true,"real subsequent ordering can be changed")
        assertEqual(contiguousProof.acceptUpcomingStationSwap(before:contiguousOriginal,after:contiguous,request:contiguousIntent,at:contiguousEnd),true,"exact complete prior proof accepts swap with original recorded prefix intact")
        assertEqual(contiguous.history,contiguousOriginal.history,"swap never alters preceding records")
    }

    static func checkUpcomingStudyAdjustment(at base:Date) throws {
        let plan=FocusRoutePlan(goal:"分站复习",studyMinutes:[1,2,3],stopMinutes:4,
                                stationNames:["基础题","错题","总结"])!
        let linkedTask=StudyTask(title:"练习")
        var routeSession=FocusSession()
        routeSession.selectTask(linkedTask.id,at:base)
        assertEqual(routeSession.startRoute(plan,at:base),true,"linked real named route")
        assertEqual(FocusNextStudyAdjustmentIntent(session:routeSession,at:base),nil,"active study cannot adjust its successor")
        let firstEnd=base.addingTimeInterval(60)
        assertEqual(routeSession.reconcile(at:firstEnd),true,"first actual study expires")
        assertEqual(FocusNextStudyAdjustmentIntent(session:routeSession,at:firstEnd),nil,"waiting next leg is real stop, not immediate study")
        routeSession.start(at:firstEnd)
        let editTime=base.addingTimeInterval(70)
        let before=routeSession
        let displayed=FocusNextStudyAdjustmentIntent(session:routeSession,at:editTime)!
        assertEqual(displayed.station,2,"only next unstarted study")
        assertEqual(displayed.choices,[1,7,12],"bounded explicit minute choices")
        assertEqual(routeSession.adjustNextStudy(ifUnchanged:displayed,minutes:181,at:editTime),false,"invalid choice rejected")
        assertEqual(routeSession,before,"invalid edit preserves exact running stop")
        assertEqual(routeSession.adjustNextStudy(ifUnchanged:displayed,minutes:7,at:editTime),true,"next study changed while stop stays live")
        let changed=routeSession
        assertEqual(changed.activeRoute?.plan.studyMinutes,[1,7,3],"only next duration changes")
        assertEqual(changed.activeRoute?.plan.stationNames,plan.stationNames,"private station names retained")
        assertEqual(changed.activeRoute?.plan.totalMinutes,plan.totalMinutes+5,"planned total reflects edited future leg")
        assertEqual(changed.activeRoute?.current,before.activeRoute?.current,"current stop unchanged")
        assertEqual(changed.deadline,before.deadline,"same active stop cutoff")
        assertEqual(changed.startedAt,before.startedAt,"no clock restart")
        assertEqual(changed.elapsed,before.elapsed,"no accrued elapsed rewrite")
        assertEqual(changed.history,before.history,"real linked history unchanged")
        assertEqual(changed.selectedTaskID,linkedTask.id,"task attribution unchanged")
        assertEqual(changed.completedFocusSessions,before.completedFocusSessions,"no invented completion")
        assertEqual(routeSession.adjustNextStudy(ifUnchanged:displayed,minutes:12,at:editTime),false,"old menu cannot overwrite revised plan")
        assertEqual(FocusRoutePresentation(session:changed).glance?.next?.plannedMinutes,7,"actual next station projection")
        let replay=try JSONDecoder().decode(FocusSession.self,from:JSONEncoder().encode(changed))
        assertEqual(replay,changed,"existing atomic encoded session retains next edit")
        let checked=try StudyBackup.decode(StudyBackup(session:changed,tasks:[linkedTask],dailyGoalMinutes:120,at:editTime).encoded())
        var frozen=changed
        frozen.pause(at:editTime);frozen.clearContinuationCue()
        assertEqual(checked.session,frozen,"backup freezes the original stop copy and retains edited upcoming study")
        assertEqual(routeSession,changed,"export does not pause actual stop")
        var pausedStop=changed
        pausedStop.pause(at:editTime)
        let pausedRequest=FocusNextStudyAdjustmentIntent(session:pausedStop,at:editTime)!
        assertEqual(pausedStop.adjustNextStudy(ifUnchanged:pausedRequest,minutes:12,at:editTime),true,"paused stop permits explicit next study edit")
        assertEqual(pausedStop.deadline,nil,"paused stop remains paused")
        assertEqual(pausedStop.elapsed,10,"paused stop elapsed history unchanged")
        assertEqual(pausedStop.history,changed.history,"paused stop never adds learning")
        let actualStopEnd=changed.deadline!
        let preEnd=FocusNextStudyAdjustmentIntent(session:changed,at:editTime)!
        assertEqual(routeSession.adjustNextStudy(ifUnchanged:preEnd,minutes:12,at:actualStopEnd),false,"natural deadline cannot be overwritten by old running menu")
        let stopRunning=routeSession
        assertEqual(routeSession.reconcile(at:actualStopEnd),true,"real stop naturally completes")
        let waiting=routeSession
        let receipt=FocusArrivalSnapshot(before:stopRunning,after:waiting,at:actualStopEnd,intention:plan.goal,taskTitle:linkedTask.title)!
        let waitingEdit=FocusNextStudyAdjustmentIntent(session:waiting,at:actualStopEnd)!
        assertEqual(waitingEdit.minutes,7,"waiting uses revised actual next plan")
        assertEqual(routeSession.adjustNextStudy(ifUnchanged:waitingEdit,minutes:12,at:actualStopEnd),true,"explicit waiting edit")
        assertEqual(routeSession.finishedCountdown,true,"waiting does not auto-depart")
        assertEqual(routeSession.startedAt,nil,"waiting has no running deadline")
        let carried=receipt.afterUpcomingStudyAdjustment(before:waiting,after:routeSession,request:waitingEdit,minutes:12,at:actualStopEnd)!
        assertEqual(carried.isCurrent(for:routeSession),true,"same nonterminal receipt rebinds only to exact authorized edit")
        assertEqual(carried.completedAt,receipt.completedAt,"original actual completion date retained")
        assertEqual(carried.durationSeconds,receipt.durationSeconds,"original stop duration retained")
        assertEqual(carried.destination,receipt.destination,"original receipt goal retained")
        assertEqual(carried.permitsHomeward(for:routeSession),false,"no forged terminal receipt")
        assertEqual(receipt.afterUpcomingStudyAdjustment(before:waiting,after:routeSession,request:waitingEdit,minutes:17,at:actualStopEnd),nil,"cannot rebind receipt to different edit")
        let depart=actualStopEnd.addingTimeInterval(5)
        routeSession.start(at:depart)
        assertEqual(routeSession.deadline,depart.addingTimeInterval(720),"new real study receives revised duration only on departure")
        assertEqual(FocusNextStudyAdjustmentIntent(session:routeSession,at:depart),nil,"active next study no longer editable")
        assertEqual(routeSession.history,before.history,"no stopover or menu event added learning time")
        do {
            let onlyPlan=FocusRoutePlan(goal:"两站",studyMinutes:[1,2],stopMinutes:3,stationNames:["基础","复盘"])!
            var only=FocusSession()
            _=only.startRoute(onlyPlan,at:base)
            let first=only
            var proof=FocusRouteTraversalProof(session:only,at:base)!
            assertEqual(FocusNextStopAdjustmentIntent(session:only,at:base),nil,"active first study never adjusts stop")
            _=only.reconcile(at:firstEnd)
            let original=only
            let actual=FocusArrivalSnapshot(before:first,after:only,at:firstEnd,intention:onlyPlan.goal,taskTitle:nil)!
            assertEqual(proof.recordNatural(before:first,after:only,arrival:actual),true,"real first leg observed")
            let stopEdit=FocusNextStopAdjustmentIntent(session:only,at:firstEnd)!
            assertEqual(stopEdit.choices,[1,2,4,5],"bounded explicit plan choices")
            assertEqual(only.adjustNextStop(ifUnchanged:stopEdit,minutes:0,at:firstEnd),false,"never erase or skip stop")
            assertEqual(only.adjustNextStop(ifUnchanged:stopEdit,minutes:2,at:firstEnd),true,"actual waiting adjusts one stop")
            let edited=only
            assertEqual(only.activeRoute?.plan.studyMinutes,onlyPlan.studyMinutes,"all studying remains original")
            assertEqual(only.activeRoute?.plan.stationNames,onlyPlan.stationNames,"names retained")
            assertEqual(only.activeRoute?.plan.totalMinutes,5,"total plan reflects real edit")
            assertEqual(only.deadline,nil,"still waiting")
            assertEqual(only.history,original.history,"actual focus history untouched")
            let retained=actual.afterUpcomingStopAdjustment(before:original,after:only,request:stopEdit,minutes:2,at:firstEnd)!
            assertEqual(retained.completedAt,actual.completedAt,"first true receipt completion retained")
            assertEqual(retained.isCurrent(for:only),true,"rebound exact nonterminal route")
            assertEqual(proof.acceptUpcomingStopEdit(before:original,after:only,request:stopEdit,minutes:2,at:firstEnd),true,"actual traversal proof retained")
            assertEqual(only.adjustNextStop(ifUnchanged:stopEdit,minutes:4,at:firstEnd),false,"stale snapshot cannot replace new plan")
            let revise=FocusNextStopAdjustmentIntent(session:only,at:firstEnd)!
            assertEqual(only.adjustNextStop(ifUnchanged:revise,minutes:3,at:firstEnd),true,"fresh explicit restore")
            assertEqual(only,original,"exact prior waiting route restored")
            assertEqual(proof.acceptUpcomingStopEdit(before:edited,after:only,request:revise,minutes:3,at:firstEnd),true,"prior proof stays intact")
            only.start(at:firstEnd)
            assertEqual(only.deadline,firstEnd.addingTimeInterval(180),"only real departure starts planned stop")
            assertEqual(FocusNextStopAdjustmentIntent(session:only,at:firstEnd),nil,"no edit active stop")
            var three=FocusSession()
            _=three.startRoute(FocusRoutePlan(goal:"",studyMinutes:[1,2,3],stopMinutes:3)!,at:base)
            _=three.reconcile(at:firstEnd)
            assertEqual(FocusNextStopAdjustmentIntent(session:three,at:firstEnd),nil,"do not rewrite shared scalar across multiple stops")
        }
        var zeroStops=FocusSession()
        _=zeroStops.startRoute(FocusRoutePlan(goal:"",studyMinutes:[1,1],stopMinutes:0)!,at:base)
        _=zeroStops.reconcile(at:firstEnd)
        let direct=FocusNextStudyAdjustmentIntent(session:zeroStops,at:firstEnd)!
        assertEqual(zeroStops.adjustNextStudy(ifUnchanged:direct,minutes:6,at:firstEnd),true,"waiting next study works without stopovers")
        zeroStops.start(at:firstEnd)
        _=zeroStops.reconcile(at:firstEnd.addingTimeInterval(360))
        assertEqual(FocusNextStudyAdjustmentIntent(session:zeroStops,at:firstEnd.addingTimeInterval(360)),nil,"terminal route cannot be edited")
    }

    static func checkShortenedStopover(at base:Date) throws {
        guard let plan=FocusRoutePlan(goal:"实际学习",studyMinutes:[1,2,1],stopMinutes:1) else {fatalError("route plan")}
        var session=FocusSession()
        assertEqual(session.startRoute(plan,at:base),true,"actual first study")
        assertEqual(FocusStopoverAdvanceIntent(session:session,at:base),nil,"cannot skip study")
        assertEqual(session.reconcile(at:base.addingTimeInterval(60)),true,"first actual study completed")
        assertEqual(FocusStopoverAdvanceIntent(session:session,at:base.addingTimeInterval(60)),nil,"waiting study is not stop")
        session.start(at:base.addingTimeInterval(61))
        let oldHistory=session.history,oldCount=session.completedFocusSessions
        let firstRequest=FocusStopoverAdvanceIntent(session:session,at:base.addingTimeInterval(70))!
        let before=session
        assertEqual(session.endStopoverEarly(ifUnchanged:firstRequest,confirmed:false,at:base.addingTimeInterval(71)),false,"requires explicit confirmation")
        assertEqual(session,before,"unconfirmed stop leaves exact real state")
        session.pause(at:base.addingTimeInterval(72))
        assertEqual(session.endStopoverEarly(ifUnchanged:firstRequest,confirmed:true,at:base.addingTimeInterval(73)),false,"stale running request cannot advance paused stop")
        let paused=FocusStopoverAdvanceIntent(session:session,at:base.addingTimeInterval(75))!
        let tap=base.addingTimeInterval(80)
        assertEqual(session.endStopoverEarly(ifUnchanged:paused,confirmed:true,at:tap),true,"explicit precise paused-stop continuation")
        assertEqual(session.activeRoute?.segmentIndex,2,"advance to actual next study")
        assertEqual(session.activeRoute?.actualShortenedStop(at:1),11,"record precise actual prior stop seconds only")
        assertEqual(session.activeRoute?.plan,plan,"plan itself preserved")
        assertEqual(session.history,oldHistory,"prior study history unchanged")
        assertEqual(session.completedFocusSessions,oldCount,"no invented completed study or Pomodoro")
        assertEqual(session.isRunning,true,"new study actually starts")
        assertEqual(session.finishedCountdown,false,"no natural completion manufactured")
        assertEqual(session.deadline,tap.addingTimeInterval(120),"actual next study owns new absolute deadline")
        let route=FocusRoutePresentation(session:session)
        let shortened=route.legs[1]
        assertEqual(shortened.state,.shortened,"past short stop not marked complete")
        assertEqual(shortened.shortenedSeconds,11,"real other than planned stop duration")
        assertEqual(shortened.filledEnd(at:1)<shortened.end,true,"unspent portion of even past planned rail remains unfilled")
        let expected=shortened.start+(shortened.end-shortened.start)*(11.0/60.0)
        assertEqual(abs(shortened.filledEnd(at:1)-expected)<0.000001,true,"actual proportional stop fill")
        assertEqual(route.legs[0].state,.completed,"actual earlier study remains complete")
        assertEqual(route.legs[2].state,.current,"actual next study is current")
        assertEqual(route.accessibilityStops.contains("提前结束"),true,"accessible rail distinguishes actual early stop")
        assertEqual(route.accessibilityStops.contains("11 秒"),true,"spoken real stop time")
        assertEqual(FocusStopoverAdvanceIntent(session:session,at:tap),nil,"cannot skip newly started study")

        // The optional route metadata survives both local Codable session and
        // validated backup, while prior legacy routes simply decode nil.
        let data=try JSONEncoder().encode(session)
        let recovered=try JSONDecoder().decode(FocusSession.self,from:data)
        assertEqual(recovered,session,"actual shortened route session roundtrip")
        let backup=StudyBackup(session:session,tasks:[],dailyGoalMinutes:120,at:tap)
        let restored=try StudyBackup.decode(backup.encoded())
        assertEqual(restored.session.activeRoute?.actualShortenedStop(at:1),11,"validated portable route preserves abbreviated stop evidence")
        let untouched=FocusRouteState(plan:plan)
        let legacy=try JSONEncoder().encode(untouched)
        assertEqual(try JSONDecoder().decode(FocusRouteState.self,from:legacy),untouched,"legacy absent optional evidence accepted")
        let routeData=try JSONEncoder().encode(session.activeRoute!)
        var corrupted=try JSONSerialization.jsonObject(with:routeData) as! [String:Any]
        corrupted["shortenedStopSeconds"]=["0":1.0] // a study leg, not a stop
        let bad=try JSONDecoder().decode(FocusRouteState.self,from:JSONSerialization.data(withJSONObject:corrupted))
        assertEqual(bad.isValid,false,"untrusted study-index early evidence invalid")
        corrupted["shortenedStopSeconds"]=["1":60.0]
        let falseFull=try JSONDecoder().decode(FocusRouteState.self,from:JSONSerialization.data(withJSONObject:corrupted))
        assertEqual(falseFull.isValid,false,"full planned stop cannot be recorded as shortened")
        corrupted["shortenedStopSeconds"]=["3":1.0]
        let badFuture=try JSONDecoder().decode(FocusRouteState.self,from:JSONSerialization.data(withJSONObject:corrupted))
        assertEqual(badFuture.isValid,false,"future stop metadata cannot be fabricated")

        var natural=FocusSession()
        assertEqual(natural.startRoute(plan,at:base),true,"natural course setup")
        _=natural.reconcile(at:base.addingTimeInterval(60))
        natural.start(at:base.addingTimeInterval(61))
        let naturalRequest=FocusStopoverAdvanceIntent(session:natural,at:base.addingTimeInterval(90))!
        assertEqual(natural.endStopoverEarly(ifUnchanged:naturalRequest,confirmed:true,at:base.addingTimeInterval(121)),false,"actual cutoff wins even before reconcile")
        assertEqual(natural.reconcile(at:base.addingTimeInterval(121)),true,"natural cutoff is reconciled")
        assertEqual(natural.endStopoverEarly(ifUnchanged:naturalRequest,confirmed:true,at:base.addingTimeInterval(122)),false,"old dialog cannot replace natural waiting")
        assertEqual(FocusRoutePresentation(session:natural).legs[1].state,.completed,"natural stop is genuinely complete")
        assertEqual(natural.activeRoute?.shortenedStopSeconds,nil,"natural stop has no fake shortened evidence")

        _=session.reconcile(at:tap.addingTimeInterval(120))
        session.start(at:tap.addingTimeInterval(121))
        _=session.reconcile(at:tap.addingTimeInterval(181))
        session.start(at:tap.addingTimeInterval(182))
        _=session.reconcile(at:tap.addingTimeInterval(242))
        assertEqual(session.activeRoute?.isLast,true,"real terminal station")
        assertEqual(session.finishedCountdown,true,"natural terminal study")
        assertEqual(session.activeRoute?.actualShortenedStop(at:1),11,"prior shortened stop remains distinguishable through real terminal")
        session.start(at:tap.addingTimeInterval(243))
        assertEqual(session.activeRoute?.segmentIndex,0,"repeat is a fresh real route")
        assertEqual(session.activeRoute?.shortenedStopSeconds,nil,"new journey does not inherit previous shortened evidence")
    }

    static func checkJourneyRoutePresentation(at base:Date) {
        var single=FocusSession()
        single.changeMode(.countdown,at:base)
        single.configure(focus:25,rest:5,countdown:1,at:base)
        let prepared=FocusJourney(session:single,intention:"阅读",taskTitle:nil,at:base)
        assertEqual(prepared.routePresentation.legs.count,1,"single segment has no invented intermediate stations")
        assertEqual(prepared.routePresentation.hasStations,false,"single segment only has endpoints")
        assertEqual(prepared.routePresentation.glance,nil,"single segment has no redundant glance")
        assertEqual(prepared.routePresentation.legs.first?.start,0,"real origin")
        assertEqual(prepared.routePresentation.legs.first?.end,1,"real endpoint")
        single.start(at:base)
        let zero=FocusJourney(session:single,intention:"阅读",taskTitle:nil,at:base.addingTimeInterval(60))
        assertEqual(zero.progress,1,"actual elapsed fraction may reach endpoint")
        assertEqual(zero.routePresentation.legs.first?.state,.current,"unreconciled zero is not a completed node")
        assertEqual(zero.statusSymbol,"tram.fill","no terminal check before real reconciliation")
        assertEqual(single.reconcile(at:base.addingTimeInterval(60)),true,"actual natural endpoint")
        let complete=FocusJourney(session:single,intention:"阅读",taskTitle:nil,at:base.addingTimeInterval(60))
        assertEqual(complete.routePresentation.legs.first?.state,.completed,"natural completion marks endpoint")
        assertEqual(complete.statusSymbol,"checkmark.circle.fill","real arrival receives checkmark")

        var multi=FocusSession()
        let plan=FocusRoutePlan(goal:"数学",studyMinutes:[2,3,1],stopMinutes:1)!
        assertEqual(multi.startRoute(plan,at:base),true,"real itinerary")
        let ready=FocusJourney(session:multi,intention:nil,taskTitle:nil,at:base)
        let legs=ready.routePresentation.legs
        assertEqual(legs.count,5,"three actual study stations and two actual stops")
        assertEqual(legs.map(\.kind),[.study,.stop,.study,.stop,.study],"real stage order")
        assertEqual(legs.map(\.station),[1,1,2,2,3],"actual station indices")
        assertEqual(legs.map(\.state),[.current,.future,.future,.future,.future],"only current first leg active")
        assertEqual(ready.routePresentation.glance?.currentTitle,"第1站","first real current station")
        assertEqual(ready.routePresentation.glance?.currentDetail,"计划 2 分钟","actual planned duration, not remaining")
        assertEqual(ready.routePresentation.glance?.nextTitle,"接下来 · 第1站停靠","next real timed stop")
        assertEqual(ready.routePresentation.glance?.nextDetail,"计划 1 分钟","actual stop duration")
        assertEqual(ready.routePresentation.glance?.compactCurrentTitle,"第1/3站","compact actual current and station count only once")
        assertEqual(ready.routePresentation.glance?.compactCurrentDetail,"计划2分","compact still labels actual planned duration")
        assertEqual(ready.routePresentation.glance?.compactNextTitle,"下一步 · 停靠","compact next stop avoids duplicate station number")
        assertEqual(ready.routePresentation.glance?.compactNextDetail,"计划1分","compact next actual stop duration")
        assertEqual(ready.routePresentation.glance?.accessibleSummary.contains("计划 1 分钟"),true,"full original accessibility remains")
        assertEqual(legs.map(\.end),[0.25,0.375,0.75,0.875,1],"actual planned proportions, not evenly invented stations")
        multi.pause(at:base.addingTimeInterval(60))
        let pause=FocusJourney(session:multi,intention:nil,taskTitle:nil,at:base.addingTimeInterval(120))
        let later=FocusJourney(session:multi,intention:nil,taskTitle:nil,at:base.addingTimeInterval(200))
        assertEqual(pause.progress,0.125,"paused route matches actual elapsed")
        assertEqual(pause.progress,later.progress,"paused route does not creep")
        assertEqual(pause.statusSymbol,"pause.fill","paused visual semantics")
        assertEqual(pause.signal,.paused,"actual pause has a distinct calm signal")
        assertEqual(pause.endpoint,nil,"actual pause has no running cutoff")
        assertEqual(pause.signal.prefersStationGlance,true,"paused route uses actual current and next station")
        multi.start(at:base.addingTimeInterval(200))
        assertEqual(multi.reconcile(at:base.addingTimeInterval(260)),true,"actual first station reached")
        let station=FocusJourney(session:multi,intention:nil,taskTitle:nil,at:base.addingTimeInterval(260))
        assertEqual(station.statusTitle,"本站已完成","intermediate station distinct from end")
        assertEqual(station.signal,.waiting,"only a genuinely completed intermediate station waits onward")
        assertEqual(station.momentTitle,"本站已完成 · 待续程","waiting display explicitly requires onward action")
        assertEqual(station.endpoint,nil,"intermediate waiting has no fake running cutoff")
        assertEqual(station.routePresentation.legs.map(\.state),[.completed,.future,.future,.future,.future],"first station only complete")
        assertEqual(station.routePresentation.glance?.currentTitle,"第1站完成","finished current station does not disappear before explicit onward action")
        assertEqual(station.routePresentation.glance?.nextTitle,"接下来 · 第1站停靠","waiting still points to actual next stage")
        assertEqual(station.routePresentation.glance?.compactCurrentTitle,"第1/3站完成","compact waiting still marks real current completed")
        assertEqual(station.routePresentation.glance?.compactNextTitle,"下一步 · 停靠","compact wait does not advance station ahead")
        multi.start(at:base.addingTimeInterval(270))
        let stop=FocusJourney(session:multi,intention:nil,taskTitle:nil,at:base.addingTimeInterval(300))
        assertEqual(stop.statusTitle,"停靠休息","actual timed stop")
        assertEqual(stop.signal,.resting,"running timed stop has warm calm state")
        assertEqual(stop.endpoint?.kind,.stopover,"running stop retains actual cutoff")
        assertEqual(stop.momentTitle,"停靠休息","active stop is not waiting continuation")
        assertEqual(stop.routePresentation.legs.map(\.state),[.completed,.current,.future,.future,.future],"rest segment marked current")
        assertEqual(stop.routePresentation.accessibilityStops.contains("第1站后停靠当前"),true,"accessible stop identified")
        multi.pause(at:base.addingTimeInterval(300))
        let pausedStop=FocusJourney(session:multi,intention:nil,taskTitle:nil,at:base.addingTimeInterval(320))
        assertEqual(pausedStop.statusTitle,"停靠暂停","pause on stop distinguished")
        assertEqual(pausedStop.signal,.paused,"pause overrides active stop tone")
        assertEqual(pausedStop.endpoint,nil,"paused stop has no active cutoff")
        assertEqual(pausedStop.progress,stop.progress,"paused stop exact position")
        assertEqual(stop.routePresentation.glance?.currentTitle,"第1站停靠","current stop distinct from study")
        assertEqual(stop.routePresentation.glance?.nextTitle,"接下来 · 第2站","next study station remains visible")
        assertEqual(stop.routePresentation.glance?.compactCurrentTitle,"第1站停靠","compact current stop distinct from study")
        assertEqual(stop.routePresentation.glance?.compactNextTitle,"下一站 · 第2站","compact actual next study station")
        assertEqual(pausedStop.routePresentation.glance,stop.routePresentation.glance,"pause cannot change itinerary")
        var finalRoute=FocusSession()
        let direct=FocusRoutePlan(goal:"阅读",studyMinutes:[1,1],stopMinutes:0)!
        assertEqual(finalRoute.startRoute(direct,at:base),true,"direct without stops")
        assertEqual(finalRoute.reconcile(at:base.addingTimeInterval(60)),true,"first station completes")
        var nextJourney=FocusJourney(session:finalRoute,intention:nil,taskTitle:nil,at:base.addingTimeInterval(60))
        assertEqual(nextJourney.routePresentation.glance?.nextTitle,"接下来 · 第2站","no invented stop")
        finalRoute.start(at:base.addingTimeInterval(70))
        nextJourney=FocusJourney(session:finalRoute,intention:nil,taskTitle:nil,at:base.addingTimeInterval(130))
        assertEqual(nextJourney.routePresentation.glance?.nextTitle,"本段完成即抵达","zero before reconcile is not arrival")
        assertEqual(nextJourney.routePresentation.glance?.terminalArrived,false,"no fake terminal")
        assertEqual(nextJourney.signal,.normal,"zero before natural reconciliation cannot signal arrival")
        assertEqual(nextJourney.routePresentation.glance?.compactNextTitle,"本段完成即抵达","compact zero before real reconcile is not arrival")
        assertEqual(finalRoute.reconcile(at:base.addingTimeInterval(130)),true,"last station natural arrival")
        nextJourney=FocusJourney(session:finalRoute,intention:nil,taskTitle:nil,at:base.addingTimeInterval(130))
        assertEqual(nextJourney.routePresentation.glance?.currentTitle,"已抵达 · 第2站","terminal actual arrival")
        assertEqual(nextJourney.routePresentation.glance?.currentDetail,"全程 2 站已完成","terminal actual route count")
        assertEqual(nextJourney.routePresentation.glance?.nextTitle,nil,"no fake next destination")
        assertEqual(nextJourney.routePresentation.glance?.compactCurrentTitle,"第2/2站 · 已抵达","compact terminal only after actual last station")
        assertEqual(nextJourney.signal,.arrived,"actual terminal arrival retains its original accent")
        assertEqual(nextJourney.momentTitle,"已抵达","terminal never claims onward wait")
        assertEqual(nextJourney.routePresentation.glance?.compactNextTitle,nil,"compact terminal does not invent onward stage")

        var pomodoro=FocusSession()
        pomodoro.configure(focus:1,rest:1,countdown:1,at:base)
        pomodoro.start(at:base)
        _=pomodoro.reconcile(at:base.addingTimeInterval(60))
        let rest=FocusJourney(session:pomodoro,intention:nil,taskTitle:nil,at:base.addingTimeInterval(60))
        assertEqual(rest.statusTitle,"准备休息","Pomodoro next phase not fabricated focus arrival")
        assertEqual(rest.signal,.waiting,"actual unstarted rest is not a ticking stop")
        assertEqual(rest.routePresentation.legs.first?.kind,.stop,"current break is not study segment")

        var free=FocusSession()
        free.changeMode(.stopwatch,at:base)
        free.start(at:base)
        let noEndpoint=FocusJourney(session:free,intention:nil,taskTitle:nil,at:base.addingTimeInterval(600))
        assertEqual(noEndpoint.progress,nil,"stopwatch has no fabricated progress")
        assertEqual(noEndpoint.signal,.normal,"free stopwatch has no invented station state")
        assertEqual(noEndpoint.routePresentation.legs.isEmpty,true,"stopwatch has no route endpoints")
    }

    static func checkRealArrivalReceipts(at base:Date) {
        func receipt(_ session:inout FocusSession,at now:Date,foreground:Bool=false,
                     intention:String?=nil,taskTitle:String?=nil)->FocusArrivalSnapshot? {
            let before=session
            guard session.advanceIfDue(at:now,inForeground:foreground) else {return nil}
            let completed=session
            let result=FocusArrivalSnapshot(before:before,after:session,at:now,intention:intention,taskTitle:taskTitle)
            assertEqual(session,completed,"receipt projection cannot mutate real session/history")
            return result
        }
        func recorded(_ session:FocusSession)->TimeInterval {
            (session.history ?? []).reduce(0.0) {$0+$1.end.timeIntervalSince($1.start)}
        }
        var timer=FocusSession()
        timer.changeMode(.countdown,at:base)
        timer.configure(focus:25,rest:5,countdown:1,at:base)
        let task=UUID()
        timer.selectTask(task,at:base)
        timer.start(at:base)
        let running=timer

        // Model the existing real deadline and task association, independent
        // of the Store's native checkoff/rename fixture.
        let mutationTime=base.addingTimeInterval(61)
        var assignment=StudyTask(title:"原目标")
        assignment.id=task
        var dueCheckoff=running
        guard let selectedArrival=receipt(&dueCheckoff,at:mutationTime,taskTitle:assignment.title) else {
            fatalError("selected task due receipt missing")
        }
        assignment.toggleCompletion(at:mutationTime)
        dueCheckoff.selectTask(nil,at:mutationTime)
        assertEqual(selectedArrival.destination,"原目标","completed real task goal remains after unlink")
        assertEqual(selectedArrival.completedAt,base.addingTimeInterval(60),"due receipt uses original deadline")
        assertEqual(assignment.completedAt,mutationTime,"task checkoff is actual action time, not earlier cutoff")
        assertEqual(selectedArrival.isCurrent(for:dueCheckoff),true,"clearing association keeps real terminal receipt")
        assertEqual(dueCheckoff.selectedTaskID,nil,"completed assignment no longer receives study")
        assertEqual(dueCheckoff.history?.count,1,"one real interval at cutoff, no duplicate")
        assertEqual(dueCheckoff.taskSeconds(for:task,asOf:mutationTime),60,"old goal receives its actual complete interval")
        assertEqual(recorded(dueCheckoff),60,"no fictitious post-cutoff study")
        assertEqual(dueCheckoff.completedFocusSessions,running.completedFocusSessions,"countdown checkoff does not invent Pomodoro rounds")

        var earlyCheckoff=running
        let earlyAction=base.addingTimeInterval(20)
        assertEqual(receipt(&earlyCheckoff,at:earlyAction,taskTitle:"原目标"),nil,"early checkoff is not an arrival")
        earlyCheckoff.selectTask(nil,at:earlyAction)
        assertEqual(earlyCheckoff.deadline,running.deadline,"early checkoff leaves original countdown endpoint")
        assertEqual(earlyCheckoff.isRunning,true,"a finished assignment does not stop the active focus timer")
        assertEqual(earlyCheckoff.taskSeconds(for:task,asOf:earlyAction),20,"old assignment receives only its actual interval")
        guard let later=receipt(&earlyCheckoff,at:mutationTime) else {fatalError("later independent arrival missing")}
        assertEqual(later.destination,"完成本段专注","after early checkoff the remaining timer has its real unlinked goal")
        assertEqual(recorded(earlyCheckoff),60,"early unlink and natural cutoff save the actual total once")
        assertEqual(earlyCheckoff.taskSeconds(for:task,asOf:mutationTime),20,"unlinked remaining study not assigned to completed task")

        assertEqual(receipt(&timer,at:base.addingTimeInterval(20)),nil,"early elapsed timer has no receipt")
        assertEqual(timer,running,"early reconciliation unchanged")
        var reset=running
        reset.reset(at:base.addingTimeInterval(20))
        assertEqual(FocusArrivalSnapshot(before:running,after:reset,at:base.addingTimeInterval(61),intention:nil,taskTitle:nil),nil,"manual reset cannot be an arrival")
        timer.pause(at:base.addingTimeInterval(20))
        timer.start(at:base.addingTimeInterval(50))
        let deadline=base.addingTimeInterval(90)
        assertEqual(timer.deadline,deadline,"pause gap preserves actual countdown duration")
        assertEqual(timer.displaySeconds(at:deadline),0,"zero display reached before reconciliation")
        assertEqual(FocusArrivalSnapshot(before:timer,after:timer,at:deadline,intention:nil,taskTitle:nil),nil,"zero digits alone cannot create a receipt")
        guard let arrived=receipt(&timer,at:base.addingTimeInterval(100),intention:"  复习数学  ",taskTitle:"其他任务") else {fatalError("real countdown receipt missing")}
        assertEqual(arrived.kind,.countdown,"real terminal countdown")
        assertEqual(arrived.completedAt,deadline,"late wake uses actual deadline rather than current time")
        assertEqual(arrived.destination,"复习数学","receipt keeps the original goal")
        assertEqual(arrived.durationSeconds,60,"actual completed interval excludes paused gap")
        assertEqual(arrived.focusSeconds,60,"real study credit")
        assertEqual(recorded(timer),60,"actual recorded study unchanged; no duplicate receipt history")
        assertEqual(timer.history?.count,2,"only actual pre/post pause records")
        assertEqual(timer.history?.allSatisfy{$0.taskID==task},true,"receipt does not change task attribution")
        assertEqual(arrived.isCurrent(for:timer),true,"terminal checkpoint remains visible")
        assertEqual(arrived.permitsHomeward(for:timer),true,"completed countdown can choose homeward")
        let anonymousBaseline=timer
        guard let anonymousTicket=FocusArrivalTicket(receipt:arrived,session:timer),
              let anonymousRequest=FocusArrivalTicketRequest(receipt:arrived,session:timer) else {
            fatalError("actual natural countdown anonymous ticket missing")
        }
        assertEqual(anonymousTicket.minutes,1,"anonymous ticket uses genuine completed study minutes excluding pause")
        assertEqual(Mirror(reflecting:anonymousTicket).children.compactMap{$0.label},["minutes"],
                    "anonymous visual projection stores no task, goal, date, history, path or identity")
        assertEqual(anonymousRequest.ticket,anonymousTicket,"owner supplies only anonymous projection")
        assertEqual(anonymousRequest.matches(current:timer,arrival:arrived),true,"exact current natural receipt")
        assertEqual(anonymousRequest.matches(current:timer,arrival:selectedArrival),false,"same duration different receipt cannot authorize old ticket")
        assertEqual(anonymousRequest.matches(current:timer,arrival:nil),false,"lost receipt rejects old ticket")
        assertEqual(FocusArrivalTicket(receipt:arrived,session:running),nil,"running countdown has no natural ticket")
        assertEqual(timer,anonymousBaseline,"anonymous ticket is read-only")
        func navigation(_ current:FocusArrivalSnapshot?,workspace:FocusWorkspaceMode = .focus,
                        cover:Bool=false,foreground:Bool=true,pending:Bool=false)->FocusHomewardNavigation.Decision {
            FocusHomewardNavigation.decision(requested:arrived,current:current,session:timer,
                workspace:workspace,coverPresented:cover,foreground:foreground,awaitingDismissal:pending)
        }
        let navigationBefore=timer
        assertEqual(navigation(arrived),.showSleepWorkspace,"home action only changes workspace")
        assertEqual(navigation(arrived,cover:true),.dismissFocusCover,"cover must dismiss before workspace change")
        assertEqual(navigation(arrived,cover:true,pending:true),.unavailable,"repeat action during dismissal is ignored")
        assertEqual(navigation(arrived,cover:false),.showSleepWorkspace,"revalidated dismissal can show sleep")
        func afterDismiss(_ current:FocusArrivalSnapshot?, confirmed:Bool=true,cover:Bool=false,
                          foreground:Bool=true,editor:Bool=false,workspace:FocusWorkspaceMode = .focus)->FocusHomewardNavigation.Decision {
            FocusHomewardNavigation.afterDismissal(requested:arrived,current:current,session:timer,workspace:workspace,
                coverPresented:cover,foreground:foreground,dismissalConfirmed:confirmed,editorOpen:editor)
        }
        assertEqual(afterDismiss(arrived,confirmed:false),.unavailable,"false presentation binding is not dismissal proof")
        assertEqual(afterDismiss(arrived,cover:true),.unavailable,"still presented may not switch")
        assertEqual(afterDismiss(arrived,foreground:false),.unavailable,"background pending intent may not switch")
        assertEqual(afterDismiss(arrived,editor:true),.unavailable,"new editor protects navigation")
        assertEqual(afterDismiss(nil),.unavailable,"stale receipt may not navigate")
        assertEqual(afterDismiss(arrived,workspace:.sleep),.unavailable,"idempotent after workspace already switched")
        assertEqual(afterDismiss(arrived),.showSleepWorkspace,"actual dismissal and same terminal receipt allow handoff")
        assertEqual(navigation(nil),.unavailable,"replacement receipt blocks stale action")
        assertEqual(navigation(arrived,workspace:.sleep),.unavailable,"never overrides newer workspace choice")
        assertEqual(navigation(arrived,foreground:false),.unavailable,"background cannot trigger navigation")
        assertEqual(timer,navigationBefore,"navigation decisions never mutate real session")
        guard let newDestination=FocusDestinationNavigationIntent(receipt:arrived,session:timer) else {
            fatalError("actual terminal new destination intent missing")
        }
        func destination(_ current:FocusSession,arrival:FocusArrivalSnapshot?,
                         workspace:FocusWorkspaceMode = .focus,foreground:Bool=true,
                         cover:Bool=true,after:Bool=false,editor:Bool=false)->Bool {
            newDestination.permits(current:current,arrival:arrival,workspace:workspace,
                foreground:foreground,coverPresented:cover,afterDismissal:after,editorOpen:editor)
        }
        assertEqual(destination(timer,arrival:arrived),true,"actual visible terminal admits preparation")
        assertEqual(destination(timer,arrival:arrived,cover:false),false,"initial choice must come from the actual fullscreen")
        assertEqual(destination(timer,arrival:arrived,cover:true,after:true),false,"cover binding alone is not dismissal")
        assertEqual(destination(timer,arrival:arrived,cover:false,after:true),true,"same exact terminal after actual cover permits preparation")
        assertEqual(destination(timer,arrival:nil,cover:false,after:true),false,"lost receipt rejects stale destination")
        assertEqual(destination(timer,arrival:arrived,workspace:.sleep),false,"newer workspace rejects stale destination")
        assertEqual(destination(timer,arrival:arrived,foreground:false),false,"background rejects destination")
        assertEqual(destination(timer,arrival:arrived,cover:false,after:true,editor:true),false,"newer editor blocks destination")
        var changed=timer
        changed.selectTask(UUID(),at:base.addingTimeInterval(101))
        assertEqual(destination(changed,arrival:arrived,cover:false,after:true),false,"new task selection makes old exact navigation stale")
        assertEqual(anonymousRequest.matches(current:changed,arrival:arrived),false,"changed actual session rejects old ticket owner")
        assertEqual(FocusDestinationNavigationIntent(receipt:arrived,session:running),nil,"active original cannot offer new destination")
        assertEqual(timer,navigationBefore,"destination eligibility never mutates real history or receipt")
        assertEqual(FocusHomewardNavigation.title(sleepActive:true),"回到当前夜旅","active sleep uses return wording")
        assertEqual(FocusHomewardNavigation.title(sleepActive:false),"今晚收工 · 助眠准备","idle sleep uses preparation wording")
        let completed=timer
        assertEqual(receipt(&timer,at:base.addingTimeInterval(120)),nil,"same deadline cannot emit a second receipt")
        assertEqual(timer,completed,"repeated tick does not change history")
        timer.start(at:base.addingTimeInterval(121))
        assertEqual(arrived.isCurrent(for:timer),false,"new departure invalidates old receipt")
        assertEqual(anonymousRequest.matches(current:timer,arrival:arrived),false,"new departure rejects old ticket")
        assertEqual(navigation(arrived),.unavailable,"new timer protected from stale homeward request")
        assertEqual(destination(timer,arrival:arrived,cover:false,after:true),false,"new departure rejects previous destination navigation")
        timer.pause(at:base.addingTimeInterval(125))
        assertEqual(navigation(arrived),.unavailable,"paused timer protected from stale homeward request")

        var pomodoro=FocusSession()
        pomodoro.configure(focus:1,rest:1,countdown:1,at:base)
        pomodoro.configurePomodoro(longBreak:1,rounds:2,autoAdvance:true)
        pomodoro.start(at:base)
        let study=receipt(&pomodoro,at:base.addingTimeInterval(60),foreground:true,taskTitle:"英语")
        assertEqual(study?.kind,.pomodoroStudy,"actual focus transition into auto rest")
        assertEqual(study?.focusSeconds,60,"focus receipt actual seconds")
        assertEqual(study?.destination,"英语","task fallback preserved")
        assertEqual(pomodoro.isRunning,true,"receipt does not alter auto-advance")
        assertEqual(study?.isCurrent(for:pomodoro),true,"same actual auto-rest checkpoint")
        assertEqual(study?.permitsHomeward(for:pomodoro),false,"nonterminal Pomodoro cannot offer homeward")
        if let study {
            assertEqual(FocusDestinationNavigationIntent(receipt:study,session:pomodoro),nil,"Pomodoro phase cannot offer terminal destination")
            assertEqual(FocusArrivalTicket(receipt:study,session:pomodoro),nil,"nonterminal Pomodoro cannot offer single countdown ticket")
        }
        let rest=receipt(&pomodoro,at:base.addingTimeInterval(120),foreground:true)
        assertEqual(rest?.kind,.pomodoroRest,"actual rest transition")
        assertEqual(rest?.durationSeconds,60,"completed rest duration shown")
        assertEqual(rest?.focusSeconds,0,"rest never credited to study")
        assertEqual(rest?.durationScopeTitle,"休息","ordinary Pomodoro rest wording unchanged")
        assertEqual(recorded(pomodoro),60,"rest does not change real study history")
        assertEqual(study?.isCurrent(for:pomodoro),false,"subsequent auto phase invalidates earlier receipt")

        var route=FocusSession()
        let plan=FocusRoutePlan(goal:"完成两组练习",studyMinutes:[1,1],stopMinutes:1)!
        assertEqual(route.startRoute(plan,at:base),true,"real route setup")
        let station=receipt(&route,at:base.addingTimeInterval(60))
        assertEqual(station?.kind,.routeStudy,"intermediate real study arrival")
        assertEqual(station?.displayTitle,"本站完成，准备停靠","preserve actual next route action")
        assertEqual(station?.durationScopeTitle,"本站专注","intermediate receipt labels only the completed station")
        assertEqual(station?.focusSeconds,60,"intermediate study credit")
        assertEqual(station?.permitsHomeward(for:route),false,"unfinished route cannot be replaced")
        route.start(at:base.addingTimeInterval(65))
        assertEqual(station?.isCurrent(for:route),false,"explicit stop departure clears previous receipt")
        let stop=receipt(&route,at:base.addingTimeInterval(125))
        assertEqual(stop?.kind,.routeStop,"real route timed stop")
        assertEqual(stop?.focusSeconds,0,"route stop is not study")
        assertEqual(stop?.durationScopeTitle,"本次停靠","timed stop names its own actual duration, never study")
        assertEqual(stop?.permitsHomeward(for:route),false,"route stop cannot offer homeward")
        assertEqual(recorded(route),60,"route stop history unchanged")
        route.start(at:base.addingTimeInterval(130))
        let final=receipt(&route,at:base.addingTimeInterval(195))
        assertEqual(final?.kind,.routeFinal,"actual final route arrival")
        assertEqual(final?.destination,plan.goal,"original route target")
        assertEqual(final?.completedAt,base.addingTimeInterval(190),"route late wake retains real final deadline")
        assertEqual(final?.focusSeconds,60,"receipt shows this station, not fabricated total")
        assertEqual(final?.displayTitle,"旅途抵达","true terminal journey arrival retained")
        assertEqual(final?.durationScopeTitle,"末站专注","terminal receipt explicitly scopes minutes to final station")
        assertEqual(final?.permitsHomeward(for:route),true,"genuine final route may choose homeward")
        if let final {
            assertEqual(FocusArrivalTicket(receipt:final,session:route),nil,"final multi-route must not mislabel last-station credit as whole-trip ticket")
        }
        assertEqual(recorded(route),120,"existing history is the only total credit")

        var stopwatch=FocusSession()
        stopwatch.changeMode(.stopwatch,at:base)
        stopwatch.start(at:base)
        assertEqual(receipt(&stopwatch,at:base.addingTimeInterval(3600)),nil,"stopwatch never invents an endpoint")
        // Start a separate real rest with time left, then skip it intentionally.
        var skip=FocusSession()
        skip.configure(focus:1,rest:1,countdown:1,at:base)
        skip.start(at:base)
        _=skip.advanceIfDue(at:base.addingTimeInterval(60),inForeground:false)
        skip.start(at:base.addingTimeInterval(60))
        let runningRest=skip
        skip.skipRest(at:base.addingTimeInterval(70))
        assertEqual(FocusArrivalSnapshot(before:runningRest,after:skip,at:base.addingTimeInterval(70),intention:nil,taskTitle:nil),nil,"manual rest skip is never natural arrival")
    }

    static func checkRouteTicketLibrary(at base:Date) throws {
        let plan=FocusRoutePlan(goal:"晚自习复习",studyMinutes:[20,15,30],stopMinutes:5,
                                stationNames:["基础题","错题","复盘"])!
        let ticket=FocusRouteTicket(title:"数学三站",plan:plan)!
        assertEqual(ticket.plan.totalMinutes,75,"saved ticket is original planned study and stops, not learned time")
        assertEqual(ticket.plan.stationName(at:2),"错题","named second station survives")
        assertEqual(FocusRouteTicket(title:" ",plan:plan),nil,"reject empty route ticket title")
        assertEqual(FocusRouteTicket(title:"一\n二",plan:plan),nil,"reject control or newline title")
        assertEqual(FocusRouteTicket(title:String(repeating:"字",count:25),plan:plan),nil,"do not silently truncate route ticket title")
        let first=FocusRouteTicket.adding(ticket,to:[])!
        assertEqual(FocusRouteTicket.adding(ticket,to:first),nil,"same ID and same plan rejected")
        assertEqual(FocusRouteTicket.adding(FocusRouteTicket(title:"重复",plan:plan)!,to:first),nil,
                    "avoid duplicate saved plans")
        let second=FocusRouteTicket(title:"二站",plan:FocusRoutePlan(goal:"",studyMinutes:[5,10],stopMinutes:0)!)!
        let third=FocusRouteTicket(title:"三站",plan:FocusRoutePlan(goal:"",studyMinutes:[7,11],stopMinutes:2)!)!
        let full=FocusRouteTicket.adding(third,to:FocusRouteTicket.adding(second,to:first)!)!
        assertEqual(full.count,3,"three separately saved multistation tickets")
        let fourth=FocusRouteTicket(title:"第四",plan:FocusRoutePlan(goal:"",studyMinutes:[1,1],stopMinutes:0)!)!
        assertEqual(FocusRouteTicket.adding(fourth,to:full),nil,"no silent eviction")
        assertEqual(FocusRouteTicket.removing(second,from:full),[ticket,third],"remove only the explicit current ticket")
        let edited=FocusRouteTicket(id:second.id,title:"已改",plan:second.plan)!
        assertEqual(FocusRouteTicket.removing(edited,from:full),nil,"stale different payload cannot remove current ticket")
        guard let bytes=FocusRouteTicket.encodedStorage(full),let decoded=FocusRouteTicket.decodedStorage(bytes) else {
            fatalError("valid versioned route ticket storage failed")
        }
        assertEqual(decoded,full,"local route library exact round trip")
        assertEqual(FocusRouteTicket.encodedStorage([ticket,ticket]),nil,"reject duplicate corrupted storage")
        assertEqual(FocusRouteTicket.encodedStorage([ticket,FocusRouteTicket(title:"重复计划",plan:plan)!]),nil,
                    "reject duplicate plan even if ID differs")
        assertEqual(FocusRouteTicket.decodedStorage(Data("not json".utf8)),nil,"corrupted storage rejected without mutation")
        assertEqual(FocusRouteTicket.decodedStorage(Data("{\"schemaVersion\":2,\"tickets\":[]}".utf8)),nil,
                    "unknown future storage version rejected")
        assertEqual(FocusRouteTicket.decodedStorage(Data(repeating:0,count:FocusRouteTicket.maximumStoredBytes+1)),nil,
                    "bound damaged storage")
        assertEqual((try? JSONDecoder().decode([FocusTicket].self,from:bytes)),nil,
                    "new collection is not an old single Countdown ticket list")
        let legacy=FocusTicket(title:"单程",minutes:37,goal:"练习")!
        assertEqual(try JSONDecoder().decode([FocusTicket].self,from:JSONEncoder().encode([legacy])),[legacy],
                    "old single ticket format unchanged")
        guard let wire=String(data:bytes,encoding:.utf8) else {fatalError("ticket storage not UTF8")}
        assertEqual(wire.contains("selectedTaskID"),false,"saved route has no task ID")
        assertEqual(wire.contains("history"),false,"saved route has no historical records")
        assertEqual(wire.contains("startedAt"),false,"saved route has no independent running clock")

        var paused=FocusSession()
        let task=StudyTask(title:"原作业")
        paused.selectTask(task.id,at:base)
        paused.changeMode(.countdown,at:base)
        paused.configure(focus:25,rest:5,countdown:10,at:base)
        paused.start(at:base)
        paused.pause(at:base.addingTimeInterval(20))
        let linked=FocusDepartureTaskSelection(task:task)!
        let draft=FocusDepartureDraft(destination:.route(plan),intention:plan.goal,withSound:true,
                                      enterImmersive:false,taskSelection:linked)
        let original=paused
        guard let saving=FocusRouteTicketIntent(choice:.save(plan),session:paused,arrival:nil,draft:draft,tickets:[]) else {
            fatalError("actual prepared multistation route should be saveable")
        }
        assertEqual(saving.matches(current:paused,arrival:nil,draft:draft,tickets:[]),true,"exact paused owner")
        let otherDraft=FocusDepartureDraft(destination:.route(second.plan),intention:second.plan.goal,
                                           withSound:true,enterImmersive:false,taskSelection:linked)
        assertEqual(saving.matches(current:paused,arrival:nil,draft:otherDraft,tickets:[]),false,"newer local plan rejects old save")
        assertEqual(saving.matches(current:paused,arrival:nil,draft:draft,tickets:[second]),false,"newer library rejects old save")
        var running=paused
        running.start(at:base.addingTimeInterval(30))
        assertEqual(saving.matches(current:running,arrival:nil,draft:draft,tickets:[]),false,"running session rejects old save")
        assertEqual(FocusRouteTicketIntent(choice:.save(plan),session:running,arrival:nil,draft:draft,tickets:[]),nil,
                    "no save from a running session")
        assertEqual(FocusRouteTicketIntent(choice:.save(plan),session:paused,arrival:nil,draft:draft,tickets:[ticket]),nil,
                    "already saved route does not duplicate")
        guard let recall=FocusRouteTicketIntent(choice:.reuse(ticket),session:paused,arrival:nil,
                 draft:otherDraft,tickets:first),let recalled=recall.recalledDraft() else {
            fatalError("actual saved route should open an independent draft")
        }
        assertEqual(recalled.destination,.route(plan),"recall same exact plan")
        assertEqual(recalled.intention,plan.goal,"recall original default goal")
        assertEqual(recalled.taskSelection,.unlinked,"never inherit previous task association")
        assertEqual(recalled.withSound,true,"recall keeps current sound preference without requesting playback")
        assertEqual(recalled.enterImmersive,false,"recall keeps current display choice")
        assertEqual(recall.matches(current:paused,arrival:nil,draft:otherDraft,tickets:[]),false,
                    "deleted selected route rejects stale preview")
        assertEqual(recall.matches(current:paused,arrival:nil,draft:otherDraft,tickets:[edited]),false,
                    "replacement collection rejects stale preview")
        assertEqual(paused,original,"save and recall are read-only to the actual session")
        let portable=StudyBackup(session:paused,tasks:[task],dailyGoalMinutes:60,at:base.addingTimeInterval(30))
        guard let backupText=String(data:try portable.encoded(),encoding:.utf8) else {fatalError("backup invalid UTF8")}
        assertEqual(backupText.contains(ticket.title),false,"explicit local route ticket library is outside old study backup")
        assertEqual(backupText.contains(FocusRouteTicket.storageKey),false,"old portable schema unchanged")
    }

    static func checkQuickMutePolicy(at base:Date) {
        var timer=SleepTimerState()
        timer.start(minutes:2,at:base)
        let original=timer
        func target(_ action:AmbientQuickMuteAction,current:Double=0.36,blend:Double=0.35,
                    offset:Double=1,fade:Int=30,onset:Bool=false)->Double? {
            action.target(current:current,blend:blend,timer:timer,at:base.addingTimeInterval(offset),
                          fadeSeconds:fade,gentleOnset:onset)
        }
        assertEqual(target(.mute),0,"explicit existing positive master goes to zero")
        assertEqual(target(.restore(0.36),current:0),0.36,"exact explicit zero-master restore")
        assertEqual(target(.restore(0.36),current:0.2),nil,"a newer volume cannot be overwritten")
        assertEqual(target(.mute,current:0),nil,"original zero never creates a restore token")
        assertEqual(target(.restore(0),current:0),nil,"invalid zero remembered level")
        assertEqual(target(.restore(.nan),current:0),nil,"invalid nonfinite old master")
        assertEqual(target(.mute,current:1.2),nil,"invalid current level")
        assertEqual(target(.mute,blend:0),nil,"not a real distinct dual mix")
        assertEqual(target(.restore(0.36),current:0,blend:1),nil,"no second nonzero layer")
        assertEqual(target(.mute,onset:true),nil,"gentle onset remains its original envelope")
        assertEqual(target(.restore(0.36),current:0,offset:90),nil,"real fade boundary rejects old restore")
        assertEqual(target(.mute,offset:120,fade:0),nil,"natural deadline takes precedence even without fade")
        assertEqual(timer,original,"quick mute policy cannot alter the existing absolute cutoff")
    }

    @MainActor static func main() throws {
        // Block the fake system IPC while submitting newer timer intents.
        // The caller must remain responsive and only the newest add is issued.
        let base=Date(timeIntervalSince1970:1000)
        assertEqual(TimerNotificationIntent(generation:1,deadline:base.addingTimeInterval(12),title:"focus").seconds(at:base),12,"notification follows the actual deadline")
        assertEqual(TimerNotificationIntent(generation:1,deadline:base,title:"focus").seconds(at:base),nil,"expired notification not scheduled")
        let blocked=DispatchSemaphore(value:0), release=DispatchSemaphore(value:0), added=DispatchSemaphore(value:0)
        let obsolete=DispatchSemaphore(value:0)
        let worker=TimerNotificationWorker(now:{base},remove:{
            blocked.signal()
            _ = release.wait(timeout:.now()+3)
        },add:{ title,seconds,completion in
            // If an obsolete add escaped coalescing it cannot satisfy this.
            if title=="new" && seconds==40 {added.signal()} else {obsolete.signal()}
            completion(nil)
        })
        worker.cancel(generation:1)
        assertEqual(blocked.wait(timeout:.now()+3),.success,"notification worker started")
        worker.schedule(.init(generation:2,deadline:base.addingTimeInterval(20),title:"old")) {_ in }
        worker.cancel(generation:3)
        worker.schedule(.init(generation:4,deadline:base.addingTimeInterval(40),title:"new")) {_ in }
        release.signal()
        // Accept either a conservative second clear or known-empty reuse.
        release.signal()
        assertEqual(added.wait(timeout:.now()+3),.success,"latest notification proceeds after blocked IPC")
        assertEqual(obsolete.wait(timeout:.now()),.timedOut,"obsolete notification never reached the transport")
        checkNotificationRaces(at: base)
        checkRealArrivalReceipts(at: base)
        try checkRouteTicketLibrary(at:base)
        checkQuickMutePolicy(at:base)
        checkJourneyRoutePresentation(at: base)
        try checkUpcomingStudyAdjustment(at:base)
        try checkUpcomingStationSwap(at:base)
        try checkShortenedStopover(at:base)
        try checkNamedRouteStages(at:base)
        try checkShortOnwardDeparture(at:base)
        try checkDayTrace()
        try checkCompleteRouteReceipt()
        checkSleepTimeline(at:base)
        checkActualEndpoints(at:base)
        checkResetProtection(at:base)
        try checkContinuationCue(at:base)
        checkTrainJourney(at:base)
        checkLocalMovieFraming()
        try checkLocalMovieTransactions()
        checkLocalMovieImportIntent()
        checkRoutePlanningPreview()
        checkSleepCancellation(at:base)
        checkSleepCutoffAdjustment(at:base)
        checkGentleSleepOnset(at:base)
        checkExactSleepCutoff()
        checkRelativeSleepPreparationAndStart()
        checkWorkspaceActivitySignal(at:base)
        checkPrivateLiveActivity(at:base)
        let bv = "BV1B7411m7LV"
        let direct = BilibiliVideoReference(bv)
        assertEqual(direct?.bvid, bv, "Bilibili BV parsing")
        assertEqual(direct?.page, 1, "default page")
        let shared = BilibiliVideoReference("【无音乐雨声】 https://www.bilibili.com/video/\(bv)/?p=3&share_source=copy_web")
        assertEqual(shared?.page, 3, "share link page")
        assertEqual(shared?.embedURL.host, "player.bilibili.com", "official embed host")
        let query=URLComponents(url:shared!.embedURL,resolvingAgainstBaseURL:false)!.queryItems!
        assertEqual(query.first(where:{$0.name=="muted"})?.value, "1", "mute online video")
        assertEqual(query.first(where:{$0.name=="autoplay"})?.value, "1", "authorized muted autoplay")
        let motionQuery=URLComponents(url:shared!.playerURL(autoplay:false),resolvingAgainstBaseURL:false)!.queryItems!
        assertEqual(motionQuery.first(where:{$0.name=="autoplay"})?.value, "0", "reduce motion prevents autoplay")
        assertEqual(BilibiliVideoReference("https://bilibili.com.example.org/video/\(bv)"),nil,"reject lookalike host")
        assertEqual(BilibiliVideoReference("https://www.bilibili.com@bad.example/video/\(bv)"),nil,"reject userinfo")
        assertEqual(BilibiliVideoReference("http://www.bilibili.com/video/\(bv)"),nil,"secure video URL only")
        assertEqual(BilibiliVideoReference("https://www.bilibili.com/video/\(bv)?p=0"),nil,"reject invalid page")
        assertEqual(BilibiliVideoReference("short"),nil,"reject arbitrary content")
        // No network is used in these deterministic authorization checks.
        let firstResolution=BilibiliResolutionIntent(input:bv)
        let reopenedResolution=BilibiliResolutionIntent(input:bv)
        assertEqual(firstResolution.permits(active:firstResolution,currentInput:bv,presented:true,cancelled:false),true,"explicit current input may apply")
        assertEqual(firstResolution.permits(active:nil,currentInput:bv,presented:true,cancelled:false),false,"cancelled request is invalid before sheet disappears")
        assertEqual(firstResolution.permits(active:firstResolution,currentInput:bv,presented:false,cancelled:false),false,"dismissed sheet rejects late reply")
        assertEqual(firstResolution.permits(active:firstResolution,currentInput:bv,presented:true,cancelled:true),false,"cancelled async work cannot apply")
        assertEqual(firstResolution.permits(active:firstResolution,currentInput:"new text",presented:true,cancelled:false),false,"editing invalidates submitted old input")
        assertEqual(firstResolution.permits(active:reopenedResolution,currentInput:bv,presented:true,cancelled:false),false,"reopening identical text does not revive prior attempt")
        let rainPicker=BilibiliPickerIntent.Snapshot(workspaceKey:"focus",sceneKey:"rain",
            reference:"",localFilename:"app-copy.mov",usesLocal:true,usesOnline:false)
        let pickerIntent=BilibiliPickerIntent(snapshot:rainPicker)
        let newPicker=BilibiliPickerIntent(snapshot:rainPicker)
        assertEqual(pickerIntent.permits(active:pickerIntent,current:rainPicker,presented:true,dynamic:true,foreground:true),true,"current explicit dynamic rain picker authorized")
        assertEqual(pickerIntent.permits(active:nil,current:rainPicker,presented:true,dynamic:true,foreground:true),false,"cancellation removes owner authorization")
        assertEqual(pickerIntent.permits(active:newPicker,current:rainPicker,presented:true,dynamic:true,foreground:true),false,"another sheet has different authorization generation")
        assertEqual(pickerIntent.permits(active:pickerIntent,current:rainPicker,presented:false,dynamic:true,foreground:true),false,"actual owner dismissed picker")
        assertEqual(pickerIntent.permits(active:pickerIntent,current:rainPicker,presented:true,dynamic:false,foreground:true),false,"quiet static or covered visual does not silently enable media")
        assertEqual(pickerIntent.permits(active:pickerIntent,current:rainPicker,presented:true,dynamic:true,foreground:false),false,"backgrounded editor cannot open new external media")
        let sleepPicker=BilibiliPickerIntent.Snapshot(workspaceKey:"sleep",sceneKey:"rain",
            reference:"",localFilename:"app-copy.mov",usesLocal:true,usesOnline:false)
        assertEqual(pickerIntent.permits(active:pickerIntent,current:sleepPicker,presented:true,dynamic:true,foreground:true),false,"another workspace cannot inherit stale external selection")
        let nonRainPicker=BilibiliPickerIntent.Snapshot(workspaceKey:"focus",sceneKey:"snow",
            reference:"",localFilename:"app-copy.mov",usesLocal:true,usesOnline:false)
        assertEqual(pickerIntent.permits(active:pickerIntent,current:nonRainPicker,presented:true,dynamic:true,foreground:true),false,"another scene cannot inherit late external selection")
        let changedMedia=BilibiliPickerIntent.Snapshot(workspaceKey:"focus",sceneKey:"rain",
            reference:"other explicit choice",localFilename:"app-copy.mov",usesLocal:false,usesOnline:true)
        assertEqual(pickerIntent.permits(active:pickerIntent,current:changedMedia,presented:true,dynamic:true,foreground:true),false,"another explicit media selection wins")
        let changedLocalFile=BilibiliPickerIntent.Snapshot(workspaceKey:"focus",sceneKey:"rain",
            reference:"",localFilename:"new app-copy.mov",usesLocal:true,usesOnline:false)
        assertEqual(pickerIntent.permits(active:pickerIntent,current:changedLocalFile,presented:true,dynamic:true,foreground:true),false,"new app-copy selection is not overridden by obsolete picker")
        var invalidatedPicker=pickerIntent
        invalidatedPicker.invalidate()
        assertEqual(pickerIntent.permits(active:invalidatedPicker,current:rainPicker,presented:true,dynamic:true,foreground:true),false,"changed then restored workspace or media cannot revive old generation")
        assertEqual(invalidatedPicker.permits(active:invalidatedPicker,current:rainPicker,presented:true,dynamic:true,foreground:true),false,"same invalidated editor remains ineligible even after visual recovery")
        let t = Date(timeIntervalSince1970: 1000)
        assertEqual(DeadlineWakePolicy.focusDelay(deadline:nil,now:t),nil,"stopwatch has no polling")
        assertEqual(DeadlineWakePolicy.focusDelay(deadline:t.addingTimeInterval(1500),now:t),60,"long focus sleeps")
        assertEqual(DeadlineWakePolicy.focusDelay(deadline:t.addingTimeInterval(0.5),now:t),0.5,"focus approaches exact deadline")
        assertEqual(DeadlineWakePolicy.focusDelay(deadline:t,now:t),0.01,"expired focus transitions promptly")
        assertEqual(DeadlineWakePolicy.sleepDelay(deadline:nil,now:t,fadeSeconds:30),nil,"inactive sleep no polling")
        assertEqual(DeadlineWakePolicy.sleepDelay(deadline:t.addingTimeInterval(1800),now:t,fadeSeconds:30),30,"steady sleep wakes infrequently")
        assertEqual(DeadlineWakePolicy.sleepDelay(deadline:t.addingTimeInterval(32),now:t,fadeSeconds:30),2,"wake when fade begins")
        assertEqual(DeadlineWakePolicy.sleepDelay(deadline:t.addingTimeInterval(10),now:t,fadeSeconds:30),1,"smooth fading interval")
        assertEqual(DeadlineWakePolicy.sleepDelay(deadline:t.addingTimeInterval(0.5),now:t,fadeSeconds:0),0.5,"no-fade timer still exact")
        assertEqual(DeadlineWakePolicy.sleepDelay(deadline:t.addingTimeInterval(-1),now:t,fadeSeconds:30),0.01,"expired sleep stops promptly")
        // The actual AV ramp target represents the original envelope at
        // the end of its duration, not a second clock or past sample.
        var rampTimer=SleepTimerState()
        var gainRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:t,fadeSeconds:30,requestedDuration:0.12)
        assertEqual(gainRamp,SleepGainRampPlan(targetGain:1,duration:0.12),"no deadline retains the original manual gain ramp")
        rampTimer.start(minutes:3,at:t)
        let rampDeadline=rampTimer.deadline!,rampOriginal=rampTimer
        let beforeFade=rampDeadline.addingTimeInterval(-15.25)
        gainRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:beforeFade,fadeSeconds:15,requestedDuration:0.95,scheduledTick:true)
        assertEqual(gainRamp,SleepGainRampPlan(targetGain:1,duration:0.95),"scheduled fade never starts before its actual boundary")
        gainRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:rampDeadline.addingTimeInterval(-0.25),fadeSeconds:0,requestedDuration:0.95,scheduledTick:true)
        assertEqual(gainRamp,SleepGainRampPlan(targetGain:1,duration:0.95),"zero-fade retains full configured gain until hard stop")
        for fade in [15.0,30.0,60.0,120.0] {
            let fadeBoundary=rampDeadline.addingTimeInterval(-fade)
            let firstRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:fadeBoundary,fadeSeconds:fade,requestedDuration:0.95,scheduledTick:true)
            assertEqual(firstRamp.duration,1,"scheduled fade starts at true boundary with original one-second cadence")
            assertEqual(firstRamp.targetGain,rampTimer.gain(at:fadeBoundary.addingTimeInterval(1),fadeSeconds:fade),"first ramp aims at actual envelope endpoint")
            let midway=rampDeadline.addingTimeInterval(-fade/2)
            let midRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:midway,fadeSeconds:fade,requestedDuration:0.95,scheduledTick:true)
            assertEqual(midRamp.duration,1,"no extra fade wake or changed cadence")
            assertEqual(midRamp.targetGain,rampTimer.gain(at:midway.addingTimeInterval(1),fadeSeconds:fade),"scheduled target follows original curve at ramp end")
            assertEqual(midRamp.targetGain<rampTimer.gain(at:midway,fadeSeconds:fade),true,"target is not the earlier sampled amplitude")
            assertEqual(midRamp.targetGain<=firstRamp.targetGain,true,"unchanged curve progressively decreases")
            for remaining in [0.25,0.95,1.0] {
                let now=rampDeadline.addingTimeInterval(-remaining)
                let finalRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:now,fadeSeconds:fade,requestedDuration:0.95,scheduledTick:true)
                assertEqual(finalRamp.targetGain,0,"last scheduled ramp reaches zero at original cutoff")
                assertEqual(abs(finalRamp.duration-remaining)<0.000001,true,"final duration clamped to actual remaining interval")
            }
            let manual=SleepGainRampPlan.resolve(timer:rampTimer,now:midway,fadeSeconds:fade,requestedDuration:0.12)
            assertEqual(manual.duration,0.12,"explicit volume mix action keeps original duration inside fade")
            assertEqual(manual.targetGain,rampTimer.gain(at:midway.addingTimeInterval(0.12),fadeSeconds:fade),"manual ramp target is deadline-aligned")
            let mixed=AmbientMixGains.make(master:0.36,blend:0.35,sleepGain:manual.targetGain,hasDistinctSecondary:true)
            assertEqual(abs(mixed.primary+mixed.secondary-0.36*manual.targetGain)<0.000001,true,"actual dual gains keep original constant sum")
            let muted=AmbientMixGains.make(master:0,blend:1,sleepGain:manual.targetGain,hasDistinctSecondary:true)
            assertEqual(muted,AmbientMixGains(primary:0,secondary:0),"muted remains muted through aligned fade")
        }
        gainRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:rampDeadline.addingTimeInterval(-0.25),fadeSeconds:30,requestedDuration:0.8)
        assertEqual(gainRamp,SleepGainRampPlan(targetGain:0,duration:0.25),"explicit crossfade also respects true cutoff")
        gainRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:rampDeadline.addingTimeInterval(-0.5),fadeSeconds:30,requestedDuration:.infinity)
        assertEqual(gainRamp.duration,0,"invalid ramp request cannot schedule nonfinite duration")
        assertEqual(gainRamp.targetGain,rampTimer.gain(at:rampDeadline.addingTimeInterval(-0.5),fadeSeconds:30),"zero duration respects present envelope")
        gainRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:rampDeadline.addingTimeInterval(-0.5),fadeSeconds:.nan,requestedDuration:0.12)
        assertEqual(gainRamp,SleepGainRampPlan(targetGain:1,duration:0.12),"invalid fade keeps the original no-fade behavior")
        gainRamp=SleepGainRampPlan.resolve(timer:rampTimer,now:rampDeadline.addingTimeInterval(1),fadeSeconds:30,requestedDuration:0.95,scheduledTick:true)
        assertEqual(gainRamp,SleepGainRampPlan(targetGain:0,duration:0),"late dispatch requests immediate zero without extending the deadline")
        assertEqual(rampTimer,rampOriginal,"gain projection does not change real timer state")
        rampTimer.cancel()
        assertEqual(SleepGainRampPlan.resolve(timer:rampTimer,now:rampDeadline,fadeSeconds:30,requestedDuration:0.3),
                    SleepGainRampPlan(targetGain:1,duration:0.3),"explicit cancel keeping sound restores original normal configuration")
        var journeySession=FocusSession()
        journeySession.changeMode(.countdown,at:t)
        journeySession.configure(focus:25,rest:5,countdown:1,at:t)
        let readyTrip=FocusJourney(session:journeySession,intention:"  阅读这一页  ",taskTitle:"数学",at:t)
        assertEqual(readyTrip.stage,.ready,"trip starts at station")
        assertEqual(readyTrip.destination,"阅读这一页","explicit destination wins")
        assertEqual(readyTrip.progress,0,"ready trip progress")
        journeySession.start(at:t)
        let halfTrip=FocusJourney(session:journeySession,intention:nil,taskTitle:"数学",at:t.addingTimeInterval(30))
        assertEqual(halfTrip.stage,.traveling,"actual countdown drives journey")
        assertEqual(halfTrip.destination,"数学","task destination fallback")
        assertEqual(halfTrip.progress,0.5,"halfway at real 30 seconds")
        journeySession.pause(at:t.addingTimeInterval(30))
        let pausedTrip=FocusJourney(session:journeySession,intention:nil,taskTitle:"数学",at:t.addingTimeInterval(300))
        assertEqual(pausedTrip.stage,.paused,"stationary while paused")
        assertEqual(pausedTrip.progress,0.5,"paused journey does not drift")
        journeySession.start(at:t.addingTimeInterval(300))
        let waitingTrip=FocusJourney(session:journeySession,intention:nil,taskTitle:nil,at:t.addingTimeInterval(330))
        assertEqual(waitingTrip.stage,.traveling,"only reconciled completion is arrival")
        assertEqual(journeySession.reconcile(at:t.addingTimeInterval(330)),true,"natural arrival")
        assertEqual(FocusJourney(session:journeySession,intention:nil,taskTitle:nil,at:t.addingTimeInterval(330)).stage,.arrived,"arrived exactly once")
        journeySession.changeMode(.stopwatch,at:t.addingTimeInterval(400))
        let freeTrip=FocusJourney(session:journeySession,intention:nil,taskTitle:nil,at:t.addingTimeInterval(400))
        assertEqual(freeTrip.progress,nil,"free travel has no fictitious destination percentage")
        assertEqual(freeTrip.remainingSeconds,nil,"free travel no fabricated remaining time")
        journeySession.changeMode(.pomodoro,at:t.addingTimeInterval(500))
        journeySession.configure(focus:1,rest:1,countdown:1,at:t.addingTimeInterval(500))
        journeySession.start(at:t.addingTimeInterval(500))
        assertEqual(journeySession.reconcile(at:t.addingTimeInterval(560)),true,"pomodoro stopover")
        assertEqual(FocusJourney(session:journeySession,intention:nil,taskTitle:nil,at:t.addingTimeInterval(560)).stage,.stopover,"rest is a stopover, not study")
        var s = FocusSession()
        assertEqual(s.displaySeconds(at: t), 1500, "default timer")
        s.start(at: t)
        assertEqual(s.displaySeconds(at: t.addingTimeInterval(60)), 1440, "elapsed")
        s.pause(at: t.addingTimeInterval(60))
        assertEqual(s.displaySeconds(at: t.addingTimeInterval(400)), 1440, "pause")
        s.start(at: t.addingTimeInterval(400))
        assertEqual(s.displaySeconds(at: t.addingTimeInterval(401)), 1439, "resume")
        let enc = try JSONEncoder().encode(s)
        var restored = try JSONDecoder().decode(FocusSession.self, from: enc)
        assertEqual(restored, s, "restart persistence")
        assertEqual(restored.reconcile(at: t.addingTimeInterval(1840)), true, "elapsed during suspension")
        assertEqual(restored.phase, .rest, "phase advancement")
        assertEqual(restored.completedFocusSessions, 1, "focus count")
        assertEqual(restored.reconcile(at: t.addingTimeInterval(2000)), false, "completion only once")
        assertEqual(restored.displaySeconds(at: t), 300, "rest duration")
        restored.changeMode(.countdown)
        restored.configure(focus: 25, rest: 5, countdown: 1)
        restored.start(at: t)
        assertEqual(restored.reconcile(at: t.addingTimeInterval(60)), true, "countdown ends")
        assertEqual(restored.finishedCountdown, true, "countdown marked finished")
        restored.start(at: t.addingTimeInterval(100))
        assertEqual(restored.displaySeconds(at: t.addingTimeInterval(100)), 60, "countdown restarts")
        restored.changeMode(.stopwatch)
        restored.start(at: t)
        assertEqual(restored.displaySeconds(at: t.addingTimeInterval(123)), 123, "stopwatch")
        restored.pause(at: t.addingTimeInterval(123))
        assertEqual(restored.displaySeconds(at: t.addingTimeInterval(999)), 123, "paused stopwatch")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = Date(timeIntervalSince1970: 86400)
        var stats = FocusSession()
        stats.changeMode(.stopwatch, at: midnight)
        stats.start(at: midnight.addingTimeInterval(-30))
        assertEqual(stats.focusSeconds(on: midnight.addingTimeInterval(-1), asOf: midnight.addingTimeInterval(30), calendar: calendar), 30, "live focus across midnight")
        stats.pause(at: midnight.addingTimeInterval(30))
        assertEqual(stats.focusSeconds(on: midnight, asOf: midnight.addingTimeInterval(400), calendar: calendar), 30, "paused history stays fixed")
        stats.start(at: midnight.addingTimeInterval(80))
        stats.reset(at: midnight.addingTimeInterval(100))
        assertEqual(stats.focusSeconds(on: midnight, asOf: midnight.addingTimeInterval(1000), calendar: calendar), 50, "reset logs only elapsed focus")
        assertEqual(stats.focusDays(ending: midnight.addingTimeInterval(1000), calendar: calendar).count, 7, "seven dates")
        stats.changeMode(.pomodoro, at: midnight)
        stats.configure(focus: 1, rest: 1, countdown: 1, at: midnight)
        stats.start(at: midnight.addingTimeInterval(200))
        assertEqual(stats.reconcile(at: midnight.addingTimeInterval(300)), true, "late completion")
        assertEqual(stats.focusSeconds(on: midnight, asOf: midnight.addingTimeInterval(300), calendar: calendar), 110, "late reconcile caps focus at phase end")
        assertEqual(stats.completedRounds(on: midnight, calendar: calendar), 1, "daily completion")
        stats.start(at: midnight.addingTimeInterval(300))
        assertEqual(stats.reconcile(at: midnight.addingTimeInterval(360)), true, "rest ends")
        assertEqual(stats.focusSeconds(on: midnight, asOf: midnight.addingTimeInterval(360), calendar: calendar), 110, "rest excluded")
        let savedStats = try JSONEncoder().encode(stats)
        let decodedStats = try JSONDecoder().decode(FocusSession.self, from: savedStats)
        assertEqual(decodedStats, stats, "stats persistence")
        var legacyJSON = try JSONSerialization.jsonObject(with: savedStats) as! [String: Any]
        legacyJSON.removeValue(forKey: "history")
        legacyJSON.removeValue(forKey: "completedDates")
        let legacyData = try JSONSerialization.data(withJSONObject: legacyJSON)
        let legacy = try JSONDecoder().decode(FocusSession.self, from: legacyData)
        assertEqual(legacy.completedFocusSessions, stats.completedFocusSessions, "v0.1 migration retains total rounds")
        assertEqual(legacy.focusSeconds(on: midnight, asOf: midnight.addingTimeInterval(360), calendar: calendar), 0, "no invented historical data")
        var sleep = SleepTimerState()
        assertEqual(sleep.gain(at: midnight), 1, "inactive sleep timer has full gain")
        sleep.start(minutes: 1, at: midnight)
        assertEqual(sleep.remaining(at: midnight.addingTimeInterval(15)), 45, "sleep deadline")
        assertEqual(sleep.gain(at: midnight.addingTimeInterval(30)), 1, "fade starts thirty seconds before end")
        assertEqual(sleep.gain(at: midnight.addingTimeInterval(45)), 0.5, "smooth fade midpoint")
        assertEqual(sleep.isExpired(at: midnight.addingTimeInterval(60)), true, "sleep expires")
        assertEqual(sleep.gain(at: midnight.addingTimeInterval(61)), 0, "silence after expiry")
        sleep.cancel()
        assertEqual(sleep.gain(at: midnight.addingTimeInterval(61)), 1, "cancelling resets gain")
        var settingsSession = FocusSession()
        settingsSession.configurePomodoro(longBreak: 22, rounds: 6, autoAdvance: true)
        settingsSession.start(at: midnight)
        var settingsDraft = TimerSettingsDraft(session: settingsSession)
        assertEqual(settingsDraft.longRest, 22, "load customized long break")
        assertEqual(settingsDraft.rounds, 6, "load custom round count")
        assertEqual(settingsDraft.autoAdvance, true, "load saved auto advance")
        assertEqual(settingsDraft.requiresTimerReset(comparedTo: settingsSession), false, "unrelated settings do not reset")
        settingsDraft.autoAdvance = false
        assertEqual(settingsDraft.requiresTimerReset(comparedTo: settingsSession), false, "auto advance toggle preserves running timer")
        settingsDraft.longRest = 25
        assertEqual(settingsDraft.requiresTimerReset(comparedTo: settingsSession), true, "duration change requires reset")

        // Opening settings is not a request to restore an old configuration.
        var settingsOpened=FocusSession()
        settingsOpened.changeMode(.countdown,at:base)
        settingsOpened.configure(focus:25,rest:5,countdown:45,at:base)
        let openedDraft=TimerSettingsDraft(session:settingsOpened)
        let untouched=TimerSettingsSaveIntent(opened:settingsOpened,openedArrival:nil,edited:openedDraft)
        var settingsLive=settingsOpened
        settingsLive.configure(focus:25,rest:5,countdown:90,at:base)
        settingsLive.start(at:base)
        assertEqual(untouched.resolution(current:settingsLive,arrival:nil,at:base.addingTimeInterval(5)),.unchanged,"old untouched settings save cannot restore duration or reset actual running countdown")
        var onlyRules=openedDraft
        onlyRules.autoAdvance.toggle()
        let ruleEdit=TimerSettingsSaveIntent(opened:settingsOpened,openedArrival:nil,edited:onlyRules)
        var mergedRules=TimerSettingsDraft(session:settingsLive)
        mergedRules.autoAdvance=onlyRules.autoAdvance
        assertEqual(ruleEdit.resolution(current:settingsLive,arrival:nil,at:base.addingTimeInterval(5)),
                    .apply(mergedRules,reset:false,requiresConfirmation:false),"only edited rule merges, unrelated changed running duration retained")
        var staleDuration=openedDraft
        staleDuration.countdown=60
        let oldDurationEdit=TimerSettingsSaveIntent(opened:settingsOpened,openedArrival:nil,edited:staleDuration)
        assertEqual(oldDurationEdit.resolution(current:settingsLive,arrival:nil,at:base.addingTimeInterval(5)),.stale,"different edited live duration cannot be overwritten")
        var alreadyApplied=settingsOpened
        alreadyApplied.configure(focus:25,rest:5,countdown:60,at:base)
        alreadyApplied.start(at:base)
        assertEqual(oldDurationEdit.resolution(current:alreadyApplied,arrival:nil,at:base.addingTimeInterval(5)),.unchanged,"already applied requested duration never resets a newer run")
        var changedOtherField=settingsOpened
        changedOtherField.configure(focus:50,rest:5,countdown:45,at:base)
        assertEqual(staleDuration.mergingChanges(from:openedDraft,into:TimerSettingsDraft(session:changedOtherField))?.focus,50,"merging edits preserves other current settings")
        assertEqual(oldDurationEdit.resolution(current:changedOtherField,arrival:nil,at:base),.stale,"destructive save still needs its exact original actual session")
        let freshIdleSettings=TimerSettingsSaveIntent(opened:settingsOpened,openedArrival:nil,edited:staleDuration)
        assertEqual(freshIdleSettings.resolution(current:settingsOpened,arrival:nil,at:base),
                    .apply(staleDuration,reset:true,requiresConfirmation:false),"exact idle timing edit retains original direct apply")
        var freshLiveDraft=TimerSettingsDraft(session:settingsLive)
        freshLiveDraft.countdown=70
        let exactActiveSettings=TimerSettingsSaveIntent(opened:settingsLive,openedArrival:nil,edited:freshLiveDraft)
        assertEqual(exactActiveSettings.resolution(current:settingsLive,arrival:nil,at:base.addingTimeInterval(5)),
                    .apply(freshLiveDraft,reset:true,requiresConfirmation:true),"exact live timing change requires explicit reset confirmation")
        let actualSettingsDeadline=settingsLive.deadline!
        assertEqual(exactActiveSettings.resolution(current:settingsLive,arrival:nil,at:actualSettingsDeadline),.stale,"real due interval supersedes old timing confirmation before reconcile")
        var settingsArrived=settingsLive
        _=settingsArrived.reconcile(at:actualSettingsDeadline)
        let settingsReceipt=FocusArrivalSnapshot(before:settingsLive,after:settingsArrived,at:actualSettingsDeadline,intention:nil,taskTitle:nil)
        assertEqual(exactActiveSettings.resolution(current:settingsArrived,arrival:settingsReceipt,at:actualSettingsDeadline),.stale,"old timing approval cannot erase genuine arrival")
        let freshArrivalSettings=TimerSettingsSaveIntent(opened:settingsArrived,openedArrival:settingsReceipt,edited:freshLiveDraft)
        assertEqual(freshArrivalSettings.resolution(current:settingsArrived,arrival:settingsReceipt,at:actualSettingsDeadline),
                    .apply(freshLiveDraft,reset:true,requiresConfirmation:true),"deliberate fresh timing edit on actual arrival requires confirmation")
        assertEqual(freshArrivalSettings.resolution(current:settingsArrived,arrival:nil,at:actualSettingsDeadline),.stale,"old arrival confirmation requires exact transient receipt too")
        var pausedSettings=settingsLive
        pausedSettings.pause(at:base.addingTimeInterval(5))
        assertEqual(exactActiveSettings.resolution(current:pausedSettings,arrival:nil,at:base.addingTimeInterval(5)),.stale,"old active editor cannot reset a later paused state")
        let actualPausedEdit=TimerSettingsSaveIntent(opened:pausedSettings,openedArrival:nil,edited:freshLiveDraft)
        assertEqual(actualPausedEdit.resolution(current:pausedSettings,arrival:nil,at:base.addingTimeInterval(6)),
                    .apply(freshLiveDraft,reset:true,requiresConfirmation:true),"current paused timing edit needs exact confirmation")
        var settingsRoute=FocusSession()
        _=settingsRoute.startRoute(FocusRoutePlan(goal:"测试旅途",studyMinutes:[1,2],stopMinutes:1)!,at:base)
        _=settingsRoute.reconcile(at:base.addingTimeInterval(60))
        var routeEditDraft=TimerSettingsDraft(session:settingsRoute)
        routeEditDraft.focus=50
        let routeSettingsEdit=TimerSettingsSaveIntent(opened:settingsRoute,openedArrival:nil,edited:routeEditDraft)
        assertEqual(routeSettingsEdit.resolution(current:settingsRoute,arrival:nil,at:base.addingTimeInterval(61)),
                    .apply(routeEditDraft,reset:true,requiresConfirmation:true),"unfinished waiting route protected")
        var invalidSettings=openedDraft
        invalidSettings.countdown=0
        assertEqual(TimerSettingsSaveIntent(opened:settingsOpened,openedArrival:nil,edited:invalidSettings)
            .resolution(current:settingsOpened,arrival:nil,at:base),.stale,"invalid edited duration rejected")

        let idleQuick=TimerQuickConfigurationContext(session:settingsOpened,arrival:nil)
        assertEqual(idleQuick.displayedMinutes,45,"custom editor captures original displayed minutes")
        assertEqual(idleQuick.durationRange,1...240,"custom editor captures actual countdown range")
        assertEqual(TimerQuickConfigurationIntent(context:idleQuick,change:.duration(0)),nil,"old custom cannot bypass original range")
        assertEqual(TimerQuickConfigurationIntent(context:idleQuick,change:.duration(45)),nil,"same duration does not reset")
        let oldIdleQuick=TimerQuickConfigurationIntent(context:idleQuick,change:.duration(60))!
        assertEqual(oldIdleQuick.requiresConfirmation,false,"exact idle quick duration needs no destructive alert")
        assertEqual(oldIdleQuick.permits(current:settingsOpened,arrival:nil,confirmed:false,at:base),true,"explicit current idle duration works")
        assertEqual(oldIdleQuick.permits(current:settingsLive,arrival:nil,confirmed:true,at:base.addingTimeInterval(5)),false,"old editor cannot change a now active different timer")
        assertEqual(TimerQuickConfigurationIntent(context:TimerQuickConfigurationContext(session:settingsLive,arrival:nil),change:.mode(.stopwatch)),nil,"running timer cannot offer mode edit")
        let pausedQuick=TimerQuickConfigurationContext(session:pausedSettings,arrival:nil)
        let pausedModeQuick=TimerQuickConfigurationIntent(context:pausedQuick,change:.mode(.stopwatch))!
        let pausedDurationQuick=TimerQuickConfigurationIntent(context:pausedQuick,change:.duration(60))!
        assertEqual(pausedModeQuick.requiresConfirmation,true,"actual paused mode change requires confirm")
        assertEqual(pausedDurationQuick.permits(current:pausedSettings,arrival:nil,confirmed:false,at:base),false,"unconfirmed paused duration rejected")
        assertEqual(pausedModeQuick.permits(current:pausedSettings,arrival:nil,confirmed:true,at:base),true,"proper exact paused mode confirmation can proceed")
        var newerPause=pausedSettings
        newerPause.start(at:base.addingTimeInterval(6))
        newerPause.pause(at:base.addingTimeInterval(8))
        assertEqual(pausedDurationQuick.permits(current:newerPause,arrival:nil,confirmed:true,at:base.addingTimeInterval(8)),false,"old custom approval cannot reset another pause")
        assertEqual(pausedModeQuick.permits(current:newerPause,arrival:nil,confirmed:true,at:base.addingTimeInterval(8)),false,"old mode approval cannot reset another pause")
        assertEqual(pausedDurationQuick.permits(current:settingsArrived,arrival:settingsReceipt,confirmed:true,at:actualSettingsDeadline),false,"real new arrival invalidates old duration")
        let arrivedQuick=TimerQuickConfigurationIntent(context:TimerQuickConfigurationContext(session:settingsArrived,arrival:settingsReceipt),change:.duration(70))!
        assertEqual(arrivedQuick.requiresConfirmation,true,"fresh explicit arrived edit cannot clear receipt without confirmation")
        assertEqual(arrivedQuick.permits(current:settingsArrived,arrival:nil,confirmed:true,at:actualSettingsDeadline),false,"actual receipt identity also matches")
        assertEqual(TimerQuickConfigurationIntent(context:TimerQuickConfigurationContext(session:settingsRoute,arrival:nil),change:.mode(.stopwatch)),nil,"multi-station route cannot change modes from ordinary quick editor")
        var restQuick=FocusSession()
        restQuick.configure(focus:1,rest:5,countdown:45,at:base)
        restQuick.start(at:base)
        _=restQuick.reconcile(at:base.addingTimeInterval(60))
        let restContext=TimerQuickConfigurationContext(session:restQuick,arrival:nil)
        assertEqual(restContext.durationRange,1...60,"native editor uses original rest range")
        let oldRestDuration=TimerQuickConfigurationIntent(context:restContext,change:.duration(8))!
        restQuick.start(at:base.addingTimeInterval(61))
        _=restQuick.reconcile(at:base.addingTimeInterval(361))
        assertEqual(oldRestDuration.permits(current:restQuick,arrival:nil,confirmed:true,at:base.addingTimeInterval(361)),false,"a custom rest duration cannot apply to subsequent focus phase")
        // Explicitly changing only a built-in visual keeps the real
        // requested source, and is never available for an absent request.
        var visualOnlyTimer=SleepTimerState()
        visualOnlyTimer.start(minutes:30,at:base)
        let visualOnly=AmbientVisualOnlyIntent(ownerKey:"focus",visualKey:"rain",independentKey:nil,
            requestedKey:"rain",configuredLayerKey:"fireplace",actualLayerKey:"fireplace",
            localSelected:false,onlineSelected:false,timer:visualOnlyTimer,revision:5,playing:true,awaitingResume:false)!
        assertEqual(visualOnly.sourceKey,"rain","preserve actual requested followed sound")
        assertEqual(visualOnly.permits(current:visualOnly,targetKey:"snow",at:base),true,"explicit built-in visual-only target")
        assertEqual(visualOnly.permits(current:visualOnly,targetKey:"rain",at:base),false,"same visual needs no source pin")
        assertEqual(visualOnly.permits(current:visualOnly,targetKey:"snow",at:visualOnlyTimer.deadline!),false,"actual cutoff wins visual-only selection")
        let pendingVisualOnly=AmbientVisualOnlyIntent(ownerKey:"focus",visualKey:"rain",independentKey:nil,
            requestedKey:"rain",configuredLayerKey:"fireplace",actualLayerKey:nil,
            localSelected:false,onlineSelected:false,timer:visualOnlyTimer,revision:5,playing:false,awaitingResume:true)!
        assertEqual(pendingVisualOnly.awaitingResume,true,"pending real request can preserve its source without pretending to play")
        assertEqual(pendingVisualOnly.permits(current:pendingVisualOnly,targetKey:"snow",at:base),true,"explicit pending-source visual selection")
        assertEqual(visualOnly.permits(current:pendingVisualOnly,targetKey:"snow",at:base),false,"old playing selection cannot act on newly pending context")
        let revisedVisualOnly=AmbientVisualOnlyIntent(ownerKey:"focus",visualKey:"rain",independentKey:nil,
            requestedKey:"rain",configuredLayerKey:"fireplace",actualLayerKey:"fireplace",
            localSelected:false,onlineSelected:false,timer:visualOnlyTimer,revision:6,playing:true,awaitingResume:false)!
        assertEqual(visualOnly.permits(current:revisedVisualOnly,targetKey:"snow",at:base),false,"new actual audio request invalidates old visual-only choice")
        let otherOwnerVisualOnly=AmbientVisualOnlyIntent(ownerKey:"sleep",visualKey:"rain",independentKey:nil,
            requestedKey:"rain",configuredLayerKey:"fireplace",actualLayerKey:"fireplace",
            localSelected:false,onlineSelected:false,timer:visualOnlyTimer,revision:5,playing:true,awaitingResume:false)!
        assertEqual(visualOnly.permits(current:otherOwnerVisualOnly,targetKey:"snow",at:base),false,"old workspace choice cannot affect a different owner")
        let otherSourceVisualOnly=AmbientVisualOnlyIntent(ownerKey:"focus",visualKey:"rain",independentKey:nil,
            requestedKey:"window",configuredLayerKey:"fireplace",actualLayerKey:"fireplace",
            localSelected:false,onlineSelected:false,timer:visualOnlyTimer,revision:5,playing:true,awaitingResume:false)!
        assertEqual(otherSourceVisualOnly.sourceKey,"window","request never inferred from the visual")
        assertEqual(visualOnly.permits(current:otherSourceVisualOnly,targetKey:"snow",at:base),false,"changed actual source rejects stale choice")
        assertEqual(AmbientVisualOnlyIntent(ownerKey:"focus",visualKey:"rain",independentKey:"window",
            requestedKey:"window",configuredLayerKey:"fireplace",actualLayerKey:"fireplace",localSelected:false,
            onlineSelected:false,timer:visualOnlyTimer,revision:5,playing:true,awaitingResume:false),nil,"already independent source keeps existing normal visual behavior")
        assertEqual(AmbientVisualOnlyIntent(ownerKey:"focus",visualKey:"rain",independentKey:nil,
            requestedKey:"rain",configuredLayerKey:"fireplace",actualLayerKey:nil,localSelected:false,
            onlineSelected:false,timer:visualOnlyTimer,revision:5,playing:false,awaitingResume:false),nil,"timer alone or configured choice is not actual audio")
        assertEqual(AmbientVisualOnlyIntent(ownerKey:"focus",visualKey:"rain",independentKey:nil,
            requestedKey:"rain",configuredLayerKey:"fireplace",actualLayerKey:"fireplace",localSelected:false,
            onlineSelected:true,timer:visualOnlyTimer,revision:5,playing:true,awaitingResume:false),nil,"official video current window excluded from visual-only promise")
        func savedWindow(_ visual:String,_ target:String,independent:String?=nil,requested:String?=nil,
                         playing:Bool=false,pending:Bool=false,local:Bool=false,online:Bool=false)->SavedWindowAudioPlan? {
            SavedWindowAudioPlan.resolve(visualKey:visual,targetKey:target,independentKey:independent,
                requestedKey:requested,playing:playing,awaitingResume:pending,localSelected:local,onlineSelected:online)
        }
        assertEqual(savedWindow("rain","snow"),.pinOriginal("rain"),"silent follow window retains next intended recording")
        assertEqual(savedWindow("rain","rain"),.keepSelection,"same bundled window never pins follow unnecessarily")
        assertEqual(savedWindow("snow","window",independent:"rain"),.keepSelection,"explicit independent source retained")
        assertEqual(savedWindow("snow","window",requested:"snow",playing:true),.pinOriginal("snow"),"actual followed request pinned")
        assertEqual(savedWindow("snow","window",requested:"fireplace",pending:true),.pinOriginal("fireplace"),"actual pending recording pinned, not inferred visual")
        assertEqual(savedWindow("snow","window",independent:"rain",requested:"rain",playing:true),.keepSelection,"actual independent selection unchanged")
        assertEqual(savedWindow("snow","window",playing:true),nil,"actual playing must have a real request")
        assertEqual(savedWindow("snow","window",requested:"rain"),nil,"silent cannot carry a stale hidden request")
        assertEqual(savedWindow("snow","window",requested:"rain",playing:true,pending:true),nil,"inconsistent audio status rejected")
        assertEqual(savedWindow("rain","snow",local:true),nil,"current external rain can't be implicitly replaced")
        assertEqual(savedWindow("snow","rain",online:true),nil,"target external rain can't be opened implicitly")
        assertEqual(savedWindow("snow","window",online:true),.pinOriginal("snow"),"unrelated unused rain choice remains untouched")
        assertEqual(savedWindow("rain","malformed"),nil,"only legal bundled source identifiers")
        var naturePreset=ScenePreset(name:"自然声",workspace:.sleep,sceneKey:"rain",
            independentKey:"ocean",layerKey:"creek",master:0.13,blend:0.84,sleepMinutes:93,fadeSeconds:15,dim:0.61)
        let naturalIdle=SavedNatureAudioPlan.resolve(naturePreset,playing:false,awaiting:false,requestedKey:nil)
        assertEqual(naturalIdle,SavedNatureAudioPlan(stage:.idle,primaryKey:"ocean",layerKey:"creek",blend:0.84),
                    "silent favorite selects only next independent source and blend")
        assertEqual(SavedNatureAudioPlan.resolve(naturePreset,playing:true,awaiting:false,requestedKey:"snow"),
                    SavedNatureAudioPlan(stage:.playing,primaryKey:"ocean",layerKey:"creek",blend:0.84),
                    "actual active request may explicitly choose the saved mix")
        assertEqual(SavedNatureAudioPlan.resolve(naturePreset,playing:false,awaiting:true,requestedKey:"snow"),
                    SavedNatureAudioPlan(stage:.held,primaryKey:"ocean",layerKey:"creek",blend:0.84),
                    "held stage remains held, not playing")
        assertEqual(SavedNatureAudioPlan.resolve(naturePreset,playing:true,awaiting:true,requestedKey:"snow"),nil,
                    "contradictory audio status rejected")
        assertEqual(SavedNatureAudioPlan.resolve(naturePreset,playing:true,awaiting:false,requestedKey:nil),nil,
                    "active command requires real existing source")
        assertEqual(SavedNatureAudioPlan.resolve(naturePreset,playing:false,awaiting:false,requestedKey:"snow"),nil,
                    "silent stale request rejected")
        naturePreset.independentKey=nil;naturePreset.layerKey="rain"
        assertEqual(SavedNatureAudioPlan.resolve(naturePreset,playing:false,awaiting:false,requestedKey:nil),
                    SavedNatureAudioPlan(stage:.idle,primaryKey:"rain",layerKey:"rain",blend:0.84),
                    "saved visual is the original recording fallback; configured duplicate preserved")
        naturePreset.sceneKey="external"
        assertEqual(SavedNatureAudioPlan.resolve(naturePreset,playing:false,awaiting:false,requestedKey:nil),nil,
                    "no unlicensed URL or arbitrary source can be selected")
        var savedNightPreset=ScenePreset(name:"夜间准备",workspace:.sleep,sceneKey:"snow",
            layerKey:"creek",master:0.13,blend:0.84,sleepMinutes:45,fadeSeconds:15,dim:0.61)
        let legacyNightPlan=SavedNightPreparation(savedNightPreset)!
        assertEqual(legacyNightPlan.minutes,45,"night-only plan actual saved duration")
        assertEqual(legacyNightPlan.fadeSeconds,15,"night-only plan actual saved fade")
        assertEqual(legacyNightPlan.autoDim,nil,"legacy missing auto dim is retained")
        assertEqual(legacyNightPlan.finalDim,nil,"legacy missing final dim is retained")
        assertEqual(legacyNightPlan.dimLead,nil,"legacy missing lead is retained")
        savedNightPreset.sleepAutoDim=false;savedNightPreset.sleepFinalDim=0.63;savedNightPreset.sleepDimLead=20
        let actualNightPlan=SavedNightPreparation(savedNightPreset)!
        assertEqual(actualNightPlan.autoDim,false,"explicit disabled automatic dim is a saved choice")
        assertEqual(actualNightPlan.finalDim,0.63,"valid saved final dim")
        assertEqual(actualNightPlan.dimLead,20,"valid saved lead")
        savedNightPreset.workspace = .focus
        assertEqual(SavedNightPreparation(savedNightPreset),nil,"focus favorite cannot supply a night plan")
        let externalSelected=AmbientVisualOnlyIntent(ownerKey:"focus",visualKey:"snow",independentKey:nil,
            requestedKey:"snow",configuredLayerKey:"fireplace",actualLayerKey:"fireplace",localSelected:true,
            onlineSelected:false,timer:visualOnlyTimer,revision:5,playing:true,awaitingResume:false)!
        assertEqual(externalSelected.allowsTarget("rain"),false,"never opens saved external movie through built-in visual-only action")
        assertEqual(externalSelected.allowsTarget("window"),true,"known other local built-in visual remains available")

        var source = AmbientSourceSelection()
        assertEqual(source.resolvedKey(visualKey:"rain"),"rain","default sound follows scenery")
        source.choose("creek")
        assertEqual(source.resolvedKey(visualKey:"snow"),"creek","independent sound retained across scenery")
        source.choose(nil)
        assertEqual(source.resolvedKey(visualKey:"snow"),"snow","restore linked environment")
        // Source labels must distinguish actual playback from current visuals
        // and next requested settings. They never synthesize another player.
        let mixActual=AmbientSourcePresentation(stage:.playing,primaryKey:"rain",secondaryKey:"fireplace")
        let configuredMix=AmbientBlendSetting(primaryKey:"snow",configuredLayerKey:"creek",blend:0.35,actual:mixActual)
        assertEqual(configuredMix.primaryKey,"snow","configured label does not borrow actual playing recording")
        assertEqual(configuredMix.secondaryKey,"creek","configured secondary does not borrow actual player")
        assertEqual(configuredMix.primaryShare,"65%","configured complementary primary share")
        assertEqual(configuredMix.secondaryShare,"35%","configured complementary secondary share")
        assertEqual(configuredMix.relation,.playingDifferent,"different actual playing sources explicitly distinguished")
        let matchedMix=AmbientBlendSetting(primaryKey:"rain",configuredLayerKey:"fireplace",blend:0.505,actual:mixActual)
        assertEqual(matchedMix.relation,.playingSame,"matching actual recordings not confused with actual loudness")
        assertEqual(matchedMix.primaryShare,"49%","complementary rounding remains one decision")
        assertEqual(matchedMix.secondaryShare,"51%","complementary rounding sums to 100")
        let singleMix=AmbientBlendSetting(primaryKey:"rain",configuredLayerKey:"rain",blend:0.35,actual:mixActual)
        assertEqual(singleMix.secondaryKey,nil,"duplicate configured layer never has a blend")
        assertEqual(singleMix.primaryShare,nil,"single configured source has no invented balance label")
        func blendLabel(_ value:Double,_ stage:AmbientSourcePresentation.Stage = .idle)->AmbientBlendSetting {
            AmbientBlendSetting(primaryKey:"rain",configuredLayerKey:"fireplace",blend:value,
                actual:AmbientSourcePresentation(stage:stage,primaryKey:"rain",secondaryKey:"fireplace"))
        }
        assertEqual(blendLabel(0).secondaryShare,"0%","real zero setting")
        assertEqual(blendLabel(1).secondaryShare,"100%","real full setting")
        assertEqual(blendLabel(0.005).secondaryShare,"<1%","tiny positive never claims zero")
        assertEqual(blendLabel(0.005).primaryShare,">99%","near full never claims 100")
        assertEqual(blendLabel(0.995).secondaryShare,">99%","near full secondary distinct from full")
        assertEqual(blendLabel(0.995).primaryShare,"<1%","positive primary distinct from zero")
        assertEqual(blendLabel(.nan).secondaryShare,"未知","invalid setting not invented")
        assertEqual(blendLabel(0.35).relation,.nextPlayback,"idle ratio is next playback configuration")
        assertEqual(blendLabel(0.35,.awaitingResume).relation,.pending,"pending ratio is not active playback")
        let sourcePlaying=AmbientSourcePresentation.resolve(visualKey:"snow",independentKey:nil,
            configuredLayerKey:"fireplace",requestedKey:"rain",playingLayerKey:"fireplace",playing:true,awaitingResume:false)
        assertEqual(sourcePlaying,AmbientSourcePresentation(stage:.playing,primaryKey:"rain",secondaryKey:"fireplace"),
                    "active sources do not follow a different visible background")
        assertEqual(AmbientSourcePresentation.resolve(visualKey:"snow",independentKey:"creek",
            configuredLayerKey:"fireplace",requestedKey:"rain",playingLayerKey:nil,playing:true,awaitingResume:false),
            AmbientSourcePresentation(stage:.playing,primaryKey:"rain",secondaryKey:nil),
            "a configured but unavailable secondary is not presented as playing")
        assertEqual(AmbientSourcePresentation.resolve(visualKey:"snow",independentKey:nil,
            configuredLayerKey:"fireplace",requestedKey:"rain",playingLayerKey:nil,playing:false,awaitingResume:true),
            AmbientSourcePresentation(stage:.awaitingResume,primaryKey:"rain",secondaryKey:"fireplace"),
            "interrupted requested source is pending not current visual playback")
        assertEqual(AmbientSourcePresentation.resolve(visualKey:"snow",independentKey:nil,
            configuredLayerKey:"fireplace",requestedKey:"rain",playingLayerKey:"fireplace",playing:false,awaitingResume:false),
            AmbientSourcePresentation(stage:.idle,primaryKey:"snow",secondaryKey:"fireplace"),
            "after stop only next visual-linked selection remains")
        assertEqual(AmbientSourcePresentation.resolve(visualKey:"snow",independentKey:"creek",
            configuredLayerKey:"creek",requestedKey:nil,playingLayerKey:nil,playing:false,awaitingResume:false),
            AmbientSourcePresentation(stage:.idle,primaryKey:"creek",secondaryKey:nil),
            "future independent selection deduplicates its configured layer")
        assertEqual(AmbientSourcePresentation.resolve(visualKey:"snow",independentKey:nil,
            configuredLayerKey:"fireplace",requestedKey:nil,playingLayerKey:"fireplace",playing:true,awaitingResume:false),
            AmbientSourcePresentation(stage:.playing,primaryKey:nil,secondaryKey:nil),
            "missing actual primary is not fabricated from background or layered preference")
        assertEqual(AmbientSourcePresentation.resolve(visualKey:"snow",independentKey:nil,
            configuredLayerKey:"rain",requestedKey:"rain",playingLayerKey:"rain",playing:true,awaitingResume:true),
            AmbientSourcePresentation(stage:.awaitingResume,primaryKey:"rain",secondaryKey:nil),
            "pending recovery wins over a transitional playing flag and deduplicates configuration")
        var studioSleep=SleepTimerState()
        studioSleep.start(minutes:30,at:midnight)
        assertEqual(studioSleep.duration,1800,"sleep studio records original duration")
        assertEqual(studioSleep.remainingFraction(at:midnight.addingTimeInterval(900)),0.5,"sleep ring reflects absolute deadline")
        assertEqual(studioSleep.remainingFraction(at:midnight.addingTimeInterval(1900)),0,"expired sleep ring is empty")
        studioSleep.cancel()
        assertEqual(studioSleep.duration,0,"cancel clears sleep presentation duration")
        assertEqual(SleepRoutine.clampedMinutes(-5),1,"sleep minimum")
        assertEqual(SleepRoutine.clampedMinutes(999),180,"sleep maximum")
        assertEqual(SleepRoutine.label(seconds:1799.1),"30:00","round remaining sleep seconds up")
        assertEqual(SleepRoutine.label(seconds:.nan),"00:00","nonfinite remains safe")
        assertEqual(SleepRoutine.displaySeconds(1799.1),1800,"spoken and visual sleep timer use identical rounded seconds")
        assertEqual(SleepRoutine.displaySeconds(.nan),0,"spoken sleep time rejects nonfinite values")
        assertEqual(SleepRoutine.displaySeconds(100_000),10_800,"spoken sleep time shares existing maximum")
        assertEqual(TimerAccessibilityText.duration(seconds:0),"0 秒","VoiceOver zero duration")
        assertEqual(TimerAccessibilityText.duration(seconds:59),"59 秒","VoiceOver seconds without colon ambiguity")
        assertEqual(TimerAccessibilityText.duration(seconds:60),"1 分钟 0 秒","VoiceOver whole minute")
        assertEqual(TimerAccessibilityText.duration(seconds:3661),"1 小时 1 分钟 1 秒","VoiceOver hour boundary")
        assertEqual(TimerAccessibilityText.duration(seconds:-1),"0 秒","VoiceOver invalid negative duration")
        assertEqual(FocusWorkspaceMode(rawValue:"sleep"),.sleep,"explicit independent sleep workspace")
        var scenePreset=ScenePreset(name:"  雨夜  ",workspace:.sleep,sceneKey:"rain",independentKey:"external",layerKey:"fireplace",
                                    master:1.5,blend:-0.4,sleepMinutes:999,fadeSeconds:99,dim:2)
        let safePreset=scenePreset.normalized()!
        assertEqual(safePreset.name,"雨夜","trimmed preset name")
        assertEqual(safePreset.master,1,"preset master clamps")
        assertEqual(safePreset.blend,0,"preset blend clamps")
        assertEqual(safePreset.sleepMinutes,180,"preset duration clamps")
        assertEqual(safePreset.fadeSeconds,30,"invalid fade falls back")
        assertEqual(safePreset.dim,0.65,"sleep dim display only, bounded")
        assertEqual(safePreset.independentKey,nil,"no arbitrary external source references")
        assertEqual(try JSONDecoder().decode(ScenePreset.self,from:JSONEncoder().encode(safePreset)),safePreset,"preset round-trip")
        scenePreset.sceneKey="file:///secret.mp4"
        assertEqual(scenePreset.normalized(),nil,"reject private path in preset source")
        assertEqual(ScenePreset.sanitize([safePreset,safePreset]).count,1,"duplicate saved identifiers removed")
        var dimPreset=safePreset
        dimPreset.sleepAutoDim=true;dimPreset.sleepFinalDim=2;dimPreset.sleepDimLead=2
        assertEqual(dimPreset.normalized()?.sleepFinalDim,0.85,"preset visual dim bounded")
        assertEqual(dimPreset.normalized()?.sleepDimLead,10,"invalid preset lead falls back")
        assertEqual(try JSONDecoder().decode(ScenePreset.self,from:JSONEncoder().encode(dimPreset.normalized()!)).sleepAutoDim,true,"optional dimming profile persisted")
        var legacyPresetJSON=try JSONSerialization.jsonObject(with:JSONEncoder().encode(safePreset)) as! [String:Any]
        legacyPresetJSON.removeValue(forKey:"sleepAutoDim")
        legacyPresetJSON.removeValue(forKey:"sleepFinalDim")
        legacyPresetJSON.removeValue(forKey:"sleepDimLead")
        let legacyPreset=try JSONDecoder().decode(ScenePreset.self,from:JSONSerialization.data(withJSONObject:legacyPresetJSON))
        assertEqual(legacyPreset.sleepAutoDim,nil,"older combinations decode without dimming fields")
        assertEqual(legacyPreset.rainLightKey,nil,"older favorite keeps prior rain lighting behavior")
        assertEqual(legacyPreset.rainIntensity,nil,"older favorite does not overwrite rain amount")
        assertEqual(legacyPreset.focusTrainJourney,nil,"older favorite does not override focus cabin")
        assertEqual(legacyPreset.sleepSnowBedroom,nil,"older favorite does not enable room")
        var framedRain=ScenePreset(name:"窗景测试",workspace:.focus,sceneKey:"rain",visualMode:.film)
        framedRain.rainLightKey="night";framedRain.rainIntensity=2;framedRain.focusTrainJourney=true
        let framedSafe=framedRain.normalized()!
        assertEqual(try JSONDecoder().decode(ScenePreset.self,from:JSONEncoder().encode(framedSafe)),framedSafe,"saved bundled rain style roundtrip")
        assertEqual(framedSafe.visualSelectionTitle.contains("夜色"),true,"existing preset card names chosen rain light")
        assertEqual(framedSafe.visualSelectionTitle.contains("列车窗景"),true,"existing preset card names cabin selection")
        framedRain.focusTrainJourney=false
        assertEqual(try JSONDecoder().decode(ScenePreset.self,from:JSONEncoder().encode(framedRain.normalized()!)).focusTrainJourney,false,"explicit full-view choice preserved distinct from legacy nil")
        framedRain.rainLightKey="file:///private.mp4";framedRain.rainIntensity=99;framedRain.sleepSnowBedroom=true
        let invalidAppearance=framedRain.normalized()!
        assertEqual(invalidAppearance.rainLightKey,nil,"never persist arbitrary external rain lighting value")
        assertEqual(invalidAppearance.rainIntensity,nil,"invalid rain amount does not invent a selection")
        assertEqual(invalidAppearance.sleepSnowBedroom,nil,"rain focus cannot carry a sleep room choice")
        framedRain.rainLightKey="overcast";framedRain.rainIntensity=1;framedRain.visualMode = .native
        assertEqual(framedRain.normalized()?.rainLightKey,nil,"native drawing has no photographic grading choice")
        assertEqual(framedRain.normalized()?.rainIntensity,1,"native rain amount remains applicable")
        framedRain.workspace = .sleep
        assertEqual(framedRain.normalized()?.focusTrainJourney,nil,"sleep preset cannot write focus cabin")
        var snowRoom=ScenePreset(name:"雪窗测试",workspace:.sleep,sceneKey:"snow",visualMode:.photo)
        snowRoom.sleepSnowBedroom=true;snowRoom.rainIntensity=2;snowRoom.rainLightKey="night";snowRoom.focusTrainJourney=true
        let snowSafe=snowRoom.normalized()!
        assertEqual(try JSONDecoder().decode(ScenePreset.self,from:JSONEncoder().encode(snowSafe)).sleepSnowBedroom,true,"explicit room setting roundtrip")
        assertEqual(snowSafe.visualSelectionTitle,"卧室雪夜窗景","room selection is labelled as saved window choice")
        assertEqual(snowSafe.rainLightKey,nil,"snow cannot write rain grading")
        assertEqual(snowSafe.rainIntensity,nil,"snow cannot write rain amount")
        assertEqual(snowSafe.focusTrainJourney,nil,"snow cannot write focus cabin")
        snowRoom.sleepSnowBedroom=false
        assertEqual(try JSONDecoder().decode(ScenePreset.self,from:JSONEncoder().encode(snowRoom.normalized()!)).sleepSnowBedroom,false,"explicit snow full scene distinct from nil")
        snowRoom.workspace = .focus
        assertEqual(snowRoom.normalized()?.sleepSnowBedroom,nil,"focus preset cannot write a sleep room choice")

        assertEqual(ScenePresetCatalog.curated.filter {$0.workspace == .sleep}.count,3,"curated sleep routines")
        assertEqual(ScenePresetCatalog.curated.filter {$0.workspace == .focus}.count,3,"curated focus soundscapes")
        let suite="FocusHavenPresetTests-"+UUID().uuidString
        let testDefaults=UserDefaults(suiteName:suite)!
        defer {testDefaults.removePersistentDomain(forName:suite)}
        let savedStore=ScenePresetStore(defaults:testDefaults)
        assertEqual(savedStore.save(safePreset),true,"save custom soundscape")
        let reloadedPresets=ScenePresetStore(defaults:testDefaults)
        assertEqual(reloadedPresets.saved,[safePreset],"persisted preset survives a new store")
        do {
            var updated=safePreset
            updated.master=0.31
            assertEqual(reloadedPresets.replaceReviewed(safePreset,with:updated,expected:[safePreset]),true,
                        "reviewed favorite replaces same entry")
            assertEqual(ScenePresetStore(defaults:testDefaults).saved,[updated],"reviewed favorite persists without duplicate")
            assertEqual(reloadedPresets.replaceReviewed(safePreset,with:updated,expected:[safePreset]),false,
                        "stale original favorite cannot replace")
            var renamed=updated;renamed.name="different"
            assertEqual(reloadedPresets.replaceReviewed(updated,with:renamed,expected:[updated]),false,
                        "replacement cannot rename")
            var moved=updated;moved.workspace = .focus
            assertEqual(reloadedPresets.replaceReviewed(updated,with:moved,expected:[updated]),false,
                        "replacement cannot switch workspace")
            var otherID=updated;otherID.id=UUID()
            assertEqual(reloadedPresets.replaceReviewed(updated,with:otherID,expected:[updated]),false,
                        "replacement cannot change identity")
            assertEqual(reloadedPresets.replaceReviewed(updated,with:safePreset,expected:[updated]),true,
                        "explicit reverse keeps initial entry")
            assertEqual(reloadedPresets.save(renamed),true,"new current record stored by original save")
            assertEqual(reloadedPresets.replaceReviewed(safePreset,with:updated,expected:[safePreset]),false,
                        "intervening collection mutation rejects stale review")
            assertEqual(reloadedPresets.save(safePreset),true,"restore original fixture record")
            let bytes=testDefaults.data(forKey:"ambient.presets.v1")
            testDefaults.set(Data([1,2,3]),forKey:"ambient.presets.v1")
            assertEqual(reloadedPresets.replaceReviewed(safePreset,with:updated,expected:[safePreset]),false,
                        "damaged persisted favorites are not overwritten")
            assertEqual(testDefaults.data(forKey:"ambient.presets.v1"),Data([1,2,3]),"damaged data unchanged")
            testDefaults.set(bytes,forKey:"ambient.presets.v1")
            var another=safePreset;another.id=UUID();another.name="another favorite"
            assertEqual(reloadedPresets.save(another),true,"second original favorite")
            let order=[another,safePreset]
            assertEqual(reloadedPresets.saved,order,"actual original collection order")
            assertEqual(reloadedPresets.replaceReviewed(safePreset,with:updated,expected:order),true,
                        "review modifies only one favorite at its original position")
            assertEqual(ScenePresetStore(defaults:testDefaults).saved,[another,updated],
                        "other favorite and original position survive reload")
            assertEqual(reloadedPresets.replaceReviewed(updated,with:safePreset,expected:[another,updated]),true,
                        "explicit reviewed return preserves other favorite")
            let staleStore=ScenePresetStore(defaults:testDefaults)
            assertEqual(reloadedPresets.replaceReviewed(safePreset,with:updated,expected:order),true,
                        "actual new store mutation")
            assertEqual(staleStore.replaceReviewed(safePreset,with:updated,expected:order),false,
                        "stale independent store cannot overwrite newer persisted record")
            assertEqual(reloadedPresets.replaceReviewed(updated,with:safePreset,expected:[another,updated]),true,
                        "restore exact fixture identity")
            reloadedPresets.remove(id:another.id)
        }
        reloadedPresets.remove(id:safePreset.id)
        assertEqual(ScenePresetStore(defaults:testDefaults).saved.isEmpty,true,"remove custom preset persists")
        var programFocus=FocusSession()
        programFocus.start(at:midnight)
        let activeProgramFocus=programFocus
        assertEqual(FocusProgram.deep.start(&programFocus,at:midnight.addingTimeInterval(15)),false,"running focus cannot be replaced")
        assertEqual(programFocus,activeProgramFocus,"blocked routine preserves active state")
        programFocus.pause(at:midnight.addingTimeInterval(30))
        assertEqual(FocusProgram.deep.requiresConfirmation(programFocus,at:midnight.addingTimeInterval(40)),true,"paused progress requires deliberate reset")
        let totalBefore=programFocus.focusSeconds(on:midnight,asOf:midnight.addingTimeInterval(40),calendar:calendar)
        assertEqual(FocusProgram.deep.start(&programFocus,at:midnight.addingTimeInterval(50)),true,"explicit deep focus starts")
        assertEqual(programFocus.focusMinutes,50,"deep focus duration")
        assertEqual(programFocus.breakMinutes,10,"deep short break")
        assertEqual(programFocus.focusSeconds(on:midnight,asOf:midnight.addingTimeInterval(50),calendar:calendar),totalBefore,"routine start keeps recorded focus")
        assertEqual(programFocus.displaySeconds(at:midnight.addingTimeInterval(50)),3000,"deep focus deadline")
        var afterRest=FocusSession()
        afterRest.configure(focus:1,rest:5,countdown:1,at:midnight)
        afterRest.start(at:midnight)
        _=afterRest.advanceIfDue(at:midnight.addingTimeInterval(60),inForeground:true)
        assertEqual(afterRest.phase,.rest,"completed focus prepares break")
        assertEqual(FocusProgram.deep.start(&afterRest,at:midnight.addingTimeInterval(61)),true,"explicit new routine can begin after completed round")
        assertEqual(afterRest.phase,.focus,"new focus routine begins focus instead of old break")
        assertEqual(afterRest.displaySeconds(at:midnight.addingTimeInterval(61)),3000,"new focus phase duration")
        var sprintFocus=FocusSession()
        assertEqual(FocusProgram.sprint.start(&sprintFocus,at:midnight),true,"fresh sprint starts")
        assertEqual(sprintFocus.mode,.countdown,"sprint countdown mode")
        assertEqual(sprintFocus.displaySeconds(at:midnight),900,"15 minute sprint")
        assertEqual(FocusProgram.cleanedIntention("  复习错题  "),"复习错题","intention is trimmed")
        assertEqual(FocusProgram.cleanedIntention("  "),nil,"blank intention omitted")
        let dimDeadline=midnight.addingTimeInterval(1800)
        assertEqual(SleepWindDownPolicy.firstDimmingUpdate(deadline:dimDeadline,now:midnight,enabled:true,foreground:true,fadeMinutes:10),midnight.addingTimeInterval(1200),"no periodic dim wake during steady sleep")
        assertEqual(SleepWindDownPolicy.firstDimmingUpdate(deadline:dimDeadline,now:midnight.addingTimeInterval(1300),enabled:true,foreground:true,fadeMinutes:10),midnight.addingTimeInterval(1300),"inside fade follows actual time")
        assertEqual(SleepWindDownPolicy.firstDimmingUpdate(deadline:dimDeadline,now:midnight,enabled:true,foreground:true,fadeMinutes:999),midnight.addingTimeInterval(1200),"invalid preference retains 10 minute fallback")
        assertEqual(SleepWindDownPolicy.firstDimmingUpdate(deadline:dimDeadline,now:midnight,enabled:false,foreground:true,fadeMinutes:10),nil,"disabled dimming has no rendering schedule")
        assertEqual(SleepWindDownPolicy.firstDimmingUpdate(deadline:dimDeadline,now:midnight,enabled:true,foreground:false,fadeMinutes:10),nil,"inactive app has no dim rendering schedule")
        assertEqual(SleepWindDownPolicy.firstDimmingUpdate(deadline:dimDeadline,now:dimDeadline,enabled:true,foreground:true,fadeMinutes:10),nil,"expired dim rendering never reschedules")
        assertEqual(SleepWindDownPolicy.firstDimmingUpdate(deadline:nil,now:midnight,enabled:true,foreground:true,fadeMinutes:10),nil,"no sleep deadline has no dim schedule")
        do {
            let preview=SleepWindDownPolicy.finalPreview(base:0.2,final:0.8,enabled:true,fadeMinutes:10,idle:true,owner:true)
            assertEqual(preview,SleepWindDownVisual(stage:.ready,dim:0.8),"actual end opacity, preview is never completed")
            assertEqual(SleepWindDownPolicy.finalPreview(base:0.2,final:0.8,enabled:true,fadeMinutes:10,idle:false,owner:true),nil,"active night refuses preview")
            assertEqual(SleepWindDownPolicy.finalPreview(base:0.2,final:0.8,enabled:true,fadeMinutes:10,idle:true,owner:false),nil,"lost owner refuses preview")
            assertEqual(SleepWindDownPolicy.finalPreview(base:0.2,final:0.8,enabled:false,fadeMinutes:10,idle:true,owner:true),nil,"disabled automatic dim refuses preview")
            assertEqual(SleepWindDownPolicy.finalPreview(base:0.6,final:0.5,enabled:true,fadeMinutes:10,idle:true,owner:true),nil,"no artificial brightening")
            assertEqual(SleepWindDownPolicy.finalPreview(base:0.2,final:.nan,enabled:true,fadeMinutes:10,idle:true,owner:true),nil,"invalid input cannot preview")
            assertEqual(SleepWindDownPolicy.finalPreview(base:0.2,final:0.9,enabled:true,fadeMinutes:10,idle:true,owner:true)?.dim,0.85,"same actual opacity cap")
        }
        let dimReady=SleepWindDownPolicy.visual(base:0.2,final:0.8,enabled:true,fadeMinutes:10,remaining:nil,completed:false)
        assertEqual(dimReady,SleepWindDownVisual(stage:.ready,dim:0.2),"opening sleep space does not auto-darken")
        let dimEarly=SleepWindDownPolicy.visual(base:0.2,final:0.8,enabled:true,fadeMinutes:10,remaining:900,completed:false)
        assertEqual(dimEarly,SleepWindDownVisual(stage:.resting,dim:0.2),"before final ten minutes dim stays baseline")
        let dimHalf=SleepWindDownPolicy.visual(base:0.2,final:0.8,enabled:true,fadeMinutes:10,remaining:300,completed:false)
        assertEqual(dimHalf.stage,.dimming,"actual deadline enters wind-down")
        assertEqual(abs(dimHalf.dim-0.5)<0.00001,true,"smooth dim halfway")
        let dimEnd=SleepWindDownPolicy.visual(base:0.2,final:0.8,enabled:true,fadeMinutes:10,remaining:nil,completed:true)
        assertEqual(dimEnd,SleepWindDownVisual(stage:.finished,dim:0.8),"natural completion preserves calming dim")
        let noDim=SleepWindDownPolicy.visual(base:0.4,final:0.8,enabled:false,fadeMinutes:10,remaining:0,completed:true)
        assertEqual(noDim.dim,0.4,"user opt-out honored")
        assertEqual(SleepWindDownPolicy.visual(base:0.6,final:0.1,enabled:true,fadeMinutes:10,remaining:50,completed:false).dim,0.6,"never brighten while winding down")
        assertEqual(SleepWindDownPolicy.visual(base:0,final:10,enabled:true,fadeMinutes:10,remaining:0,completed:false).dim,0.85,"app dim upper bound")
        // Equal or lower final opacity does not make the room brighten or
        // schedule an invisible transition. The user's enabled choice stays.
        for (base,final) in [(0.65,0.50),(0.60,0.60),(0.65,0.10),(0.60,Double.nan)] {
            assertEqual(SleepWindDownPolicy.hasEffectiveDimming(base:base,final:final,enabled:true),false,"constant normalized range has no real transition")
            assertEqual(SleepWindDownPolicy.firstDimmingUpdate(deadline:dimDeadline,now:midnight.addingTimeInterval(1750),
                enabled:true,foreground:true,fadeMinutes:10,base:base,final:final),nil,"constant range does not schedule invisible periodic updates")
            assertEqual(SleepWindDownPolicy.isDimming(base:base,final:final,enabled:true,fadeMinutes:10,remaining:50),false,"no false dimming clock stage")
            let constant=SleepWindDownPolicy.visual(base:base,final:final,enabled:true,fadeMinutes:10,remaining:50,completed:false)
            assertEqual(constant,SleepWindDownVisual(stage:.resting,dim:base),"constant normalized background remains at chosen opacity")
            assertEqual(SleepWindDownPolicy.visual(base:base,final:final,enabled:true,fadeMinutes:10,remaining:nil,completed:true).dim,base,"natural completion keeps original no-brightening behavior")
        }
        assertEqual(SleepWindDownPolicy.hasEffectiveDimming(base:0.65,final:0.8,enabled:false),false,"explicit opt-out remains independent")
        assertEqual(SleepWindDownPolicy.hasEffectiveDimming(base:1.0,final:0.65,enabled:true),false,"compare canonical bounded amounts")
        assertEqual(SleepWindDownPolicy.hasEffectiveDimming(base:0.65,final:0.66,enabled:true),true,"small actual difference remains enabled")
        assertEqual(SleepWindDownPolicy.isDimming(base:0.24,final:0.78,enabled:true,fadeMinutes:10,remaining:601),false,"no false early transition")
        assertEqual(SleepWindDownPolicy.isDimming(base:0.24,final:0.78,enabled:true,fadeMinutes:10,remaining:600),true,"real onset")
        assertEqual(SleepWindDownPolicy.isDimming(base:0.24,final:0.78,enabled:true,fadeMinutes:10,remaining:0),false,"already due is not ongoing dimming")
        assertEqual(SleepWindDownPolicy.visual(base:0.24,final:0.78,enabled:true,fadeMinutes:10,remaining:0,completed:false),
                    SleepWindDownVisual(stage:.resting,dim:0.78),"due opacity preserved without false completion")
        var dimTimelineTimer=SleepTimerState()
        dimTimelineTimer.start(minutes:15,at:midnight)
        let dimTimelineOriginal=dimTimelineTimer
        let effectiveTimeline=SleepTimelineProjection(timer:dimTimelineTimer,completedAt:nil,draftMinutes:15,
            autoDim:true,dimLead:20,quietLead:5,fadeSeconds:30,manualQuiet:false,restored:false,baseDim:0.24,finalDim:0.78)
        let constantTimeline=SleepTimelineProjection(timer:dimTimelineTimer,completedAt:nil,draftMinutes:15,
            autoDim:true,dimLead:20,quietLead:5,fadeSeconds:30,manualQuiet:false,restored:false,baseDim:0.60,finalDim:0.50)
        assertEqual(effectiveTimeline.boundaries.flatMap(\.events),[.start,.dim,.quiet,.fade,.stop],"actual positive dim range retains five events")
        assertEqual(constantTimeline.boundaries.flatMap(\.events),[.start,.quiet,.fade,.stop],"no fake dim event in the active schedule")
        assertEqual(constantTimeline.boundaries.map(\.date),effectiveTimeline.boundaries.map(\.date),"other original dates remain unchanged even when start and dim coincide")
        assertEqual(constantTimeline.dimMayBeHidden,false,"no fictitious dim to hide")
        assertEqual(dimTimelineTimer,dimTimelineOriginal,"visual-only projection cannot alter original sleep clock")
        let effectiveStage=SleepWindDownPolicy.isDimming(base:0.24,final:0.78,enabled:true,fadeMinutes:20,remaining:500)
        let constantStage=SleepWindDownPolicy.isDimming(base:0.60,final:0.50,enabled:true,fadeMinutes:20,remaining:500)
        assertEqual(SleepNightJourneyStage.resolve(active:true,completed:false,remaining:500,quiet:false,dimming:effectiveStage,fadeSeconds:30),.dimming,"actual enabled dim can be displayed")
        assertEqual(SleepNightJourneyStage.resolve(active:true,completed:false,remaining:500,quiet:false,dimming:constantStage,fadeSeconds:30),.listening,"constant actual background remains truthful listening")
        assertEqual(SleepNightJourneyStage.resolve(active:true,completed:false,remaining:20,quiet:true,dimming:constantStage,fadeSeconds:30),.fading,"independent actual fade and black window still take precedence")
        assertEqual(SleepWindDownPolicy.curtainVisible(enabled:true,completedAt:midnight,dismissedAt:nil),true,"new completed event may display curtain")
        assertEqual(SleepWindDownPolicy.curtainVisible(enabled:true,completedAt:midnight,dismissedAt:midnight),false,"dismissed event never repeats")
        assertEqual(SleepWindDownPolicy.curtainVisible(enabled:false,completedAt:midnight,dismissedAt:nil),false,"curtain requires opt-in")
        // Pause cue is a projection of the current presentation's own
        // real accepted single-countdown pause, never idle or an old owner.
        var pauseCabinTest=FocusSession()
        pauseCabinTest.changeMode(.countdown,at:midnight)
        pauseCabinTest.configure(focus:25,rest:5,countdown:25,at:midnight)
        assertEqual(TrainPauseReflectionPolicy.canArm(session:pauseCabinTest,at:midnight,owner:true),false,"idle cannot arm pause reflection")
        pauseCabinTest.start(at:midnight)
        assertEqual(TrainPauseReflectionPolicy.canArm(session:pauseCabinTest,at:midnight.addingTimeInterval(2),owner:true),true,"current actual running pause allowed")
        assertEqual(TrainPauseReflectionPolicy.canArm(session:pauseCabinTest,at:midnight.addingTimeInterval(2),owner:false),false,"no normal foreground owner")
        pauseCabinTest.pause(at:midnight.addingTimeInterval(3))
        let actualPauseCabin=pauseCabinTest
        assertEqual(TrainPauseReflectionPolicy.visible(paused:actualPauseCabin,current:pauseCabinTest,owner:true),true,"own exact actual pause")
        assertEqual(TrainPauseReflectionPolicy.visible(paused:nil,current:pauseCabinTest,owner:true),false,"restored or external pause cannot invent this presentation receipt")
        assertEqual(TrainPauseReflectionPolicy.visible(paused:actualPauseCabin,current:pauseCabinTest,owner:false),false,"quiet or invalid visual owner suppresses pause reflection")
        pauseCabinTest.start(at:midnight.addingTimeInterval(10))
        assertEqual(TrainPauseReflectionPolicy.visible(paused:actualPauseCabin,current:pauseCabinTest,owner:true),false,"actual resumed timer invalidates old pause")
        for (w,h) in [(440.0,956.0),(956.0,440.0)] {
            let pauseCabinRegions=TrainPauseReflectionPolicy.regions(width:w,height:h)
            assertEqual(pauseCabinRegions.count,2,"two actual symmetric warm trim regions")
            if let opening=TrainJourneyPolicy.aperture(width:w,height:h) {
                for region in pauseCabinRegions {
                    assertEqual(region.x+region.width<opening.x || region.x>opening.x+opening.width,true,"pause light never enters original rain aperture")
                    assertEqual(region.y>=opening.y && region.y+region.height<=opening.y+opening.height,true,"bounded original trim")
                }
            }
        }
        assertEqual(TrainPauseReflectionPolicy.regions(width:0,height:956).isEmpty,true,"invalid cabin geometry cannot render cue")
        // The local sill is derived only from the original global dim
        // projection, and its geometry cannot cover the original window.
        let sillRestingVisual=SleepWindDownPolicy.visual(base:0.24,final:0.78,enabled:true,fadeMinutes:5,remaining:301,completed:false)
        let sillDimmingVisual=SleepWindDownPolicy.visual(base:0.24,final:0.78,enabled:true,fadeMinutes:5,remaining:150,completed:false)
        let sillFinishedVisual=SleepWindDownPolicy.visual(base:0.24,final:0.78,enabled:true,fadeMinutes:5,remaining:nil,completed:true)
        assertEqual(SleepWindDownPolicy.sillAttenuation(visual:sillRestingVisual,base:0.24,final:0.78,enabled:true,eligible:true),0,"no extra light change before real fade")
        let sillHalf=SleepWindDownPolicy.sillAttenuation(visual:sillDimmingVisual,base:0.24,final:0.78,enabled:true,eligible:true)
        assertEqual(abs(sillHalf-0.21)<0.0001,true,"same existing eased global dim sample")
        assertEqual(SleepWindDownPolicy.sillAttenuation(visual:sillFinishedVisual,base:0.24,final:0.78,enabled:true,eligible:true),0.42,"bounded actual completed shade")
        assertEqual(SleepWindDownPolicy.sillAttenuation(visual:sillDimmingVisual,base:0.24,final:0.78,enabled:false,eligible:true),0,"disabled original dim adds no sill attenuation")
        assertEqual(SleepWindDownPolicy.sillAttenuation(visual:sillDimmingVisual,base:0.24,final:0.78,enabled:true,eligible:false),0,"quiet/static/reduced motion or nonbedroom adds no sill attenuation")
        assertEqual(SleepWindDownPolicy.sillAttenuation(visual:sillDimmingVisual,base:0.78,final:0.24,enabled:true,eligible:true),0,"constant effective global dim adds no local change")
        for (width,height,composition) in [(440.0,956.0,SnowBedroomPolicy.Composition.windowAbove),(956.0,440.0,.windowBeside),(1024.0,1366.0,.original)] {
            if let opening=SnowBedroomPolicy.aperture(width:width,height:height,composition:composition),
               let sill=SnowBedroomPolicy.sillRegion(width:width,height:height,composition:composition) {
                assertEqual(sill.y>opening.y+opening.height,true,"extra dim never enters existing exterior")
                assertEqual(sill.x>=opening.x && sill.x+sill.width<=opening.x+opening.width,true,"local gradient stays within sill")
                assertEqual(sill.y+sill.height<=height,true,"actual viewport contains entire gradient")
            } else {fatalError("actual tested bedroom viewport must have a sill")}
        }
        assertEqual(SnowBedroomPolicy.sillRegion(width:0,height:956,composition:.windowAbove),nil,"invalid viewport cannot draw local light")
        // The receipt represents the true scheduled cutoff, never a measured
        // stop time or an inferred history. Pending requests/players and an
        // unreconciled expired timer all fail closed.
        let stopReceiptDeadline=midnight
        let stopReceiptIdle=SleepTimerState()
        func stopReceiptProbe(completed:Date?,dismissed:Date?=nil,revision:UInt64=17,
                              timer:SleepTimerState=SleepTimerState(),requested:Bool=false,
                              released:Bool=true,safety:Bool=false)->SleepStopReceipt? {
            SleepStopReceipt.resolve(completedAt:completed,dismissedAt:dismissed,revision:revision,
                timer:timer,hasPlaybackRequest:requested,playersReleased:released,safetyStopped:safety)
        }
        let originalStopReceipt=stopReceiptProbe(completed:stopReceiptDeadline)
        assertEqual(originalStopReceipt?.scheduledCutoff,stopReceiptDeadline,"receipt uses original scheduled cutoff only")
        assertEqual(originalStopReceipt?.revision,UInt64(17),"original completion revision")
        assertEqual(stopReceiptProbe(completed:stopReceiptDeadline,timer:stopReceiptIdle),originalStopReceipt,"idle projection does not change receipt")
        assertEqual(stopReceiptProbe(completed:nil),nil,"no genuine natural completion")
        assertEqual(stopReceiptProbe(completed:stopReceiptDeadline,dismissed:stopReceiptDeadline),nil,"already restored event cannot reopen receipt")
        assertEqual(stopReceiptProbe(completed:stopReceiptDeadline,requested:true),nil,"playing or held request must invalidate receipt")
        assertEqual(stopReceiptProbe(completed:stopReceiptDeadline,released:false),nil,"actual AV teardown must finish")
        assertEqual(stopReceiptProbe(completed:stopReceiptDeadline,safety:true),nil,"safety stop is not natural completion")
        var stopReceiptActive=SleepTimerState()
        stopReceiptActive.start(minutes:1,at:midnight)
        assertEqual(stopReceiptProbe(completed:stopReceiptDeadline,timer:stopReceiptActive),nil,"active or expired unreconciled cutoff never gives receipt")
        assertEqual(stopReceiptProbe(completed:stopReceiptDeadline,revision:18)==originalStopReceipt,false,"equal cutoff from changed revision rejects stale receipt")
        var eyesTimer=SleepTimerState()
        assertEqual(SleepClosedEyesPolicy.canEnter(timer:eyesTimer,at:midnight,hasStopAction:false),false,"idle cannot hide a nonexistent active countdown")
        eyesTimer.start(minutes:1,at:midnight)
        assertEqual(SleepClosedEyesPolicy.canEnter(timer:eyesTimer,at:midnight,hasStopAction:true),true,"explicit actual active cutoff and safe stop")
        assertEqual(SleepClosedEyesPolicy.canEnter(timer:eyesTimer,at:midnight,hasStopAction:false),false,"safe stop must remain available")
        assertEqual(SleepClosedEyesPolicy.canEnter(timer:eyesTimer,at:midnight.addingTimeInterval(60),hasStopAction:true),false,"actual cutoff wins over stale hide action")
        assertEqual(SleepClosedEyesPolicy.showsReadout(closedEyes:false,curtainVisible:false),true,"ordinary existing timer remains")
        assertEqual(SleepClosedEyesPolicy.showsReadout(closedEyes:true,curtainVisible:false),false,"closed eyes removes readout")
        assertEqual(SleepClosedEyesPolicy.showsReadout(closedEyes:false,curtainVisible:true),false,"natural curtain has original priority")
        assertEqual(SleepClosedEyesPolicy.showsReadout(closedEyes:true,curtainVisible:true),false,"natural curtain also overrides hidden readout")
        do {
            assertEqual(SleepLightsOutPolicy.canEnter(timer:eyesTimer,at:midnight,hasStopAction:true,ownerActive:true,blocked:false),true,"real user-owned active night can turn out lights")
            assertEqual(SleepLightsOutPolicy.canEnter(timer:eyesTimer,at:midnight,hasStopAction:true,ownerActive:false,blocked:false),false,"inactive or foreign owner cannot turn out lights")
            assertEqual(SleepLightsOutPolicy.canEnter(timer:eyesTimer,at:midnight,hasStopAction:false,ownerActive:true,blocked:false),false,"real stop is necessary")
            assertEqual(SleepLightsOutPolicy.canEnter(timer:eyesTimer,at:midnight,hasStopAction:true,ownerActive:true,blocked:true),false,"curtain or native editor owns presentation")
            assertEqual(SleepLightsOutPolicy.canEnter(timer:eyesTimer,at:midnight.addingTimeInterval(60),hasStopAction:true,ownerActive:true,blocked:false),false,"true expiry takes priority")
            let appointment=SleepBlackoutAppointment(timer:eyesTimer,revision:7,at:midnight,
                lightsOut:true,closedEyes:false,curtainVisible:false,ownerActive:true,playing:true,hasScheduledStop:true)
            assertEqual(appointment?.deadline,eyesTimer.deadline,"blackout displays only the actual scheduled stop")
            assertEqual(appointment?.revision,7,"blackout appointment belongs to actual schedule revision")
            assertEqual(SleepBlackoutAppointment(timer:eyesTimer,revision:8,at:midnight.addingTimeInterval(1),
                lightsOut:true,closedEyes:false,curtainVisible:false,ownerActive:true,playing:true,hasScheduledStop:true)==appointment,false,
                "new revision invalidates appointment evidence even with same absolute deadline")
            for flags in [[false,false,false,true,true,true],[true,true,false,true,true,true],
                          [true,false,true,true,true,true],[true,false,false,false,true,true],
                          [true,false,false,true,false,true],[true,false,false,true,true,false]] {
                assertEqual(SleepBlackoutAppointment(timer:eyesTimer,revision:7,at:midnight,
                    lightsOut:flags[0],closedEyes:flags[1],curtainVisible:flags[2],ownerActive:flags[3],
                    playing:flags[4],hasScheduledStop:flags[5]),nil,
                    "ordinary, closed-eye, natural, foreign, held/safety and missing scheduled Stop must not show appointment")
            }
            assertEqual(SleepBlackoutAppointment(timer:SleepTimerState(),revision:7,at:midnight,
                lightsOut:true,closedEyes:false,curtainVisible:false,ownerActive:true,playing:true,hasScheduledStop:true),nil,
                "untimed has no invented scheduled stop")
            assertEqual(SleepBlackoutAppointment(timer:eyesTimer,revision:7,at:midnight.addingTimeInterval(60),
                lightsOut:true,closedEyes:false,curtainVisible:false,ownerActive:true,playing:true,hasScheduledStop:true),nil,
                "due deadline is not a surviving appointment")
            for closed in [false,true] {
                assertEqual(SleepLightsOutPolicy.showsScene(lightsOut:true,curtainVisible:false),false,"temporary blackout removes scene")
                assertEqual(SleepLightsOutPolicy.showsReadout(lightsOut:true,closedEyes:closed,curtainVisible:false),false,"temporary blackout removes either readout")
                assertEqual(SleepLightsOutPolicy.showsScene(lightsOut:false,curtainVisible:false),true,"explicit restore permits original scene")
                assertEqual(SleepLightsOutPolicy.showsReadout(lightsOut:false,closedEyes:closed,curtainVisible:false),!closed,"restores exact prior closed-eye choice")
                assertEqual(SleepLightsOutPolicy.showsScene(lightsOut:false,curtainVisible:true),false,"natural curtain supersedes restoration")
                assertEqual(SleepLightsOutPolicy.showsReadout(lightsOut:false,closedEyes:closed,curtainVisible:true),false,"natural curtain supersedes any readout")
            }
        }
        do {
            let untimedTimer=SleepTimerState()
            func appointmentAllowed(_ timer:SleepTimerState?=nil,minutes:Int=30,fade:Int=30,lead:Int=5,
                                    playing:Bool=true,held:Bool=false,audible:Bool=true,stable:Bool=true,
                                    owner:Bool=true,blocked:Bool=false)->Bool {
                SleepUntimedAppointmentPolicy.permits(timer:timer ?? untimedTimer,minutes:minutes,fadeSeconds:fade,quietLead:lead,
                    playing:playing,awaitingResume:held,positiveMaster:audible,stable:stable,ownerActive:owner,blocked:blocked)
            }
            assertEqual(appointmentAllowed(),true,"explicit stable currently playing untimed request")
            assertEqual(appointmentAllowed(eyesTimer),false,"actual existing schedule cannot be replaced")
            assertEqual(appointmentAllowed(playing:false),false,"silent state never creates sound")
            assertEqual(appointmentAllowed(held:true),false,"held recovery cannot be scheduled here")
            assertEqual(appointmentAllowed(audible:false),false,"zero or unknown master is not offered")
            assertEqual(appointmentAllowed(stable:false),false,"retiring, changed or masked playback is not authorized")
            assertEqual(appointmentAllowed(owner:false),false,"actual inactive or old cover")
            assertEqual(appointmentAllowed(blocked:true),false,"untimed black and other covered states")
            assertEqual(appointmentAllowed(minutes:1,fade:60,lead:0),false,"immediate fade cannot promise steady current sound")
            assertEqual(appointmentAllowed(minutes:5,lead:5),false,"immediately hidden night window is not a retained view")
            assertEqual(appointmentAllowed(minutes:0),false,"invalid duration does not become a timer")
            assertEqual(SleepUntimedRestPolicy.mayEnter(timer:untimedTimer,awaitingResume:false,ownerActive:true,blocked:false),true,"explicit idle rest can show no timer")
            assertEqual(SleepUntimedRestPolicy.mayEnter(timer:untimedTimer,awaitingResume:true,ownerActive:true,blocked:false),false,"cannot enter while recovery awaits")
            assertEqual(SleepUntimedRestPolicy.mayEnter(timer:untimedTimer,awaitingResume:false,ownerActive:false,blocked:false),false,"foreign/inactive owner cannot enter")
            assertEqual(SleepUntimedRestPolicy.mayEnter(timer:untimedTimer,awaitingResume:false,ownerActive:true,blocked:true),false,"quiet or curtain has priority")
            assertEqual(SleepUntimedRestPolicy.mayDisplay(timer:untimedTimer,blocked:false),true,"ordinary untimed playback or exception can remain visible")
            assertEqual(SleepUntimedRestPolicy.mayDisplay(timer:eyesTimer,blocked:false),false,"real later cutoff restores ordinary controls without changing it")
            assertEqual(SleepUntimedRestPolicy.mayDisplay(timer:untimedTimer,blocked:true),false,"owner loss or blocked presentation restores old controls")
            assertEqual(SleepUntimedRestPolicy.mayDarken(timer:untimedTimer,awaitingResume:false,ownerActive:true,sitting:true,completed:false),true,"untimed blackout only within actual no-cutoff sitting")
            assertEqual(SleepUntimedRestPolicy.mayDarken(timer:eyesTimer,awaitingResume:false,ownerActive:true,sitting:true,completed:false),false,"real new cutoff supersedes untimed blackout")
            assertEqual(SleepUntimedRestPolicy.mayDarken(timer:untimedTimer,awaitingResume:true,ownerActive:true,sitting:true,completed:false),false,"pending system recovery supersedes temporary appearance")
            assertEqual(SleepUntimedRestPolicy.mayDarken(timer:untimedTimer,awaitingResume:false,ownerActive:false,sitting:true,completed:false),false,"inactive owner cannot darken")
            assertEqual(SleepUntimedRestPolicy.mayDarken(timer:untimedTimer,awaitingResume:false,ownerActive:true,sitting:false,completed:false),false,"not another ordinary preparation mode")
            assertEqual(SleepUntimedRestPolicy.mayDarken(timer:untimedTimer,awaitingResume:false,ownerActive:true,sitting:true,completed:true),false,"real completed state takes priority")
            let oldUntimedStop=AmbientPlaybackControlIntent(revision:100,timer:untimedTimer,playing:true,awaitingResume:false)
            assertEqual(oldUntimedStop.permits(currentRevision:101,timer:eyesTimer,playing:true,awaitingResume:false,at:midnight),false,"stale untimed action cannot stop newer scheduled sound")
        }
        do {
            let pending=SleepClosedEyesAudioNotice.resolve(closedEyes:true,curtainVisible:false,output:.awaitingSystem)
            assertEqual(pending?.title,"环境音暂停 · 等待系统","actual pending recommendation only")
            assertEqual(pending?.accessibilityExplanation,AmbientOutputPresentation.awaitingSystem.title,"truthful accessible reason")
            let safety=AmbientSafetyStopNotice(cause:.systemResumeNotPermitted,cancelledSleepSchedule:true)
            let stopped=SleepClosedEyesAudioNotice.resolve(closedEyes:true,curtainVisible:false,output:.safetyStopped(safety))
            assertEqual(stopped?.title,"已安全停声 · 定时已取消","actual timed safety stop explains real cancellation")
            assertEqual(stopped?.accessibilityExplanation,safety.title,"actual system rejection reason")
            let untimed=AmbientSafetyStopNotice(cause:.outputUnavailable,cancelledSleepSchedule:false)
            assertEqual(SleepClosedEyesAudioNotice.resolve(closedEyes:true,curtainVisible:false,output:.safetyStopped(untimed))?.title,
                        "已安全停声","untimed safety stop never claims a cancelled schedule")
            assertEqual(SleepClosedEyesAudioNotice.resolve(closedEyes:true,curtainVisible:false,output:.silent),nil,"ordinary manual or natural stop is not an exception")
            assertEqual(SleepClosedEyesAudioNotice.resolve(closedEyes:true,curtainVisible:false,output:.playing(.unknown)),nil,"configured playing or zero remains playing")
            assertEqual(SleepClosedEyesAudioNotice.resolve(closedEyes:false,curtainVisible:false,output:.awaitingSystem),nil,"normal readout already owns sound status")
            assertEqual(SleepClosedEyesAudioNotice.resolve(closedEyes:true,curtainVisible:true,output:.safetyStopped(safety)),nil,"natural completion curtain always wins")
        }
        assertEqual(eyesTimer.deadline,midnight.addingTimeInterval(60),"readout policy does not alter original real cutoff")
        var nightWindow = SleepNightWindowState()
        let nightDeadline = midnight.addingTimeInterval(600)
        let nightBoundary = midnight.addingTimeInterval(480)
        assertEqual(SleepNightWindowState.leadOptions,[0,2,5,10,15],"night window offers bounded options")
        assertEqual(SleepNightWindowState.normalizedLead(Int.max),0,"invalid night settings default off")
        assertEqual(nightWindow.nextBoundaryDelay(deadline:nil,leadMinutes:2,now:midnight),nil,"idle state schedules no visual wake")
        assertEqual(nightWindow.nextBoundaryDelay(deadline:nightDeadline,leadMinutes:0,now:midnight),nil,"disabled night window schedules nothing")
        assertEqual(nightWindow.nextBoundaryDelay(deadline:nightDeadline,leadMinutes:2,now:nightBoundary.addingTimeInterval(-0.5)),0.5,"visual boundary shares the absolute sleep deadline")
        nightWindow.reconcile(deadline:nightDeadline,completedAt:nil,leadMinutes:2,now:nightBoundary.addingTimeInterval(-0.5))
        assertEqual(nightWindow.visible,false,"background stays visible before the boundary")
        nightWindow.reconcile(deadline:nightDeadline,completedAt:nil,leadMinutes:2,now:nightBoundary)
        assertEqual(nightWindow.visible,true,"black window begins at the boundary")
        assertEqual(nightWindow.nextBoundaryDelay(deadline:nightDeadline,leadMinutes:2,now:nightBoundary),nil,"never produce zero-delay wake loop")
        nightWindow.restore(deadline:nightDeadline)
        nightWindow.reconcile(deadline:nightDeadline,completedAt:nil,leadMinutes:10,now:nightDeadline.addingTimeInterval(-5))
        assertEqual(nightWindow.visible,false,"restore exempts this deadline despite preference changes")
        assertEqual(nightWindow.nextBoundaryDelay(deadline:nightDeadline,leadMinutes:2,now:midnight),nil,"restored session needs no visual wake")
        nightWindow.reconcile(deadline:nightDeadline,completedAt:nil,leadMinutes:2,now:nightDeadline.addingTimeInterval(90))
        assertEqual(nightWindow.visible,false,"resuming after cutoff honors prior restore")
        nightWindow.reset()
        let shortDeadline = midnight.addingTimeInterval(60)
        nightWindow.reconcile(deadline:shortDeadline,completedAt:nil,leadMinutes:15,now:midnight)
        assertEqual(nightWindow.visible,true,"short session inside lead enters immediately")
        nightWindow.reconcile(deadline:nil,completedAt:shortDeadline,leadMinutes:15,now:shortDeadline)
        assertEqual(nightWindow.visible,true,"natural completion does not flash scenic background")
        nightWindow.restore(deadline:shortDeadline)
        nightWindow.reconcile(deadline:nil,completedAt:shortDeadline,leadMinutes:15,now:shortDeadline)
        assertEqual(nightWindow.visible,false,"restoration also removes retained black after cutoff")
        nightWindow.reset()
        nightWindow.reconcile(deadline:nightDeadline,completedAt:nil,leadMinutes:2,now:nightDeadline.addingTimeInterval(120))
        assertEqual(nightWindow.visible,true,"late wake still reconciles the same session")
        nightWindow.reconcile(deadline:nil,completedAt:nightDeadline,leadMinutes:0,now:nightDeadline)
        assertEqual(nightWindow.visible,false,"turning off at completion restores scenery")
        nightWindow.reconcile(deadline:nil,completedAt:nightDeadline,leadMinutes:2,now:nightDeadline)
        assertEqual(nightWindow.visible,false,"completed session never starts a new blackout")
        nightWindow.reset()
        assertEqual(nightWindow.visible,false,"manual stop or fresh timer clears prior presentation")
        assertEqual(SleepNightJourneyStage.resolve(active:false,completed:false,remaining:0,quiet:true,dimming:false,fadeSeconds:30),.ready,"opening quiet sleep does not start a journey")
        assertEqual(SleepNightJourneyStage.resolve(active:true,completed:false,remaining:300,quiet:false,dimming:false,fadeSeconds:30),.listening,"normal listening")
        assertEqual(SleepNightJourneyStage.resolve(active:true,completed:false,remaining:100,quiet:false,dimming:true,fadeSeconds:30),.dimming,"dimming follows the real remaining time")
        assertEqual(SleepNightJourneyStage.resolve(active:true,completed:false,remaining:100,quiet:true,dimming:true,fadeSeconds:30),.quiet,"black window supersedes dimming")
        assertEqual(SleepNightJourneyStage.resolve(active:true,completed:false,remaining:30,quiet:true,dimming:true,fadeSeconds:30),.fading,"fade status follows the audio lead")
        assertEqual(SleepNightJourneyStage.resolve(active:false,completed:true,remaining:0,quiet:true,dimming:true,fadeSeconds:30),.finished,"cutoff supersedes fade")

        let blended=AmbientMixGains.make(master:0.8,blend:0.25,sleepGain:0.5,hasDistinctSecondary:true)
        assertEqual(abs(blended.primary-0.3)<0.000001,true,"primary gain respects total volume and sleep fade")
        assertEqual(abs(blended.secondary-0.1)<0.000001,true,"secondary gain respects mix fraction and sleep fade")
        assertEqual(AmbientMixGains.make(master:1,blend:0.5,sleepGain:1,hasDistinctSecondary:false),
                    AmbientMixGains(primary:1,secondary:0),"duplicate or absent layer does not double playback")
        assertEqual(AmbientMixGains.make(master:1,blend:0.3,sleepGain:0,hasDistinctSecondary:true),
                    AmbientMixGains(primary:0,secondary:0),"sleep cutoff silences both layers")
        assertEqual(AmbientMixGains.make(master:2,blend:-1,sleepGain:2,hasDistinctSecondary:true),
                    AmbientMixGains(primary:1,secondary:0),"invalid bounds cannot exceed master gain")
        assertEqual(AmbientMixGains.make(master:.nan,blend:.nan,sleepGain:1,hasDistinctSecondary:true),
                    AmbientMixGains(primary:0,secondary:0),"nonfinite levels are safe")
        assertEqual(AmbientStereoBalanceChoice.center.pan,0,"original centered pan")
        assertEqual(AmbientStereoBalanceChoice.left.pan,Float(-0.16),"bounded subtle left balance")
        assertEqual(AmbientStereoBalanceChoice.right.pan,Float(0.16),"bounded subtle right balance")
        assertEqual(AmbientStereoBalanceChoice.permits(primaryChannels:2,secondaryChannels:2,outputChannels:2,routeVerified:true,mono:false),true,"verified actual stereo pair can offer balance")
        assertEqual(AmbientStereoBalanceChoice.permits(primaryChannels:1,secondaryChannels:2,outputChannels:2,routeVerified:true,mono:false),false,"mono recording not accepted")
        assertEqual(AmbientStereoBalanceChoice.permits(primaryChannels:2,secondaryChannels:1,outputChannels:2,routeVerified:true,mono:false),false,"both actual recordings must be stereo")
        assertEqual(AmbientStereoBalanceChoice.permits(primaryChannels:2,secondaryChannels:2,outputChannels:1,routeVerified:true,mono:false),false,"mono output cannot authorize")
        assertEqual(AmbientStereoBalanceChoice.permits(primaryChannels:2,secondaryChannels:2,outputChannels:0,routeVerified:true,mono:false),false,"unknown output channels fail closed")
        assertEqual(AmbientStereoBalanceChoice.permits(primaryChannels:2,secondaryChannels:2,outputChannels:6,routeVerified:true,mono:false),false,"unverified surround balance is not stereo")
        assertEqual(AmbientStereoBalanceChoice.permits(primaryChannels:2,secondaryChannels:2,outputChannels:2,routeVerified:false,mono:false),false,"unverified route cannot authorize")
        assertEqual(AmbientStereoBalanceChoice.permits(primaryChannels:2,secondaryChannels:2,outputChannels:2,routeVerified:true,mono:true),false,"system Mono always wins")
        // Audition is an ephemeral mask over the real original gains, not
        // normalization or a second sound request. Check every envelope.
        for envelope in [0.0,0.25,1.0] {
            let original=AmbientMixGains.make(master:0.36,blend:0.35,sleepGain:envelope,hasDistinctSecondary:true)
            assertEqual(AmbientAuditionChoice.mixed.gains(original),original,"restoring audition keeps original targets")
            assertEqual(AmbientAuditionChoice.primary.gains(original),
                        AmbientMixGains(primary:original.primary,secondary:0),"primary audition cannot boost")
            assertEqual(AmbientAuditionChoice.secondary.gains(original),
                        AmbientMixGains(primary:0,secondary:original.secondary),"secondary audition cannot boost")
        }
        let auditionBase=AmbientMixGains.make(master:0.36,blend:0.35,sleepGain:1,hasDistinctSecondary:true)
        var auditionTimer=SleepTimerState()
        assertEqual(AmbientAuditionChoice.permits(timer:auditionTimer,now:base,fadeSeconds:30,
                    gentleOnset:false,base:auditionBase),true,"untimed steady dual request qualifies")
        auditionTimer.start(minutes:1,at:base)
        for (offset,allowed) in [(29.9,true),(30.0,false),(30.1,false),(60.0,false),(61.0,false)] {
            assertEqual(AmbientAuditionChoice.permits(timer:auditionTimer,now:base.addingTimeInterval(offset),
                        fadeSeconds:30,gentleOnset:false,base:auditionBase),allowed,"original fade/cutoff revokes audition")
        }
        assertEqual(AmbientAuditionChoice.permits(timer:auditionTimer,now:base.addingTimeInterval(59),
                    fadeSeconds:0,gentleOnset:false,base:auditionBase),true,"zero fade permits steady until hard cutoff")
        assertEqual(AmbientAuditionChoice.permits(timer:auditionTimer,now:base.addingTimeInterval(60),
                    fadeSeconds:0,gentleOnset:false,base:auditionBase),false,"zero fade still never outlives cutoff")
        assertEqual(AmbientAuditionChoice.permits(timer:auditionTimer,now:base,
                    fadeSeconds:30,gentleOnset:true,base:auditionBase),false,"gentle onset cannot be overridden")
        assertEqual(AmbientAuditionChoice.permits(timer:auditionTimer,now:base,
                    fadeSeconds:30,gentleOnset:false,base:AmbientMixGains(primary:0,secondary:0.3)),false,"one zero source is not a distinct audible pair")
        assertEqual(AmbientOutputCategory.resolve([]),.unknown,"no known current system port")
        assertEqual(AmbientOutputCategory.resolve([.wiredHeadphones]),.wiredHeadphones,"explicit wired headphone type")
        assertEqual(AmbientOutputCategory.resolve([.builtInSpeaker]),.builtInSpeaker,"actual device speaker")
        assertEqual(AmbientOutputCategory.resolve([.externalDevice]),.externalDevice,"Bluetooth/external transport never assumes headphones")
        assertEqual(AmbientOutputCategory.resolve([.builtInSpeaker,.externalDevice]),.multiple,"multiple actual ports do not imply a single output")
        assertEqual(AmbientOutputPresentation.resolve(playing:false,awaitingResume:false,output:.externalDevice),.silent,"silent never displays last route")
        assertEqual(AmbientOutputPresentation.resolve(playing:false,awaitingResume:true,output:.wiredHeadphones),.awaitingSystem,"interrupted playback has no promise of same output")
        assertEqual(AmbientOutputPresentation.resolve(playing:true,awaitingResume:true,output:.builtInSpeaker),.awaitingSystem,"pending system intent is not actual playback")
        assertEqual(AmbientOutputPresentation.resolve(playing:true,awaitingResume:false,output:.unknown),.playing(.unknown),"truthful unknown while actual player runs")
        let causes:[AmbientSafetyStopNotice.Cause]=[.outputUnavailable,.systemResumeNotPermitted,.originalOutputUnverified,.mediaServicesReset]
        for cause in causes {
            for cancelled in [false,true] {
                let notice=AmbientSafetyStopNotice(cause:cause,cancelledSleepSchedule:cancelled)
                assertEqual(AmbientOutputPresentation.resolve(playing:false,awaitingResume:false,output:.externalDevice,safetyStop:notice),
                            .safetyStopped(notice),"an established safety stop may explain current silence")
                assertEqual(AmbientOutputPresentation.resolve(playing:true,awaitingResume:false,output:.unknown,safetyStop:notice),
                            .playing(.unknown),"real new playback takes precedence over any old explanation")
                assertEqual(AmbientOutputPresentation.resolve(playing:false,awaitingResume:true,output:.wiredHeadphones,safetyStop:notice),
                            .awaitingSystem,"an actual pending request is not a completed safety stop")
                assertEqual(notice.title.contains("助眠定时已取消"),cancelled,"only actually cleared schedule is mentioned")
                assertEqual(notice.title.contains("已安全停止"),true,"explanation never promises automatic restart")
            }
        }
        let headphones=AmbientOutputIdentity(ports:["Headphones|original"])!
        let speaker=AmbientOutputIdentity(ports:["BuiltInSpeaker|phone"])!
        assertEqual(AmbientOutputIdentity(ports:[]),nil,"unknown route cannot authorise playback")
        assertEqual(AmbientOutputIdentity(ports:["b","a"]),AmbientOutputIdentity(ports:["a","b"]),"output ordering is not identity")
        assertEqual(headphones.permitsPlayback(on:speaker),false,"no automatic speaker fallback")
        assertEqual(headphones.permitsPlayback(on:nil),false,"unverified post-activation route cannot play")
        assertEqual(headphones.permitsPlayback(on:headphones),true,"same original output may play")
        var interruption = AmbientInterruptionState()
        assertEqual(interruption.end(shouldResume:true,sleepExpired:false,observedOutput:headphones),.ignore,"no unsolicited resume")
        interruption.begin(wasRequested:false,output:headphones)
        assertEqual(interruption.isAwaitingResume,false,"inactive audio stays inactive")
        interruption.begin(wasRequested:true,output:headphones)
        interruption.begin(wasRequested:true,output:speaker)
        assertEqual(interruption.interruptedOutput,headphones,"duplicate deactivation never replaces safe original output")
        assertEqual(interruption.end(shouldResume:true,sleepExpired:false,observedOutput:headphones),.resume,"permitted interruption end")
        assertEqual(interruption.end(shouldResume:true,sleepExpired:false,observedOutput:headphones),.ignore,"resume once")
        interruption.begin(wasRequested:true,output:headphones)
        assertEqual(interruption.end(shouldResume:false,sleepExpired:false,observedOutput:headphones),.stop,"system denies resume")
        interruption.begin(wasRequested:true,output:headphones)
        assertEqual(interruption.end(shouldResume:true,sleepExpired:true,observedOutput:headphones),.stop,"expired sleep never resumes")
        interruption.begin(wasRequested:true,output:headphones)
        assertEqual(interruption.end(shouldResume:true,sleepExpired:false,observedOutput:speaker),.stop,"route loss before recommendation fails closed")
        interruption.begin(wasRequested:true,output:nil)
        assertEqual(interruption.end(shouldResume:true,sleepExpired:false,observedOutput:headphones),.stop,"unknown original route denies automatic playback")
        interruption.begin(wasRequested:true,output:headphones)
        assertEqual(interruption.end(shouldResume:true,sleepExpired:false,observedOutput:nil),.resume,"inactive unknown route may attempt activation; post-activation must match")
        interruption.begin(wasRequested:true,output:headphones)
        interruption.cancel()
        assertEqual(interruption.end(shouldResume:true,sleepExpired:false,observedOutput:headphones),.ignore,"user stop and route loss cancel pending resume")
        let loop=AmbientLoopBookmark(sceneKey:"rain",seconds:17)
        assertEqual(loop.position(for:"rain",duration:10),7,"same loop resumes at original position modulo duration")
        assertEqual(loop.position(for:"snow",duration:10),nil,"newly selected scene never reuses another loop position")
        assertEqual(loop.position(for:"rain",duration:0),nil,"invalid duration cannot seek")
        var customizableSleep = SleepTimerState()
        customizableSleep.start(minutes: 1, at: midnight)
        let sleepDeadlineSnapshot = customizableSleep.deadline
        let halfway = midnight.addingTimeInterval(30)
        assertEqual(customizableSleep.gain(at: halfway, fadeSeconds: 60), 0.5, "custom 60-second fade")
        assertEqual(customizableSleep.gain(at: halfway, fadeSeconds: 0), 1, "immediate-stop no premature fading")
        assertEqual(customizableSleep.gain(at: midnight.addingTimeInterval(60), fadeSeconds: 0), 0, "immediate-stop at deadline")
        assertEqual(SleepTimerState.permitsAutomaticPlayback(deadline: sleepDeadlineSnapshot, at: halfway), true, "prior deadline permits continuation")
        assertEqual(customizableSleep.completionDeadline(at: halfway), nil, "sleep not completed before deadline")
        assertEqual(customizableSleep.completionDeadline(at: midnight.addingTimeInterval(60)), sleepDeadlineSnapshot,
                    "exact deadline is the completion event")
        assertEqual(customizableSleep.completionDeadline(at: midnight.addingTimeInterval(900)), sleepDeadlineSnapshot,
                    "late interruption callback preserves original completion event")
        customizableSleep.cancel()
        assertEqual(customizableSleep.completionDeadline(at: midnight.addingTimeInterval(900)), nil,
                    "manual cancellation cannot produce a completion event")
        assertEqual(SleepTimerState.permitsAutomaticPlayback(deadline: sleepDeadlineSnapshot, at: midnight.addingTimeInterval(60)), false, "expired captured deadline forbids scene restart after cleanup")
        assertEqual(SleepTimerState.permitsAutomaticPlayback(deadline: nil, at: midnight.addingTimeInterval(61)), true, "manual new playback has no prior deadline")
        var timingPresets = FocusSession()
        assertEqual(timingPresets.allowedPresetMinutes, 1...180, "focus preset bounds")
        assertEqual(timingPresets.acceptsPreset(25), false, "current preset is a no-op")
        assertEqual(timingPresets.acceptsPreset(181), false, "focus out-of-bounds rejected")
        timingPresets.start(at: midnight)
        assertEqual(timingPresets.acceptsPreset(45), false, "running timer cannot change duration")
        timingPresets.pause(at: midnight.addingTimeInterval(5))
        assertEqual(timingPresets.acceptsPreset(45), true, "paused alternate preset accepted")
        timingPresets.changeMode(.countdown, at: midnight.addingTimeInterval(5))
        assertEqual(timingPresets.allowedPresetMinutes, 1...240, "countdown preset bounds")
        assertEqual(timingPresets.additionalPresetMinutes.contains(150), true, "exam countdown preset")
        timingPresets.changeMode(.stopwatch, at: midnight.addingTimeInterval(6))
        assertEqual(timingPresets.allowedPresetMinutes, nil, "stopwatch has no duration")
        assertEqual(timingPresets.acceptsPreset(30), false, "stopwatch rejects presets")
        var assignment = StudyTask(title: "物理作业")
        assertEqual(TaskFilter.today.includes(assignment, on: midnight, calendar: calendar), true, "undated task visible")
        assignment.dueDate = midnight.addingTimeInterval(-86400)
        assignment.subject = .physics
        assignment.important = true
        assertEqual(assignment.isOverdue(on: midnight, calendar: calendar), true, "overdue task")
        assertEqual(TaskFilter.today.includes(assignment, on: midnight, calendar: calendar), true, "overdue task included")
        assignment.toggleCompletion(at: midnight)
        assertEqual(assignment.isOverdue(on: midnight, calendar: calendar), false, "done task not overdue")
        assertEqual(TaskFilter.today.includes(assignment, on: midnight, calendar: calendar), true, "today completed retained")
        assertEqual(TaskFilter.today.includes(assignment, on: midnight.addingTimeInterval(86400), calendar: calendar), false, "older completion not in today")
        assignment.toggleCompletion(at: midnight)
        assignment.dueDate = midnight.addingTimeInterval(86400)
        assertEqual(TaskFilter.upcoming.includes(assignment, on: midnight, calendar: calendar), true, "future deadline")
        assertEqual(TaskFilter.today.includes(assignment, on: midnight, calendar: calendar), false, "future not today")
        assignment.toggleCompletion(at: midnight)
        assertEqual(TaskFilter.today.includes(assignment, on: midnight, calendar: calendar), true, "future assignment completed early appears today")
        assertEqual(assignment.validEstimatedMinutes, nil, "legacy task no estimate")
        var workloadTask = StudyTask(title: "语文练习")
        workloadTask.estimatedMinutes = 25
        assertEqual(workloadTask.remainingEstimatedSeconds(focusedSeconds: 600), 900, "estimate minus focused seconds")
        assertEqual(workloadTask.remainingEstimatedSeconds(focusedSeconds: 2000), 0, "overrun does not become negative")
        workloadTask.toggleCompletion(at: midnight)
        assertEqual(workloadTask.remainingEstimatedSeconds(focusedSeconds: 0), 0, "done assignment excluded from workload")
        workloadTask.toggleCompletion(at: midnight)
        var early = StudyTask(title: "明天物理")
        early.dueDate = midnight.addingTimeInterval(86400)
        var priority = StudyTask(title: "周末数学")
        priority.dueDate = midnight.addingTimeInterval(3*86400)
        priority.important = true
        let manual = [workloadTask, priority, early]
        assertEqual(StudyTaskSort.manual.ordered(manual).map { $0.id }, manual.map { $0.id }, "manual order preserved")
        assertEqual(StudyTaskSort.deadline.ordered(manual).map { $0.id }, [early.id, priority.id, workloadTask.id], "deadline order, undated last")
        assertEqual(StudyTaskSort.priority.ordered(manual).first?.id, priority.id, "important tasks first")
        let workload = StudyWorkload(tasks: manual, session: FocusSession(), at: midnight)
        assertEqual(workload.remainingMinutes, 25, "estimated workload total")
        assertEqual(workload.unestimatedTasks, 2, "unknown estimates not counted as zero")
        let oldTask = try JSONDecoder().decode(StudyTask.self, from: JSONEncoder().encode(early))
        assertEqual(oldTask.estimatedMinutes, nil, "optional estimate decodes old data")
        workloadTask.estimatedMinutes = -10
        assertEqual(workloadTask.validEstimatedMinutes, nil, "invalid estimate not accepted")
        assignment.estimatedMinutes = 40
        let assignmentData = try JSONEncoder().encode(assignment)
        let assignmentDecoded = try JSONDecoder().decode(StudyTask.self, from: assignmentData)
        assertEqual(assignmentDecoded, assignment, "task metadata persistence")
        var categoryPhysics = StudyTask(title: "物理")
        categoryPhysics.subject = .physics
        let categoryUnclassified = StudyTask(title: "未分类")
        let vanished = UUID()
        let startPrevious = midnight.addingTimeInterval(-30)
        var buckets = FocusSession()
        buckets.changeMode(.stopwatch, at: startPrevious)
        buckets.selectTask(categoryPhysics.id, at: startPrevious)
        buckets.start(at: startPrevious)
        buckets.selectTask(categoryUnclassified.id, at: midnight.addingTimeInterval(30))
        buckets.selectTask(vanished, at: midnight.addingTimeInterval(45))
        buckets.selectTask(nil, at: midnight.addingTimeInterval(65))
        let end = midnight.addingTimeInterval(90)
        let todayBuckets = Dictionary(uniqueKeysWithValues: buckets.subjectBreakdown(tasks: [categoryPhysics, categoryUnclassified], asOf: end, calendar: calendar).map { ($0.bucket, $0.seconds) })
        assertEqual(todayBuckets[.subject(.physics)], 30, "subject duration splits at midnight")
        assertEqual(todayBuckets[.unclassified], 15, "unclassified interval retained")
        assertEqual(todayBuckets[.deletedTask], 20, "deleted interval retained")
        assertEqual(todayBuckets[.noTask], 25, "active unlinked interval retained")
        assertEqual(todayBuckets.values.reduce(0,+), buckets.focusSeconds(on: midnight, asOf: end, calendar: calendar), "subjects sum to actual daily time")
        let weekBuckets = Dictionary(uniqueKeysWithValues: buckets.subjectBreakdown(tasks: [categoryPhysics, categoryUnclassified], days: 7, asOf: end, calendar: calendar).map { ($0.bucket, $0.seconds) })
        assertEqual(weekBuckets[.subject(.physics)], 60, "weekly includes previous day part")
        assertEqual(buckets.taskTotals(asOf: end)[categoryPhysics.id], 60, "single pass task totals")
        categoryPhysics.subject = .chemistry
        assertEqual(buckets.subjectBreakdown(tasks: [categoryPhysics, categoryUnclassified], asOf: end, calendar: calendar).contains { $0.bucket == .subject(.chemistry) }, true, "current subject classification")
        var tracking = FocusSession()
        tracking.configure(focus: 2, rest: 1, countdown: 1, at: midnight)
        let taskA = UUID(), taskB = UUID()
        tracking.selectTask(taskA, at: midnight)
        tracking.start(at: midnight)
        tracking.selectTask(taskB, at: midnight.addingTimeInterval(30))
        assertEqual(tracking.displaySeconds(at: midnight.addingTimeInterval(30)), 90, "task switch preserves timer deadline")
        assertEqual(tracking.taskSeconds(for: taskA, asOf: midnight.addingTimeInterval(60)), 30, "old task fixed interval")
        assertEqual(tracking.taskSeconds(for: taskB, asOf: midnight.addingTimeInterval(60)), 30, "new task starts at selection")
        assertEqual(tracking.reconcile(at: midnight.addingTimeInterval(150)), true, "timer finishes at original deadline")
        assertEqual(tracking.taskSeconds(for: taskB, asOf: midnight.addingTimeInterval(150)), 90, "task time capped at deadline")
        tracking.start(at: midnight.addingTimeInterval(150))
        tracking.selectTask(taskA, at: midnight.addingTimeInterval(180))
        assertEqual(tracking.taskSeconds(for: taskA, asOf: midnight.addingTimeInterval(180)), 30, "rest not attributed")
        assertEqual(tracking.focusSeconds(on: midnight, asOf: midnight.addingTimeInterval(180), calendar: calendar), 120, "task attribution preserves daily total")
        let trackingEncoded = try JSONEncoder().encode(tracking)
        let trackingDecoded = try JSONDecoder().decode(FocusSession.self, from: trackingEncoded)
        assertEqual(trackingDecoded, tracking, "task attribution persists")
        var cycle = FocusSession()
        cycle.configure(focus: 1, rest: 1, countdown: 1, at: midnight)
        cycle.configurePomodoro(longBreak: 2, rounds: 2, autoAdvance: false)
        cycle.start(at: midnight)
        assertEqual(cycle.advanceIfDue(at: midnight.addingTimeInterval(60), inForeground: true), true, "first focus complete")
        assertEqual(cycle.phase, .rest, "first short rest")
        assertEqual(cycle.isRunning, false, "default no auto transition")
        assertEqual(cycle.cycleProgress, 1, "one cycle complete")
        cycle.skipRest(at: midnight.addingTimeInterval(61))
        assertEqual(cycle.phase, .focus, "skip short rest")
        cycle.start(at: midnight.addingTimeInterval(62))
        assertEqual(cycle.advanceIfDue(at: midnight.addingTimeInterval(122), inForeground: true), true, "second focus")
        assertEqual(cycle.phase, .longRest, "configured long break")
        assertEqual(cycle.duration, 120, "long break duration")
        assertEqual(cycle.cycleProgress, 2, "full set")
        cycle.skipRest(at: midnight.addingTimeInterval(123))
        assertEqual(cycle.cycleProgress, 0, "new group")
        cycle.configurePomodoro(longBreak: 2, rounds: 2, autoAdvance: true)
        cycle.start(at: midnight.addingTimeInterval(150))
        assertEqual(cycle.advanceIfDue(at: midnight.addingTimeInterval(210), inForeground: true), true, "foreground auto transition")
        assertEqual(cycle.isRunning, true, "auto start rest")
        assertEqual(cycle.phase, .rest, "auto short break")
        assertEqual(cycle.advanceIfDue(at: midnight.addingTimeInterval(500), inForeground: true), true, "late resume")
        assertEqual(cycle.isRunning, false, "avoid unattended cycle")
        assertEqual(cycle.phase, .focus, "resume next phase manually")
        cycle.start(at: midnight.addingTimeInterval(550))
        assertEqual(cycle.advanceIfDue(at: midnight.addingTimeInterval(610), inForeground: false), true, "background completion")
        assertEqual(cycle.isRunning, false, "background cannot auto start")
        assertEqual(MusicBarPresentation.resolve(immersive:true,summaryOnly:false,authorized:true,hasEntry:true),.full,"actual authorized fullscreen track keeps full music controls")
        assertEqual(MusicBarPresentation.resolve(immersive:true,summaryOnly:false,authorized:true,hasEntry:false),.compactUnavailable,"authorized empty fullscreen retains a smaller truthful status")
        assertEqual(MusicBarPresentation.resolve(immersive:true,summaryOnly:false,authorized:false,hasEntry:true),.compactUnavailable,"unauthorized stale queue must not show a track")
        assertEqual(MusicBarPresentation.resolve(immersive:true,summaryOnly:false,authorized:false,hasEntry:false),.compactUnavailable,"unconnected fullscreen shows compact access only")
        assertEqual(MusicBarPresentation.resolve(immersive:false,summaryOnly:false,authorized:false,hasEntry:false),.full,"normal workspace keeps original detailed connection")
        assertEqual(MusicBarPresentation.resolve(immersive:true,summaryOnly:true,authorized:true,hasEntry:true),.summary,"pure fullscreen always keeps the read-only actual track summary")
        assertEqual(MusicBarPresentation.resolve(immersive:true,summaryOnly:true,authorized:false,hasEntry:false),.summary,"pure unconnected stays noninteractive")
        assertEqual(PlaybackProgress(current: .nan, duration: 200), nil, "unknown playback time is omitted")
        assertEqual(PlaybackProgress(current: 30, duration: .infinity), nil, "live or invalid duration omitted")
        assertEqual(PlaybackProgress(current: 30, duration: nil), nil, "missing duration does not fabricate")
        assertEqual(ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:true,foreground:true,needsTime:true),true,"visible foreground readout remains live")
        assertEqual(ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:false,foreground:true,needsTime:true),false,"covered running presenter pauses its display schedule")
        assertEqual(ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:true,foreground:false,needsTime:true),false,"inactive app readout must not poll")
        assertEqual(ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:true,foreground:true,needsTime:false),false,"idle fixed readout needs no ticks")
        let dynamicWindow=WindowScenePreference(quiet:false,still:false)
        let stillWindow=dynamicWindow.selecting(.still)
        assertEqual(dynamicWindow.choice,.dynamic,"default visible dynamic mode")
        assertEqual(stillWindow,WindowScenePreference(quiet:false,still:true),"direct still selects only existing flags")
        let coveredStill=stillWindow.selecting(.quiet)
        assertEqual(coveredStill,WindowScenePreference(quiet:true,still:true),"quick quiet remembers prior photo setting")
        assertEqual(coveredStill.choice,.quiet,"manual black has presentation priority")
        assertEqual(coveredStill.selecting(.still),stillWindow,"direct quiet to still restores photo without dynamic")
        assertEqual(coveredStill.selecting(.dynamic),dynamicWindow,"direct quiet to dynamic clears only two flags")
        let coveredDynamic=dynamicWindow.selecting(.quiet)
        assertEqual(coveredDynamic,WindowScenePreference(quiet:true,still:false),"quick quiet preserves prior dynamic")
        assertEqual(coveredDynamic.selecting(.still),stillWindow,"direct quiet to still from dynamic")
        assertEqual(coveredStill.selecting(.quiet),coveredStill,"repeated quiet cannot erase remembered still")
        assertEqual(BackgroundRenderBudget.sceneMode(quiet:true,still:stillWindow.still),.hidden,"automatic black wins even if visible preference is still")
        assertEqual(BackgroundRenderBudget.sceneMode(quiet:false,still:stillWindow.still),.still,"automatic restore reads original current preference")
        assertEqual(BackgroundRenderBudget.sceneMode(quiet:false,still:false),.dynamic,"default remains original dynamic")
        assertEqual(BackgroundRenderBudget.sceneMode(quiet:false,still:true),.still,"explicit photo-only selection")
        assertEqual(BackgroundRenderBudget.sceneMode(quiet:true,still:true),.hidden,"quiet wins without overwriting still preference")
        assertEqual(BackgroundRenderBudget.sceneMode(quiet:false,still:true,visible:false),.hidden,"covered still scene is hidden")
        assertEqual(BackgroundRenderBudget.sceneMode(quiet:false,still:false,visible:false),.hidden,"covered dynamic scene is hidden")
        assertEqual(BackgroundRenderBudget.sceneLayersAllowed(quiet:false),true,"normal scene allowed")
        assertEqual(BackgroundRenderBudget.sceneLayersAllowed(quiet:true),false,"quiet removes all photo video and weather layers")
        assertEqual(BackgroundRenderBudget.sceneLayersAllowed(quiet:false,visible:false),false,"covered online scene prohibited")
        assertEqual(BackgroundRenderBudget.sceneLayersAllowed(quiet:true,visible:false),false,"quiet and covered scene prohibited")
        assertEqual(BackgroundRenderBudget.videoAllowed(active:true,reduceMotion:false,economy:false,lowPower:false,thermalPressure:false),true,"normal video allowed")
        assertEqual(BackgroundRenderBudget.videoAllowed(active:false,reduceMotion:false,economy:false,lowPower:false,thermalPressure:false),false,"background decoder released")
        assertEqual(BackgroundRenderBudget.videoAllowed(active:true,reduceMotion:false,economy:true,lowPower:false,thermalPressure:false),false,"economy decoder released")
        assertEqual(BackgroundRenderBudget.videoAllowed(active:true,reduceMotion:false,economy:false,lowPower:false,thermalPressure:true),false,"thermal pressure decoder released")
        // These are selection/policy statements only, never fake first-frame
        // readiness. Every decoder prohibition must follow the existing gate.
        func sourceStrip(_ scene:String="rain",quiet:Bool=false,still:Bool=false,local:Bool=false,
                         localAvailable:Bool=false,online:Bool=false,onlineAvailable:Bool=false,
                         photos:Bool=true,bundledRain:Bool=true,live:Bool=true,bedroom:Bool=false,
                         allowed:Bool=true)->WindowSourcePresentation {
            WindowSourcePresentation.resolve(sceneKey:scene,quiet:quiet,still:still,localSelected:local,
                localAvailable:localAvailable,onlineSelected:online,onlineAvailable:onlineAvailable,
                photos:photos,bundledRain:bundledRain,liveVideos:live,snowBedroom:bedroom,nativeVideoAllowed:allowed)
        }
        assertEqual(RainViewportMediaPolicy.landscapeSourceAspect,16.0/9.0,"actual bundled source aspect")
        assertEqual(sourceStrip().title.contains("摄影＋动态雨雾"),true,"rain source is animation, not filmed weather")
        assertEqual(sourceStrip("snow").title.contains("摄影动画"),true,"snow source is photo animation")
        assertEqual(sourceStrip("ocean").title.contains("摄影动画"),true,"ocean source is photo animation")
        assertEqual(sourceStrip("creek").title.contains("实拍"),true,"creek remains filmed water")
        assertEqual(sourceStrip("window").title.contains("实拍"),true,"window remains filmed rain")
        assertEqual(sourceStrip("fireplace").title.contains("实拍"),true,"fireplace remains filmed flames")
        assertEqual(sourceStrip(quiet:true).animatedPhoto,false,"quiet does not expose motion provenance")
        assertEqual(sourceStrip(local:true,localAvailable:true).animatedPhoto,false,"local movie is not relabelled")
        assertEqual(sourceStrip().kind,.bundledAdaptive,"actual adaptive rain selection not a guarantee of native video")
        assertEqual(sourceStrip(allowed:false).videoSuppressed,true,"known native video budget explicitly prohibits selected decoder")
        assertEqual(sourceStrip(photos:false).kind,.native,"original native rain choice never labelled film")
        assertEqual(sourceStrip(bundledRain:false).kind,.photo,"original rain photo selection")
        assertEqual(sourceStrip("ocean").kind,.bundledFilm,"built-in film choice is offline and not a mounted-frame claim")
        assertEqual(sourceStrip("ocean",live:false).kind,.photo,"built-in photo choice")
        assertEqual(sourceStrip("ocean",photos:false).kind,.native,"non-rain native renderer not a film")
        assertEqual(sourceStrip("snow",photos:false,live:false,bedroom:true).kind,.bundledFilm,"existing bedroom explicit snow movie choice")
        assertEqual(sourceStrip(local:true,localAvailable:true).kind,.local,"authorized existing local selection")
        assertEqual(sourceStrip(local:true,localAvailable:true,allowed:false).videoSuppressed,true,"local selection remains while native decoder prohibited")
        assertEqual(sourceStrip(local:true).unavailable,.local,"missing owned copy is never labelled selected local playback")
        assertEqual(sourceStrip(local:true).kind,.bundledAdaptive,"missing local copy follows existing rain fallback")
        assertEqual(sourceStrip(local:true,localAvailable:true,online:true,onlineAvailable:true,allowed:false).kind,.online,"valid explicit official online choice takes precedence")
        assertEqual(sourceStrip(online:true,onlineAvailable:true,allowed:false).videoSuppressed,false,"native budget never claims whether Web player fetched or played")
        assertEqual(sourceStrip(online:true).unavailable,.online,"invalid external reference is labelled unavailable")
        assertEqual(sourceStrip(online:true).kind,.photo,"existing online-invalid photo fallback cannot claim a video")
        assertEqual(sourceStrip(quiet:true,still:true,local:true,localAvailable:true,online:true,onlineAvailable:true).kind,.quiet,"quiet takes precedence without media disclosure")
        assertEqual(sourceStrip(still:true,local:true,localAvailable:true,allowed:false).kind,.stillLocal,"authorized own still is conditional real frame, not continuous playback")
        assertEqual(sourceStrip(still:true,online:true,onlineAvailable:true).kind,.stillPhoto,"static selection never implies online loading")
        assertEqual(sourceStrip("snow",local:true,localAvailable:true,online:true,onlineAvailable:true).kind,.bundledFilm,"unused rain external settings don't label other scenes")
        let selectedVideo="已选 · 本地视频"
        let blockedVideo=selectedVideo+" · 视频暂不启用"
        for active in [false,true] {
            for reduced in [false,true] {
                for economical in [false,true] {
                    for lowPower in [false,true] {
                        for thermal in [false,true] {
                            let allowed=BackgroundRenderBudget.videoAllowed(active:active,reduceMotion:reduced,
                                economy:economical,lowPower:lowPower,thermalPressure:thermal)
                            assertEqual(BackgroundRenderBudget.nativeVideoSelectionTitle("本地视频",requestsNativeVideo:true,
                                active:active,reduceMotion:reduced,economy:economical,lowPower:lowPower,thermalPressure:thermal),
                                allowed ? selectedVideo:blockedVideo,"selection notice follows actual existing native video gate")
                            assertEqual(BackgroundRenderBudget.nativeVideoSelectionTitle("B 站视频",requestsNativeVideo:false,
                                active:active,reduceMotion:reduced,economy:economical,lowPower:lowPower,thermalPressure:thermal),
                                "已选 · B 站视频","never infer official web player from native gate")
                            assertEqual(BackgroundRenderBudget.nativeVideoSelectionTitle("摄影底图",requestsNativeVideo:false,
                                active:active,reduceMotion:reduced,economy:economical,lowPower:lowPower,thermalPressure:thermal),
                                "已选 · 摄影底图","never infer photo or weather readiness from native gate")
                        }
                    }
                }
            }
        }
        assertEqual(BackgroundRenderBudget.weatherAnimated(active:true,reduceMotion:false,criticalThermal:true),false,"critical pressure stops weather")
        assertEqual(BackgroundRenderBudget.weatherAnimated(active:true,reduceMotion:true,criticalThermal:false),false,"reduce motion stops weather")
        assertEqual(BackgroundRenderBudget.nativeWeatherAnimated(active:true,reduceMotion:false,thermalPressure:true),false,"serious/critical pressure stops all native procedural weather")
        assertEqual(BackgroundRenderBudget.nativeWeatherAnimated(active:false,reduceMotion:false,thermalPressure:false),false,"inactive native weather has no animated schedule")
        assertEqual(BackgroundRenderBudget.nativeWeatherAnimated(active:true,reduceMotion:false,thermalPressure:false),true,"normal native weather remains dynamic")
        assertEqual(PhotoDecodePolicy.maxPixel(width:440,height:960,scale:3,efficient:false),3111,"phone photographic decode targets actual device pixels")
        assertEqual(PhotoDecodePolicy.maxPixel(width:440,height:960,scale:3,efficient:true),2200,"economy photo decode limits memory")
        assertEqual(PhotoDecodePolicy.maxPixel(width:1800,height:1200,scale:3,efficient:false),4096,"high-resolution iPad decode bounded")
        assertEqual(PhotoDecodePolicy.maxPixel(width:.nan,height:800,scale:2,efficient:false),1200,"invalid size safe fallback")
        assertEqual(PhotoDecodePolicy.cacheMaxPixel(width:440,height:960,scale:3,efficient:false),3200,"photo cache rounds upward, never below target")
        assertEqual(PhotoDecodePolicy.cacheMaxPixel(width:441,height:961,scale:3,efficient:false),3200,"small window resize reuses decoded pixel band")
        assertEqual(PhotoDecodePolicy.cacheMaxPixel(width:440,height:960,scale:3,efficient:true),2200,"efficient ceiling unchanged")
        assertEqual(PhotoDecodePolicy.cacheMaxPixel(width:1800,height:1200,scale:3,efficient:false),4096,"normal ceiling unchanged")
        for width in stride(from:320.0,through:1600.0,by:13.0) {
            for efficient in [false,true] {
                let requested=PhotoDecodePolicy.maxPixel(width:width,height:740,scale:2,efficient:efficient)
                let bucket=PhotoDecodePolicy.cacheMaxPixel(width:width,height:740,scale:2,efficient:efficient)
                assertEqual(bucket>=requested && bucket-requested<128,true,"decode band preserves requested detail")
            }
        }
        assertEqual(BackgroundRenderBudget.videoPosterRequired(bundledOpaque:true,frameFullyPresented:false),true,"poster retained while opaque video is loading or lost")
        assertEqual(BackgroundRenderBudget.videoPosterRequired(bundledOpaque:true,frameFullyPresented:true),false,"covered bundled poster can be unmounted")
        assertEqual(BackgroundRenderBudget.videoPosterRequired(bundledOpaque:false,frameFullyPresented:true),true,"imported video may be transparent")
        assertEqual(WindowlineLayoutPolicy.usesSideDock(width:852,height:393),true,"actual short landscape uses side dock")
        assertEqual(WindowlineLayoutPolicy.usesSideDock(width:393,height:852),false,"phone portrait preserves existing layout")
        assertEqual(WindowlineLayoutPolicy.usesSideDock(width:1366,height:1024),false,"wide tall iPad preserves layout")
        assertEqual(WindowlineLayoutPolicy.usesSideDock(width:620,height:420),true,"short resized window uses side dock")
        assertEqual(WindowlineLayoutPolicy.usesSideDock(width:.nan,height:420),false,"invalid geometry safe default")
        assertEqual(RainViewportMediaPolicy.select(width:393,height:852,portraitVideoAvailable:false,landscapeVideoAvailable:true),.portraitPhoto,"phone portrait never crops horizontal rain movie")
        assertEqual(RainViewportMediaPolicy.select(width:852,height:393,portraitVideoAvailable:false,landscapeVideoAvailable:true),.landscapeVideo,"phone landscape uses native footage")
        assertEqual(RainViewportMediaPolicy.select(width:1366,height:1024,portraitVideoAvailable:false,landscapeVideoAvailable:true),.landscapeVideo,"4:3 iPad landscape keeps native video")
        assertEqual(RainViewportMediaPolicy.select(width:500,height:900,portraitVideoAvailable:true,landscapeVideoAvailable:true),.portraitVideo,"future native portrait resource selected")
        assertEqual(RainViewportMediaPolicy.select(width:900,height:500,portraitVideoAvailable:true,landscapeVideoAvailable:false),.landscapePhoto,"landscape never crops portrait footage")
        assertEqual(RainViewportMediaPolicy.select(width:600,height:600,portraitVideoAvailable:true,landscapeVideoAvailable:true),.portraitPhoto,"square resizable window avoids heavy video crop")
        assertEqual(RainViewportMediaPolicy.select(width:.nan,height:852,portraitVideoAvailable:true,landscapeVideoAvailable:true),.portraitPhoto,"invalid geometry safe photo")
        assertEqual(RainViewportMediaPolicy.fillsWithoutHeavyCrop(width:393,height:852,sourceAspect:9.0/16.0),true,"native portrait retains over 70 percent")
        assertEqual(RainViewportMediaPolicy.fillsWithoutHeavyCrop(width:200,height:1000,sourceAspect:9.0/16.0),false,"extreme portrait uses proportional fit")
        assertEqual(RainViewportMediaPolicy.fillsWithoutHeavyCrop(width:393,height:852,sourceAspect:RainViewportMediaPolicy.landscapeSourceAspect),false,"horizontal movie crop rejected")
        assertEqual(HDScenePolicy.video(sceneKey:"window",enabled:true),true,"native 4K window available")
        assertEqual(HDScenePolicy.video(sceneKey:"creek",enabled:true),true,"native 4K waterfall available")
        assertEqual(HDScenePolicy.video(sceneKey:"rain",enabled:true),false,"rain video retains its actual resolution")
        assertEqual(HDScenePolicy.video(sceneKey:"window",enabled:false),false,"standard footage remains available")
        assertEqual(HDScenePolicy.photo(sceneKey:"rain",enabled:true,rainVideo:false),true,"HD foggy photo mode")
        assertEqual(HDScenePolicy.photo(sceneKey:"rain",enabled:true,rainVideo:true),false,"real rain video keeps matching frame")
        assertEqual(HDScenePolicy.photo(sceneKey:"snow",enabled:true,rainVideo:false),false,"unsupported scene never claims 4K")
        assertEqual(MotionPolicy.sceneTransitionTargetScale(sleeping:true),1,"sleep scene fades without geometric zoom")
        assertEqual(MotionPolicy.sceneTransitionTargetScale(sleeping:false),1.018,"focus journey retains original subtle zoom")
        assertEqual(MotionPolicy.allowsElaborate(enabled:true,reduceMotion:false,economy:false,lowPower:false),true,"cinematic motion enabled by default")
        assertEqual(MotionPolicy.allowsElaborate(enabled:true,reduceMotion:true,economy:false,lowPower:false),false,"reduce motion overrides")
        assertEqual(MotionPolicy.allowsElaborate(enabled:true,reduceMotion:false,economy:true,lowPower:false),false,"economy overrides")
        assertEqual(MotionPolicy.allowsElaborate(enabled:true,reduceMotion:false,economy:false,lowPower:true),false,"low-power overrides")
        assertEqual(MotionPolicy.allowsElaborate(enabled:false,reduceMotion:false,economy:false,lowPower:false),false,"user preference overrides")
        assertEqual(MotionPolicy.normalizedProgress(.nan),0,"invalid dial progress safely empty")
        assertEqual(MotionPolicy.normalizedProgress(1.4),1,"dial progress upper bound")
        assertEqual(MotionPolicy.normalizedProgress(-0.2),0,"dial progress lower bound")
        var endingCountdown=FocusSession()
        endingCountdown.changeMode(.countdown,at:midnight)
        endingCountdown.configure(focus:25,rest:5,countdown:1,at:midnight)
        endingCountdown.start(at:midnight)
        assertEqual(endingCountdown.displaySeconds(at:midnight.addingTimeInterval(59.9)),1,"last fractional second is displayed")
        assertEqual(endingCountdown.advanceIfDue(at:midnight.addingTimeInterval(59.9),inForeground:true),false,"no early completion")
        assertEqual(endingCountdown.advanceIfDue(at:midnight.addingTimeInterval(60),inForeground:true),true,"deadline reconciles exactly once")
        assertEqual(endingCountdown.displaySeconds(at:midnight.addingTimeInterval(60)),0,"completed countdown displays zero")
        assertEqual(endingCountdown.isRunning,false,"completed countdown stops")
        assertEqual(endingCountdown.advanceIfDue(at:midnight.addingTimeInterval(61),inForeground:true),false,"no duplicate completion")
        do {
            var departureSession=FocusSession()
            departureSession.changeMode(.countdown,at:midnight)
            assertEqual(FocusDeparturePulse(session:departureSession,at:midnight)==nil,true,"idle never emits departure evidence")
            departureSession.start(at:midnight)
            guard let departure=FocusDeparturePulse(session:departureSession,at:midnight) else {fatalError("real start can emit departure")}
            assertEqual(departure.matches(departureSession),true,"departure reflects same actual clock")
            assertEqual(FocusDeparturePulse(session:departureSession,at:midnight.addingTimeInterval(1))==nil,true,"no event on later refresh")
            assertEqual(FocusDeparturePulse.celebrates(.nextStudy),true,"actual next study can celebrate")
            assertEqual(FocusDeparturePulse.celebrates(.resume),false,"pause resume never emits departure")
            assertEqual(FocusDeparturePulse.celebrates(.nextStop),false,"stopover is not departure")
            assertEqual(FocusDeparturePulse.celebrates(.startRest),false,"rest is not departure")
            let eligibilityCases:[(Bool,Bool,Bool,Bool,Bool,Bool,Bool)]=[
                (false,false,true,true,true,false,false),(true,true,true,true,true,false,false),
                (true,false,false,true,true,false,false),(true,false,true,false,true,false,false),
                (true,false,true,true,false,false,false),(true,false,true,true,true,true,false),
                (true,false,true,true,true,false,true)]
            for flags in eligibilityCases {
                assertEqual(FocusDeparturePulse.allowsMotion(elaborate:flags.0,quiet:flags.1,visible:flags.2,
                    foreground:flags.3,context:flags.4,glance:flags.5,accessibility:flags.6),false,"motion must be suppressed by each policy independently")
            }
            assertEqual(FocusDeparturePulse.allowsMotion(elaborate:true,quiet:false,visible:true,
                foreground:true,context:true,glance:false,accessibility:false),true,"normal visible departure is eligible")
            departureSession.pause(at:midnight.addingTimeInterval(1))
            assertEqual(departure.matches(departureSession),false,"old event not eligible after pause")
        }
        do {
            let plan=FocusRoutePlan(goal:"真实余程",studyMinutes:[25,15,20],stopMinutes:5,
                                    stationNames:["数学","英语","物理"])!
            var route=FocusSession()
            assertEqual(FocusRouteRemainingSnapshot(session:route,at:midnight)==nil,true,"single study never becomes route ticket")
            assertEqual(route.startRoute(plan,at:midnight),true,"actual three-station departure")
            let reference=midnight.addingTimeInterval(600)
            guard let running=FocusRouteRemainingSnapshot(session:route,at:reference) else {fatalError("running remainder missing")}
            assertEqual(running.currentRemaining,900,"real current cutoff remainder")
            assertEqual(running.studyRemaining,3000,"remaining study excludes completed time")
            assertEqual(running.stopRemaining,600,"future stop plan separate")
            assertEqual(running.conditionalArrival,midnight.addingTimeInterval(4200),"conditional arrival from true cutoff plus future plan")
            assertEqual(running.legs.map{$0.stationName},["数学","数学","英语","英语","物理"],"all named actual legs")
            assertEqual(running.matches(current:route),true,"read-only snapshot leaves session unchanged")
            assertEqual(FocusRouteRemainingSnapshot(session:route,at:midnight.addingTimeInterval(1500))==nil,true,"unreconciled due route never predicts")
            route.pause(at:reference)
            let paused=FocusRouteRemainingSnapshot(session:route,at:reference.addingTimeInterval(30))
            assertEqual(paused?.phase,.paused,"actual paused route")
            assertEqual(paused?.studyRemaining,3000,"paused remainder anchored to real elapsed")
            assertEqual(paused?.conditionalArrival,nil,"paused cannot claim absolute arrival")
            assertEqual(running.matches(current:route),false,"previous snapshot detects real changed state")
            let resume=reference.addingTimeInterval(30)
            route.start(at:resume)
            let firstEnd=route.deadline!
            assertEqual(route.advanceIfDue(at:firstEnd,inForeground:true),true,"real first station cutoff")
            let waiting=FocusRouteRemainingSnapshot(session:route,at:firstEnd)
            assertEqual(waiting?.phase,.waiting,"actual completed station waiting")
            assertEqual(waiting?.currentRemaining,0,"no time on completed stage")
            assertEqual(waiting?.studyRemaining,2100,"only future study")
            assertEqual(waiting?.conditionalArrival,nil,"waiting cannot promise continuation")
            route.start(at:firstEnd)
            let stopNow=firstEnd.addingTimeInterval(60)
            let edit=FocusNextStudyAdjustmentIntent(session:route,at:stopNow)!
            assertEqual(route.adjustNextStudy(ifUnchanged:edit,minutes:20,at:stopNow),true,"actual future edit")
            let advance=FocusStopoverAdvanceIntent(session:route,at:stopNow)!
            assertEqual(route.endStopoverEarly(ifUnchanged:advance,confirmed:true,at:stopNow),true,"actual shortened stop")
            let shortened=FocusRouteRemainingSnapshot(session:route,at:stopNow)
            assertEqual(shortened?.studyRemaining,2400,"revised current and future study")
            assertEqual(shortened?.stopRemaining,300,"past shortened stop excluded")
            assertEqual(shortened?.legs[1].shortenedSeconds,60,"real actual shortened stop duration only")
            assertEqual(shortened?.conditionalArrival,stopNow.addingTimeInterval(2700),"conditional revised endpoint")
            let snapshotHistory=route.history
            assertEqual(shortened?.matches(current:route),true,"projection read only")
            assertEqual(route.history,snapshotHistory,"no new learning record")
            let lastSecond=FocusRouteRemainingSnapshot(session:route,at:route.deadline!.addingTimeInterval(-0.1))
            assertEqual(lastSecond?.currentRemaining.rounded(.up),1,"positive final fraction never displays zero")
            assertEqual(FocusRouteRemainingSnapshot(session:route,at:Date(timeIntervalSinceReferenceDate:.nan))==nil,true,"invalid clock no snapshot")
            let revisedEnd=route.deadline!
            assertEqual(route.advanceIfDue(at:revisedEnd,inForeground:true),true,"real revised study cutoff")
            route.start(at:revisedEnd)
            let stopEnd=route.deadline!
            assertEqual(route.advanceIfDue(at:stopEnd,inForeground:true),true,"real final scheduled stop cutoff")
            route.start(at:stopEnd)
            let lastEnd=route.deadline!
            assertEqual(route.advanceIfDue(at:lastEnd,inForeground:true),true,"real final study cutoff")
            let arrived=FocusRouteRemainingSnapshot(session:route,at:lastEnd)
            assertEqual(arrived?.phase,.arrived,"actual arrived terminal projection")
            assertEqual(arrived?.studyRemaining,0,"terminal has no remaining study")
            assertEqual(arrived?.stopRemaining,0,"terminal has no remaining stop")
            assertEqual(arrived?.conditionalArrival,nil,"terminal never predicts another trip")
        }
        var presentationGate=CompletionPresentationGate()
        let pulse=UUID(), secondPulse=UUID()
        assertEqual(presentationGate.claim(token:pulse,occurredAt:midnight,now:midnight,eligible:false),false,"hidden or quiet view cannot claim a completion")
        assertEqual(presentationGate.claim(token:pulse,occurredAt:midnight,now:midnight.addingTimeInterval(-1),eligible:true),false,"future completion denied")
        assertEqual(presentationGate.claim(token:pulse,occurredAt:midnight,now:midnight.addingTimeInterval(1.01),eligible:true),false,"old completion cannot replay")
        assertEqual(presentationGate.claim(token:pulse,occurredAt:midnight,now:midnight,eligible:true),true,"visible fresh completion claims once")
        assertEqual(presentationGate.claim(token:pulse,occurredAt:midnight,now:midnight.addingTimeInterval(0.2),eligible:true),false,"remount cannot replay claimed completion")
        assertEqual(presentationGate.claim(token:secondPulse,occurredAt:midnight,now:midnight.addingTimeInterval(0.2),eligible:true),true,"separate completion remains eligible")
        assertEqual(CompletionFeedbackPolicy.shouldCelebrate(mode:.pomodoro,previousPhase:.focus,deadline:midnight,now:midnight.addingTimeInterval(1),foreground:true),true,"fresh focus completion celebrates")
        assertEqual(CompletionFeedbackPolicy.shouldCelebrate(mode:.countdown,previousPhase:.focus,deadline:midnight,now:midnight,foreground:true),true,"countdown completion celebrates")
        assertEqual(CompletionFeedbackPolicy.shouldCelebrate(mode:.pomodoro,previousPhase:.rest,deadline:midnight,now:midnight,foreground:true),false,"ordinary rest completion is restrained")
        assertEqual(CompletionFeedbackPolicy.shouldCelebrate(mode:.pomodoro,previousPhase:.focus,deadline:midnight,now:midnight.addingTimeInterval(4),foreground:true),false,"stale completion does not replay")
        assertEqual(CompletionFeedbackPolicy.shouldCelebrate(mode:.pomodoro,previousPhase:.focus,deadline:midnight,now:midnight,foreground:false),false,"background reconciliation no celebration")
        var intent = PlaybackIntent()
        assertEqual(intent.update(true), true, "new video requests playback")
        assertEqual(intent.update(true), false, "redraw does not repeat play")
        assertEqual(intent.update(false), true, "background requests pause")
        assertEqual(intent.update(false), false, "redraw does not repeat pause")
        intent.reset()
        assertEqual(intent.update(true), true, "new scene may request playback")
        let musicProgress = PlaybackProgress(current: 30, duration: 120)!
        assertEqual(musicProgress.fraction, 0.25, "real playback fraction")
        assertEqual(musicProgress.seekTime(fraction: 0.5), 60, "safe seek")
        assertEqual(musicProgress.seekTime(fraction: 3), 120, "seek clamp")
        assertEqual(musicProgress.seekTime(fraction: .nan), nil, "invalid seek rejected")
        assertEqual(PlaybackProgress(current: 150, duration: 120)?.fraction, 1, "progress clamp")
        assertEqual(PlaybackProgress.label(125), "02:05", "music duration format")
        var running = FocusSession()
        running.start(at: midnight)
        let localTask = StudyTask(title: "物理作业")
        let backup = StudyBackup(session: running, tasks: [localTask], dailyGoalMinutes: 120, at: midnight.addingTimeInterval(45))
        assertEqual(running.isRunning, true, "export snapshot does not pause live timer")
        assertEqual(backup.session.isRunning, false, "import snapshot cannot run")
        assertEqual(backup.session.displaySeconds(at: midnight.addingTimeInterval(1000)), 1455, "backup records exact elapsed")
        let restoredBackup = try StudyBackup.decode(backup.encoded())
        assertEqual(restoredBackup, backup, "local backup roundtrip")
        let csv = String(decoding: backup.studyCSV(now: midnight.addingTimeInterval(60), calendar: calendar), as: UTF8.self)
        assertEqual(csv.contains("专注分钟"), true, "CSV header")
        assertEqual(csv.contains("0.75"), true, "CSV actual study minutes")
        let duplicate = StudyBackup(session: running, tasks: [localTask,localTask], dailyGoalMinutes: 120, at: midnight)
        do { _ = try StudyBackup.decode(duplicate.encoded()); fatalError("duplicate task IDs accepted") }
        catch StudyBackup.BackupError.invalid {}
        var future = backup; future.schemaVersion = 99
        do { _ = try StudyBackup.decode(future.encoded()); fatalError("future backup accepted") }
        catch StudyBackup.BackupError.unsupported {}
        do { _ = try StudyBackup.decode(Data("{".utf8)); fatalError("corrupt backup accepted") }
        catch StudyBackup.BackupError.invalid {}
        // Saved departure tickets are data only, separate from the active timer.
        let ticket = FocusTicket(title: "  数学练习  ", minutes: 37, goal: "  完成三道题  ")!
        assertEqual(ticket.title, "数学练习", "ticket trims title")
        assertEqual(ticket.goal, "完成三道题", "ticket trims goal")
        assertEqual(FocusTicket(title:" ", minutes:25, goal:""), nil, "empty ticket rejected")
        assertEqual(FocusTicket(title:"too long", minutes:241, goal:""), nil, "duration capped")
        assertEqual(FocusTicket(title:"too short", minutes:0, goal:""), nil, "invalid zero duration")
        assertEqual(FocusTicket(title:String(repeating:"字",count:30),minutes:1,goal:String(repeating:"字",count:90))?.title.count,24,"title length")
        var tickets: [FocusTicket] = []
        assertEqual(FocusTicket.upsert(ticket,into:&tickets),true,"new ticket saved")
        let changedTicket = FocusTicket(id:ticket.id,title:"物理",minutes:50,goal:"复习")!
        assertEqual(FocusTicket.upsert(changedTicket,into:&tickets),true,"ticket edit")
        assertEqual(tickets,[changedTicket],"edit preserves identity and updates in place")
        for i in 1...5 {
            assertEqual(FocusTicket.upsert(FocusTicket(title:"路线 \(i)",minutes:15,goal:"")!,into:&tickets),true,"save within six")
        }
        assertEqual(FocusTicket.upsert(ticket,into:&tickets),true,"edit allowed at capacity")
        assertEqual(FocusTicket.upsert(FocusTicket(title:"extra",minutes:25,goal:"")!,into:&tickets),false,"no silent eviction")
        assertEqual(FocusTicket.cleaned(tickets + [ticket]).count,6,"unique capped list")
        let decodedTickets = try JSONDecoder().decode([FocusTicket].self,from:JSONEncoder().encode(tickets))
        assertEqual(FocusTicket.cleaned(decodedTickets),tickets,"local ticket roundtrip")
        var ticketSession = FocusSession()
        ticketSession.selectTask(localTask.id,at:t)
        assertEqual(ticket.start(&ticketSession,at:t),true,"explicit ticket departure")
        assertEqual(ticketSession.mode,.countdown,"ticket uses countdown")
        assertEqual(ticketSession.deadline,t.addingTimeInterval(37*60),"real ticket deadline")
        assertEqual(ticketSession.selectedTaskID,localTask.id,"task attribution survives departure")
        let activeTicket = ticketSession
        assertEqual(FocusTicket.upsert(changedTicket,into:&tickets),true,"edit library while timer is running")
        assertEqual(ticketSession,activeTicket,"editing library preserves running countdown")
        assertEqual(changedTicket.start(&ticketSession,at:t.addingTimeInterval(10)),false,"active trip cannot be replaced")
        assertEqual(ticketSession,activeTicket,"running journey unchanged")
        assertEqual(ticketSession.reconcile(at:t.addingTimeInterval(37*60)),true,"ticket naturally completes")
        let ticketJourney = FocusJourney(session:ticketSession,intention:ticket.goal,taskTitle:nil,at:t.addingTimeInterval(37*60))
        assertEqual(ticketJourney.stage,.arrived,"ticket arrives only from real completion")
        assertEqual(ticketJourney.destination,ticket.goal,"private ticket goal retained")
        // A route remains a single absolute timer, including stopovers.
        let routePlan = FocusRoutePlan(goal:"数学复习",studyMinutes:[1,1],stopMinutes:1)!
        assertEqual(routePlan.totalMinutes,3,"route includes one real stop")
        assertEqual(routePlan.checkpointPositions,[0,1.0/3,1],"station points follow planned time, not equal spacing")
        assertEqual(routePlan.segments.map(\.isStop),[false,true,false],"no stop after final station")
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[25],stopMinutes:5),nil,"two stations minimum")
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[25,25,25,25,25],stopMinutes:5),nil,"four stations maximum")
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[25,0],stopMinutes:5),nil,"invalid station rejected")
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[25,25],stopMinutes:31),nil,"invalid stop rejected")
        assertEqual(FocusRoutePlan(goal:"",studyMinutes:[2,3],stopMinutes:0)?.segments.count,2,"zero stop omits rests")
        var routeSession = FocusSession()
        routeSession.selectTask(localTask.id,at:t)
        assertEqual(routeSession.startRoute(routePlan,at:t),true,"explicit departure")
        assertEqual(routeSession.deadline,t.addingTimeInterval(60),"station one deadline")
        assertEqual(routeSession.selectedTaskID,localTask.id,"route preserves task attribution")
        assertEqual(routeSession.isStudyPhase,true,"first station counts study")
        assertEqual(routeSession.startRoute(routePlan,at:t),false,"running route cannot be overwritten")
        routeSession.pause(at:t.addingTimeInterval(30))
        let pausedProgress = routeSession.activeRoute!.progress(elapsed:routeSession.elapsedAt(t.addingTimeInterval(3600)))
        assertEqual(pausedProgress,1.0/6,"route pause freezes real progress")
        let resumedAt=t.addingTimeInterval(600)
        routeSession.start(at:resumedAt)
        assertEqual(routeSession.deadline,resumedAt.addingTimeInterval(30),"resume exact remaining time")
        let firstEnd=resumedAt.addingTimeInterval(30)
        assertEqual(routeSession.advanceIfDue(at:firstEnd,inForeground:true),true,"first station completes")
        assertEqual(routeSession.isRunning,false,"no unattended stop departure")
        assertEqual(routeSession.routeActionTitle,"开始停靠","explicit next stop action")
        assertEqual(FocusJourney(session:routeSession,intention:nil,taskTitle:nil,at:firstEnd).stage,.stopover,"intermediate stop is not arrival")
        assertEqual(FocusJourney(session:routeSession,intention:nil,taskTitle:nil,at:firstEnd).destination,"数学复习","route goal remains local")
        assertEqual(FocusProgram.classic.requiresConfirmation(routeSession,at:firstEnd),true,"unfinished itinerary needs replacement confirmation")
        let waiting = routeSession
        assertEqual(routeSession.advanceIfDue(at:firstEnd.addingTimeInterval(7200),inForeground:true),false,"suspension never creates new time")
        assertEqual(routeSession,waiting,"route waiting state retained")
        assertEqual(try JSONDecoder().decode(FocusSession.self,from:JSONEncoder().encode(routeSession)),routeSession,"persist route and waiting state together")
        assertEqual(routeSession.isValidForBackup,true,"route backup is valid")
        let stopStart=firstEnd.addingTimeInterval(60)
        routeSession.start(at:stopStart)
        assertEqual(routeSession.isStudyPhase,false,"timed stop does not count learning")
        assertEqual(routeSession.deadline,stopStart.addingTimeInterval(60),"stop uses same absolute timer")
        let beforeStopHistory=routeSession.history
        let routeFrozenBackup = StudyBackup(session:routeSession,tasks:[localTask],dailyGoalMinutes:120,at:stopStart.addingTimeInterval(10))
        let routeRestoredBackup = try StudyBackup.decode(routeFrozenBackup.encoded())
        assertEqual(routeRestoredBackup.session.isRunning,false,"route backup cannot start itself")
        assertEqual(routeRestoredBackup.session.activeRoute?.current?.isStop,true,"route backup preserves current stop")
        assertEqual(routeRestoredBackup.session.history,beforeStopHistory,"route backup does not count a stop")

        routeSession.pause(at:stopStart.addingTimeInterval(20))
        assertEqual(routeSession.history,beforeStopHistory,"paused stop records no study")
        let stopResume=stopStart.addingTimeInterval(90)
        routeSession.start(at:stopResume)
        let stopEnd=stopResume.addingTimeInterval(40)
        assertEqual(routeSession.reconcile(at:stopEnd),true,"stop deadline completes")
        assertEqual(routeSession.history,beforeStopHistory,"completed stop records no study")
        assertEqual(routeSession.routeActionTitle,"驶向下一站","next station needs tap")
        assertEqual(routeSession.isRunning,false,"stop does not auto-advance")
        let lastStart=stopEnd.addingTimeInterval(30)
        routeSession.start(at:lastStart)
        assertEqual(routeSession.isStudyPhase,true,"second station counts study")
        assertEqual(routeSession.reconcile(at:lastStart.addingTimeInterval(60)),true,"final station completes")
        assertEqual(FocusJourney(session:routeSession,intention:nil,taskTitle:nil,at:lastStart.addingTimeInterval(60)).stage,.arrived,"only final station arrives")
        assertEqual(routeSession.activeRoute?.progress(elapsed:routeSession.elapsed),1,"complete route progress")
        assertEqual(routeSession.history?.reduce(0.0){ $0+$1.end.timeIntervalSince($1.start) },120,"two minutes studied; no break counted")
        assertEqual(FocusProgram.classic.requiresConfirmation(routeSession,at:lastStart.addingTimeInterval(60)),false,"completed route replacement permitted")
        let repeatAt = lastStart.addingTimeInterval(90)
        routeSession.start(at:repeatAt)
        assertEqual(routeSession.activeRoute?.segmentIndex,0,"explicit repeat returns to first station")
        routeSession.reset(at:repeatAt.addingTimeInterval(5))
        assertEqual(routeSession.activeRoute,nil,"reset explicitly ends route")
        assertEqual(routeSession.history?.reduce(0.0){ $0+$1.end.timeIntervalSince($1.start) },125,"reset retains actual learning")
        // A crafted mismatched stage can neither resume nor add study time.
        let routeEnc = try JSONEncoder().encode(waiting)
        var malformed = try JSONSerialization.jsonObject(with:routeEnc) as! [String:Any]
        var routeDict=malformed["activeRoute"] as! [String:Any]
        routeDict["segmentIndex"]=99
        malformed["activeRoute"]=routeDict
        var broken = try JSONDecoder().decode(FocusSession.self,from:JSONSerialization.data(withJSONObject:malformed))
        assertEqual(broken.isValidForBackup,false,"invalid route segment rejected by backup")
        let retainedHistory=broken.history
        broken.discardInvalidRoute()
        assertEqual(broken.history,retainedHistory,"corruption recovery does not fabricate time")
        assertEqual(broken.activeRoute,nil,"corruption recovery clears route")
        assertEqual(broken.isRunning,false,"corrupt route cannot resume")
        // Shortcuts never take ownership of a running or paused journey.
        let shortcutNow=firstEnd.addingTimeInterval(10)
        let quickRequest=FocusShortcutRequest(action:.startClassic,issuedAt:shortcutNow)
        assertEqual(quickRequest.decision(for:FocusSession(),now:shortcutNow),.startClassic,"ready shortcut starts explicit program")
        assertEqual(quickRequest.decision(for:waiting,now:shortcutNow),.keepCurrent,"unfinished route stopover protected")
        var shortcutPaused=FocusSession()
        shortcutPaused.start(at:shortcutNow)
        assertEqual(quickRequest.decision(for:shortcutPaused,now:shortcutNow),.keepCurrent,"active shortcut cannot replace program")
        shortcutPaused.pause(at:shortcutNow.addingTimeInterval(10))
        assertEqual(quickRequest.decision(for:shortcutPaused,now:shortcutNow.addingTimeInterval(10)),.keepCurrent,"paused timer protected")
        assertEqual(quickRequest.decision(for:FocusSession(),now:shortcutNow.addingTimeInterval(121)),nil,"stale shortcut discarded")
        assertEqual(quickRequest.decision(for:FocusSession(),now:shortcutNow.addingTimeInterval(-1)),nil,"future issued time rejected")
        let planRequest=FocusShortcutRequest(action:.plan,issuedAt:shortcutNow)
        assertEqual(planRequest.decision(for:waiting,now:shortcutNow),.plan,"planning shortcut never starts a timer")
        let openRequest=FocusShortcutRequest(action:.showJourney,issuedAt:shortcutNow)
        assertEqual(openRequest.decision(for:waiting,now:shortcutNow),.keepCurrent,"return shortcut does not auto-advance")
        assertEqual(openRequest.decision(for:FocusSession(),now:shortcutNow),.plan,"return without active timer opens planning")
        // Cabin color follows only existing user scene lighting and dim.
        let cabinDefault=TrainCabinTone(rainLightKey:"overcast",sceneDim:0.05)
        let originalPigment=TrainCabinTone.RGB(red:0.38,green:0.37,blue:0.35)
        assertEqual(cabinDefault.color(red:0.38,green:0.37,blue:0.35),originalPigment,"ordinary original cabin palette unchanged")
        let cabinNight=TrainCabinTone(rainLightKey:"night",sceneDim:0.05)
        let nightWarm=cabinNight.color(red:0.5,green:0.5,blue:0.5)
        let nightCool=cabinNight.color(red:0.5,green:0.5,blue:0.5,material:.textile)
        assertEqual(nightWarm.red<0.5 && nightWarm.red>nightWarm.green && nightWarm.green>nightWarm.blue,true,"night interior muted warm light")
        assertEqual(nightCool.blue<0.5 && nightCool.blue>nightCool.green && nightCool.green>nightCool.red,true,"night upholstery retains subdued cool material")
        let cabinDim=TrainCabinTone(rainLightKey:"night",sceneDim:0.30)
        assertEqual(cabinDim.color(red:0.5,green:0.5,blue:0.5).red<nightWarm.red,true,"existing explicit scene dim also reaches interior")
        assertEqual(TrainCabinTone(rainLightKey:"night",sceneDim:0.05,imported:true),cabinDefault,"user movie does not infer built-in rain tone")
        assertEqual(TrainCabinTone(rainLightKey:"invalid",sceneDim:.nan),cabinDefault,"unknown tone and invalid dim recover default")
        assertEqual(TrainCabinTone(rainLightKey:"overcast",sceneDim:2).dim,0.40,"existing dim upper bound")
        assertEqual(TrainCabinTone(rainLightKey:"overcast",sceneDim:-1).dim,0.0,"existing dim lower bound")
        let safePigment=TrainCabinTone(rainLightKey:"daylight",sceneDim:0).color(red:.nan,green:1,blue:-0.1)
        assertEqual(safePigment,TrainCabinTone.RGB(red:0,green:1,blue:0),"finite pigment channel bounds")

        // One readout schedule: only the explicitly animated normal surface
        // requests half-second progress; the real deadline stays elsewhere.
        assertEqual(ReadoutRefreshPolicy.focusInterval(elaborate:true,quiet:false,pure:false),0.5,"normal motion remains smooth")
        assertEqual(ReadoutRefreshPolicy.focusInterval(elaborate:true,quiet:false,pure:true),1,"pure requests only one second")
        assertEqual(ReadoutRefreshPolicy.focusInterval(elaborate:true,quiet:true,pure:false),1,"quiet requests one second")
        assertEqual(ReadoutRefreshPolicy.focusInterval(elaborate:false,quiet:false,pure:false),1,"reduced motion requests one second")
        assertEqual(ReadoutRefreshPolicy.animatesReadout(elaborate:true,quiet:false,pure:true),false,"pure digit and rail transitions disabled")
        assertEqual(ReadoutRefreshPolicy.animatesReadout(elaborate:true,quiet:false,pure:false),true,"normal rail and dial motion preserved")
        var explicitExtension=FocusSession()
        explicitExtension.changeMode(.countdown,at:base)
        explicitExtension.configure(focus:25,rest:5,countdown:20,at:base)
        explicitExtension.selectTask(UUID(),at:base)
        explicitExtension.start(at:base)
        let extensionRequest=FocusCountdownExtensionIntent(session:explicitExtension,at:base.addingTimeInterval(10))!
        let extensionBefore=explicitExtension
        assertEqual(extensionRequest.choices,[5,10],"explicit active extension bounded choices")
        assertEqual(explicitExtension.extendCountdown(extensionRequest,minutes:5,at:base.addingTimeInterval(10)),true,"real original single countdown can extend")
        assertEqual(explicitExtension.startedAt,extensionBefore.startedAt,"same actual start after explicit extension")
        assertEqual(explicitExtension.deadline,base.addingTimeInterval(25*60),"same absolute deadline moved five minutes")
        assertEqual(explicitExtension.history,extensionBefore.history,"extension does not create a record")
        assertEqual(explicitExtension.elapsed,extensionBefore.elapsed,"extension preserves elapsed prefix")
        assertEqual(explicitExtension.selectedTaskID,extensionBefore.selectedTaskID,"extension preserves task attribution")
        assertEqual(explicitExtension.extendCountdown(extensionRequest,minutes:5,at:base.addingTimeInterval(12)),false,"old action cannot extend newer deadline")
        let renewedExtension=FocusCountdownExtensionIntent(session:explicitExtension,at:base.addingTimeInterval(12))!
        var pausedExtension=explicitExtension
        pausedExtension.pause(at:base.addingTimeInterval(30))
        assertEqual(FocusCountdownExtensionIntent(session:pausedExtension,at:base.addingTimeInterval(31)),nil,"paused countdown cannot extend")
        assertEqual(pausedExtension.extendCountdown(renewedExtension,minutes:5,at:base.addingTimeInterval(31)),false,"old running confirmation rejected after pause")
        var dueExtension=extensionBefore
        assertEqual(dueExtension.extendCountdown(extensionRequest,minutes:5,at:base.addingTimeInterval(1200)),false,"at original natural deadline extension cannot win")
        assertEqual(dueExtension.reconcile(at:base.addingTimeInterval(1200)),true,"original natural receipt can still reconcile")
        assertEqual(dueExtension.history?.last?.end,base.addingTimeInterval(1200),"unchanged natural recorded cutoff")
        var cappedExtension=extensionBefore
        cappedExtension.countdownMinutes=235
        assertEqual(FocusCountdownExtensionIntent(session:cappedExtension,at:base.addingTimeInterval(10))?.choices,[5],"cap at 240 minutes")
        cappedExtension.countdownMinutes=240
        assertEqual(FocusCountdownExtensionIntent(session:cappedExtension,at:base.addingTimeInterval(10)),nil,"no extension past cap")
        var otherExtension=extensionBefore;otherExtension.mode = .pomodoro
        assertEqual(FocusCountdownExtensionIntent(session:otherExtension,at:base.addingTimeInterval(10)),nil,"Pomodoro unaffected")
        otherExtension.mode = .stopwatch
        assertEqual(FocusCountdownExtensionIntent(session:otherExtension,at:base.addingTimeInterval(10)),nil,"stopwatch unaffected")
        var multiExtension=FocusSession()
        let multiExtensionPlan=FocusRoutePlan(goal:"合法多站",studyMinutes:[5,5],stopMinutes:1)!
        assertEqual(multiExtension.startRoute(multiExtensionPlan,at:base),true,"actual multi-station fixture")
        assertEqual(FocusCountdownExtensionIntent(session:multiExtension,at:base.addingTimeInterval(10)),nil,"multi-station plan unaffected")
        var pausedAdjustRecipe=pausedExtension
        let pausedAdjustBeforeCue=pausedAdjustRecipe
        assertEqual(pausedAdjustRecipe.updateContinuationCue("回到原题",ifUnchanged:pausedAdjustBeforeCue),true,"paused actual cue fixture")
        let pausedAdjustOriginal=pausedAdjustRecipe
        let pausedAdjustTime=base.addingTimeInterval(31)
        let pausedAdjustIntent=FocusPausedCountdownAdjustmentIntent(session:pausedAdjustRecipe,at:pausedAdjustTime)!
        assertEqual(pausedAdjustIntent.choices,[-10,-5,5,10],"actual paused choices preserve a full remaining minute")
        assertEqual(pausedAdjustIntent.elapsedSeconds,30,"already recorded actual seconds are not rounded to minutes")
        assertEqual(pausedAdjustIntent.remainingSeconds(delta:-5),1170,"new remaining derives from original exact elapsed")
        assertEqual(pausedAdjustIntent.remainingSeconds(delta:0),nil,"no silent no-op or arbitrary value")
        assertEqual(pausedAdjustRecipe.adjustPausedCountdown(pausedAdjustIntent,delta:-5,at:pausedAdjustTime),true,"explicit paused shortening")
        var pausedAdjustExpected=pausedAdjustOriginal;pausedAdjustExpected.countdownMinutes=20
        assertEqual(pausedAdjustRecipe,pausedAdjustExpected,"only real total changes; history, attribution, cue, elapsed and all other fields exact")
        assertEqual(pausedAdjustRecipe.deadline,nil,"confirmation must never resume")
        assertEqual(pausedAdjustRecipe.adjustPausedCountdown(pausedAdjustIntent,delta:5,at:pausedAdjustTime),false,"stale exact paused request rejected")
        let pausedAdjustFresh=FocusPausedCountdownAdjustmentIntent(session:pausedAdjustRecipe,at:pausedAdjustTime)!
        assertEqual(pausedAdjustRecipe.adjustPausedCountdown(pausedAdjustFresh,delta:5,at:pausedAdjustTime),true,"fresh explicit restore")
        assertEqual(pausedAdjustRecipe,pausedAdjustOriginal,"restore exact prior paused session")
        var pausedAdjustResume=pausedAdjustExpected
        pausedAdjustResume.start(at:base.addingTimeInterval(90))
        assertEqual(pausedAdjustResume.deadline,base.addingTimeInterval(1260),"only the real Resume establishes new remaining deadline")
        assertEqual(pausedAdjustResume.history,pausedAdjustOriginal.history,"resume cannot duplicate the committed prefix")
        assertEqual(FocusPausedCountdownAdjustmentIntent(session:explicitExtension,at:pausedAdjustTime),nil,"running uses old extension only")
        assertEqual(FocusPausedCountdownAdjustmentIntent(session:dueExtension,at:pausedAdjustTime),nil,"natural receipt must not reopen paused editing")
        var pausedAdjustNear=pausedAdjustOriginal;pausedAdjustNear.countdownMinutes=5
        assertEqual(FocusPausedCountdownAdjustmentIntent(session:pausedAdjustNear,at:pausedAdjustTime)?.choices,[5,10],"no shortening below already elapsed or minimum remainder")
        var pausedAdjustCap=pausedAdjustOriginal;pausedAdjustCap.countdownMinutes=240
        assertEqual(FocusPausedCountdownAdjustmentIntent(session:pausedAdjustCap,at:pausedAdjustTime)?.choices,[-10,-5],"bounded max 240 minutes")
        var pausedAdjustRoute=multiExtension;pausedAdjustRoute.pause(at:base.addingTimeInterval(10))
        assertEqual(FocusPausedCountdownAdjustmentIntent(session:pausedAdjustRoute,at:pausedAdjustTime),nil,"no active route mutation from single control")
        var pausedAdjustOther=pausedAdjustOriginal;pausedAdjustOther.mode = .stopwatch
        assertEqual(FocusPausedCountdownAdjustmentIntent(session:pausedAdjustOther,at:pausedAdjustTime),nil,"not a stopwatch")
        pausedAdjustOther.mode = .pomodoro
        assertEqual(FocusPausedCountdownAdjustmentIntent(session:pausedAdjustOther,at:pausedAdjustTime),nil,"not a Pomodoro")
        var perspectiveSession=FocusSession()
        perspectiveSession.changeMode(.countdown,at:base)
        perspectiveSession.configure(focus:25,rest:5,countdown:25,at:base)
        perspectiveSession.selectTask(UUID(),at:base)
        perspectiveSession.start(at:base)
        let perspectiveOriginal=perspectiveSession
        let perspective=FocusElapsedPerspective(session:perspectiveSession,at:base.addingTimeInterval(65))!
        assertEqual(perspective.seconds(current:perspectiveSession,at:base.addingTimeInterval(65.9)),65,"elapsed perspective floors actual study seconds")
        assertEqual(perspectiveSession.displaySeconds(at:base.addingTimeInterval(65.9)),1435,"original remaining readout still uses true countdown")
        assertEqual(perspectiveSession,perspectiveOriginal,"view-only projection does not mutate the actual timer, task or history")
        assertEqual(perspective.seconds(current:perspectiveSession,at:base.addingTimeInterval(-1)),nil,"before start is ineligible")
        assertEqual(perspective.seconds(current:perspectiveSession,at:base.addingTimeInterval(1500)),nil,"real natural cutoff wins")
        perspectiveSession.pause(at:base.addingTimeInterval(80))
        assertEqual(FocusElapsedPerspective(session:perspectiveSession,at:base.addingTimeInterval(81)),nil,"paused view returns original display")
        perspectiveSession.start(at:base.addingTimeInterval(120))
        assertEqual(perspective.seconds(current:perspectiveSession,at:base.addingTimeInterval(121)),nil,"new start rejects old perspective")
        assertEqual(FocusElapsedPerspective(session:perspectiveSession,at:base.addingTimeInterval(121))?.seconds(current:perspectiveSession,at:base.addingTimeInterval(121)),81,"resumed segment includes only actual study, not pause")
        var perspectiveOther=perspectiveSession
        perspectiveOther.changeMode(.stopwatch,at:base.addingTimeInterval(122))
        assertEqual(FocusElapsedPerspective(session:perspectiveOther,at:base.addingTimeInterval(123)),nil,"not a stopwatch mode switch")
        perspectiveOther.changeMode(.pomodoro,at:base.addingTimeInterval(124))
        assertEqual(FocusElapsedPerspective(session:perspectiveOther,at:base.addingTimeInterval(125)),nil,"not a Pomodoro stage")
        assertEqual(FocusElapsedPerspective(session:multiExtension,at:base.addingTimeInterval(10)),nil,"not a multi-route or stopover")
        let fixedStudyBudgetRouteSession=FocusSession()
        let budgetDraft35=FocusDepartureDraft(destination:.single(FocusSingleDeparture(minutes:35)!),
            intention:"自习",withSound:false,enterImmersive:true,taskSelection:.unlinked)
        let budgetIntent35=FocusBudgetRouteIntent(session:fixedStudyBudgetRouteSession,arrival:nil,draft:budgetDraft35)!
        assertEqual(budgetIntent35.plan.studyMinutes,[16,16],"even split of actual fixed available study minutes")
        assertEqual(budgetIntent35.plan.stopMinutes,3,"two stations include one real planned stop")
        assertEqual(budgetIntent35.plan.totalMinutes,35,"rest is included, not extra time")
        assertEqual(budgetIntent35.reviewLabel,"专注 16 分钟 · 停靠 3 分钟 · 专注 16 分钟","explicit per-leg review")
        assertEqual(budgetIntent35.preparedDraft.taskSelection,budgetDraft35.taskSelection,"preserve explicit original local task choice")
        assertEqual(budgetIntent35.preparedDraft.withSound,false,"preparing must not change explicit sound choice")
        for budgetValue in [19,20,55,56,120,121] {
            let draft=FocusDepartureDraft(destination:.single(FocusSingleDeparture(minutes:budgetValue)!),
                intention:"",withSound:false,enterImmersive:true,taskSelection:.unlinked)
            let intent=FocusBudgetRouteIntent(session:fixedStudyBudgetRouteSession,arrival:nil,draft:draft)
            if (20...120).contains(budgetValue) {
                assertEqual(intent?.plan.totalMinutes,budgetValue,"complete original budget")
                assertEqual(intent?.plan.studyMinutes.count,budgetValue<=55 ? 2:3,"bounded station count")
                let study=intent!.plan.studyMinutes
                assertEqual(study.max()! - study.min()! <= 1,true,"remaining study minutes differ by at most one")
            } else {assertEqual(intent,nil,"unsupported fixed duration is not offered")}
        }
        assertEqual(budgetIntent35.mayAdopt(current:fixedStudyBudgetRouteSession,arrival:nil,draft:budgetDraft35,tasks:[]),true,"exact fixed source")
        assertEqual(budgetIntent35.mayRestore(current:fixedStudyBudgetRouteSession,arrival:nil,draft:budgetIntent35.preparedDraft,tasks:[]),true,"exact adopted draft can restore")
        assertEqual(budgetIntent35.mayAdopt(current:fixedStudyBudgetRouteSession,arrival:nil,draft:budgetIntent35.preparedDraft,tasks:[]),false,"old adopt after use is stale")
        assertEqual(budgetIntent35.mayRestore(current:fixedStudyBudgetRouteSession,arrival:nil,draft:budgetDraft35,tasks:[]),false,"old restore after return is stale")
        let editedBudgetDraft=FocusDepartureDraft(destination:.route(budgetIntent35.plan),intention:"后来手改",withSound:false,enterImmersive:true,taskSelection:.unlinked)
        assertEqual(budgetIntent35.mayRestore(current:fixedStudyBudgetRouteSession,arrival:nil,draft:editedBudgetDraft,tasks:[]),false,"do not overwrite a later goal")
        let budgetLinkedTask=StudyTask(title:"本次预算任务")
        let budgetLinkedChoice=FocusDepartureTaskSelection(task:budgetLinkedTask)!
        let budgetLinkedDraft=FocusDepartureDraft(destination:budgetDraft35.destination,intention:"自习",withSound:false,
            enterImmersive:true,taskSelection:budgetLinkedChoice)
        let budgetLinkedIntent=FocusBudgetRouteIntent(session:fixedStudyBudgetRouteSession,arrival:nil,draft:budgetLinkedDraft)!
        assertEqual(budgetLinkedIntent.mayAdopt(current:fixedStudyBudgetRouteSession,arrival:nil,draft:budgetLinkedDraft,tasks:[budgetLinkedTask]),true,"current explicit task is valid")
        var budgetRenamedTask=budgetLinkedTask
        budgetRenamedTask.title="后来重命名"
        assertEqual(budgetLinkedIntent.mayAdopt(current:fixedStudyBudgetRouteSession,arrival:nil,draft:budgetLinkedDraft,tasks:[budgetRenamedTask]),false,"stale task name cannot be carried into a route")
        assertEqual(budgetLinkedIntent.mayRestore(current:fixedStudyBudgetRouteSession,arrival:nil,draft:budgetLinkedIntent.preparedDraft,tasks:[]),false,"deleted task cannot be restored")
        var budgetChangedSession=fixedStudyBudgetRouteSession
        budgetChangedSession.changeMode(.stopwatch,at:base)
        assertEqual(budgetIntent35.mayAdopt(current:budgetChangedSession,arrival:nil,draft:budgetDraft35,tasks:[]),false,"changed actual session rejects a stale suggestion")
        assertEqual(FocusBudgetRouteIntent(session:fixedStudyBudgetRouteSession,arrival:nil,
            draft:FocusDepartureDraft(destination:.program(.classic),intention:"",withSound:false,enterImmersive:true)),nil,"no fabricated fixed source")
        var approachDemo=FocusSession()
        approachDemo.changeMode(.countdown,at:base)
        approachDemo.configure(focus:25,rest:5,countdown:1,at:base)
        approachDemo.start(at:base)
        let approachUnchanged=approachDemo
        assertEqual(FocusArrivalApproachPhase.resolve(session:approachDemo,at:base.addingTimeInterval(44.99),eligible:true),.ordinary,"actual remaining above fifteen seconds")
        assertEqual(FocusArrivalApproachPhase.resolve(session:approachDemo,at:base.addingTimeInterval(45),eligible:true),.approaching,"exact fifteen second boundary")
        assertEqual(FocusArrivalApproachPhase.resolve(session:approachDemo,at:base.addingTimeInterval(59.99),eligible:true),.approaching,"still before actual cutoff")
        assertEqual(FocusArrivalApproachPhase.resolve(session:approachDemo,at:base.addingTimeInterval(60),eligible:true),.hidden,"expired never predicts arrival")
        assertEqual(FocusArrivalApproachPhase.resolve(session:approachDemo,at:base.addingTimeInterval(46),eligible:false),.hidden,"hidden or pure owner never signals")
        assertEqual(approachDemo,approachUnchanged,"presentation does not change the exact session")
        approachDemo.pause(at:base.addingTimeInterval(46))
        assertEqual(FocusArrivalApproachPhase.resolve(session:approachDemo,at:base.addingTimeInterval(46),eligible:true),.hidden,"paused never claims imminent arrival")
        approachDemo.changeMode(.stopwatch,at:base.addingTimeInterval(47))
        approachDemo.start(at:base.addingTimeInterval(47))
        assertEqual(FocusArrivalApproachPhase.resolve(session:approachDemo,at:base.addingTimeInterval(59),eligible:true),.hidden,"free journey has no terminal approach")
        assertEqual(FocusArrivalApproachPhase.resolve(session:multiExtension,at:base.addingTimeInterval(10),eligible:true),.hidden,"multi-route journey retains its actual station semantics")
        assertEqual(JourneyClockLabel.format(seconds:0),"00:00","complete arrival readout")
        assertEqual(JourneyClockLabel.format(seconds:840),"14:00","all four digits across a minute boundary")
        assertEqual(JourneyClockLabel.format(seconds:839),"13:59","one atomic next value")
        assertEqual(JourneyClockLabel.format(seconds:3600),"1:00:00","whole hour readout")
        assertEqual(JourneyClockLabel.format(seconds:360000),"100:00:00","stopwatch hours are never clipped by formatting")
        let nativeClockSamples=[842,841,840,839,837]
        assertEqual(JourneyClockLabel.matchesCapturedCountdown(first:"14:00",second:"13:59",samples:nativeClockSamples),true,"exact captured values from the native sample sequence")
        assertEqual(JourneyClockLabel.matchesCapturedCountdown(first:"14:0",second:"13:59",samples:nativeClockSamples),false,"missing digit must fail")
        assertEqual(JourneyClockLabel.matchesCapturedCountdown(first:"14:00",second:"14:00",samples:nativeClockSamples),false,"identical real readouts cannot pass")
        assertEqual(JourneyClockLabel.matchesCapturedCountdown(first:"13:59",second:"14:00",samples:nativeClockSamples),false,"reverse sample order fails")
        assertEqual(JourneyClockLabel.matchesCapturedCountdown(first:"14:02",second:"13:59",samples:[842,839]),false,"no consecutive actual mounted values fails")
        let elapsedCropCanvas=ElapsedOCRPixelRect(x:0,y:0,width:712,height:309)
        let elapsedLeft=(text:"00:",rect:ElapsedOCRPixelRect(x:27,y:68,width:320,height:152))
        let elapsedRight=(text:"03",rect:ElapsedOCRPixelRect(x:357,y:69,width:300,height:151))
        let elapsedObserved: Set<String> = ["00:02","00:03","00:04"]
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedLeft,elapsedRight],canvas:elapsedCropCanvas,observed:elapsedObserved),"00:03","all actual adjacent OCR fragments form one mounted label")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedRight,elapsedLeft],canvas:elapsedCropCanvas,observed:elapsedObserved),"00:03","geometry determines order, not Vision array order")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedLeft,elapsedRight],canvas:elapsedCropCanvas,observed:["00:04"]),nil,"different actual observed label fails")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedLeft],canvas:elapsedCropCanvas,observed:elapsedObserved),nil,"missing fragment fails")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedLeft,elapsedRight,elapsedRight],canvas:elapsedCropCanvas,observed:elapsedObserved),nil,"ambiguous third observation fails")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedLeft,(text:"03",rect:ElapsedOCRPixelRect(x:345,y:69,width:300,height:151))],canvas:elapsedCropCanvas,observed:elapsedObserved),nil,"overlapping fragments fail")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedLeft,(text:"03",rect:ElapsedOCRPixelRect(x:380,y:69,width:300,height:151))],canvas:elapsedCropCanvas,observed:elapsedObserved),nil,"unrelated far fragment fails")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedLeft,(text:"03",rect:ElapsedOCRPixelRect(x:357,y:95,width:300,height:151))],canvas:elapsedCropCanvas,observed:elapsedObserved),nil,"different baseline fails")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([(text:"00",rect:elapsedLeft.rect),elapsedRight],canvas:elapsedCropCanvas,observed:elapsedObserved),nil,"no inferred colon")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([(text:"0O:",rect:elapsedLeft.rect),elapsedRight],canvas:elapsedCropCanvas,observed:elapsedObserved),nil,"no character correction")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedLeft,(text:"63",rect:elapsedRight.rect)],canvas:elapsedCropCanvas,observed:["00:63"]),nil,"invalid seconds are not a clock")
        assertEqual(JourneyClockLabel.matchesElapsedFragments([elapsedLeft,(text:"03",rect:ElapsedOCRPixelRect(x:357,y:69,width:370,height:151))],canvas:elapsedCropCanvas,observed:elapsedObserved),nil,"outside original crop fails")
        assertEqual(ReadoutRefreshPolicy.animatesReadout(elaborate:MotionPolicy.allowsElaborate(enabled:true,reduceMotion:true,economy:false,lowPower:false),
                                                        quiet:false,pure:false),false,"reduce motion controls continuous readout")
        assertEqual(ReadoutRefreshPolicy.animatesReadout(elaborate:MotionPolicy.allowsElaborate(enabled:true,reduceMotion:false,economy:true,lowPower:false),
                                                        quiet:false,pure:false),false,"economy controls continuous readout")
        assertEqual(ReadoutRefreshPolicy.animatesReadout(elaborate:MotionPolicy.allowsElaborate(enabled:true,reduceMotion:false,economy:false,lowPower:true),
                                                        quiet:false,pure:false),false,"low power controls continuous readout")

        // Measured toolbar packing reserves both real control groups first.
        assertEqual(ImmersiveToolbarPacking.choose(width:404,leading:44,center:130,trailing:142,gap:5),
                    .inline,"normal native fullscreen retains single row")
        assertEqual(ImmersiveToolbarPacking.choose(width:284,leading:44,center:110,trailing:142,gap:5),
                    .stacked,"narrow restore text gets a full row")
        assertEqual(ImmersiveToolbarPacking.choose(width:404,leading:44,center:250,trailing:142,gap:5),
                    .stacked,"large dynamic text never compresses controls")
        assertEqual(ImmersiveToolbarPacking.choose(width:190,leading:44,center:110,trailing:142,gap:5),
                    .splitControls,"extremely narrow window separates control groups")
        assertEqual(ImmersiveToolbarPacking.choose(width:196,leading:44,center:0,trailing:142,gap:5),
                    .inline,"inclusive exact width")
        assertEqual(ImmersiveToolbarPacking.choose(width:.nan,leading:44,center:110,trailing:142,gap:5),
                    .splitControls,"invalid width is not inline")

        // Ordinary visible control matches its exact rendered state, including
        // real waiting/rest actions. No timer or later phase can reuse an old tap.
        var primary=FocusSession()
        primary.changeMode(.countdown,at:base)
        primary.configure(focus:25,rest:5,countdown:1,at:base)
        let primaryDepart=FocusPrimaryControlIntent(session:primary)
        assertEqual(primaryDepart.action,.depart,"normal idle has explicit departure")
        assertEqual(primaryDepart.permits(current:primary,at:base),true,"current normal departure allowed")
        primary.start(at:base)
        let primaryPause=FocusPrimaryControlIntent(session:primary)
        assertEqual(primaryPause.action,.pause,"actual running normal Pause")
        assertEqual(primaryDepart.permits(current:primary,at:base),false,"old departure cannot become pause")
        assertEqual(primaryPause.permits(current:primary,at:base.addingTimeInterval(1)),true,"real current pause")
        assertEqual(primaryPause.permits(current:primary,at:primary.deadline!),false,"normal old pause rejected at real deadline even before reconciliation")
        primary.pause(at:base.addingTimeInterval(20))
        let primaryResume=FocusPrimaryControlIntent(session:primary)
        assertEqual(primaryResume.action,.resume,"actual paused normal continue")
        assertEqual(primaryPause.permits(current:primary,at:base.addingTimeInterval(21)),false,"old pause never resumes")
        primary.start(at:base.addingTimeInterval(25))
        assertEqual(primaryResume.permits(current:primary,at:base.addingTimeInterval(26)),false,"old resume never pauses newer run")
        let lastPause=FocusPrimaryControlIntent(session:primary),primaryDeadline=primary.deadline!
        _=primary.reconcile(at:primaryDeadline)
        assertEqual(lastPause.permits(current:primary,at:primaryDeadline),false,"real arrival cannot become new departure via stale pause")
        assertEqual(FocusPrimaryControlIntent(session:primary).action,.repeatCountdown,"fresh actual terminal departure available")

        var primaryRoute=FocusSession()
        let primaryPlan=FocusRoutePlan(goal:"测试旅途",studyMinutes:[1,1],stopMinutes:1)!
        _=primaryRoute.startRoute(primaryPlan,at:base)
        let stationPause=FocusPrimaryControlIntent(session:primaryRoute)
        _=primaryRoute.reconcile(at:base.addingTimeInterval(60))
        let nextStop=FocusPrimaryControlIntent(session:primaryRoute)
        assertEqual(nextStop.action,.nextStop,"actual first arrival can explicitly start stopover")
        assertEqual(stationPause.permits(current:primaryRoute,at:base.addingTimeInterval(60)),false,"stale station pause cannot start stop")
        primaryRoute.start(at:base.addingTimeInterval(62))
        let stopPause=FocusPrimaryControlIntent(session:primaryRoute)
        assertEqual(nextStop.permits(current:primaryRoute,at:base.addingTimeInterval(63)),false,"stale continue cannot pause actual stop")
        _=primaryRoute.reconcile(at:base.addingTimeInterval(122))
        assertEqual(FocusPrimaryControlIntent(session:primaryRoute).action,.nextStudy,"actual completed stop explicitly offers next study")
        assertEqual(stopPause.permits(current:primaryRoute,at:base.addingTimeInterval(122)),false,"old stop pause cannot start study")
        primaryRoute.start(at:base.addingTimeInterval(123))
        _=primaryRoute.reconcile(at:base.addingTimeInterval(183))
        assertEqual(FocusPrimaryControlIntent(session:primaryRoute).action,.restartRoute,"actual last station can explicitly restart route")

        var primaryPomodoro=FocusSession()
        primaryPomodoro.configure(focus:1,rest:1,countdown:1,at:base)
        primaryPomodoro.configurePomodoro(longBreak:1,rounds:2,autoAdvance:false)
        assertEqual(FocusRestSkipIntent(session:primaryPomodoro),nil,"study cannot be skipped as rest")
        primaryPomodoro.start(at:base)
        let oldWork=FocusPrimaryControlIntent(session:primaryPomodoro)
        _=primaryPomodoro.reconcile(at:base.addingTimeInterval(60))
        let preparedRest=FocusPrimaryControlIntent(session:primaryPomodoro)
        assertEqual(preparedRest.action,.startRest,"actual waiting Pomodoro offers start rest")
        assertEqual(oldWork.permits(current:primaryPomodoro,at:base.addingTimeInterval(60)),false,"old work pause cannot start rest")
        let unstartedSkip=FocusRestSkipIntent(session:primaryPomodoro)!
        assertEqual(unstartedSkip.permits(current:primaryPomodoro,at:base.addingTimeInterval(61)),true,"same real prepared rest can be explicitly skipped")
        primaryPomodoro.start(at:base.addingTimeInterval(62))
        let timedSkip=FocusRestSkipIntent(session:primaryPomodoro)!
        assertEqual(unstartedSkip.permits(current:primaryPomodoro,at:base.addingTimeInterval(63)),false,"old prepared skip cannot skip a different actual running rest")
        assertEqual(timedSkip.permits(current:primaryPomodoro,at:base.addingTimeInterval(63)),true,"same current rest can skip")
        assertEqual(timedSkip.permits(current:primaryPomodoro,at:base.addingTimeInterval(122)),false,"natural rest cutoff wins even before tick")
        _=primaryPomodoro.reconcile(at:base.addingTimeInterval(122))
        assertEqual(timedSkip.permits(current:primaryPomodoro,at:base.addingTimeInterval(122)),false,"old skip cannot erase natural rest arrival")
        assertEqual(primaryPomodoro.completedFocusSessions,1,"natural rest does not count as study")
        var primaryAuto=FocusSession()
        primaryAuto.configure(focus:1,rest:1,countdown:1,at:base)
        primaryAuto.configurePomodoro(longBreak:1,rounds:2,autoAdvance:true)
        primaryAuto.start(at:base)
        let autoOld=FocusPrimaryControlIntent(session:primaryAuto)
        _=primaryAuto.advanceIfDue(at:base.addingTimeInterval(60),inForeground:true)
        assertEqual(primaryAuto.isRunning,true,"existing real automatic rest remains running")
        assertEqual(autoOld.permits(current:primaryAuto,at:base.addingTimeInterval(60)),false,"stale prior Pause cannot pause auto-advanced rest")
        var primaryWatch=FocusSession()
        primaryWatch.changeMode(.stopwatch,at:base)
        primaryWatch.start(at:base)
        let watchPause=FocusPrimaryControlIntent(session:primaryWatch)
        assertEqual(watchPause.permits(current:primaryWatch,at:base.addingTimeInterval(500)),true,"real stopwatch pause has no invented deadline")
        assertEqual(watchPause.permits(current:primaryWatch,at:Date(timeIntervalSinceReferenceDate:.infinity)),false,"invalid action date rejected")

        // Minimal pure fullscreen actions cannot turn into departures or repeats.
        var pureFocus=FocusSession()
        assertEqual(FocusPureControlIntent(session:pureFocus),nil,"pure idle exposes no departure")
        pureFocus.start(at:base)
        let purePause=FocusPureControlIntent(session:pureFocus)!
        assertEqual(purePause.action,.pause,"pure running exposes pause")
        assertEqual(purePause.permits(current:pureFocus,at:base.addingTimeInterval(10)),true,"pure exact pause")
        assertEqual(purePause.permits(current:pureFocus,at:pureFocus.deadline!),false,"expired pure pause rejected")
        pureFocus.pause(at:base.addingTimeInterval(10))
        let pureResume=FocusPureControlIntent(session:pureFocus)!
        assertEqual(pureResume.action,.resume,"pure paused exposes resume")
        assertEqual(purePause.permits(current:pureFocus,at:base.addingTimeInterval(11)),false,"stale pure pause never resumes")
        pureFocus.start(at:base.addingTimeInterval(12))
        assertEqual(pureResume.permits(current:pureFocus,at:base.addingTimeInterval(13)),false,"stale pure resume never pauses")
        assertEqual(FocusPureControlIntent(session:waiting),nil,"pure waiting route exposes no continuation")
        var pureWatch=FocusSession()
        pureWatch.changeMode(.stopwatch,at:base)
        pureWatch.start(at:base)
        pureWatch.pause(at:base.addingTimeInterval(1))
        assertEqual(FocusPureControlIntent(session:pureWatch)?.action,.resume,"real stopwatch pause can resume")
        var pureSleep=SleepTimerState()
        assertEqual(SleepPureStopIntent(revision:0,timer:pureSleep,hasPlaybackRequest:false),nil,"pure silent night cannot start audio")
        let unscheduledStop=SleepPureStopIntent(revision:1,timer:pureSleep,hasPlaybackRequest:true)!
        assertEqual(unscheduledStop.includesSchedule,false,"only sound stop has no fictitious timer")
        assertEqual(unscheduledStop.permits(currentRevision:1,timer:pureSleep,hasPlaybackRequest:true,at:base),true,"pure unscheduled request can stop")
        assertEqual(unscheduledStop.permits(currentRevision:2,timer:pureSleep,hasPlaybackRequest:true,at:base),false,"old audio stop cannot clear new request")
        pureSleep.start(minutes:30,at:base)
        let scheduledStop=SleepPureStopIntent(revision:3,timer:pureSleep,hasPlaybackRequest:true)!
        assertEqual(scheduledStop.includesSchedule,true,"scheduled stop explicitly includes actual timer")
        assertEqual(scheduledStop.permits(currentRevision:3,timer:pureSleep,hasPlaybackRequest:false,at:base),true,"active timer is stoppable even without playback")
        assertEqual(scheduledStop.permits(currentRevision:3,timer:pureSleep,hasPlaybackRequest:true,at:pureSleep.deadline!),false,"natural sleep deadline wins pure stop")
        let idleAudio=SleepTimerState()
        let displayedPlay=AmbientPlaybackControlIntent(revision:1,timer:idleAudio,playing:false,awaitingResume:false)
        assertEqual(displayedPlay.action,.start,"silent environment explicitly offers Play")
        assertEqual(displayedPlay.permits(currentRevision:1,timer:idleAudio,playing:false,awaitingResume:false,at:base),true,"current explicit Play is permitted")
        assertEqual(displayedPlay.permits(currentRevision:1,timer:idleAudio,playing:true,awaitingResume:false,at:base),false,"old Play cannot stop actual audio")
        assertEqual(displayedPlay.permits(currentRevision:1,timer:idleAudio,playing:false,awaitingResume:true,at:base),false,"old Play cannot cancel pending system recovery")
        assertEqual(displayedPlay.permits(currentRevision:2,timer:idleAudio,playing:false,awaitingResume:false,at:base),false,"old Play cannot start after a newer request ended")
        assertEqual(displayedPlay.permits(currentRevision:1,timer:pureSleep,playing:false,awaitingResume:false,at:base),false,"old Play cannot replace a real schedule")
        let displayedStop=AmbientPlaybackControlIntent(revision:3,timer:pureSleep,playing:true,awaitingResume:false)
        assertEqual(displayedStop.action,.stop,"actual playing night explicitly offers Stop")
        assertEqual(displayedStop.permits(currentRevision:3,timer:pureSleep,playing:true,awaitingResume:false,at:base),true,"current early Stop is permitted")
        assertEqual(displayedStop.permits(currentRevision:3,timer:pureSleep,playing:true,awaitingResume:false,at:pureSleep.deadline!),false,"due cutoff always wins before old Stop")
        assertEqual(displayedStop.permits(currentRevision:4,timer:idleAudio,playing:false,awaitingResume:false,at:pureSleep.deadline!),false,"naturally completed Stop can never become Play")
        assertEqual(displayedStop.permits(currentRevision:3,timer:pureSleep,playing:false,awaitingResume:true,at:base),false,"old Stop does not silently switch to a different displayed action")
        let displayedCancel=AmbientPlaybackControlIntent(revision:3,timer:pureSleep,playing:false,awaitingResume:true)
        assertEqual(displayedCancel.action,.cancelResume,"interrupted request explicitly offers cancel recovery")
        assertEqual(displayedCancel.permits(currentRevision:3,timer:pureSleep,playing:false,awaitingResume:true,at:base),true,"same pending recovery may be cancelled")
        assertEqual(displayedCancel.permits(currentRevision:3,timer:pureSleep,playing:true,awaitingResume:false,at:base),false,"old cancel cannot stop a now-resumed request")
        let unscheduledAudioStop=AmbientPlaybackControlIntent(revision:7,timer:idleAudio,playing:true,awaitingResume:false)
        assertEqual(unscheduledAudioStop.permits(currentRevision:7,timer:idleAudio,playing:true,awaitingResume:false,at:base),true,"untimed original sound can be stopped")
        assertEqual(unscheduledAudioStop.permits(currentRevision:8,timer:idleAudio,playing:true,awaitingResume:false,at:base),false,"stale untimed Stop cannot stop a newer request")
        let scheduledWithoutPlayer=AmbientPlaybackControlIntent(revision:9,timer:pureSleep,playing:false,awaitingResume:false)
        assertEqual(scheduledWithoutPlayer.action,.stop,"active schedule cannot offer accidental Play even if players are not ready")
        assertEqual(displayedPlay.permits(currentRevision:1,timer:idleAudio,playing:false,awaitingResume:false,at:Date(timeIntervalSinceReferenceDate:.nan)),false,"invalid observation time cannot command playback")
        let departureTicket=FocusTicket(title:"本地测试票卡",minutes:37,goal:"完成练习")!
        let departureDraft=FocusDepartureDraft(destination:.ticket(departureTicket),intention:departureTicket.goal,
                                                withSound:false,enterImmersive:true)
        var departurePaused=FocusSession()
        departurePaused.changeMode(.countdown,at:base)
        departurePaused.start(at:base)
        let departureNow=base.addingTimeInterval(20)
        departurePaused.pause(at:departureNow)
        let pendingDeparture=FocusDepartureIntent(session:departurePaused,draft:departureDraft)
        assertEqual(pendingDeparture.requiresConfirmation(at:departureNow),true,"paused actual study requires confirmation")
        assertEqual(pendingDeparture.permits(current:departurePaused,tickets:[departureTicket],currentDraft:departureDraft,confirmed:false,at:departureNow),false,"unconfirmed replacement rejected")
        assertEqual(pendingDeparture.permits(current:departurePaused,tickets:[departureTicket],currentDraft:departureDraft,confirmed:true,at:departureNow),true,"exact confirmed paused session/ticket accepted")
        let changedDepartureTicket=FocusTicket(id:departureTicket.id,title:departureTicket.title,minutes:41,goal:departureTicket.goal)!
        assertEqual(pendingDeparture.permits(current:departurePaused,tickets:[changedDepartureTicket],currentDraft:departureDraft,confirmed:true,at:departureNow),false,"same ticket ID with edited value rejected")
        assertEqual(pendingDeparture.permits(current:departurePaused,tickets:[],currentDraft:departureDraft,confirmed:true,at:departureNow),false,"deleted selected ticket never falls back")
        let changedDepartureDraft=FocusDepartureDraft(destination:.ticket(departureTicket),intention:"另一目标",withSound:true,enterImmersive:false)
        assertEqual(pendingDeparture.permits(current:departurePaused,tickets:[departureTicket],currentDraft:changedDepartureDraft,confirmed:true,at:departureNow),false,"changed goal and explicit sound/fullscreen cannot use old confirmation")
        assertEqual(pendingDeparture.permits(current:departurePaused,tickets:[departureTicket],currentDraft:nil,confirmed:true,at:departureNow),false,"missing draft rejected")
        var replacementPaused=departurePaused
        replacementPaused.start(at:departureNow)
        replacementPaused.pause(at:departureNow.addingTimeInterval(1))
        assertEqual(pendingDeparture.permits(current:replacementPaused,tickets:[departureTicket],currentDraft:departureDraft,confirmed:true,at:departureNow.addingTimeInterval(1)),false,"another paused session cannot use old confirmation")
        var departureRunning=departurePaused
        departureRunning.start(at:departureNow)
        assertEqual(pendingDeparture.permits(current:departureRunning,tickets:[departureTicket],currentDraft:departureDraft,confirmed:true,at:departureNow),false,"running study never replaced")
        let readyDeparture=FocusSession()
        let programDraft=FocusDepartureDraft(destination:.program(.classic),intention:"",withSound:false,enterImmersive:false)
        let readyIntent=FocusDepartureIntent(session:readyDeparture,draft:programDraft)
        assertEqual(readyIntent.permits(current:readyDeparture,tickets:[],currentDraft:programDraft,confirmed:false,at:base),true,"idle normal departure works without alert")
        let departureRoute=FocusRoutePlan(goal:"两组练习",studyMinutes:[1,2],stopMinutes:1)!
        let routeDraftForDeparture=FocusDepartureDraft(destination:.route(departureRoute),intention:departureRoute.goal,withSound:false,enterImmersive:true)
        let routePending=FocusDepartureIntent(session:departurePaused,draft:routeDraftForDeparture)
        assertEqual(routePending.permits(current:departurePaused,tickets:[],currentDraft:routeDraftForDeparture,confirmed:true,at:departureNow),true,"same actual confirmed route accepted")
        let otherRouteDraft=FocusDepartureDraft(destination:.route(FocusRoutePlan(goal:departureRoute.goal,studyMinutes:[2,2],stopMinutes:1)!),intention:departureRoute.goal,withSound:false,enterImmersive:true)
        assertEqual(routePending.permits(current:departurePaused,tickets:[],currentDraft:otherRouteDraft,confirmed:true,at:departureNow),false,"changed route cannot use old confirmation")
        // The departure's written goal and its explicit task attribution
        // can differ; checking/editing a task invalidates a pending selection.
        let oldDepartureTask=StudyTask(title:"之前作业"),newDepartureTask=StudyTask(title:"新的课内作业")
        let newAttribution=FocusDepartureTaskSelection(task:newDepartureTask)!
        var taskPaused=FocusSession()
        taskPaused.changeMode(.countdown,at:base)
        taskPaused.selectTask(oldDepartureTask.id,at:base)
        taskPaused.start(at:base)
        taskPaused.pause(at:departureNow)
        let originalTaskHistory=taskPaused.history
        let chosenDeparture=FocusDepartureDraft(destination:.program(.sprint),intention:"自填的小目标",
                                                withSound:false,enterImmersive:false,taskSelection:newAttribution)
        let chosenIntent=FocusDepartureIntent(session:taskPaused,draft:chosenDeparture)
        assertEqual(taskPaused.selectedTaskID,oldDepartureTask.id,"new draft does not edit real paused task")
        assertEqual(chosenIntent.permits(current:taskPaused,tickets:[],currentDraft:chosenDeparture,confirmed:false,at:departureNow,tasks:[oldDepartureTask,newDepartureTask]),false,"task choice cannot bypass actual pause approval")
        assertEqual(chosenIntent.permits(current:taskPaused,tickets:[],currentDraft:chosenDeparture,confirmed:true,at:departureNow,tasks:[oldDepartureTask,newDepartureTask]),true,"actual pending task title/identity and exact paused session permitted")
        assertEqual(chosenIntent.permits(current:taskPaused,tickets:[],currentDraft:chosenDeparture,confirmed:true,at:departureNow,tasks:[oldDepartureTask]),false,"deleted linked task invalidates old confirmation")
        var renamedDepartureTask=newDepartureTask
        renamedDepartureTask.title="更新的题目"
        assertEqual(chosenIntent.permits(current:taskPaused,tickets:[],currentDraft:chosenDeparture,confirmed:true,at:departureNow,tasks:[oldDepartureTask,renamedDepartureTask]),false,"renamed linked task invalidates old confirmation")
        var completedDepartureTask=newDepartureTask
        completedDepartureTask.toggleCompletion(at:departureNow)
        assertEqual(FocusDepartureTaskSelection(task:completedDepartureTask),nil,"finished task excluded")
        assertEqual(chosenIntent.permits(current:taskPaused,tickets:[],currentDraft:chosenDeparture,confirmed:true,at:departureNow,tasks:[oldDepartureTask,completedDepartureTask]),false,"completed linked task invalidates old confirmation")
        let detachedDraft=FocusDepartureDraft(destination:.program(.sprint),intention:"自填的小目标",
                                             withSound:false,enterImmersive:false,taskSelection:.unlinked)
        assertEqual(chosenIntent.permits(current:taskPaused,tickets:[],currentDraft:detachedDraft,confirmed:true,at:departureNow,tasks:[oldDepartureTask,newDepartureTask]),false,"different association cannot reuse old approval")
        var changedTaskPause=taskPaused
        changedTaskPause.selectTask(nil,at:departureNow)
        assertEqual(chosenIntent.permits(current:changedTaskPause,tickets:[],currentDraft:chosenDeparture,confirmed:true,at:departureNow,tasks:[oldDepartureTask,newDepartureTask]),false,"changed previous association invalidates paused snapshot")
        var nextLinked=taskPaused
        assertEqual(newAttribution.apply(to:&nextLinked,at:departureNow),true,"validated choice updates only nonrunning copy")
        assertEqual(nextLinked.history,originalTaskHistory,"past paused study retains original task")
        assertEqual(FocusProgram.sprint.start(&nextLinked,at:departureNow),true,"same original program begins new linked interval")
        assertEqual(nextLinked.selectedTaskID,newDepartureTask.id,"new actual interval belongs to chosen task")
        assertEqual(FocusJourney(session:nextLinked,intention:chosenDeparture.intention,taskTitle:newDepartureTask.title,at:departureNow).destination,"自填的小目标","written goal independent of task attribution")
        assertEqual(FocusJourney(session:nextLinked,intention:nil,taskTitle:newDepartureTask.title,at:departureNow).destination,newDepartureTask.title,"empty goal naturally falls back to actual linked task")
        assertEqual(FocusDepartureTaskSelection.unlinked.apply(to:&nextLinked,at:departureNow.addingTimeInterval(1)),false,"draft association cannot be applied to a running session")
        nextLinked.pause(at:departureNow.addingTimeInterval(5))
        assertEqual(nextLinked.history?.last?.taskID,newDepartureTask.id,"new real record has selected task")
        assertEqual(nextLinked.history?.first?.taskID,oldDepartureTask.id,"old real record retains old task")
        assertEqual(nextLinked.history?.last?.start,departureNow,"new actual record starts at departure")
        assertEqual(nextLinked.history?.last?.end,departureNow.addingTimeInterval(5),"new actual record ends at actual pause")
        let keptLinkedHistory=nextLinked.history
        assertEqual(FocusDepartureTaskSelection.unlinked.apply(to:&nextLinked,at:departureNow.addingTimeInterval(5)),true,"explicit next departure can be untied")
        assertEqual(nextLinked.selectedTaskID,nil,"unlinked next interval not counted to earlier task")
        assertEqual(nextLinked.history,keptLinkedHistory,"unlinking never reattributes past study")
        // Existing actual attribution, not wall-clock time or a completion estimate.
        var budgetTask=StudyTask(title:"测试计划预算")
        budgetTask.estimatedMinutes=37
        var budgetSession=FocusSession()
        budgetSession.changeMode(.stopwatch,at:base)
        budgetSession.selectTask(budgetTask.id,at:base)
        budgetSession.start(at:base)
        budgetSession.pause(at:base.addingTimeInterval(450))
        guard let suggestion=FocusTaskPlanRemainingSuggestion(task:budgetTask,session:budgetSession,at:base.addingTimeInterval(451)) else {
            fatalError("actual task budget reference missing")
        }
        assertEqual(suggestion.recordedSeconds,450,"only actual attributed focus subtracted")
        assertEqual(suggestion.minutes,30,"remaining fractional minute rounded upward for preparation")
        assertEqual(suggestion.matches(task:budgetTask,session:budgetSession,at:base.addingTimeInterval(500)),true,"no active second clock")
        var changedBudget=budgetTask;changedBudget.estimatedMinutes=40
        assertEqual(suggestion.matches(task:changedBudget,session:budgetSession,at:base),false,"changed estimate rejects old choice")
        changedBudget=budgetTask;changedBudget.title="新任务"
        assertEqual(suggestion.matches(task:changedBudget,session:budgetSession,at:base),false,"renamed task rejects old choice")
        changedBudget=budgetTask;changedBudget.isDone=true
        assertEqual(FocusTaskPlanRemainingSuggestion(task:changedBudget,session:budgetSession,at:base),nil,"completed task has no plan suggestion")
        changedBudget=budgetTask;changedBudget.estimatedMinutes=nil
        assertEqual(FocusTaskPlanRemainingSuggestion(task:changedBudget,session:budgetSession,at:base),nil,"missing estimate no guess")
        changedBudget=budgetTask;changedBudget.estimatedMinutes=5
        assertEqual(FocusTaskPlanRemainingSuggestion(task:changedBudget,session:budgetSession,at:base),nil,"zero remaining does not auto complete")
        changedBudget=budgetTask;changedBudget.estimatedMinutes=480
        assertEqual(FocusTaskPlanRemainingSuggestion(task:changedBudget,session:budgetSession,at:base),nil,"remaining beyond legal single duration not silently truncated")
        var newBudgetSession=budgetSession
        newBudgetSession.start(at:base.addingTimeInterval(500))
        assertEqual(FocusTaskPlanRemainingSuggestion(task:budgetTask,session:newBudgetSession,at:base.addingTimeInterval(501)),nil,"active journey never offers a ticking planning projection")
        assertEqual(suggestion.matches(task:budgetTask,session:newBudgetSession,at:base),false,"new actual session rejects old plan")
        assertEqual(FocusDepartureTaskSelection.preserve.permits(tasks:[]),true,"legacy programmatic no-choice departure remains compatible")

        assertEqual(FocusSingleDeparture(minutes:0),nil,"one-off timer lower boundary")
        assertEqual(FocusSingleDeparture(minutes:241),nil,"one-off timer upper boundary")
        assertEqual(FocusSingleDeparture(minutes:1)?.minutes,1,"one-minute one-off allowed")
        assertEqual(FocusSingleDeparture(minutes:240)?.minutes,240,"four-hour one-off allowed")
        var planningCalendar=Calendar(identifier:.gregorian)
        planningCalendar.timeZone=TimeZone(secondsFromGMT:0)!
        let referenceNow=planningCalendar.date(from:DateComponents(year:2026,month:12,day:26,hour:10,minute:0,second:20))!
        let localTarget=planningCalendar.date(from:DateComponents(year:2026,month:12,day:26,hour:10,minute:35))!
        let timeReference=FocusArrivalTimeReference(selected:localTarget,at:referenceNow,calendar:planningCalendar)!
        assertEqual(timeReference.minutes,34,"reference floors genuine available seconds, never rounds past local target")
        let wallBudgetDraft=FocusDepartureDraft(destination:.single(FocusSingleDeparture(reference:timeReference)),
            intention:"",withSound:false,enterImmersive:true,taskSelection:.unlinked)
        assertEqual(FocusBudgetRouteIntent(session:FocusSession(),arrival:nil,draft:wallBudgetDraft),nil,"do not discard the genuine absolute local reference")
        assertEqual(timeReference.matches(at:referenceNow.addingTimeInterval(20),calendar:planningCalendar),true,"same whole minutes still valid")
        assertEqual(timeReference.matches(at:referenceNow.addingTimeInterval(41),calendar:planningCalendar),false,"elapsed complete minute rejects old displayed reference")
        assertEqual(FocusArrivalTimeReference(selected:referenceNow,at:referenceNow,calendar:planningCalendar),nil,"past local target rejected")
        assertEqual(FocusArrivalTimeReference(selected:referenceNow.addingTimeInterval(14460),at:referenceNow,calendar:planningCalendar),nil,"beyond four hours not silently capped")
        let arrivalReferenceMidnight=planningCalendar.date(from:DateComponents(year:2026,month:12,day:27,hour:0,minute:0))!
        assertEqual(FocusArrivalTimeReference(selected:arrivalReferenceMidnight,at:arrivalReferenceMidnight.addingTimeInterval(-120),calendar:planningCalendar),nil,"cross-day local target rejected")
        assertEqual(FocusArrivalTimeReference.suggested(at:arrivalReferenceMidnight.addingTimeInterval(-30),calendar:planningCalendar),nil,"no valid today reference near midnight")
        var changedZone=planningCalendar;changedZone.timeZone=TimeZone(secondsFromGMT:3600)!
        assertEqual(timeReference.matches(at:referenceNow,calendar:changedZone),false,"timezone change revokes old local reference")
        var dstCalendar=Calendar(identifier:.gregorian);dstCalendar.timeZone=TimeZone(identifier:"America/New_York")!
        let fallStart=dstCalendar.date(from:DateComponents(year:2026,month:11,day:1,hour:0,minute:45))!
        let repeated=DateComponents(hour:1,minute:30,second:0)
        let earlyRepeat=dstCalendar.nextDate(after:fallStart,matching:repeated,matchingPolicy:.strict,repeatedTimePolicy:.first,direction:.forward)!
        let lateRepeat=dstCalendar.nextDate(after:fallStart,matching:repeated,matchingPolicy:.strict,repeatedTimePolicy:.last,direction:.forward)!
        assertEqual(FocusArrivalTimeReference(selected:earlyRepeat,at:fallStart,calendar:dstCalendar),nil,"repeated local clock minute rejected")
        assertEqual(FocusArrivalTimeReference(selected:lateRepeat,at:fallStart,calendar:dstCalendar),nil,"second occurrence also rejected")
        let springBefore=dstCalendar.date(from:DateComponents(year:2026,month:3,day:8,hour:1,minute:20))!
        let springAfter=dstCalendar.date(from:DateComponents(year:2026,month:3,day:8,hour:3,minute:20))!
        assertEqual(FocusArrivalTimeReference(selected:springAfter,at:springBefore,calendar:dstCalendar),nil,"intervening local clock change rejected")
        let plannedTime=FocusSingleDeparture(reference:timeReference)
        var staleTimeSession=FocusSession()
        let beforeStaleTime=staleTimeSession
        assertEqual(plannedTime.start(&staleTimeSession,at:referenceNow.addingTimeInterval(41),calendar:planningCalendar),false,"stale time reference never starts session")
        assertEqual(staleTimeSession,beforeStaleTime,"rejected local time leaves original session untouched")
        assertEqual(plannedTime.start(&staleTimeSession,at:referenceNow,calendar:planningCalendar),true,"fresh local-time plan uses the real countdown")
        assertEqual(staleTimeSession.deadline,referenceNow.addingTimeInterval(2040),"single existing clock remains duration-based")
        var seatPlan=ImmersivePlanPresentation()
        assertEqual(seatPlan.visibleChoice(wide:true,widePreference:true),true,"original first wide preference retained")
        assertEqual(seatPlan.visibleChoice(wide:false,widePreference:true),false,"original first compact choice closed")
        seatPlan.initialize(wide:false,widePreference:true)
        assertEqual(seatPlan.visibleChoice(wide:true,widePreference:true),false,"same initial compact cover remains closed on width change")
        assertEqual(seatPlan.toggle(wide:false,widePreference:true),nil,"compact explicit opening does not persist wide preference")
        seatPlan.filter = .all
        seatPlan.initialize(wide:true,widePreference:false)
        assertEqual(seatPlan.visible(chrome:true,wide:true,widePreference:false),true,"explicit compact opening remains open in same wide cover")
        assertEqual(seatPlan.filter,.all,"real chosen filter remains with cover")
        assertEqual(seatPlan.visible(chrome:false,wide:true,widePreference:false),false,"pure chrome temporarily hides plan")
        assertEqual(seatPlan.visible(chrome:true,wide:true,widePreference:false),true,"restored chrome returns same plan")
        assertEqual(seatPlan.toggle(wide:true,widePreference:true),false,"explicit wide close updates old preference")
        assertEqual(seatPlan.visibleChoice(wide:false,widePreference:true),false,"same explicit close remains closed in compact")
        assertEqual(seatPlan.filter,.all,"close or geometry does not reset filter")
        var quickTask=ImmersiveQuickTaskDraft()
        assertEqual(quickTask.newTask(),nil,"blank quick task cannot be added")
        quickTask.title=" \n  "
        assertEqual(quickTask.newTask(),nil,"whitespace quick task cannot be added")
        quickTask.title=String(repeating:"字",count:161)
        assertEqual(quickTask.newTask(),nil,"quick editor requests explicit valid title length")
        assertEqual(StudyTask.cleanedTitle(quickTask.title)?.count,160,"old shared title validator still trims to existing maximum")
        quickTask.title="  下一次物理练习  "
        let explicitTask=quickTask.newTask()
        assertEqual(explicitTask?.id,quickTask.id,"same request can only address one task identity")
        assertEqual(explicitTask?.title,"下一次物理练习","same existing cleaned task title")
        assertEqual(explicitTask?.isDone,false,"new task never automatically completes")
        assertEqual(explicitTask?.dueDate,nil,"quick add never guesses a future deadline")
        assertEqual(explicitTask?.estimatedMinutes,nil,"quick add never invents work estimate")
        assertEqual(quickTask.newTask()?.id,explicitTask?.id,"stale repetition cannot create a new task identity")
        let actualSingle=FocusSingleDeparture(minutes:35)!
        let singleDraft=FocusDepartureDraft(destination:.single(actualSingle),intention:"本次自填目标",
                                           withSound:false,enterImmersive:true,taskSelection:newAttribution)
        let singleIntent=FocusDepartureIntent(session:taskPaused,draft:singleDraft)
        assertEqual(singleIntent.permits(current:taskPaused,tickets:[],currentDraft:singleDraft,confirmed:false,at:departureNow,tasks:[oldDepartureTask,newDepartureTask]),false,"new one-off cannot bypass old pause confirmation")
        assertEqual(singleIntent.permits(current:taskPaused,tickets:[],currentDraft:singleDraft,confirmed:true,at:departureNow,tasks:[oldDepartureTask,newDepartureTask]),true,"fresh one-off needs no saved ticket")
        let changedSingle=FocusDepartureDraft(destination:.single(FocusSingleDeparture(minutes:36)!),intention:singleDraft.intention,withSound:false,enterImmersive:true,taskSelection:newAttribution)
        assertEqual(singleIntent.permits(current:taskPaused,tickets:[],currentDraft:changedSingle,confirmed:true,at:departureNow,tasks:[oldDepartureTask,newDepartureTask]),false,"old approval cannot change minutes")
        assertEqual(singleIntent.permits(current:taskPaused,tickets:[],currentDraft:singleDraft,confirmed:true,at:departureNow,tasks:[oldDepartureTask,completedDepartureTask]),false,"one-off still requires valid unfinished task")
        var singleSession=taskPaused
        assertEqual(newAttribution.apply(to:&singleSession,at:departureNow),true,"real selected task applied to local paused copy")
        assertEqual(actualSingle.start(&singleSession,at:departureNow),true,"one-off starts only through real FocusSession")
        assertEqual(singleSession.mode,.countdown,"one-off uses ordinary countdown")
        assertEqual(singleSession.countdownMinutes,35,"one-off exact selected length")
        assertEqual(singleSession.deadline,departureNow.addingTimeInterval(2100),"same real absolute timer")
        assertEqual(singleSession.activeRoute,nil,"one-off not an artificial route")
        assertEqual(singleSession.history,taskPaused.history,"old actual history remains")
        assertEqual(singleSession.selectedTaskID,newDepartureTask.id,"one-off respects linked actual task")
        assertEqual(FocusJourney(session:singleSession,intention:singleDraft.intention,taskTitle:newDepartureTask.title,at:departureNow).destination,"本次自填目标","one-off real goal independent of task")
        let originalRunningSingle=singleSession
        assertEqual(actualSingle.start(&singleSession,at:departureNow.addingTimeInterval(1)),false,"one-off cannot replace active session")
        assertEqual(singleSession,originalRunningSingle,"active one-off unchanged by refused new start")

        let readySleepControls=SleepControlPresentation(intent:displayedPlay,completed:false)
        assertEqual(readySleepControls.primaryTitle,"开始助眠","idle night offers explicit start")
        assertEqual(SleepControlPresentation(intent:displayedPlay,completed:true).primaryTitle,"开始下一次","completed real night remains completed until explicit new start")
        let untimedSleepControls=SleepControlPresentation(intent:unscheduledAudioStop,completed:false)
        assertEqual(untimedSleepControls.primaryTitle,"为当前声音定时","playing without cutoff offers attachment not restart")
        assertEqual(untimedSleepControls.stopTitle,"立即停止环境音","untimed stop does not claim a cutoff")
        let waitingUntimed=AmbientPlaybackControlIntent(revision:7,timer:idleAudio,playing:false,awaitingResume:true)
        let waitingControls=SleepControlPresentation(intent:waitingUntimed,completed:false)
        assertEqual(waitingControls.primaryTitle,"为待恢复声音定时","waiting without cutoff offers attachment not automatic playback")
        assertEqual(waitingControls.shortStopTitle,"取消恢复","untimed pending request explicitly cancels recovery")
        assertEqual(waitingControls.timedStartTitle,"设置停声定时","editor on current request labels actual cutoff")
        assertEqual(waitingControls.primaryHint.contains("不主动恢复播放"),true,"waiting attachment explains no new playback")
        assertEqual(SleepControlPresentation(intent:displayedStop,completed:false).primaryTitle,"立即结束助眠","active real schedule offers explicit stop")
        assertEqual(SleepControlPresentation(intent:displayedStop,completed:false).stopTitle,"停止环境音与定时","active menu stop names both effects")
        assertEqual(SleepControlPresentation(intent:displayedCancel,completed:false).stopTitle,"结束定时与等待恢复","scheduled waiting menu says both cancelled")
        assertEqual(unscheduledAudioStop.permits(currentRevision:8,timer:pureSleep,playing:true,awaitingResume:false,at:base),false,"old untimed stop cannot cancel a newly attached actual cutoff")
        let displayedNightPreparation=SleepDisplayedPreparation(revision:12,minutes:30)
        let preparationInactive=SleepTimerState()
        assertEqual(displayedNightPreparation.permits(currentRevision:12,currentMinutes:30,timer:preparationInactive),true,"same ordinary idle duration can be edited")
        assertEqual(displayedNightPreparation.permits(currentRevision:12,currentMinutes:45,timer:preparationInactive),false,"same revision but new shared duration rejects stale menu")
        assertEqual(displayedNightPreparation.relativeDraft(currentRevision:12,currentMinutes:45,timer:preparationInactive),nil,"same revision but new duration rejects stale start")
        assertEqual(displayedNightPreparation.relativeDraft(currentRevision:12,currentMinutes:30,timer:preparationInactive),
                    SleepRelativeStartDraft(revision:12,minutes:30),"fresh ordinary default uses original true relative draft")
        assertEqual(displayedNightPreparation.permits(currentRevision:13,currentMinutes:30,timer:preparationInactive),false,"changed real request still rejects old preparation")
        var activePreparationCheck=SleepTimerState();activePreparationCheck.start(minutes:30,at:Date(timeIntervalSinceReferenceDate:0))
        assertEqual(displayedNightPreparation.relativeDraft(currentRevision:12,currentMinutes:30,timer:activePreparationCheck),nil,"real active cutoff cannot be replaced")
        assertEqual(SleepDisplayedPreparation(revision:12,minutes:0).permits(currentRevision:12,currentMinutes:0,timer:preparationInactive),false,"invalid default never admitted")
        let preparedDuration=SleepPreparedDurationChoice(revision:12,minutes:45)
        assertEqual(preparedDuration.resolvedMinutes(currentRevision:12,timer:idleAudio),45,"prepare existing duration only while idle")
        assertEqual(preparedDuration.resolvedMinutes(currentRevision:13,timer:idleAudio),nil,"stale preparation picker cannot update newer request")
        assertEqual(preparedDuration.resolvedMinutes(currentRevision:12,timer:pureSleep),nil,"active cutoff cannot accept a draft choice")
        assertEqual(SleepPreparedDurationChoice(revision:12,minutes:0).resolvedMinutes(currentRevision:12,timer:idleAudio),nil,"invalid zero preparation rejected")
        assertEqual(SleepPreparedDurationChoice(revision:12,minutes:181).resolvedMinutes(currentRevision:12,timer:idleAudio),nil,"oversized preparation rejected")
        assertEqual(SleepNightJourneyStage.ready.subtitle,"尚未开始定时","ready clock explicitly describes no actual cutoff")
        do {
            let routeStart=Date(timeIntervalSince1970:12345600)
            let routePlan=FocusRoutePlan(goal:"复习",studyMinutes:[1,1],stopMinutes:1,stationNames:["基础题","错题"])!
            var routeSession=FocusSession()
            assertEqual(routeSession.startRoute(routePlan,at:routeStart),true,"real single route starts")
            let firstBefore=routeSession,firstEnd=routeStart.addingTimeInterval(60)
            assertEqual(routeSession.advanceIfDue(at:firstEnd,inForeground:false),true,"natural first station")
            let firstReceipt=FocusArrivalSnapshot(before:firstBefore,after:routeSession,at:firstEnd,intention:"复习",taskTitle:nil)
            let firstWaiting=FocusGlanceRouteWaiting(before:firstBefore,current:routeSession,arrival:firstReceipt,at:firstEnd)
            assertEqual(firstWaiting?.primary.action,.nextStop,"only waiting for original next stop")
            assertEqual(firstWaiting?.next.minutes,1,"planned next duration, not a clock")
            assertEqual(FocusGlanceRouteWaiting(before:firstBefore,current:routeSession,arrival:nil,at:firstEnd),nil,"no synthetic receipt")
            assertEqual(FocusGlanceRouteWaiting(before:firstBefore,current:routeSession,arrival:firstReceipt,at:routeStart),nil,"not before natural deadline")
            let studyHistory=routeSession.history
            routeSession.start(at:firstEnd.addingTimeInterval(3))
            let stopBefore=routeSession,stopEnd=firstEnd.addingTimeInterval(63)
            assertEqual(routeSession.advanceIfDue(at:stopEnd,inForeground:false),true,"natural timed stop")
            let stopReceipt=FocusArrivalSnapshot(before:stopBefore,after:routeSession,at:stopEnd,intention:"复习",taskTitle:nil)
            let stopWaiting=FocusGlanceRouteWaiting(before:stopBefore,current:routeSession,arrival:stopReceipt,at:stopEnd)
            assertEqual(stopWaiting?.primary.action,.nextStudy,"original next study action")
            assertEqual(stopWaiting?.nextTitle,"第 2 站 · 错题","actual next named study station")
            assertEqual(routeSession.history,studyHistory,"real stop never becomes study history")
            assertEqual(FocusGlanceRouteWaiting(before:firstBefore,current:routeSession,arrival:stopReceipt,at:stopEnd),nil,"stale originating stage")
            routeSession.start(at:stopEnd.addingTimeInterval(3))
            let finalBefore=routeSession,finalEnd=stopEnd.addingTimeInterval(63)
            assertEqual(routeSession.advanceIfDue(at:finalEnd,inForeground:false),true,"real final stage")
            let finalReceipt=FocusArrivalSnapshot(before:finalBefore,after:routeSession,at:finalEnd,intention:"复习",taskTitle:nil)
            assertEqual(FocusGlanceRouteWaiting(before:finalBefore,current:routeSession,arrival:finalReceipt,at:finalEnd),nil,"terminal receipt always restores original")
            let finalWindowMoment=FocusArrivalWindowMoment(receipt:finalReceipt!,session:routeSession)!
            assertEqual(finalWindowMoment.minutes,1,"actual last station, not planned route total")
            assertEqual(finalWindowMoment.caption,"末站专注 1 分钟","honest terminal rest caption")
            assertEqual(finalWindowMoment.matches(current:routeSession,arrival:finalReceipt),true,"exact real current final receipt")
            assertEqual(finalWindowMoment.matches(current:routeSession,arrival:nil),false,"missing arrival never creates a terminal surface")
            assertEqual(FocusArrivalWindowMoment(receipt:firstReceipt!,session:routeSession),nil,"intermediate study never offers final window")
            assertEqual(FocusArrivalWindowMoment(receipt:stopReceipt!,session:routeSession),nil,"stopover never offers final window")
            assertEqual(FocusArrivalWindowMoment(receipt:finalReceipt!,session:finalBefore),nil,"running final leg cannot offer terminal window")
            var afterWindowReset=routeSession
            afterWindowReset.reset(at:finalEnd)
            assertEqual(finalWindowMoment.matches(current:afterWindowReset,arrival:finalReceipt),false,"old action after reset is stale")
        }
        print("FocusSession, SleepTimer, StudyTask, Music playback and backup checks passed")
    }
}
