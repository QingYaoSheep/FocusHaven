import SwiftUI

/// A deliberate, one-tap start ritual using the existing absolute timer.
struct FocusRoutineSheet:View {
    @Bindable var store:StudyStore
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let elaborate:Bool
    let onStarted:(Bool)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var selected:FocusProgram = .classic
    @State private var intention=""
    @AppStorage("focus.routineImmersive") private var enterImmersive=true
    @AppStorage("focus.routineSound") private var withSound=false
    @State private var confirmRestart=false
    @Namespace private var selection
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    VStack(alignment:.leading,spacing:7) {
                        Text("准备出发").font(.largeTitle.weight(.semibold))
                        Text("为这一段旅途选个目标。你只需要一步一步向终点前进。")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10) {
                        ForEach(FocusProgram.allCases) {program in programTile(program)}
                    }
                    VStack(alignment:.leading,spacing:10) {
                        Text("目的地 · 本次目标").font(.headline)
                        TextField("例如：完成数学练习册这一页",text:$intention,axis:.vertical)
                            .lineLimit(2...3).padding(12)
                            .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:16))
                            .onChange(of:intention) {_,value in if value.count>80 {intention=String(value.prefix(80))}}
                        Text("可留空。只显示在应用内，不会出现在通知、锁屏或灵动岛。")
                            .font(.caption2).foregroundStyle(.secondary)
                        Toggle("开始后进入沉浸全屏",isOn:$enterImmersive).tint(scene.accent)
                        Toggle("同时播放当前环境音",isOn:$withSound).tint(scene.accent)
                    }.padding(14).modifier(Panel())
                    if store.session.isRunning {
                        Text("已有专注正在进行。先暂停当前计时才能开始新方案。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Button {
                        if selected.requiresConfirmation(store.session) {confirmRestart=true}
                        else {start()}
                    } label: {
                        Label("出发 · \(selected.minutes) 分钟",systemImage:"tram.fill")
                            .font(.headline).frame(maxWidth:.infinity).padding(.vertical,10)
                    }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                        .disabled(store.session.isRunning)
                }.padding(16)
            }.scrollDismissesKeyboard(.interactively)
                .navigationTitle("规划旅途").navigationBarTitleDisplayMode(.inline)
                .toolbar {ToolbarItem(placement:.cancellationAction) {Button("取消") {dismiss()}}}
        }.presentationDetents([.large])
            .confirmationDialog("替换已暂停的计时？",isPresented:$confirmRestart,titleVisibility:.visible) {
                Button("重新开始专注",role:.destructive) {start()}
                Button("保持当前计时",role:.cancel) {}
            } message: {Text("已记录的专注时长会保留，但当前暂停的计时进度将重置。")}
    }
    private func programTile(_ program:FocusProgram)->some View {
        Button {
            withAnimation(elaborate ? .spring(response:0.35,dampingFraction:0.88):nil) {selected=program}
        } label: {
            VStack(alignment:.leading,spacing:9) {
                HStack {
                    Image(systemName:program.symbol).font(.title3.weight(.medium))
                        .foregroundStyle(scene.accent)
                    Spacer()
                    if selected==program {Image(systemName:"checkmark.circle.fill").foregroundStyle(scene.accent)}
                }
                HStack(alignment:.firstTextBaseline,spacing:5) {
                    Text("\(program.minutes)").font(.system(size:39,weight:.light,design:.rounded)).monospacedDigit()
                    Text("分钟").font(.caption).foregroundStyle(.secondary)
                }
                Text(program.title).font(.subheadline.weight(.semibold))
                Text(program.mode == .pomodoro ? "\(program.minutes) + \(program.shortRest) 分钟":"独立倒计时")
                    .font(.caption2).foregroundStyle(.secondary)
                Text(program.subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(14)
                .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:21))
                .overlay {
                    if selected==program {
                        if elaborate {
                            RoundedRectangle(cornerRadius:21).strokeBorder(scene.accent.opacity(0.85),lineWidth:1.5)
                                .matchedGeometryEffect(id:"routine-frame",in:selection)
                        } else {RoundedRectangle(cornerRadius:21).strokeBorder(scene.accent,lineWidth:1.5)}
                    } else {RoundedRectangle(cornerRadius:21).strokeBorder(.white.opacity(0.10),lineWidth:0.75)}
                }.contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(program.title+"，\(program.minutes)分钟")
            .accessibilityAddTraits(selected==program ? .isSelected:[])
    }
    private func start() {
        guard store.startProgram(selected,intention:intention) else {return}
        if withSound && !sound.hasPlaybackRequest {sound.toggle(scene:scene)}
        onStarted(enterImmersive)
        dismiss()
    }
}
