# 雨林背景方向适配（v0.54）

## Private replacement candidate (not released)

Horizontal 1920×1080/24 fps/8 s silent real Sangha tropical rainforest photograph + authored rain/mist; independent Namdapha portrait source delivers a 1908×3392 native crop, with existing real-time Canvas weather. Neither is filmed rainy footage. No portrait video added, no alternate decoder; actual 16:9 source aspect still requires the existing 70% crop-retention threshold. Source licenses/credits are recorded in the active asset manifests. The original v0.54 implementation and evidence below are historical.


## 当前真实素材与限制

| 用途 | 已有素材 | 原始出处与许可 |
|---|---|---|
| 横屏实拍 | `rain-live-loop.mp4`，2304×1214，24fps，约26.5秒，静音循环 | binary Ego，[A Rainy Day in a Green Forest](https://www.pexels.com/video/a-rainy-day-in-a-green-forest-14213660/)，现有应用集成素材。Pexels 许可并非 CC0；使用边界与原素材署名遵循 [现有素材声明](AssetLicenses.md)，不提供独立素材下载服务，不新增源文件镜像。 |
| 竖屏摄影 | `photo-hd-rain-portrait.jpg`，2160×3840；原片3311×4967 是纵向构图，不是横电影截帧。现有横屏高清摄影为3200×1800。 | Mar Mkrtchyan，[Foggy forest trail.jpg](https://commons.wikimedia.org/wiki/File:Foggy_forest_trail.jpg)，[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)，仓库已有转换、署名及校验。 |

手机 393×852 视口的横视频宽度保留约 24%，改 9:16 纵构图后约 82%。这是等比 aspect fill 的理论保留宽度，不声称完全无裁切、不声明新图像细节；正常比例用已有照片及动态天气，遇异常比例使任一方向剩余不足 70% 时改为保留比例的摄影配深森林色留边。4:3 横屏 iPad 可保留现有横画面约 70%。低耗时图片按实际显示像素解码、降低天气更新，静听完全移除渲染树。

竖屏的移动雨滴及雾光来自应用实时 Canvas，**不是原生竖屏实拍视频**。找到合法、真实阴雨、原生竖版高分辨率的视频后，可接入 `rain-portrait-live-loop.mp4`；横屏新版本可接入 `rain-landscape-live-loop.mp4`。新资源需验证来源及许可、原视频比例、视频尺寸、无阳光和动态质量、删除任何声音轨、循环接点、编码大小及 SHA256。未通过不注册、不下载不明保护素材、不增加当前包体。用户主动选取的本地视频和官方 Bilibili 播放方式保持原状，未修改任何计时、环境音或 Apple Music。

## 原生竖版搜索记录（2026-12-26）

- [Wikimedia：Wandering through the greenish forest](https://commons.wikimedia.org/wiki/File:Wandering_through_the_greenish_forest,_I_follow_an_unknown_path_where_every_leaf_hides_a_secret_and_every_step_feels_like_discovery.webm)，Mathanprasath K，1080×1920，60秒，CC BY 4.0；实看页面样帧可见阳光，不确认雨天，拒绝。
- [Wikimedia：Singapore Botanic Gardens Rain Forest Trail](https://commons.wikimedia.org/wiki/File:Singapore_-_Singapore_Botanic_Gardens_-_Rain_Forest_Trail_-_2022-12-21.webm)，Sjenghai，1080×1920；页面有外部来源许可核查提示，且未证实下雨，拒绝。
- [Wikimedia：Raining.webm](https://commons.wikimedia.org/wiki/File:Raining.webm)，Amuzujoe，608×1080，CC BY-SA 4.0；分辨率及森林构图不满足。
- [Scenoptica：Tropical Rain and Banana Leaves One](https://scenoptica.com/footage/tropical-rain-and-banana-leaves-one.html)，Joaquim Baeta，原生1920×1080、25fps、11秒、CC BY 4.0；实际雨中近景叶片，不是用户要求的独立纵构图和宽阔雨林。现有横屏实拍更适合总体场景。
- 其他含直射阳光、音乐、许可不明、仅限制性素材库许可或横裁冒充竖版者均不采用。没有新素材进入仓库；后续继续独立寻找原生高质量阴雨实景。

## 真实验证

纯策略测试覆盖正常手机双方向、4:3 iPad、未来竖素材、双向缺失、方形/窄窗口、异常尺寸、裁切边界。仅 DEBUG 使用 [UIWindowScene.requestGeometryUpdate](https://developer.apple.com/documentation/uikit/uiwindowscene/requestgeometryupdate(_:errorhandler:)) 请求真实系统旋转，实际几何决定生产渲染分支；横屏需当前 PID 实际 AVPlayerLayer 第一帧，竖屏需当前 PID 真正纵向高清照片已解码且雨雾动画运行。原生屏幕截图需符合各自实际尺寸，纵向第二帧必须与前帧不同；不得通过旋转后处理截图、静态假帧、跳过实际状态或原阈值。iPhone/iPad 的整体验收及真机资源/耗电仍分别报告。

### v0.54 官方真实结果与 v0.58 强化

真实 run 51948471721，iPhone job 160616051488：横屏 PID36327 实际 AVPlayer 首帧及原生 2868×1320 图片，竖屏 PID36928 实际原纵向照片和天气挂载及两张 1320×2868 原图。两者方向检查通过。但横屏原图主钟被底部工具和音乐区严重挤出可视范围，不能据背景正确就声称整体界面良好；iPhone 完整 smoke 因另一个归航失败缺图而失败，iPad 作业取消未验收。

v0.58 将短横屏主页重排为左侧实际时钟、目标、路线及主控，右侧辅助玻璃工具、音乐和计划等。实际截图前必须由同 PID 真实几何证明主钟/主控落在可视舞台、彼此及右侧不交叠，保留真实媒体首帧和尺寸要求。

竖屏两帧原图固定背景区域实测（RGB任一通道差≥4）：左 x2–14% × y18–43% 为0.734%、左 y70–82% 为1.610%；右 x86–98% × y18–43% 为2.025%、右 y70–82% 为1.512%。v0.58 保留原全图差异，并要求每侧至少一个固定背景区域的差异像素达到0.3%，拒绝只变化中央时间数字或单侧的图。此启发式与实际 Canvas marker 联用，不宣称用数值证明艺术质量；v0.58 已实际通过 Xcode 27.1 Release/core，未签名 IPA 124205972 字节已交付；两部模拟器作业均从队列取消、未实际运行、无截图或日志 artifact。v0.58 横屏布局和方向回归仍待实际图，不能以旧 v0.54 图代替。v0.59–v0.61 保留全部原横/竖和实际背景门禁。v0.61.0（build 53，run 51957295279）已通过真实 Xcode 27.1 Release/core 与32个截图验证器固定用例；未签名 IPA 124242780 字节，SHA256 5e83bb14c71fc69616bff26de071c03c4455630ddcf7f766b04f50e9f901e493，内嵌资源122239713字节，已交付。iPad job 160647095925 真实8张2064×2752原图及全部严格门禁通过；iPhone job 160647095849 真实终态 FAILURE（2项：Live Activity 返回后的统一状态检查超时、缺必需 protected-shortcut.png）。实际 PID36354 已于14:30:50呈现助眠全屏，14:30:51真实返回专注；诊断原图为普通专注主页、计时真实继续，主线程样本正常空闲循环而非死锁；旧 launch-only 捕获视图的等待循环仍耗满20秒，原最终保护快照未被证明，不能据实际导航推断全部状态保持，也不等同于已实测锁屏/灵动岛系统触碰。实际归航 PID27472 完整同PID真实关闭及独立睡眠/音频不变成功；真实短横 PID40152 主钟86pt、主操作64pt、舞台346pt且互不遮挡，原2868×1320横向实拍首帧/截图通过；PID41143 两张1320×2868纵构图天气实际通过。运行/重置保护真实确认、多站停靠及当前下一站、实际夜旅五边界及取消定时保留双播放/立即停止释放两播放器均通过（PID32344、16069、19999）。

### v0.65 原创列车窗景

用户希望像真实乘车。专注默认可开启的原生静态车厢、窗框、玻璃反光、座椅与头枕并非列车照片或实拍录像，无新增资源。唯一现有离线雨林渲染树被裁在实际车窗洞内；可关闭回到全景，其他场景、导入、官方 Bilibili 控件、睡眠与静听不挂车厢。列车窗洞的目标纵比约0.61–0.78，横比约1.78–2.22，使已核实纵摄影和横影片的比例保持在原安全构图规则内，不强拉伸、不伪称找到竖实拍。横窗真实首帧、纵窗照片与天气、实际嵌套SceneBackdrop几何（与外窗误差小于1.5pt）、竖侧轨和短横主操作互不遮挡均需同PID证据。旧全景雨林测试明确关闭车厢继续运行，另取两真实列车方向与竖二帧，在窗内左右固定区域分别核验真实天气变化；未以程序装饰/中心计时变化冒充雨景。实际新图与Xcode结果尚待。
