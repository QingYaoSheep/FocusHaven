# Changelog

## 0.1.0 — 2026-12-25
- 首版 SwiftUI 学习仪表盘与宽屏双栏布局。
- 按绝对日期计算的三模式计时、阶段切换与暂停恢复；本地任务和计时状态持久化。
- 程序化雨林、雪夜背景动画及原创立体声循环环境音。
- MusicKit 当前播放显示及基础控制。
- 完整 Xcode 工程、资产、核心状态机检查、Xcode 27 专用 GitHub Actions workflow。
- 尚未在 Xcode 或真机验证；无实际 IPA 现成产物，尚未创建远程仓库。

## 下一轮候选
- 首先核实可能的 Swift 编译警告和边界；增强后台计时的通知和重启恢复行为。
- 优化背景的视觉层次、雨滴动效/雪景窗户构图及低性能设备开销。
- 提升专注记录（按日统计实际学习时长与完成轮数）、快捷时长和任务编辑能力。
- 检查 MusicKit 在真实设备上实时刷新和无授权时的状态、音频中断处理。

### 静态验证记录
- `python3 Scripts/check_structure.py`：通过（35 个工程对象、源码及资源引用、scheme、Info.plist、图标、24 秒立体声资源、Xcode 27 workflow 与 shell 语法）。
- Xcode 27 / Swift 编译器在本机不存在，未运行 `FocusSessionChecks` 或 iOS 编译；脚本已配置在首次 CI 执行。
