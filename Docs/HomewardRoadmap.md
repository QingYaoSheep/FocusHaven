# 静屿 FocusHaven · 滚动路线「归航」 v0.50–v0.58
制定时间：2026-12-26。唯一产品设计、实施与测试负责人：GPT-6.2 Astra。集成和交付由 Dot 按用户既有授权执行。当前是滚动实施路线。v0.49 真实终态已查明 iPhone 混音夹具未挂载导致独立失败，iPad、Release/core 及真正风幕三阶段通过；后续 v0.50–v0.54 合批源码已修复该夹具并实现归航及用户最新视觉需求，实际 Xcode 27.1 Release/core 及 124142014 字节未签名 IPA 已交付，iPhone 真正终态失败2项（归航实际全屏关闭但未交接到睡眠，缺图），iPad 取消。混音修复及实际横竖背景确实通过，短横主钟实际遮挡；v0.55–v0.58 四个内部实际切片合批，实际 Xcode 27.1 Release/core 与未签名 IPA 124205972 字节交付完成；run 51954658368 双设备模拟器从队列取消、没有实际运行证据，修复的归航及短横屏实际图仍待。确定故障优先修，不提前取消正在进行的真实 CI。

## 产品研究（公开一手资料，2026-12-26）
1. [FocusFlight App Store](https://apps.apple.com/us/app/focusflight-focus-timer/id6648771147)：开发者把专注会话作为完整旅途，强调从启程到抵达及体验感。可借鉴的是明确结束和进展，不是飞行器、地图、机场视觉、专注屏蔽或订阅体系。静屿采取原创雨夜车窗旅途，时间来自真实 FocusSession。
2. [Portal — Escape Into Nature App Store](https://apps.apple.com/us/app/portal-escape-into-nature/id1436994560)：开发者呈现自然动态视觉、空间声景、专注与睡眠计时。可借鉴自然本身成为内容，而非越多按钮越好；静屿不复制素材/界面、不增加媒体包，不接入家庭/位置/睡眠传感器。
3. [Endel 官方网站](https://endel.io/) 和 [Sleep](https://endel.io/sleep)：产品强调专注、放松、睡眠连续体验。可借鉴低操作负担与主动收心，不引入算法声称、医学效果保证、心率/天气/地理或生成其音乐。静屿保留用户已选择的真实环境声及独立截止。
4. [Apple HIG Materials](https://developer.apple.com/design/human-interface-guidelines/materials) 与 [Design Principles](https://developer.apple.com/design/human-interface-guidelines/design-principles)：玻璃应辨识可操作控件与内容，清晰主层级，辅助功能从设计之初考虑。静屿持续用原生 Liquid Glass 交互，不把背景、时间、回执全部装进玻璃卡。

## 原创核心体验：静屿归航
一个高中生晚自习做题时真正需要的不是额外的仪表板，而是三个明确时刻：知道出发去做什么、确切知道时间完成了、可以安心结束今天的学习。专注结束与夜间助眠原本是两项独立功能，现在用一个**用户主动选择的轻量桥梁**连起来，但仍分别由已有计时与声音状态机负责。

- 学习中的屏幕只显示窗景、目标、真实数字、路线、主操作；计划、音景、音乐仍是辅助。到站时原有一次光环/勾号反馈，不新增高频光效或卡片堆叠。
- 实际截止自然完成后，在现有完成文字所在位置显示一张轻量「抵达回执」：本段目标/站名、真实完成时间、本段真正专注/停靠时长语义。不能因计时完成推断作业完成；如果以后添加便利勾选，只能明确由用户触发原任务 toggle，且不会自动将未完成任务勾掉。
- 多站旅途的中间站继续原来的停靠/续程；番茄休息不是已学习；当前实现仅普通倒计时或多站最终真实抵达后、无被保护的当前旅途时允许「今晚收工，进入助眠准备」。这是低优先级文本操作，仅完成态出现，不抢走继续下一段的主动作。
- 用户主动选择后，只更换 workspace 展示，不停止/启动/重置专注，不开始环境音、不改场景/音量/睡眠截止、不发通知、不控制 Apple Music。若已有助眠，显示「回到当前夜旅」并保留实际剩余时间。未启动则展示现有助眠选择和明确「开始助眠」。独立专注/助眠入口依然可直接使用。
- 不自动按时进入睡眠、不假定学校时间、不要求填写睡眠健康数据或明天的任务、不做奖励和连续打卡。自然景观偏暗、雨林无不合时宜阳光，保持当前素材实拍质量。

## 版本路线与可检验交付

| 版本 | 目标 | 实现及门槛 |
|---|---|---|
| **v0.50 发布候选 / 真实基线** | 完成旧 Windowline 路线，先稳住可靠性 | 必须实际 Xcode 27.1 Release/core，真实 iPhone/iPad 截图与同 PID 关键 marker。审 v0.48 真图和 v0.49 A–D 变化；修实际 UI 可读性、系统 API、编译或门禁失败，不为通过修改真实阈值。保持 v0.49 DeviceValidation.md 的设备待验事实。旧 JSON/备份、旅票、音乐、双音源、夜窗和隐私不退步。 |
| **v0.51 抵达回执** | 第一项核心新体验：给学习一个真实终点 | 由 StudyStore 真实自然 reconcile 产生只读、短小的当前完成快照；在同一个主读数部位呈现，首页/全屏共用。准确区分倒计时完成、番茄专注、番茄休息、路线中站/停靠/末站；秒表、暂停、手动跳过及未到期不虚构抵达。无补记历史、无重复统计、无新的持久键、无额外 always-on 控件。 |
| **v0.52 静屿归航** | 明确从学习收工到夜旅准备 | 在安全的实际完成态用单一「今晚收工」入口，经 Dashboard 唯一 workspace 导航切换。已有睡眠显示当前真实状态，不重新播放；不替换正在进行或暂停的多站旅程，不因切换截断任何时间。手机和 iPad、全屏/返回路径验证；绝不自动开始助眠。 |
| **v0.53 圆润旅途** | 响应用户要求使真实专注旅途更直观、更优雅 | 系统 SF Pro Rounded、等宽数字与真实正倒计方向；按既有多站学习和停靠时间比例绘图、标出真实进度和终点。秒表不制造目标，停靠不是学习，纯净与减弱动态优先。无额外图像、音源或业务时钟。 |
| **v0.54 雨林方向适配** | 用户追加优先：横/竖构图原生适配 | 实际 viewport 选同方向资源；横屏既有真雨林视频，竖屏既有 CC0 原生纵构图高清摄影与实时雨雾，不假称新实拍。真实横竖屏媒体 marker、截图尺寸和动态帧门禁；现阶段不新增素材，后续继续寻找符合许可的竖影片。详见 RainOrientation.md。 |
| **v0.55A 夜旅时间线（接续原计划）** | 明确睡眠何时变暗、何时关画面、何时声音渐弱、何时停止 | 仅在「渐暗与结束方式」当前准备区，以一条简洁的夜旅刻度替代文字堆叠。未开助眠仅显示明确标注的相对设置预览；运行时完全取真实 SleepTimer deadline 和既有 fade/dim/automatic quiet 策略，显示可发生的边界及期限冲突，不开第二计时器。短会话、关闭、2/5/10/15 自动静听、0秒淡出、过期、恢复本次、手动黑窗分别测试；不增加或改写真实播放。 |
| **v0.56 下一站可见** | 真实旅途状态在窄屏与大字号中持续可读 | 从真实 route.segmentIndex 投影当前站、实际下一段及计划时长，当前站自然结束等待时不跳站；较宽保留完整比例路线；零秒未 reconcile、秒表及真实停靠不虚构终点。 |
| **v0.57 真实截止时刻** | 真正知道本段何时完成、夜旅何时停止 | 仅实际在跑的专注或助眠截止；多站不推测未开始的未来过站时刻，最后真实运行段才显示全程终点截止。跨日标日期，静听/渐弱和音频恢复状态真实。无周期更新、无新资产、无持久键。 |
| **v0.58 真实归航/横屏修复** | 以 v0.54 实际失败和真实图为依据，真实关闭生命周期后幂等切空间；短宽独立左右主/辅区 | 保留原同 PID 的所有真实快照与状态门禁，新增真实关闭证据、横屏主钟与主操作四框几何、竖屏两侧背景动态证据。 |
| **后续归航整体验收** | 体验闭环、减法及架构收敛（移至 [无扰旅途 v0.59–v0.63](QuietJourneyRoadmap.md) 下一批真实验收） | 走通「真实专注出发→途中→停靠→抵达→可选归航→明确开始助眠→自动静听／真实截止」，比较全屏及首页同一状态、最大动态字号及真实图，逐一检查 MusicKit、任务及 Bilibili 官方嵌入。移除确证重复的表现组件，不删现有能力；45资源基线不增加、源码无新的业务时钟、无网络/权限、IPA 大小实际测。按约3–5个实质内部版本合批，不为每个小修滥跑CI。 |

## 原始编码切片设计（v0.51A 历史记录）
v0.50 先处理确定缺陷。**v0.51A 抵达回执投影** 是当时最小完整切片，以下保留原源码审计及实施建议，不作为最终真实验收证明。

已读 e49a945816c163948dec3290135876477dd543a4 底层实际源码和 v0.49内部编辑：App/Core/FocusSession.swift（绝对 deadline、elapsed、reconcile、真实历史，番茄与路线）、App/Core/FocusProgram.swift（FocusRoutePlan/State、FocusJourney）、App/Services/StudyStore.swift（真实 tick、completionMessage、completionPulseID/At、notify）、App/UI/FocusJourneyHero.swift（共用 readout/actions）、App/UI/Dashboard.swift、App/UI/ImmersiveView.swift、App/UI/SleepStudioView.swift、App/Core/SleepTimer.swift、Tests/FocusSessionChecks.swift。

**模型/事件**
- 新纯值型 `FocusArrivalSnapshot`（可放 App/Core/FocusProgram.swift 同文件，避免不必要 PBX/脚本变更）。字段：截止真实 Date、本段模式/结果 kind、目标/站名、本段实际完成秒数、可选关联 taskID（本地且不得全局广播）；无 deadline 更新逻辑。结果种类 terminalCountdown、routeStudyStopoverNext、routeRest、routeFinal、pomodoroStudy、pomodoroRest。现有 `FocusRouteState.isLast` 结合 previous.isStudyPhase，不从当前显示 00:00 或光晕 ID 反推动作。
- StudyStore.tick 先取 previous=session，调用现有 next.advanceIfDue；仅返回 true 后由 previous 和 next 生成一次回执。完成时间取 previous.deadline，不取晚唤醒时间；真实完成的本段 study 为既有 previous.duration（包含实际运行秒数、排除暂停；停靠则不计学习），不伪造整个路线总时长或重复 append history。晚唤醒可显示旧完成但不得自动导航或播放；真实完成反馈仍由现有 CompletionFeedbackPolicy 控制。state snapshot 只在内存，已存 FocusRecord/history 仍唯一统计来源。
- 新回执只由同一 store 持有/展示，reset、显式开启新段、换模式/预设重置、startJourney、跳过休息、备份恢复时清除旧快照；不要改变原 session、历史、真实计时及 UI 完成反馈。初始化过期会话如果原 tick 真正 reconcile，可展示实际旧回执但无动画强制，无第二计时，不从纯备份合成新的完成。
- 现有 UI：Dashboard 和 Immersive 均通过 WindowlineFocusReadout 传递 completion。先在现有完成文本部位接受可选 snapshot 并替换同一处文字，不增加永久卡片/主按钮、不改变时间字号或任务空间。纯净模式只保持原有允许的展示，不强行恢复控件。新 UI 未挂载时不创建动画/定时更新。在 v0.51 先只有只读回执，不提前接入夜旅导航，不改 AmbientSound。

**第一切片验收**
- 真实模式、路段状态转换和时间来源已有 core tests；新纯测试分别覆盖真实普通倒计时（含暂停恢复）、晚唤醒 deadline、一段番茄专注→休息含自动进程、番茄休息、路线本站/停靠/最终站、0秒未 reconcile、秒表、提前重置/跳过、不重复、备份及损坏路线。比较历史与选中任务 ID 保持一致，真实休息秒数永远不加入 focus 统计。
- DEBUG 截图仅复用真实完成预览和同 PID marker，marker 必须在真实 completion 被发布后检查回执 kind、deadline 和原记录未重复。已有 multi-route、ticket、quick/protected shortcut、night-window、wind-down 门禁不可移除或放松。
- UI：正常焦点时没有新增辅助按钮；前后截图对比首屏目标与时间突出。真实完成后回执不遮挡主动作、纯净/quiet 无彩光泛滥、VoiceOver 两个独立空间能读到真实时长。每次到站只产生既有一次光环，若下一站自动运行也不能出现遮挡阻断。
- 代码指标：App/Core 新业务 timer=0，AudioPlayer=0，新媒体资产=0，额外持续 TimelineView=0，持久键=0（v0.51/52）。辅助功能与视觉场景只投影真实状态。新增文档、测试可复核；所有 SDK、真实截图、核验版本分开报告。

## v0.52 导航实现约束
Dashboard 现有 `workspaceKey` 和 fullScreenCover 唯一所有者。全屏返回归航通过显式 UI 回调，先在当前 store 检验 receipt 仍匹配真实完成且当前非运行、无被保护 route；由 Dashboard 正常关闭 cover 后切换 workspace 与 utility，不在 ImmersiveView 另存 workspace，也不制造定时器/延时模拟。若已有 SleepTimer，显示原剩余时间，不走 startSleepTimer。若用户此前正处于其他功能编辑，保留当前已有确认规则。进入准备前后测试前后 FocusSession == 原、SleepTimer.deadline == 原、sound.hasPlaybackRequest == 原、播放意图/场景/音量不变、MusicKit 不调用 transport；明确选择开始后才允许原有启动路径。

## v0.55–v0.58 合批验收检查点（实际 Release 成功，双设备待验）

- 核心：夜旅时间线禁用、0秒渐弱、短时重叠、会话恢复豁免、手动静听、完成后预览、实际起点和截止；多站当前与下一段、等待续程、无停靠、暂停、零秒未 reconcile 及真正抵达；真实截止暂停/续跑/秒表、跨日、独立助眠与渐弱/恢复语义。新 Core checks 尚未在 Xcode 实际运行。
- iPhone 真实夜旅安排新图：真实15分钟助眠、同 PID 夜旅工具区打开并保持原专注/场景、实际截止及声音正常，然后设置区确实挂载五个阶段边界。缺图或空白图仍失败。
- 原 multi-route 必须附真正当前停靠和下一学习站的紧凑 UI 挂载、真正停靠截止标签；iPad 真实路线保留原门禁及截止标签。原 sleep-sanctuary 必须有实际助眠截止标签；不替代原独立专注状态检查，不新增单独构建。
- 原风幕实际阶段、黑窗边界、混音、到站、归航、雨林双方向真实截图与所有旧门禁都保留。v0.54 的实际 PID24198 已关闭但归航未切助眠，新门禁增加确切关闭回调/真实 UIKit 关闭证明和原状态快照无变化。实际横屏 PID36327 已首帧，但主钟遮挡，新增真实 stage/clock/primary/side 四框在可视区域、不交叠证据。竖屏PID36928 已成功照片+天气，两张原图双侧背景变化实测，新增固定ROI双侧阈值，中央数字变化与单侧变化负例。
- v0.55–v0.57 本地28个固定图片验证器用例、Swift及shell语法通过；v0.58 累计 12 个 Swift 文件语法、shell 语法及 30 个固定用例通过，旧版真实竖屏原图双侧门禁通过；v0.58 实际 Xcode27.1、Swift core及IPA构建已通过，真模拟器双方队列取消、真实设备仍待。固定45项资源及原音景不变。下一路线 [无扰旅途 v0.59–v0.63](QuietJourneyRoadmap.md)，维持原严门槛。

## 通用约束
- 用户真正主次：focus & sleep。必要时大胆删掉视觉噪声；不删用户已有的合法功能或数据，无积分、排行榜、分享、位置、地图、复制第三方音乐或素材。
- 进度、完成与休息来自已有真实绝对时间；不把 UI 计时 00:00 作为业务完成事件，也不补造历史。静听严格移除场景树，Apple Music 信息保留；高质量自然背景不因性能随意降质。
- SDK 真实 Xcode27.1/iOS27、原生玻璃、移动端默认/最大辅助字号，优先真实模拟器和受控核心测试；未授权真实硬件/签名不限于诚实说明。既有公开 FocusHaven 是唯一授权repo。
- v0.59 及以后的整验不停止开发：按实际用户反馈、真实证据和上述产品方向重新搜索、定原创下一路线并马上自主实施。默认继续小批内部验证、约3–5实质版本聚合构建，重大真实故障可提前。不要为了追进度牺牲版本可信度。
