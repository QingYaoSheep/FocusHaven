# 夜幕真正落下：v1.45–v1.49

目标：在原专注旅途、真实高铁和雨雪窗景之外，回到纯净助眠和真正近手控制。原资源、时钟、数据和合法媒体授权不新增；没有新的活动墙或计时器。四项实际源码改进如下：

- **真正关灯**：自然结束且原明确启用黑幕时，实际移除背景媒体、车窗/卧室、普通倒计时和可见音乐条，黑幕仅保原轻触恢复；保持原全屏与已打开的音乐/音景native presenter owner、独立focus和MusicKit用户意图，绝不自动开启。原三阶段实际自然截止/停止/黑图/恢复，实际Scene/Readout/Music可见挂载从1→0→1、同一个音乐呈现owner全程不变的严格同PID门槛；尚不承诺硬件耗电下降。
- **床边音量**：正常助眠全屏现有折叠行加入44pt的真实设定音量入口，现有同一master slider放入短native sheet，移除重复展开slider；零设定不自动停止/开始、未播放时不唤醒声音，原独立音源、两实际player、停声截止、Apple Music均不被音量编辑改变；真实原生sheet挂载/0/恢复与真实两player或idle证明，纯净/黑幕不新增可见按钮。
- **只调整本次停声**：仅实际正在稳定播放的定时、尚未进入任何当前/目标渐弱渐暗自动静听阶段，现有展开停声区给明确−5/+5/+10分钟和本地目标时刻。保原真实开始与唯一绝对截止、原1–180分钟边界、双音音量/来源/原默认与另一钟；先自然到期核对，旧owner/配置/revision/播放输出不符拒绝。旧Stop、调整、Cancel-only即使恢复完全相同旧deadline仍拒旧revision；fresh取消仍保声音。原真实同PID时间线、两原player、改动及恢复、自然截止和旧意图门槛。
- **睡前窗景淡过，不前冲**：原0.52秒旧缓存照片淡出保留，助眠不再额外缩放，Focus原轻微1.018不变；原动态视频单decoder/原合法素材、静听/静景/Reduce Motion/低耗门槛保持。新实际两次旧照片挂载、scale=1及真实消失的同PID证据，不改变原明确用户选择声音行为。

## 质量收口

v1.49候选针对v1.44真终局质量收口：原四项实质切片外，仅用真实Dashboard cover Binding作为全屏计划操作owner并细分快速添加前置拒绝、保真实native输入/取消/保存及两钟双声；所有孤立夜窗DEBUG先真实启动长独立focus、原严格状态不减；独立雨林真mounted同PID/token有限一次实际截图宿主失败复验与重拍、210秒有限窗口、原2图和双侧ROI全保；本地静图/黑窗改DEBUG原生UIKit child window与实际非零几何的独立生命周期证据，不改变产品静听渲染或把旧失败猜作已确认问题，仍实际要求真黑挂载、静图及AV移除和合法原文件恢复。原48 App Swift源、2 Widget源、45合法资源和已有持久键不变；保76+13及iPhone62/iPad10全部规范原图、原严格真实到站录屏和同PID/token/ROI门槛。v1.49.0 build73 真实 Xcode27.1 Release/Core 和76+13成功（run52072675900，build161010859699），已交付官方核验未签名IPA124968810字节，SHA256 dc7788578b11f881aa3e9ee161e5113307bd292a67fead67c511c3e8bb88152f，官方ZIP17961227423，原资源122239713字节不变。实际Debug双端均运行但未完整通过：iPhone161012380235真实48/62规范图、10 capture/setup失败，iPad161012380194真实8/10规范图、3失败。iPhone实际快速添加前置owner的旧环境active=false、其他具体owner字段真；原两张几何图未成为规范图。真实bedroom、pure、床边音量先验后助眠旧照片fade复合证据拒绝，具体字段未知。真local两静帧及AV释放后黑0/静图1，未拍到实际切黑画面，不能推断真实用户黑窗内容。独立rain及train landscape实际原first-frame/poster/safe geometry/rail marker存在，前者宿主截图失败无文件，后者宿主窄log query超时，均未获真规范图。iPad真实原独立sleep和截止/双声及主图接受，后active bedside复合拒绝，具体字段未知。真实iPad独立夜窗规范图与focus/audio/cutoff保持、iPhone三阶段winddown真实自然截止及普通树卸载/恢复、真实v147调整停声并复原及旧等截止revision取消拒、真零master保持原双音与截止、独立雨林portrait双图和13.02秒186帧真静音到站录屏（1320×2868）均取得。官方双ZIP及原图校验；不冒称完整双端、真实签名设备、物理听感或电耗实测。

## 上一正式版本真实终态

v1.44.0（build72）真实 Xcode27.1 Release/Core 及76+13通过（run52066707095，build160991884170）；已实际交付未签名IPA 124936069 字节、SHA256 1845171880c2cddfbb9bb06bb91d8c1f2fa44a1f10a751968d63452053387713，资源122239713字节不变。真实 native Debug 双端均运行但未全过：iPhone160993396909 56/62规范原图、6 capture/setup失败（真实计划横竖与筛选通过，但quick-add owner/双声复合前置拒绝，故2图未成为规范图；独立雨林原照片/天气真实挂载后宿主45s截图超时，缺2图；本地真静帧两图和原AV释放通过，但随后黑窗/静图挂载证据拒绝，2图未成为规范图，无实际黑窗诊断图）；iPad160993396968 9/10规范原图、2 capture/setup失败（夜窗实黑、声音请求与截止保持，但独立focus未保持运行且改变，拒绝该图）。官方原图与ZIP实际校验；iPhone真静音到站录屏1320×2868、11.498333秒、181帧，原standard ocean、night-window-home规范图恢复。不是完整双端成功，也未实测物理音频听感、设备功耗或签名安装。

## 后续原创方向（设计，尚未实施）

下一路线以有意义的站名与自己安静的夜晚为主：可选私密短站名、抵达后主动再专注一小段、条件性的专注/助眠各自记住原合法内置窗景（切空间不改音源、不自动打开本地/联网媒体）、条件性的温柔开始环境声（唯一真实计时、保原硬截止与老音源/防误恢复）。只在严格数据兼容和实际状态验证后进入下一合批，继续独立实际原生/签名设备边界，不为版本号强加功能。

交互参考仅作原则，不复制内容：Apple iPhone 背景声官方使用指南 https://support.apple.com/en-ca/guide/iphone/iphb2cfa052c/27/ios/27 ；Apple HIG Motion https://developer.apple.com/design/human-interface-guidelines/motion ；Apple HIG Accessibility https://developer.apple.com/design/human-interface-guidelines/accessibility 。
