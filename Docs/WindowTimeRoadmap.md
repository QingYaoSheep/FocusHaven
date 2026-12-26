# 静屿 FocusHaven · 下一站「自己的窗外，明确的时刻」v0.70–v0.74
设计、计划、代码和测试：GPT-6.2 Astra 独立；集成/真实构建交付：Dot。2026-12-26。v0.69.0（build 55，run 51968701859）首个 GitHub Actions Release job 160678372371 从 queued 直接 canceled；原授权免费 Actions 同一提交重试 build job 160684992046 也从 queued 直接 canceled，模拟器 job 160690596363 skipped。两次均未实际进入 Xcode，无 v0.69 IPA、验证日志或新车厢原图，不是已证实代码错误，也没有实际新编译成功。停止重复重试，后续 v0.73 合批包含全部 v0.69–v0.73 源码；最后可验证交付仍为 v0.65。 v0.70–v0.73 四个切片源码已完成，累计15个 Swift 文件语法、shell、39个图片验证器固定用例与4个宿主命令测试真实通过，未实际 Xcode/Core 或模拟器运行。当前真实缺陷、真正 v0.69 新图和用户最新反馈优先。

## 设计判断
高中学生需要的不是更复杂的行程地图，而是能把真实窗外带进一段确定的学习和睡眠时间。上一批已按真实图改善车座/窗槽、可靠保护确认、双空间状态和声音输出。真正欠缺的是：用户拥有喜欢的实拍视频时，窗景还不能按其原生比例保存和用于列车；准备一段晚间学习或助眠时，不容易直观看到「要到几点」，必须自己心算。提议把现有工具变成两个有实际用途的、明确的选择：自己拥有的真实窗外、自己选的真实时间。无地图、行车里程、定位、站点联网、游戏奖惩、云账户、闹钟/医疗承诺或新增付费媒体。

## 原始参考及取舍（2026-12-26）
- [FocusTrain: Study on the Train 开发者 App Store](https://apps.apple.com/tw/app/focustrain-study-on-the-train/id6824507203) 将实际计时旅途和车窗视图并列、支持隐藏显示，产品也有真实铁路网、地理、地点印章、App 阻断、音乐。静屿只借鉴车窗和专注可以共存的设计原则，不模仿其界面/路线内容，不加地图、定位、积分、屏蔽或音乐资产。
- [Portal 原始体验](https://portal.app/experience) 与 [官方专注/睡眠模式说明](https://portal.app/faq/what-is-the-difference-between-the-focus-sleep-escape-modes) 强调高真实度声音和画面、按不同目的提供 timer；其 [v4 原始介绍](https://portal.app/campfire/portal-v4) 提到自然光变化、静止/动景选择及专注/助眠。静屿继续只用已核实或用户明确提供的离线素材、原生低耗静止/动景、已有独立音景；不复制视觉、空间音频素材、地理同步、智能灯、闹醒或健康宣传。
- Apple [AVPlayerLayer.videoGravity](https://developer.apple.com/documentation/avfoundation/avplayerlayer/videogravity) / [resizeAspect](https://developer.apple.com/documentation/avfoundation/avlayervideogravity/resizeaspect) / [resizeAspectFill](https://developer.apple.com/documentation/AVFoundation/AVLayerVideoGravity/resizeAspectFill) 明确 fit 与 fill 都保比例，fill 可裁切。用实际 layer.videoRect 证明原图完整而非截图旋转或强拉伸。
- Apple [Playing video HIG](https://developer.apple.com/design/human-interface-guidelines/playing-video)、[Going full screen](https://developer.apple.com/design/human-interface-guidelines/going-full-screen) 及 [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) 保主要内容显著、不过多叠控件、支持用户 opt-out 和大字。在既有背景菜单内放选择，纯净全屏/纯黑静听不插新控件。
- Apple [Pickers HIG](https://developer.apple.com/design/human-interface-guidelines/pickers) 建议紧凑时用原生 date/time picker；[Clock Timer 官方说明](https://support.apple.com/guide/iphone/set-timers-iph8241d6b2a/27/ios/27) 有显式计时结束停播。静屿仅把现有单独环境音截止变成可选真实时间，不把系统音乐/其他音频当作自己的控制对象，不设闹钟或自动播放。

## 实际源核查
- 213011e4 的 App/UI/RainVideoBackdrop.swift 指定 makeUIView 中固定 AVPlayerLayer.videoGravity = .resizeAspectFill，所有导入 MP4/MOV/M4V 在极端纵横比例会被裁掉，和用户先前明确反对横片大裁竖屏相冲突。SceneBackdrop.cinematicBackdrop -> CinematicVideoSurface -> RainVideoBackdrop；现有 imported=true 保留透明视频底图，背景/低耗/quiet 释放播放器。RainVideoStorage 仅由用户主动选中≤300MiB可播放本地文件后复制到 app 沙盒，旧文件替换后删除，播放时明确 mute/volume 0；无网络上传，原外链官方嵌入单独。TrainJourneyPolicy.framesOfflineRain 当前无条件排除导入视频与在线视频，因此即便用户提供自己拍摄的列车雨景也不能选择在原创静态高铁窗框内看。
- App/Core/FocusProgram.swift FocusRoutePlan.totalMinutes 已从真实分段计划合计，但计划下一时间并非真实未来截止（因中途停靠结束后必须主动续车）。既有 JourneyEndpoint 只展示真正当前运行段截止，这是正确边界，禁止把预计时间写作真实抵达。
- App/Core/SleepTimer.swift 的 SleepTimerState 已有单一 deadline:Date 与 duration，所有音频、渐弱、夜窗、时间线、到期幕、取消协商都以此为本；当前 start(minutes:at:) 只能以分钟时长开始，没有可选明确夜间当地时刻。App/UI/SleepStudioView.swift 的 existing SleepSetupPanel / SleepSessionControls 适合继续使用原生自定义菜单；无需额外设置首页卡片。
- 检查合法实拍素材上一轮已有明确负结果：未找到同时满足真实阴雨车窗、原生高清纵横、原作者公开再分发许可、无保护内容的影片。现有横向实拍雨林是森林原雨片而非真正高铁录影，纵向是摄影+实时雨雾，不能冒称；本路线优先用户自己提供的内容，绝不抓取 B站/YouTube/不明确 stock 作品，不伪造公开视频许可。

## 具体滚动切片
| 版本 | 可交付方案 | 不变量与验证 |
|---|---|---|
| v0.70 完整视野 | 修复确实存在的导入大片裁切。既有背景模式菜单只在有效本地影片时增加少量明确策略：「完整显示」安全默认/暗色留边、不伸缩，以及用户主动的「填满（可能裁切）」选项用于旧偏好；只影响用户导入，不改合法旧内置方向策略/外链。使用一个轻量 localMoviePresentation preference，默认/新导入完整，兼容旧 JSON/原文件。 | 只一个 AVQueuePlayer；同URL更改 gravity 只更新现有 AVPlayerLayer，不重新解码/重置播放器或声音；真实 layer.videoRect、fit 几何、横竖旋转、旧填满、实际首帧证据。不因静默影片改音频意图、不会启动 Apple Music。保实际导入 alpha/海报保护：完整显示需要明确中性暗色留边。若为保透明内容，使用实际 videoRect 的静态遮罩让已有 poster 只在真实影片区域可见，而不是以另一张森林图填满留边；未就绪/节能/quiet 原退化模式不变。仅用户提供媒体，不添加公开素材、不下载。 |
| v0.71 我的车窗 | 复用 v70 同一 localMoviePresentation 单一选择，在有效本地视频/专注雨林、已允许列车样式时新增「本地影片 · 车窗内完整显示」明确选项。原有默认本地全景不自动框；新导入不继承旧车窗选择。实际 source fits within native aperture，纵横不强裁；视频静音、环境音独立。无文件/无效、非雨、纯黑、助眠、B站官方播放都不加载额外车厢，不替换既有源策略。 | 不重复AV decoder、素材不出 app 沙盒、只读用户明确提供文件；不引入第三方影片素材。测试用 CI 生成极小原创、无音乐的色块四角 synthetic fixture，仅用于证明真实导入、画幅、layer.videoRect 和真实窗洞，明确非效果图/正式素材；保现有真实两方向雨林/车窗、天气ROI、静听、时钟安全等所有旧门禁。 |
| v0.72 夜旅到点收声 | 在现有助眠自定义时长编辑内部提供明确「于当地时刻停止」可选方式（如 23:30），默认原分钟选择；仅当前起至1–180分钟内有效真实日期/时间，使用原生 date picker。未开始始终只草稿，不自动播放、不是闹钟；主动作明确开始助眠后才创建同一个准确 absolute SleepTimerState.deadline 与 duration。跨午夜完整日期、已到/不足一分钟/超上限/过时弹窗必须拒绝或请用户明确改期，禁止暗自顺延一天。 | 现有正常分钟起始、所有 fade/nightWindow/real natural cutoff/stop/cancel/route/interruption/独立focus原路径。DST、系统时钟变化、时间编辑取消、同一精确秒 deadline 等测试。以真实模拟器已有夜旅或轻量新明确截止案例严格证据；实际硬件仍待签名，无系统或 MusicKit 停播。 |
| v0.73 出发前时刻表 | 仅既有旅程/票卡准备编辑内加入一个「若现在出发，最快约 X 时抵达」及学习/停靠分钟构成，使用计划的已有实际 segments；不是实际活动截止或动态预测，不在运行舞台制造第二读数。中途需用户继续是关键条件，单段只有计划时长/估计结束；正计时没有固定到站。时间超出午夜显式日期。 | 不新增计时调度、不改保存计划/选中目标/用户数据，不自动启动；只在编排或编辑时展示（时间参考为打开/编辑时刻，明确标签，不持续 tick）。跨午夜、极端计划、秒表与等待状态 core 验收，VoiceOver/原短横/大字号。 |
| v0.74 实际视野与时刻验收 | 审查真实 iPhone/iPad、实际原雨及用户选择的本地影片、短横竖轨/主控、sleep精确时刻和旧手动边界。实际 v69 高铁窗槽/座椅图若不够好，先独立修真实视觉（保原窗洞/真实天气ROI），不增加重媒体或伪造实拍。完成后根据用户和真实结果主动拟下一原创路线。 | 3–5 有意义切片合批真实 Xcode27.1、core、全部同PID严格旧/新门禁、原资源预算。无未经验证的省电/实拍/签名设备承诺。 |

## 实际实施记录（源码完成，真构建待验）
v70 优先解决有明确源码证据与用户先前直指的重裁问题：局部 LocalMoviePresentation 绑定只在已有本地背景菜单有效文件时出现，默认 fit 与显式 fill；RainVideoBackdrop 接受明确 gravity，走 updateUIView 已知同URL协调器而不是 .id(layout)，真实 layer 保持同一实例。CinematicVideoSurface 里在 fit 且真实首帧完全显示时，使用暗色安全边缘，真实视频 alpha 只在实际 videoRect 内保留原 poster；可考虑 layer.videoRect 的观察仅在既有 geometry/ready 更新时发生，不另建持续帧级 query。实作采取明确「完整显示 · 暗色留边」路径，透明视频填满仍沿旧海报，完整模式透明区域暗底在选项中明确，实际首帧全呈现后才卸载被遮盖底图。TrainJourneyBackdrop 本切片不改，后续 v71 再把明确本地窗景选择接入。原有内置 rain aspect policy、官方外链、静听、当前计时和声音不动。用户没有提供素材时测试 fixture只由CI原创简单无音轨彩色色块几何，通过真实导入路径和实际AV播放器；不替代既有雨景真实性截图。
Tests/FocusSessionChecks.swift 纯比例/状态边界；既有 simulator scripts 新 test 要确保真实 layer 的 videoRect/bounds、source orientation/首帧、同一实例跨fit/fill、真实quiet拆树，不只预期函数或PNG尺寸。v0.69 两次队列取消均无真图，新合批需首次真实验证全部车厢改造与 v0.70–v0.73 新功能。

真实QA实现：v70、v71复用一个iPhone真实case，将已授权静音雨林原片通过实际本地导入接口验证真实 AVPlayerLayer.videoRect，原全屏fit/fill/fit与车窗fit/fill/fit均必须同原player/layer。host随机token/同PID确认初张全景原图后才切车窗，最终第二张portrait原图及全部旧严格门禁必须通过。没有下载或新增影片，测试不是用户真实高铁素材。v72 用原真实夜旅同PID案例证明具体绝对截止、过期与旧/active请求拒绝、现有五实际边界和原两播放器取消/停止，原分钟模式其他case保持。v73 计划参考打开或最新编辑，不新增周期更新；新core覆盖真实专注/停靠分解、跨午夜、最大计划、计划与真实第一段deadline不混同。
实际质量与下一原创路线见 [安静、可撤离、可控存储](SteadyJourneyRoadmap.md)。