# 静屿 FocusHaven · 「无扰旅途」滚动路线 v0.59–v0.63

制定时间：2026-12-26。唯一产品设计、代码与测试负责人 GPT-6.2 Astra；集成、构建与交付由 Dot。v0.58 的 Xcode 27.1 Release 已成功，但两设备从队列取消，没有实际执行或截图。v0.61 真Release/core和iPad 8张原图/全部门禁通过；iPhone真实终态 FAILURE 2项（LiveActivity应用回访已经导航到专注，但旧最终状态核验超时并缺protected图），原归航、短横时钟安全、雨方向、夜旅双声及时控制及重置真实通过；v0.65 已修DEBUG实际返回舞台的原完整同快照核验并保留旧门槛，仍待真实重验。之后v0.62–v0.65源码待验。当前路线是内部分批开发计划，不等同于已经发布。实际构建故障、用户最新反馈、真实截图问题优先于新功能。

## 原创方向

不用完成任务游戏化，也不强迫用户一直留在应用里。高中学习遇到需要停顿或结束的实际情况，静屿应该给人安全感：看清正在去哪里，主动暂停不丢位置，确实要结束才结束，夜里不需要在深层设置里找停止声音或取消定时。旅程、夜旅、锁屏的展示同源；实际状态永远来自 FocusSession、SleepTimer 与已有音频控制，保持本地隐私。原生 Liquid Glass 只用于操作；原有真实场景、纯黑静听及短横屏布局优先，不堆叠卡片。

## 研究来源（公开一手资料，2026-12-26）

- [Apple HIG Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)、[Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets) 与 [Design Principles](https://developer.apple.com/design/human-interface-guidelines/design-principles)：需承担真实损失的操作才进行必要确认，选择清晰且结果一致；在短横/iPad继续使用系统呈现。不为普通出发和暂停反复警告。
- [Tide App Store](https://apps.apple.com/us/app/tide-sleep-focus-meditation/id1077776989)：开发者展示自然声音、学习计时、独立入睡流程。可借鉴的是核心控制明确与低操作负担；不复制其内容、声景、冥想、健康数据或订阅机制。
- [Forest 官方](https://forestapp.cc/)：产品提供中途暂停及可选择更严格的承诺机制。静屿取「允许中途停顿」这个人性化原则，不采用树木死亡、罚分、限制其他应用、过度打卡及共享惩罚。
- [FocusFlight App Store](https://apps.apple.com/us/app/focusflight-focus-timer/id6648771147)：明确起点与真实抵达是优点；静屿坚持原创窗景/旅行状态，不复制机舱、地图、随机地点、飞行记录或积分。
- [Apple HIG Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities) 和 [ActivityKit](https://developer.apple.com/documentation/ActivityKit/displaying-live-data-with-live-activities)：现有系统展示应低干扰、关注可一眼读懂的信息并保持隐私。只有用户明确开启的已有实时活动生效，不新增 push 或跨设备健康行为。

## 下一批实施与真实门槛

| 版本 | 核心工作 | 真实验收 |
|---|---|---|
| v0.59 安全结束 | 原有专注重置按钮只对运行、暂停真实进度、未结束路线提示原生确认。取消不暂停/改变计时；明确确认后已有历史保留。StudyStore 单一真实时刻先 reconcile 再核验请求所见完整 session，旧确认不擦掉自然到期/新段。已完成或空闲仍直接重置。 | 纯核心确认授权、旧快照/新段/自然到期、等待停靠/暂停/正计时、实际记录保留；iPhone DEBUG真实25分钟，真正未确认请求被拒、独立助眠与声音原状态未变、同PID实际确认层挂载和真实图。 |
| v0.60 夜旅控制减法 | 已有主要“结束助眠”保持即时停止（不在用户需立即关声音时加额外确认）。在既有展开夜旅设置明确原来已支持的“仅取消助眠定时，继续环境音”操作；主动取消的真实播放意图、音量返回设置值、自动静听解除与手动静听保留等含义清楚。不引入任何新时钟、睡眠算法或用户健康数据。 | 音频真正继续或停止符合所选动作；真实 SleepTimer cutoff、双音源、手动静听、Apple Music 与 FocusSession 不被意外重置；自然截止与手动取消不产生假完成幕。 |
| v0.61 低干扰系统回访 | 审计实际已有 ActivityKit、快捷指令和通知 payload。只在已获许可情况下强化系统展示的可理解阶段/暂停/等待续程及回到真实当前旅途；不把任务目标、姓名、音源收藏或睡眠信息写入公开锁屏，不增加权限或网络。真实系统 API 及签名真机待验边界清楚。 | 原单一真实 deadline，当前阶段来源一致、已结束及时清理、旧请求不改正在运行旅途；脱离显示不改变计时/声音。仅模拟器证明能验证的部分，锁屏/灵动岛真机另列。 |
| v0.62 安静渲染及可读性 | 实际内置视频完全覆盖后卸载隐藏摄影树、失帧恢复；缓存向上分档，不降原目标；被全屏盖住的主页、后台、展开音乐时的重复读数停止周期更新。 | 同PID实际海报卸载、全屏真运行和隐藏展示暂停；原背景、音频、短横几何及双侧运动门禁不减，设备性能待测。 |
| v0.63 整体无扰体验验收 | 宿主实际日志读取及诊断有界、当前成功证据累计、旧输出独立保存、不接受失败部分输出；增加真机实测手册。 | 按3–5个重大内部切片合批，真实Xcode27.1/core、双设备图与同PID、实际资源；没有实际结果不称通过。已制定 [留住下一步](ContinuationRoadmap.md)，用户新增雨夜列车设计作为最高优先独立切片，不以版本号停止。 |

## 工程不变量

- 只沿原 StudyStore、FocusSession、AmbientSound 与 SleepTimer 真实时间及单一持久状态，不复制一套时钟、自动播音、锁机或强制模式。
- 旧本地持久键、任务记录、备份 JSON、六种原音景、真实 Apple Music 与 Bilibili 官方外链保持；现有45资源不增加。如未来真实授权素材替换需逐个核许可、尺寸、声音、实际质量及体积。
- 原全部截图门槛与同PID状态门槛保留，失败公开真实事实，不放宽标准；真实设备未签名、来电/蓝牙/耗电/锁屏/VoiceOver分开验证。仅授权的 FocusHaven 仓库。
