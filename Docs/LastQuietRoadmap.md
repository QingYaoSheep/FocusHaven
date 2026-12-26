# FocusHaven v0.95–v0.99 · 最后一口安静
2026-12-27 中国时间。设计、实际源码及测试 GPT-6.2 Astra；集成、实际构建与交付 Dot。围绕真实学习/助眠，3–5个实质变化合批；真实CI、实际用户原图优先，不为版本号扩展功能。

v0.94.0（build62，main 329f04610bca52d87e1e228f51f9f5121be8410b，run 52003930208）实际提交24个精确源文本，14个Swift语法及shell、65个截图验证器固定用例和4个宿主命令测试本地通过；48 App Swift源、2 Widget源引用、原45项资源、四配置0.94.0/62，真实母版项目生成相符。首 Release job160790395719 从 queued 直接 cancelled（steps null），模拟器 skipped；随后一次免费失败阶段重试的真实 Release job160796309100 实际 SUCCESS，Xcode 27.1 Release/Core、65个固定截图验证器及4个宿主命令测试实际通过。未签名 IPA 124502746 字节，SHA256 e20219e3a674b663fbb7d076a1b5395d27cbd6657b11558101f9cab9028b761b，资源122239713字节不变；官方 artifact17934757356，ZIP124518301字节、SHA256 1eabdf5927f6346c7a50a9090fe6fbc43a258bb6367a12d41656ee9be06f6c26，真实完整校验，主程序/Widget 0.94.0/62、SDK27.1/ARM64、无签名配置，已交付。该 Release 成功后的 iPhone job160797635779、iPad job160797635802 都从 queued 直接 terminal cancelled（steps null）；仅一次免费失败阶段重试复用已成功 Release，iPhone job160804647904、iPad job160804648107 也均从 queued 直接 terminal cancelled（steps null）。四个设备 job 均未进入真实 Debug 构建/模拟器验收，无 v0.94 新设备截图或运行证据，未证明新卧室雪窗、车内光色、纯净控制等原生挂载，不是已证实的编译或功能失败；停止第三次重试，下一批保全部旧门禁。最近实际交付为 v0.94，最近完整双设备仍 v0.73.2；签名设备与实际听感/功耗仍待独立验证。
v0.99.0（build63，main ab8b633b85667f120e6785a495f70388c3922678，tree a933abb98df61df37fcff7afd54113186d372550，run 52010791397）实际提交19个远端逐字相符文件，9个Swift语法及shell、66固定截图验证器和4宿主命令用例实际本地通过。原48 App Swift源、2 Widget源引用、45资源及四配置0.99.0/63，项目母版真实生成相符。首 Release job160812424651 从 queued 直接 terminal cancelled（steps null），模拟器 job160818001075 skipped；唯一一次免费失败阶段重试 Release job160818901491 同样从 queued 直接 terminal cancelled（steps null），模拟器 job160824366243 skipped。两次均未实际进入 Xcode、无该版 IPA、Debug模拟器或新原图，不是已证实的编译或功能失败。停止第三次重试，下一正常合批保留全部v0.95–v0.99源码及原iPhone58/iPad10真实原图合同。截至v0.99队列终止时，最后真实交付为 v0.94，最近完整双设备为 v0.73.2；v0.94两次双设备也均在队列取消，当时无新版实际原生截图。源码/候选原生QA及Core用例不等于实际Xcode/模拟器、物理听感或签名设备验证。

## 原始资料与证据
- [Dark Noise 官方 App Store](https://apps.apple.com/us/app/dark-noise-ambient-sounds/id1465439395)：原环境音、混音、定时渐弱启发停止体验，不复制商业界面或声音。 [Portal 官方 App Store](https://apps.apple.com/us/app/portal-escape-into-nature/id1436994560)：自然视听与专注/休息互补的原则；不复刻商业体验、位置/设备控制或付费模式。
- Apple [AVAudioPlayer.setVolume(_:fadeDuration:)](https://developer.apple.com/documentation/avfaudio/avaudioplayer/setvolume(_:fadeduration:))：目标音量和达成时间；[Motion](https://developer.apple.com/design/human-interface-guidelines/motion)、[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)：实际变化、可退出、减少视觉刺激。
- [既有媒体及原自然音质量证据](QualityEvidence79.md) 对实际原包六个原许可自然音、12声道只读PCM验收无必须再编码的削波、DC或环口问题；此次不改音源、文件大小、原立体声/双单声道声明，也不认为测得数字参数等于真实设备听感。

## 源码范围及真实门槛
| 项目 | 实际改动/延期 | 验收边界 |
|---|---|---|
| v0.95 真渐弱终点 | 原真实剩余时间smoothstep，真实AVPlayer声音是原AVAudioPlayer。原tick每次正渐弱把now gain作为未来 .95秒目标；源码推导15s渐弱末1s目标.012741、master .36为 .004587，30s末1s为.003259（非实测声压或听感）。现只有真实正渐弱区以真实ramp结束时刻求原gain，至真实下一一秒唤醒；最后≤1秒目标0，保持绝对deadline自然硬停。原用户即时音量与混合、明确零秒硬停、未进入渐弱、取消保原声音、系统中断及焦点/MusicKit不变。 | 原 Core 正渐弱15/30/60/120秒、零秒、边界、迟到、恒定双音和原截止；原实际wind-down PID/tokens/三图及实际双播放器自然结束，真实原两AVAudioPlayer收到非零渐弱目标/有界时长、曲线与DDL，同一身份。仅最后真实正剩余唤醒确观察到零目标才额外标明，不能模拟或用音量getter假实时PCM。 |
| v0.96 有效渐暗 | 先前原Core把final≤base钳为常量，但视图和时间轴仍声称渐暗、安排无效1秒更新。统一原规范化范围，相等或下降时保当前亮度及用户autoDim/最终选择原值，无假阶段/无无效周期，无新选项。正常默认正渐暗、黑窗、自动渐弱、实际结束状态不变。 | 原正常真实五边界图后同PID用原设置将lead设20进入真实当前时间段的有效渐暗，再实际base .60/final .50产生常量；真实原Clock状态Text、挂载时间轴无虚假dim行、真正周期分支移除、静态分支存在，1新真实原图/token承认。再恢复原五边界及设置，原真实取消与立即停止继续，两真实音源/独立focus原状态。 |
| v0.97 安全明确应用 | 原 Bili picker 不持有异步解析任务，取消/界面消失后可能迟到 apply 并修改全局在线来源。现临时UUID/实际输入/呈现及拥有者scope+旧媒体精确快照，取消、编辑、变化后恢复也不能复活；实际apply最终核验已授权的当前动态雨林。请求取消终止后续短链查询，用户明确正常应用仍官方链接/原当前媒体标志；不下载流、不开新权限/不动用户文件。 | 18纯Core确定性授权边界，实际签名设备才可使用用户自选的真实合法分享链接验证取消或正常明确应用。CI不访问B站或制作试验假视频/图。 |
| v0.98 有意延期 | 上一批真实卧室 portrait 校验/图还未得到结论，不盲调短横构图；下一真修设计见下。 | 不增加本批模拟器启动或新横图，不声称已验。 |
| v0.99 收口 | 三个确证独立改进，不新业务时钟、素材、设置屏或后台权限；原48/2/45资源不变。 | 原66固定checker +4宿主，iPhone58/iPad10真实必需图，所有旧严格状态/PID及图片门禁保留。真签名设备听感、音频路由、VoiceOver和实际耗电另验。 |

## v0.98 下一真实横屏设计（当前未编码）
原 BedroomWindowPolicy 窗洞按真实 viewport，1.62:1；956×440pt短横约542×334pt，保原宽向松枝影片，不为满屏强裁。真实卧室portrait通过后，在原同一个sleep-sanctuary PID、旧原图与动态截图后，真实 UIKit 更新横屏方向并确认 scene.effectiveGeometry 与实际主窗口尺寸，不伪造横画布。读实际卧室开口、原同一个静音 AVPlayerLayer/QueuePlayer 及窗口geometry；既有 short-wide SleepImmersiveView HStack 中实际 clock/readout、dock 当前主要Stop、NowPlayingBar 可视区分离，DEBUG只读实际布局，真实短横安全触控，不将ScrollView全部content尺寸当作可见viewport。拍唯一新增实际 landscape PNG 后真实恢复portrait，保原decoder/两音源和真实focus/sleep绝对截止，继续原静景双帧、静听、复原及纯净动作，不新启动。若旧真实图发现布局阻挡，按实测真实控件优先而不改窗源或新增装饰；目前保原已有长宽设计。

## 独立场景记忆继续条件延期
完整安全迁移见 [窗光与真实夜旅](WindowLightingRoadmap.md)。原全局scene.v1、局部/在线来源和明确音频行为不可直接拆成两个暗开媒体的空间。v0.97仅修当前已确证取消/晚reply的旧授权竞态，不声称完成跨空间记忆。待 v0.94/新测试真实通过，采用独立 scope、旧数据安全迁移及两实际场景/原双player/原两个截止真证，绝不自动联动播放/联网或私有文件。

## 官方免费构建器核验（2026-12-27）
GitHub [Xcode 27 image GA](https://blog.github.com/changelog/2026-10-15-xcode-27-runner-image-generally-available/) 明确 Xcode27系列 Apple Silicon 标签 `xcode-27` 和 `xcode-27-xlarge`。 [官方标准运行器表](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) 公开仓库可免费使用标准macOS ARM64，其中 `xcode-27`。官方 [xcode-27 image manifest](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md) 当前20261216.0451.1列Xcode27.1默认 build27A9275和SDK27.1；[macos-26 / macos-latest对应软件清单](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md) 仅Xcode26.6及以下，[macos-15](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md) 最高26.3。没有另一个已证实的免费标准Xcode27.1镜像，不改现有正确标签、不降级、不付费，不把队列取消伪作已经编译失败。

## 真机与继续滚动
在相同设备、音量/耳机、原自然声、同实际截止实测最后渐弱与中断/蓝牙路由、原Apple Music无干扰；真实签名设备若不可用，不声称物理听感或耗电已验证。真实短横/大字/原媒体与用户反馈优先，完成此路线后继续原创少而精计划。
