import SwiftUI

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
                secondary.frame(width:min(390,width*0.39))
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
                .font(.headline).frame(width:42,height:42)
                .foregroundStyle(enabled ? accent:.white)
        }.buttonStyle(.glass)
            .accessibilityLabel(enabled ? "退出静听模式":"开启静听模式")
            .accessibilityValue(enabled ? "已开启":"已关闭")
    }
}
