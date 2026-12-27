# 有自己的站名，也有自己的夜晚：v1.50–v1.54

用户的核心是专注和助眠：高铁窗景和途中真实目标、床边声音，不增计划墙/社交/虚构进度，不引入未经授权的新媒体。

- **给自己的专注旅途命名站点**：原2–4站编辑器内可选折叠站名，最多24字符且限UTF-8字节、非法控制/换行拒绝，全空归旧nil，旧Codable/本地备份继续兼容且非法数据拒绝。实际明确保存才记住路线；原站数/时长/真实停靠、目标、学习记录与单一clock不变，读数只突出真实当前和下一站，仍显示站序，宽屏不把长名塞满小站；私密名称不进入Live Activity、通知或CSV。原生真实输入取消/保存、实际旧路线/时钟/声音不变，真实当前等待/停靠/下一学习站的同PID Text确认。
- **抵达之后，主动再专注一小段**：正常全屏真实自然终点现有低优先行提供明确开始5/10/15分钟选项，打开不启动，保原再次出发、换目的地、归航。真实到站原任务ID与名称/明确目标仅内存快照；旧任务改名/完成/删除/改选，旧receipt或session均拒绝复用，不偷偷转移归属。沿现有FocusDepartureIntent与原StudyStore单计时器开启新single倒计时，原历史/任务和另一助眠绝对截止、双AV/原声音不改变；旧真录屏/旧边界先验后同PID真实菜单及新300秒截止、拒旧重复。
- **下次新助眠，柔和起声**：原结束渐弱Menu内一个可选默认关闭的8秒设置；仅用户明确全新idle有定时助眠捕获该偏好，未播放/仅改设置不会开声，已经播放/等待恢复加定时不重启。真实原deadline-duration推导开始，现有AV gain ramp取实际8秒entry与原exit较小值，原唯一sleepTask只在这8秒早阶段有界≤1秒且原边界最终tick，随后恢复既有频率，原硬截止、停止/取消、原输出授权/中断、双声及Apple Music不改变；渐入阶段不称稳定或允许截止调整。Core真数学/重叠和零音量，原实际原生先验后实际两个AV目标命令/身份、原截止、既有双声新挂定时不重入、显式立即停声严格证明。没有测量物理听感或硬件功耗。
- **v1.52 独立窗景记忆延期**：实际源码中共享scene.v1同时用于声音跟随、保存窗景和既有本地/B站异步授权；不在未经完整隔离及实际原生验证的情况下添加可能自动加载已存媒体或暗改音源的快捷字段。后续进行显式离线原景选择与原授权/声音隔离的安全分阶段设计。

## 真质量收口
v1.54 quality 按v1.49真实终局：床边音量单一native sheet(item)请求身份、真实UIKit窗口和Text/Slider双AV严格确认，真实首失败细化并保留，不改变实际音频功能；全屏计划以实际弱owning UIWindow和该scene/app真实foreground为主、同原cover/modal/状态严格，不把旧SwiftUI环境值或其他活跃窗口当权限。Local movie纯黑保同一空host而非父分支重建，黑分支先于授权文件解析、无cabin/媒体，静图0/AV0/真黑严格并在失败时真实同PID诊断截图，未声称旧实际画面已确认。Sleeping淡出原scale/时长不变，真实native cached Image与根的独立非零window挂载及卸载证据、具体失败字段。横向两种雨林用原真实first-frame/poster/geometry/车厢实际route证据同PID/token、真实同层player及有限一次宿主截图错误复验重拍，原真实hold/ROI/夜灯、录屏和旧marker保留。保48 App Swift源、2 Widget源、45资源，新增默认关闭的柔和起声单项本地偏好；全部原严格76+13、62+10规范PNG与实际原到站录屏、ROI及同PID/token门槛不放松。v1.54.0 build74实际进入Xcode27.1 Core，但站名隐私测试误对Data调用contains(String)导致编译停止（run52079560580 / job161032825063；模拟器161035355005跳过），无该版新IPA/真图。v1.54.1保留build74，仅修正测试：必须有效UTF-8解码真实CSV并核验两私密站名均不存在；生产源码和全部严格76+13、62+10及原录屏不变。v1.54.1 build74真实Xcode27.1 Release/Core和76+13固定测试成功，已交付未签名IPA。run52081167403官方实际Release job161049948965日志确认IPA125034371字节、原资源122239713字节；官方ZIP artifact17965390808，125047098字节，SHA256 e0b5511ccf6d0246e8d298635ac11f906696971ae07eca87aa147364b02bdb41。首次双原生sim在队列取消，未实际执行；仅一次重跑iPhone161049895536/iPad161049895277，二者实际进入Xcode27.1 Debug编译，都因WorkspacePreviewDriver.swift:1001:95的换行“+ is not a postfix unary operator”失败，未真正启动原生smoke或取得规范截图；两个小型日志/诊断artifact不代表真实画面通过。v1.59仅修正已确证的DEBUG数组构造，保同PID三项真实雨林及六项列车geometry/route证据原顺序和所有真实门槛。

## 上一正式版本真实证据
v1.49.0 build73 真实 Xcode27.1 Release/Core 和76+13成功（run52072675900，build161010859699），已交付官方核验未签名IPA124968810字节，SHA256 dc7788578b11f881aa3e9ee161e5113307bd292a67fead67c511c3e8bb88152f，官方ZIP17961227423，原资源122239713字节不变。实际Debug双端均运行但未完整通过：iPhone161012380235真实48/62规范图、10 capture/setup失败，iPad161012380194真实8/10规范图、3失败。iPhone实际快速添加前置owner的旧环境active=false、其他具体owner字段真；原两张几何图未成为规范图。真实bedroom、pure、床边音量先验后助眠旧照片fade复合证据拒绝，具体字段未知。真local两静帧及AV释放后黑0/静图1，未拍到实际切黑画面，不能推断真实用户黑窗内容。独立rain及train landscape实际原first-frame/poster/safe geometry/rail marker存在，前者宿主截图失败无文件，后者宿主窄log query超时，均未获真规范图。iPad真实原独立sleep和截止/双声及主图接受，后active bedside复合拒绝，具体字段未知。真实iPad独立夜窗规范图与focus/audio/cutoff保持、iPhone三阶段winddown真实自然截止及普通树卸载/恢复、真实v147调整停声并复原及旧等截止revision取消拒、真零master保持原双音与截止、独立雨林portrait双图和13.02秒186帧真静音到站录屏（1320×2868）均取得。官方双ZIP及原图校验；不冒称完整双端、真实签名设备、物理听感或电耗实测。

## 后续原创方向（只计划）
- 重新审查显式内置窗景记忆：共享声音选择不写，独立画面仅原已授权六种内置；所有SceneBackdrop/本地静景/外部player边界明确禁止隐式外部媒体，将新scope及真实owner纳入既有异步导入、B站、保存窗景权限快照。在真正可安全推出后实现，不能通过换空间自动改音或加载媒体。
- 用户主动暂时闭眼：助眠可暂时收起大数字，并真正卸载其周期性readout，保原44pt立即停止/恢复、真实截止及原声景。无新持久键、资源或自动行为，真实原生验证后才发布。
- 真实车窗座位构图可选、下一站时长的明确编辑等后续方向只在确证实际需求/现有状态安全时实施；不改变原历史或编造路线/环境运动。继续3–5项实质合批和真实周末成果，不以版本数量替代真实通过。

交互参考只借鉴原则不复制：FocusFlight 官方 App Store https://apps.apple.com/us/app/focusflight-focus-timer/id6648771147 、Portal https://apps.apple.com/us/app/portal-escape-into-nature/id1436994560 、Endel https://apps.apple.com/us/app/endel-focus-sleep-sounds/id1346247457 ；Apple HIG Motion与Accessibility。原合法资源内容不挪用其他应用。
