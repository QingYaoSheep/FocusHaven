# FocusHaven v0.90–v0.94 · 窗光与真实夜旅
2026-12-27 中国时间。原创设计、源码及测试：GPT-6.2 Astra；集成、构建与交付：Dot。继续以3–5个实质变化合批，真实专注/助眠优先，新的原图和真实错误优先于增加功能。

v0.89.0（build61，main b7f77ebe6f78da7782a42e06a2b522705f4b1607，run 51999528574）已真实提交源码：实际本地13个修改Swift文件语法、shell语法、56个截图验证器固定用例及4个宿主命令测试通过；以修订checker对官方 v0.84 两对原列车PNG复算，动态双侧3.565%/4.835%、4个静景区均0.000%，这只是旧原图的真实离线复验，不是 v0.89 模拟器通过。首 Release job160776228448 与同run唯一一次免费失败阶段重试 Release job160782685408 均从 queued 直接 terminal cancelled（steps null）；重试模拟器 job160788506792 skipped。两次均未实际进入 Xcode、未运行模拟器、无该版 IPA 或新的实际截图，不是证实的编译代码错误。该次停止第三次重试；截至该队列中断时，最后已交付是 v0.84 未签名IPA，最近完整双设备为 v0.73.2。
v0.94.0（build62，main 329f04610bca52d87e1e228f51f9f5121be8410b，run 52003930208）实际提交24个精确源文本，14个Swift语法及shell、65个截图验证器固定用例和4个宿主命令测试本地通过；48 App Swift源、2 Widget源引用、原45项资源、四配置0.94.0/62，真实母版项目生成相符。首 Release job160790395719 从 queued 直接 cancelled（steps null），模拟器 skipped；随后一次免费失败阶段重试的真实 Release job160796309100 实际 SUCCESS，Xcode 27.1 Release/Core、65个固定截图验证器及4个宿主命令测试实际通过。未签名 IPA 124502746 字节，SHA256 e20219e3a674b663fbb7d076a1b5395d27cbd6657b11558101f9cab9028b761b，资源122239713字节不变；官方 artifact17934757356，ZIP124518301字节、SHA256 1eabdf5927f6346c7a50a9090fe6fbc43a258bb6367a12d41656ee9be06f6c26，真实完整校验，主程序/Widget 0.94.0/62、SDK27.1/ARM64、无签名配置，已交付。该 Release 成功后的 iPhone job160797635779、iPad job160797635802 都从 queued 直接 terminal cancelled（steps null）；仅一次免费失败阶段重试复用已成功 Release，iPhone job160804647904、iPad job160804648107 也均从 queued 直接 terminal cancelled（steps null）。四个设备 job 均未进入真实 Debug 构建/模拟器验收，无 v0.94 新设备截图或运行证据，未证明新卧室雪窗、车内光色、纯净控制等原生挂载，不是已证实的编译或功能失败；停止第三次重试，下一批保全部旧门禁。最近实际交付为 v0.94，最近完整双设备仍 v0.73.2；签名设备与实际听感/功耗仍待独立验证。

最近完整双设备成功仍为 v0.73.2。v0.84 Release/Core 与 iPad 实际成功，iPhone 缺普通竖雨的必需两帧，真实诊断原图不能代替。详见 [夜行座位，不失控](PureControlRoadmap.md)。v0.89 真实窄修保留独立实际竖雨 file/PID/ROI、原修订四静区及全部旧门禁。

## 原始资料与原素材
- [Siemens Velaro 高速列车](https://www.mobility.siemens.com/global/en/portfolio/rail/rolling-stock/high-speed-and-intercity-trains/velaro.html) 的直接与间接照明、材料深浅原则（只借原理，原创窗洞与车内结构）。
- Apple HIG [Materials](https://developer.apple.com/design/human-interface-guidelines/materials)、[Color](https://developer.apple.com/design/human-interface-guidelines/color)、[Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode)、[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)；低刺激夜间材料与实际可读性、不会为了华丽引入高频动画。
- [Portal](https://apps.apple.com/us/app/portal-escape-into-nature/id1436994560) 的自然视听与安静休息互补仅作产品理念启发；不复制商业设计、声音或媒体。雪夜仍重用现有 Natallia Vlasenko [Snow-Covered Pine Branches at Night](https://www.pexels.com/video/snow-covered-pine-branches-at-night-34941942/) 的原已嵌入静音影片及同源摄影，详见原 App/Resources/VIDEO_CREDITS.txt、PHOTO_CREDITS.txt、AUDIO_CREDITS.txt。不是新素材、不宣称已获得新的实拍飘雪，不额外添加模拟雪粒；原自然录音及合法许可不改。

## 实际候选源码
| 版本 | 变化 | 下一真实门禁 |
|---|---|---|
| v0.90 车厢光 | 原雨林光照/暗度响应静态内饰及织物，默认阴雨 .05 原色，夜色暖内冷布、日光近中性；本地影片不预测色调，媒体和原玻璃反射不重复染色，原窗洞不变。 | 原真实 train-landscape / portrait PID 加同token实际材质挂载、原静音AV层/player或实际同身份纵摄影天气、两张夜色原图、原暗度变化与恢复，两侧实际内饰亮度证明不是中央数字或外景。原所有图、双侧天气及四静区保持。 |
| v0.91A 真实声音 | 已核全47 App Swift源，视觉scene 与媒体flag共享且混音显示曾根据当前画面推测声音。现改只读真实已请求主源/实际叠音、待系统恢复与下次选择，原歌曲/自然音状态与播放器命令不变。 | 7纯核心边界、原实际混音的真双播放器与真实mounted sheet追加3条marker，不冒充实际换空间。 |
| v0.92 卧室雪夜 | 只在助眠雪夜选择，可恢复原全景，默认关闭。横向1.62:1窗洞、暖灰墙和细窗框、深槽/侧帘/窗台为原生静态绘制，实际原雪夜松枝影片或真实照片，静态时无假雪粒，不重启独立音频/时钟。 | 原iPhone sleep-sanctuary同PID先真实原雪场景、实际原相同native AV层/player及实际时间推进；原真实静态雪景两照片、无视频与天气Timeline，静听真移除房间前景/所有媒体，原普通雪景及两时钟/两真实音源身份、场景/视觉设置精确恢复；新增3张真实普通图及严格双侧幕布和4个静态背景区（阈值0.15%），标准snow/普通纯净/大字旧门禁完整保留。 |
| v0.93 有真实源码风险的交接修复 | 原默认关闭的普通雪夜条件容器会切断 SceneBackdrop 原 scene 交接。稳定同一原身份和唯一媒体，安静状态只剩黑分支和无渲染工作的尺寸容器，实际前景 Canvas 仅明确开启时出现。 | 原生 foreground mount/remove 实证，不拿惰性容器当场景或前景，不添加近雨假动效；横向构图待真实图评审。 |
| v0.94 质量 | 原全套门槛不减，候选真实照片与材质审查，合批build62。 | iPhone57、iPad10必需真图，65个checker固定用例及4个宿主命令测试；实际编译、IPA和端到端另报，不以任何旧/诊断/合成图替代。 |

## 独立画面记忆：有意暂缓的安全迁移
旧 Dashboard、两cover和 ScenePresetCoordinator 共用 scene.v1；旧 rain.useVideo / rain.useBilibili 是全局标志。直接分开三个场景键会令恢复雨景时在另一空间挂载此前未选的本地 decoder 或官方网络播放，同时旧音景文案会错认新的视觉为正在播放的音源。旧备份 schema1 只含学习会话/作业/日目标，保不包含媒体路径/链接/偏好。当前仅完成真实源投影，不虚称已记住两空间不同画面。

下一轮如实施：两个经验证的本地 scene selection 使用旧合法 scene.v1 初始化两空间，默认保持原场景；媒体模式应是明确的每空间 offline/local/online 而非推断 rain 是联网。旧有效外部媒体只迁到升级时活跃空间；另一空间离线。共享原 App 本地副本需按原明确替换/删除审批，记录异步导入请求的工作区，不把新副本或新 Bilibili 参考链接静默附到未选空间；不修改原文件或备份默认。SceneBackdrop/FocusJourneyBackdrop 和两cover、现有gallery/preset使用同一显式 scoped选择，正常导航永不调用 changeScene 或声音播放/媒体选择。原明确选择场景/音景/组合仍按原意图操作。旧 DEBUG snapshot 要比较两记忆值及实际已挂载目标场景，原完整音频ID与两个实际截止及所有旧门禁保留；真实 local fixture 验另一空间不会挂载本地decoder，online仅测试纯策略/无Web挂载，不发外部请求。先等真实当前批结果，原全局媒体行为不冒险变更。

## 实际设备待验
- 实际iPhone/iPad与横竖两方向原图：材质明暗、主钟/控制/计划清楚，亮度不过度、实际窗口不重裁；真实iPad分屏及VoiceOver、减少动效。
- 实际本地影片原画、原静音播放器与官方媒体只在显式选择时挂载。确切同一音源、来电恢复、原耳机输出与夜旅实际截止、MusicKit签名设备另验。
- 实际设备同时间/亮度/温度对照原正常动态、静景、静听、纯净与原可选呼吸。当前只改静态材料及原结构，不声称新增硬件省电数字，所有实际结果到达再写。
