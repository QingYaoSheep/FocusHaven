# FocusHaven v0.74 实际收口与 v0.75–v0.79 下一原创方向：安静、可撤离、可控存储
2026-12-27 中国时间。设计/计划/源码/测试由 GPT-6.2 Astra 独立，Dot 集成与交付。用户长期要求每条路线完成自动制定下一原创路线。v0.69.0（build 55，run 51968701859）首个 GitHub Actions Release job 160678372371 从 queued 直接 canceled；原授权免费 Actions 同一提交重试 build job 160684992046 也从 queued 直接 canceled，模拟器 job 160690596363 skipped。两次均未实际进入 Xcode，无 v0.69 IPA、验证日志或新车厢原图，不是已证实代码错误，也没有实际新编译成功。停止重复重试，后续 v0.73 合批包含全部 v0.69–v0.73 源码；最后可验证交付仍为 v0.65。 v0.70–v0.73 4实质源码切片准备好，15 Swift grammar/shell/39图固定用例/4宿主命令固定测试真实通过，v0.73.0（build 56，run 51973330234，Release job 160692994173）实际进入 Xcode 27.1，Core Swift 编译在 App/Core/FocusSession.swift:667 的 CGRect 组合表达式触发类型检查超时，未完成 Release、IPA 或模拟器验收；模拟器未执行。v0.73.1（build 57，run 51974207420，Release job 160695755810）拆分类型检查后，实际 Core 编译在 App/Core/FocusSession.swift:675 进一步报告 CGRect 初始化器不接受参数，仍未产生 Release、IPA 或模拟器验收。v0.73.2（build 58）将纯预期等比几何改为自有 Double 值类型，仅在真正 AVPlayerLayer 比较时转换 CGFloat；四个几何值、真实原生层测量、同一播放器/层身份、全部原门禁与资源不变。真实 Xcode/Core、IPA 与双设备仍待本次验收。 不宣称新真实 UI；禁止先推无关改动、重复开 CI 或写无必要新代码。

## v0.74 真正验证，而非第5个强行功能
1. v0.69 两次从 queued 取消已实际终局，无实质代码故障证据、不反复重试，不伪造新IPA或新图。下一 v0.73 合批包含 v0.69 全部源码，若发生实际 Swift/Core 或安装/运行错误，读取完整日志、实际 app state、原PNG及进程样本再精确修；真正新 IPA 成功后按真实尺寸/SHA交付，明确 unsigned。用户当前实见仍只有 v0.65 的真实原图。
2. 下一真正合批高铁图首先审新窗槽透视、窗台、冷蓝织物和头枕/侧翼/扶手接触阴影是否相比 v0.65 真正更立体，主读数不被座椅和右辅助区域遮；原窗洞 size/portrait/landscape、两个不相邻窗内背景ROI、真实首帧与海报卸载、竖轨/主钟/primary安全、纯黑静听/音景不变。若确有美感/功能缺陷才改，本批 v0.73.2 build58；若新真图暴露问题，再按后续节奏精确原功能修复。用户最新指示优先。
3. v0.70–v0.73 准备真正下一批：Xcode 27.1 全源Release/Core，四配置实际版本和45资源；运行原所有严格 iPhone/iPad + 现有4宿主 command；两新本地影片事件须同PID真实 AVPlayer/AVPlayerLayer 身份，actual presentationSize/videoRect 等比保源，native aperture bounds差≤2.5pt，先真正全景 PNG 经随机token/PID验证，后实际窗洞 PNG，真实本地 source为现有许可已核静音视频经原导入（非新列车真实实拍）。不得用旧图；如真实 Apple API videoRect 对 fill 返回 clipped rect 允许旧测试规定的 containment+实际gravity，并非降低fit严格几何；若同一 layer/player 不一致，先修真实 SwiftUI 结构。实际五边界夜旅用具体绝对本地截止验证并拒绝过期/旧/active，原同PID真实音频两层及cancel/stop/black/restore不减。
4. 检视新 v72 / v73 native picker与准备页 UI，特别是动态大字/短横 iPhone/iPad、多站参考时间真实、DST重复时间实际日期不变。签名真机 Apple Music、系统入口、来电/蓝牙/耳机、实际内存/耗电仍区分，按 DeviceVerification 和 DeviceValidation 实测。当前 v0.69 两次未开始，v0.73 无新真机结论。

## 下一原创方向
高中学习会常常被临时任务打断；理想助眠窗景需要真正轻松、不耗用额外空间，也应让用户掌握是否动、是否继续。之前「自己的窗外」实现本地原画与指定截止；接着让用户能**收好自己的本地素材、在保留自然环境的情况下完全静止画面、主动离开真实停靠并诚实记录**。仅在现有折叠层/适用的真实休息态加明确操作，不堆叠首页按钮，不模仿别的界面。

原始参考：
- Apple [Using the file system effectively](https://developer.apple.com/documentation/foundation/using-the-file-system-effectively) 和 [Optimizing Your App’s Data for iCloud Backup](https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup?changes=_2___8_8&language=objc) 明确支持文件与可删缓存分开，用户导入且可能不可重建的任意文件不应默认排除备份。旧本地影片是用户明确选择的 app 沙盒副本，不保证用户已保留其他副本；因此不暗中排除 iCloud 系统备份、不宣称绝不被系统备份，只明确本 app 不上传或系统同步。临时可重建阶段文件才可排除备份并按范围清理。Apple [isExcludedFromBackupKey](https://developer.apple.com/documentation/foundation/urlresourcekey/isexcludedfrombackupkey) 也指出普通文件操作可能重置该属性且只是指导，不作绝对隐私承诺。
- [Portal 原作者介绍 v4](https://portal.app/campfire/portal-v4) 提供动景/静景选择；静屿仅借鉴动态程度可选，原有纯黑静听保留，不能复制其图像、音轨、地点或智能家居方案。Apple [Motion HIG](https://developer.apple.com/design/human-interface-guidelines/motion) 与 [改善真实渲染效率](https://developer.apple.com/documentation/xcode/improving-your-app-s-rendering-efficiency) 提倡必要的短反馈、避免无变化渲染，尤其 Liquid Glass 下方。保现有互动动效，不为美观强迫背景持续渲染。
- [Flow 官方 Using the timer](https://docs.flow.app/using-the-timer/) 支持停、跳过休息、再开始；静屿已有 Pomodoro skipRest，实际多站停靠却只能等待原计划时长或结束整条旅途。学习轮和真实等待不可混淆。不是模仿其模式，不给学习惩罚或积分。

| 内部版本 | 设计优先级 | 真正边界 |
|---|---|---|
| v0.75 本地素材可控与稳健导入 | 实际代码 RainVideoStorage.url(for:) 调用 folder() 并在读路径创建目录；importMovie 复制后在 Dashboard 新指针落盘前删旧文件，新复制失败/中断可留残片，旧影片切回场景后无直接移除 app 副本功能。先修确实有价值的原子存储：read-only path 不建目录，新的实际校验/同目录临时 staging+原子提交，新指针成功后才释放旧 app-owned 副本；明确可选移除当前本地影片/显示真实占用，先确认只删 app 副本、原文件不碰，删除失败保可恢复路径。不扫描用户其他文件。 | 旧前缀UUID文件兼容；只针对单个已授权app副本和精确临时文件，过期临时清理不能碰真实已选/未提交文件；备份系统行为诚实。错误、取消、替换失败时上一片仍可播放。真实沙盒、导入、实际两图及同player门槛、静听不变。隐私/资源不增加网络，用户外部素材不下载。 |
| v0.76 可停住的窗外 | 实际已有 quiet 完全黑、economy 限制视频但原生天气仍可能15fps；若用户觉得动态车窗干扰阅读，既有音景/全屏场景选择提供可选「静景画面」（默认动景不变）。沿已有 SceneBackdrop.animate / BackgroundRenderBudget：静态合法摄影+原有窗槽、真实时钟/轨/音景，不持续Canvas/Ticker/视频/网页；纯黑仍优先。 | 不自动降低清晰度/背景默认。对本地影片不冒充冻结真实画面：若能安全从用户文件一次取代表帧并有界缓存、可释放decoder，才明确支持“影片静帧”；否则仅内置可用，明确原背景来源。官方B站不截取/缓存；仍保原官方方式和操作。实测具体内存/耗电前不承诺。 |
| v0.77 自主停靠续程 | 现有 Pomodoro 可跳休息；多站路线只能待完停靠。研究用户在真实停靠进行/暂停时主动提前续程（没有专注时长损失或额外工作）是否安全；若确实能区分提前停靠，现有共享次要操作可显示“提前续程”（不出现于学习段）。 | 单一真实FocusSession，先真实截止结算、精确同一当前停靠；必须保原实际专注和自然完成次数，提前休息显示为“提前离站”而不是自然完整等待，绝不跳学习段、不假累计、路线进度仍按明示的计划站点而非实际学习秒；旧 Codable 兼容、手动继续、stop/reset、已有书签、备份和隐私。若需复杂状态或虚假轨迹，推迟实现，保旧安全逻辑。 |
| v0.78 真实音景舒适度 | 经现有合法非音乐素材的真实本地音频测量，检查循环首尾过渡、峰值、跨层合并增益与音量阶跃，用户此前要求清晰真实雨声。仅明确缺陷可改已有处理/增益/交叉淡入，不新增音乐、重素材、采样率或设备权限；当前ALAC和原授权不变。 | 先实际来源/授权、原资产哈希/音量峰值/客观环口对比，保两层真实停止、渐弱/中断规则、音量偏好、Apple Music独立，不声称所有原声本来无损/设备音质实测。 |
| v0.79 收口 | 实际设备和双模拟器低干扰可读性、原资源与存储、路线真实性、独立助眠；仍以用户反馈及真实证据优先，下一原创路线自动制定。 | 3–5实质切片合批Xcode27.1、实际core、原/新严格同PID真图，iPad不因队列取消算通过。真实签名设备来电/耳机/电池测量独立记录。 |

v75首切片需要重新核当前真实提交中的 RainVideoStorage / Dashboard importer、实际单文件 size、已有app副本删除语义；先证明切换失败旧片不丢失，做可验证的小事务控制。不得默认删真实用户影片、强制恢复旧素材、建立目录扫描或自动迁移新文件。所有可逆内部工作可按用户授权推进，但实际 v0.69 和下一合批真实 build 错误优先。
