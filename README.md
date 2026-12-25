# 静屿 · Focus Haven (v0.29.0)

面向高中生的 iOS 27 / iPadOS 27 原生沉浸式学习和休息空间。本工程持续迭代，名称与视觉方向均可后续调整。

## 已实现的源码
- SwiftUI 自适应首页：iPad/宽屏双栏，手机紧凑纵向滚动，独立底部音乐栏不覆盖内容。可调卡片雾化透明感并尊重系统增强对比度。
- 雨林、窗雨、雪夜、夜海、溪流、壁炉六种摄影质感场景；六种场景默认为真实动态视频（静音平滑循环；雨林无直射阳光），另有原生 2.5D 雨林五层景深，叶片摇摆、雾气、积水涟漪与三层雨滴，30 fps Canvas，低电量自动降至 15 fps，尊重“减弱动态效果”设置；真实授权自然实录，48 kHz 16-bit Apple Lossless 双声道输出（部分原始素材为单声道或有损格式，不虚称原始均为无损）；雪夜另叠原创风声层，音量可调，支持本地循环、场景切换交叉淡化与 Apple Music 混音。雨林中可以切换渲染雨量，或从设备「文件」导入 MP4/MOV/M4V（≤300 MB）作为静音循环背景；只复制选中的视频到本地 App 沙盒，不上传。助眠定时独立于学习计时，可选 0/15/30/60/120 秒渐弱并停止环境音，允许自定义 1–180 分钟。来电等系统中断暂停，系统允许且助眠未截止才恢复；耳机断连立即停止，防止意外外放。
- 番茄钟（默认 25 分钟专注、5 分钟短休、每 4 轮 15 分钟长休）、自定义倒计时、正计时；自定义长休与组轮数，前台自动衔接可选，支持跳过休息；暂停、继续、重置、日期差计时、跨休眠恢复、本地通知授权、实时权限状态及系统设置入口；前台完成可选触感提醒，修改外观或自动衔接不会重置计时。可在设置启用 ActivityKit 锁屏与灵动岛实时计时；仅显示模式和时间，不在锁屏展示任务内容，系统不允许时不发起。
- 学习计划：添加、打勾/划线、撤销完成、编辑、置顶、删除，按今日/未来/全部筛选；科目、重要标记、截止日期、备注与完成日期本地持久化。可将一项任务设为当前专注，切换任务不会重置计时，统计独立投入时间。
- 每日专注目标、累计时长与七日专注图，按日期统计，自动排除休息时间；全屏沉浸模式。
- MusicKit SystemMusicPlayer：授权之后展示当前歌曲/艺术家/封面及播放状态、真实进度、播放/暂停、上一首/下一首；点击展开播放器，可在有效曲目内定位播放位置，未知时长不虚构进度；没有音乐时明确显示空状态，不伪造歌曲。
- 原生 Liquid Glass 控件与底部音乐栏。

- 雨林背景模式也支持 B 站官方公开外链播放器：用户选允许站外播放的无音乐自然雨声视频，输入 BV/完整 URL/分享短链。联网且默认静音，保留官方控制，应用不下载/提取流/绕过限制或登录；本地音景独立播放。官方接口：https://player.bilibili.com/ 。沉浸模式横竖屏分区布局、紧凑 Apple Music 实时信息栏与可切纯净模式；背景暗度和节能渲染可调。动态阴雨雨林可切阴雨、原片、夜色光照；声音与背景可独立选择或跟随，也可叠加第二种离线环境音并独立调整混音比例；总音量与助眠渐弱共同作用于两层。摄影底图为合法授权原图的调色与裁切，已随仓库保存并锁定生成图 SHA256，CI 无需重新请求原图；动态雨林视频来源和许可明确，静音处理后固定 SHA256 分片打包，源码 ZIP 包含组装后的完整视频而不重复保存分片；来源及许可见 App/Resources/PHOTO_CREDITS.txt 与 VIDEO_CREDITS.txt；六种场景均默认实拍动态视频，匹配静帧和实时光影备用。夜海展示真实满月和波浪；溪流展示真实苔藓岩石与流水。节能或系统低电量降至 15 FPS 光影备用，系统减弱动态效果停止动画；后台停止视频。

## 打开源代码
1. 在安装 **Xcode 27** 的 Mac 上解压并打开 `FocusHaven.xcodeproj`。
2. 选择 iOS 27 模拟器或真机，按 Run。真机需要选择自己的签名团队和唯一 Bundle ID，MusicKit App Service 的配置及 Apple Music 授权按 Apple 开发者要求处理。
3. 如新增或移除 Swift 文件，运行 `python3 Scripts/generate_project.py` 重新生成 Xcode 工程。
4. 下载的源码 ZIP 包含环境声和 App 图标；Git 仓库内的二进制资源会在 CI 中自动生成。若从 Git 仓库本地构建，先安装 FFmpeg（含 ffprobe），运行 `python3 -m pip install -r Scripts/requirements-assets.txt` 后运行 `python3 Scripts/generate_assets.py`。生成器只在需要时从已公开授权的 Wikimedia Commons 原文件下载，校验固定 SHA256，构建缓存不依赖运行时网络。

## GitHub Actions
工作流 `.github/workflows/ios.yml` 使用 GitHub 官方 `xcode-27` runner，构建脚本硬性验证 Xcode 主版本为 27，且 SDK 为 iOS 27。先运行核心状态机测试，再编译 Release app，打包未签名 IPA。含 `[preview]` 的视觉变更提交或手动运行时，额外尝试 iOS 27 模拟器启动 smoke test 与真实 iPhone/iPad 屏幕截图，预览产物独立于 IPA，失败如实记录而非虚构截图。
- 仓库为 QingYaoSheep/FocusHaven，私有。每次 main 分支版本提交自动构建；生成资源、验证 SDK、运行核心检查再打包。
- IPA 产物为 unsigned，仅构建产物，不可直接安装，安装前必须合法签名；v0.9 起需同时正确签名 App 内的 WidgetKit .appex 扩展。
- 使用 Apple Developer 账号和相应签名能力后可打包签名版；不得把密钥或证书提交到仓库。
- [GitHub Xcode 27 runner](https://github.blog/changelog/2026-10-15-xcode-27-runner-image-generally-available/)
- [Apple Liquid Glass 自定义控件](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)
- [Apple ActivityKit Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- [Apple SystemMusicPlayer](https://developer.apple.com/documentation/musickit/systemmusicplayer)

## 验证状态
当前本地开发环境为 Linux，无 Xcode/iOS SDK/Swift 编译器。v0.1 已通过 GitHub Actions 的 Xcode 27.1 / iOS 27.1 SDK 编译及核心检查并生成未签名 IPA；v0.2 至 v0.5 均已编译通过并完成交付；v0.6 已通过两台真实 iOS 27 模拟器启动和截图验证；v0.7 也已验证真实运行截图；v0.8 已完成核心检查及 IPA 编译；v0.9 增加 WidgetKit 实时活动扩展，真实锁屏效果还需真机确认。真机画面、MusicKit 授权与后台音频仍待设备验证。

## 开发原则
- 本地、无广告、核心功能无需联网；用户任务文本不传输给第三方。
- 新增功能应保持安静简单、流畅，优先减少学习时的干扰。
- 不复制受版权保护的音乐/录音。环境声来自经过许可核验的非音乐实录（CC0/公共领域/CC BY 3.0），雪夜另添加原创环境音层，来源见 App/Resources/AUDIO_CREDITS.txt；Apple Music 由系统授权处理。
- 每次迭代实际修改、验证、更新 CHANGELOG、备份完整源码；不将未验证功能称为完成的真机版本。
- 设置 → 学习数据备份与导出：本地文件 JSON 备份/恢复，开始恢复前用户确认；最近 30 天 CSV 可供自己分析。备份不含视频或 Apple Music 内容，不向第三方上传。

- 任务支持预计用时、实际专注与剩余工作量统计，截止日期/重要优先排序（默认仍手动）；可详细新建作业。

- 新增按当前作业科目统计今日或最近7天实际专注分布，未分类、未关联、已删除作业的历史时间均保留。

- 全屏模式可直接点击顶部场景切换六种环境，支持已添加 B 站及本地雨林视频，首页和全屏同步，保留当前专注计时和助眠截止。

- 更多按模式和番茄阶段区分的计时预设，包括考试常用 75/90/120/150 分钟；自定义分钟数、暂停变更时确认，选择相同预设不重置。

- 性能：暂停或不运行的学习计时停止250ms轮询，闲置统计降低刷新频率，动态视频只在播放意图变化时请求播放或暂停。

- 流光动效：轻量旧场景摄影帧交叉淡化、可打断的选中态玻璃胶囊、刻度和渐变计时盘、克制的入场编排、全屏居中标题与音乐封面淡化，尊重系统减弱动态效果/低电量/节能设置。
- 开发技能：50 个项目级技能固定版本安装，参见 Docs/DevelopmentSkills.md。

- 六种真实场景提供轻量静帧缩略图，沉浸选择器原生弹层，iPad 锚定顶部入口、iPhone 自适应抽屉；实际视频保持动态，预览图片不会另外启动视频。

- 真正完成专注或倒计时时出现一次短暂流光涟漪与亮点，避免长期背景闪烁；过期后台计时、跳过休息不触发。
