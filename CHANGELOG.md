# Changelog

## v2.40.1（build103）真实DEBUG Dashboard类型推导窄修
- v2.40.0/build102 正式main b6d484cbff745d18b613d12aedc37cc56fc3f0be，run53174419777 attempt2、build164671979930，真正Xcode27.1/iPhoneOS27.1与Swift Core成功，184截图固定用例109.424秒＋25宿主命令6.602秒＝209实际通过，BUILD SUCCEEDED。官方artifact18417465232 ZIP118499673字节SHA256 d76dbe03b848ac4401c926b298888124ca5eb03be430147d7c6f4c9ce29a3d22；实际核验未签名IPA118500313字节SHA256 6b539f493a73e8f27e3493a49fc84efe167dbf41701a58c8c5c9ea25faa3f66e，57项CRC，App/Widget均2.40.0/102，DTXcode2710、SDK iphoneos27.1、min27、ARM64、无embedded.mobileprovision。此是真实上一版Release，不是本次热修成功或签名真机验证。
- 同版两个实际DEBUG模拟器编译均失败，iPad164674851007与iPhone164674851072同报 `App/UI/Dashboard.swift:468:16: the compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions`；位置在原大型body的末段Bilibili sheet回调，巨大连续SwiftUI泛型modifier链（DEBUG原背景/任务/真实探针、原观察回调与多个原生presentation）并未成功类型推导。无实际新版App模拟器运行、规范原图、录像或业务验收；官方诊断ZIP iPad18417113130 288484字节与iPhone18417726131 243846字节，不冒充原生证据。最近真实原生仍是v2.36.1部分iPhone和完整iPad（以下事实）。
- 唯一源码窄修仅在Dashboard：将原Geometry与DEBUG背景、原生命周期与部分观察、其余原观察、原presentation以独立opaque `some View`属性提供类型推导边界；将原真实全屏条件内容提取为独立typed `@ViewBuilder`属性，原Dismiss、原Homeward/paused rest/LiveActivity回调逐字保持（仅缩进/边界）。保持原modifier作用顺序、状态所在Dashboard、真实挂载/owner/业务与DEBUG探针，未新增AnyView或改变业务、时间、声音、入口、图验收，也不关闭Debug。此次需以实际Swift/Xcode重新编译验证，不宣称静态边界已解决所有平台编译。
- App与Widget统一2.40.1/build103，原209固定宿主合同、123张iPhone＋12张iPad规范原图、原真实无声H.264录像、旧同PID/token全部业务及新增独立6＋9＋7阶段、24授权素材门、48 App Swift＋2 Widget Swift引用＋45资源、iPhone58/68与iPad32/40分钟有限硬预算全部保留。新无外部素材、付费、权限、第二计时、自动声音或新业务变动。未降低任何门；本次热修仍待实际Core、Release、DEBUG与全部原生。

## v2.40.0（build102）到站望窗 · 中途短休 · 收藏本程原计划
- v2.36.1/build101 正式main 1f87de532c25decdccb4f8fa3250b3555d90eb0d，run53156022029、实际首轮Release164605690745（重排后承接成功build164615334661），Xcode27.1/iPhoneOS27.1，Swift Core及181截图固定用例92.934秒＋25宿主命令5.812秒＝206全部实际通过，BUILD SUCCEEDED。官方artifact18408955975 ZIP118363605字节SHA256 c67c9ba6f08113b81baa2a4943ca8fc0f29e7d483d6d355b402bca09c57fe03a；已实际核验并交付的未签名IPA118364178字节SHA256 59c8bbd7ccc902709020825e6478e97086fb4c8b0153a37b5e8f9334ec911f82，57项IPA文件CRC，实际App与Widget均2.36.1/101、DTXcode2710、SDK iphoneos27.1、min27、ARM64、无embedded.mobileprovision。不是当前新版本的构建或签名真机验证。
- 双端实际DEBUG成功。iPad164615296211原12/12规范图及整体真实通过，包括此前超时的utility-plan；官方artifact18409817310 ZIP90297470字节SHA256 0a4e1247dd952229653845af5eb92d8b1df65c1aa5b97ef8e1ff6145f9b6a4a6。iPhone164615296498原全部120个要求文件名已实际产生，经取得原ZIP逐CRC/PIL核，但不能据此称整体120/120验收：官方artifact18412256954 ZIP455612319字节SHA256 a73227e4d6172594a0b7f6744c222c64780cc44e2c67ff13431b63af6cf38227，220项文件，本地独立重放原整体严格图片函数发现 `sleep-bedroom-landscape` 右墙取样RGB均值14.320757/12.436264/12.045788，红蓝差2.275低于原≥3（亮度红≥10满足）；相邻原右墙同样偏中性、实际横向窗和原播放器保持。新增临站终态门亦确实拒绝：真实PID76020/token ed33f638-3124-40a8-b307-c44dacf2b025 原普通/临站两阶段逐字校验通过，原到站关联任务独立9阶段及其原图已归档；新增终态诊断 `ordinary=true lit=true mounts=1`，不能称全部3阶段通过。原一节自习分站4阶段PID74495及散坐预约停声4阶段PID42444实际全部归档通过，原day-trace图已真实取得。原真实无声H.264到站录像核8.531667秒、135帧、1320×2868、无音轨。iPhone模拟器步骤最终达到原58分钟硬截止，晚期实际本地影片事务已记录但整批脚本未自然结束；不把宿主超时推定为产品失败、不掩盖未完整的门。原run仅一次重排结束，不追加盲同版重跑。
- **v2.37 窄质量修正**：临站灯原普通/临站真证与严格终态空mount门保留。原UIViewRepresentable已挂载但后续nil可能只是布局无效；记录仅在原真实弱UIView释放或window实际脱离时清理，仍附着视图即使透明或被裁剪也不得冒称退休。在原任务按钮25秒绝对预算中使用其真实剩余时间独立等待两原挂载实际退休，再核原任务控件、原真实终端receipt/session/deadline/foreground cover/window/原独立环境才可发布终态，不能模拟注销或延长预算；诊断逐项真实owner/receipt/仍挂part。雪卧室仅横屏windowBeside原静态室内渐变暗端由(0.075,0.065,0.066)改为低亮度暖棕(0.085,0.064,0.052)，保留室内原间接照明、外窗原几何/解码/全局dim/sill与其他模式；无追加局部检测补丁、图像函数或颜色阈值改变。旧两项问题的当前修复均尚待真实原生重新验证。
- **v2.38 到站后再看一眼窗外**：只在实际普通雨林高铁离线竖屏原native window≥390×800、无quiet/still/AX等禁用状态、真实多站最后一站自然抵达且当前owner/receipt/session有效时，原完整终点回执旁44pt明确“望窗”。用户主动进入原小票布局，真实静态“旅途抵达／末站专注 X 分钟”（非本程计划总时长或虚构真实运动）；不新建或保留periodic readout，不擦除真正回执或原任务，原场景与媒体、两独立时钟/声音、Music以及原计划/宽屏选择/filter等保持。原顶部44pt查看回执和退出随时恢复原完整终点，owner、真实session/receipt、前景/旋转、场景或实际plan变化撤销；旧callback拒绝，不自动进下一站。原v2.28已有真实多站最终恢复全12阶段先独立归档；使用其原最后阶段85秒app/105秒host绝对预算的余量验证真正native入口、原小票实际布局、noTimeline、同原真实音景/时钟/Music/history/owner和回原布局，新增6个独立阶段及1张实际规范竖图，原门失败规则不降。
- **v2.39 专注中途歇 5 分钟**：只在实际single countdown已主动暂停、无自然到站receipt、未完成、无multi-route/Pomodoro/stopwatch或活跃/待恢复/retiring独立夜旅及不稳声音的合法原内置场景，原普通全屏dock提供单个44pt“歇 5 分钟”。准确保留原paused session/real elapsed/goal/task/已记录history及独立音频/scene/default/revision的前景native cover快照，先真实原cover dismissal及唯一实际Root再次确认才到普通助眠页已有一次性5分准备；这不是自然到站，也不更改默认分钟数，不自行启动环境声或计时。准备内“返回专注”明确取消，原仍暂停；明确原Start使用既有相对截止（5分钟）和既有合法音源/原稳定双播放器，当前现有声音不重启；随后原工作区选择可返回仍暂停的专注，绝无自动续程。失去真实owner/其他editor/inactive、focus实际进度/关联/scene/原有效音频/default/cutoff revision变化拒绝旧动作。原Homeward+原arrival-rest真实合同（8+12阶段）独立归档，再用旧rest最后25秒app/55秒host剩余预算执行真实新倒计时、实际native Pause、选休/取消、重新领草稿、真实Start新300秒截止同原双AV、原workspace switch实际返回paused与原记录、旧callback拒绝；新9阶段及1真实规范竖图，不等待五分钟，不增加预算。
- **v2.40 把真正走完的旅途收藏为下次旅票**：只在当前真实完整多站自然终点回执和原session/actual post-edit有效计划都可验证且原收藏canonical storage未坏/未变、未重复、3张原多站票容量允许时，已有完整行车回执中44pt“收藏原计划”打开原地计划预览：真实最终plan的具名站、每段计划学习分钟、原计划停靠与总时段、实际显示将保存的票名；已提前停靠等实际经过秒数不被冒称下次计划，实证合法调整未来站的分钟则照当前计划。用户明确“保存原计划”后仅复用原canonical三票储存与重新读取/编码/写读回操作，原坏/更新集合拒绝，无伪造出发draft、自动出发、任务ID、历史、音景或新持久键。仅本次真实sheet中可明确撤销刚保存的exact新票、其他任何条目不可删除；同原receipt/session/collection与native window/cover/sheet owner及action generation严格守卫，关闭/失前景/更换owner撤销授权而不自动删除已保存票。原完整旅程10阶段回执先真实归档，再于旧postcapture35秒app/60秒host剩余预算真实重开、原生滚动实际可见预览和真图、明确保存/同原canonical集合的精确Undo、旧callback拒绝、重新滚回原summary及原严格Close、真实返回原完整终点；fixture仅在准确知道自己新保存项且原集合已安全还原时复原原字节，不能冒充UI Undo正证。新增7阶段及1实际规范竖图，不增自然等待或预算。
- 本轮A+B+D+E+guard+F已实际完成184截图固定宿主用例（188.557秒）＋25宿主命令用例（4.712秒）＝209本地全部通过；50 Swift源码grammar、bash -n、diff和Xcode27捕获输出模拟门通过，均不冒充实际新Swift Core、Release、DEBUG或原生。规范保留原120张iPhone＋12张iPad与原真实无声H.264到站录像、旧全部同PID/token业务证据及v2.36独立3+4+4阶段；新增3张规范iPhone原图至123+12、独立6＋9＋7真实阶段；24授权素材门、48 App Swift源＋2 Widget Swift引用＋45资源、原iPhone58/68与iPad32/40分钟有限CI硬预算全部保留。此次最终含正式元数据完整本地复核与后续真实Xcode、Core、原生、签名真机、音效及功耗仍分别要以实际结果为准。App和Widget统一2.40.0/build102，无新增外部素材、自动声、计时器、付费、权限或假造到站。

## v2.36.1（build101）真实Swift Core同名局部绑定窄修
- v2.36.0/build100 正式main a564ea873d8a01446143475f748d913ce1aef624，run53151608777、build164591836852真正进入Xcode27.1工作流，181截图固定用例87.207秒＋25宿主命令5.580秒＝206实际通过，随后Swift Core CLI在Tests/FocusSessionChecks.swift:4315:13报出 `invalid redeclaration of 'budgetSession'`：新时段分站用例的局部常量与原按任务剩余计划用例的局部变量同名且在同一作用域。实际失败，没有成功App Release/IPA，模拟器依赖job164594803835跳过，不存在v2.36的新原生截图、录像或功能验收。最近实际成功交付与原生证据仍为v2.33.2（以下原记录）。
- 本次唯一源码修复：将新时段分站用例的局部常量及组内全部14处声明/引用改为唯一 `fixedStudyBudgetRouteSession`，保留原任务计划 `budgetSession`、所有赋值、测试输入与断言，不改实际产品行为。逐核新预算/临站/散坐预约Core测试局部绑定，未见其他同作用域确定重名；未以本地静态复核冒充真实Swift编译。三项新功能的生产源码与严格原生验收完全保留。
- App/Widget统一2.36.1/build101，原181截图固定用例＋25宿主命令＝206、120张iPhone＋12张iPad、原真实无声H.264录像、旧全部同PID/token业务证据及新增独立3＋4＋4阶段、24授权素材检查、48 App Swift源＋2 Widget Swift引用＋45资源，iPhone58/68与iPad32/40分钟硬预算全部保留。此次更正仍须真实Swift Core、正式Release/DEBUG与原生验证，不增资源、计时、播放、权限或付费。

## v2.36.0（build100）临站灯 · 一节自习的分站旅票 · 窗边预约停声
- v2.33.2/build99 正式main d4fddcf0dd01382ba4346b985153fe58cf75f705，run53139101900、Release164552548019真正Xcode27.1/iPhoneOS27.1、Swift Core（含D严格两个OCR片段的全部12个实际Core合同）和181截图固定用例＋25宿主命令用例＝206通过，BUILD SUCCEEDED。官方artifact18401951377 ZIP118299206字节，SHA256 68e8bfc0b495ce52ddb3c015df4b8b011cbb430291c4870a1d2cbfb240364483，已交付的未签名IPA118299059字节SHA256 dce1cbfdea35dc74c7569e9fca4cd523ac982e62f608f3cafd43dd9bec22f6ec；实际App与Widget均2.33.2/99、DTXcode2710、SDK iphoneos27.1、min27，63项IPA文件核验。不是当前v2.36的新构建或签名设备验证。
- 双端实际DEBUG均成功；iPhone164556984807 实际119/120规范PNG，仅真实day-trace已获ready（PID20871）但xcrun原45s截图超时，2项capture/setup失败（该项及总图门），不能据宿主超时判定产品失败或整体通过。官方artifact18404551404 ZIP462096978字节SHA256 148133ef0f3f4eea55a5d04f5e22844b5ba115bf9df63a25e88cb8b8f9316518，219项、121张PNG（119规范＋2未验诊断）；实际独立ffprobe验证原无声H.264到站录像1320×2868、12.49秒、267帧，无音轨。iPad164556984808实际11/12规范原图，新增原全屏共享学习计划PID14560严格4阶段（真实共享勾选、ready、captured、complete）确实通过；另一项原utility-plan真实统一日志查询25秒超时，不能推定UI不工作，未验收整体。官方artifact18403361800 ZIP82354299字节SHA256 caa401e5fa0b2b510bfd32f01c1a25f45fe66c83ad9b5e058722653623bf2779，29项、11张PNG。上述真实下载文件SHA与官方相符；两项旧强制门完整保留，不为孤立宿主故障盲重跑同版、掩盖失败或延长预算。
- 原v2.33 A–F其他实际重点证据：iPhone独立elapsed6阶段真实原crop712×309只返回一个真实raw observation“00:02”且同原mounted labels/owner/rect/pixels匹配；严格两片段路径实际Core12合同通过，但本轮Vision未返回2片，不能称实际该分片情形已原生发生。原本地双画幅15真实阶段、seat-away/pause/gallery/等候续程、雪卧室原27与独立展开详情9完整真实通过；其他真实旧门和录屏取得，仍严格保留所有原条件。当前三个产品切片没有实际新Swift/Xcode或原生结果。
- **v2.34 临站灯**：仅实际普通前景全屏train journey、原垂直真实单段countdown rail显示、原有真实有效owner和单段正在学习（非多站、停靠、暂停、自由计时、quiet、纯净、望窗、AX或已到期）时，同原existing Timeline值最后15秒将原旅途状态轻柔替换为暖色“即将抵达”，原终点与移动rail marker同一暖色；无新增轨迹、控件、动画循环、震动、声音或时间预测，Reduce Motion同样静态。真正自然到期仍由原独立绝对deadline、原到站回执和原完成反馈负责。九个Core边界/状态断言；利用已有真实v2.25独立从实际60秒出发的完整自然一分钟，同真实session、foreground cover/window、原实际状态与两声/媒体/Music检查，DEBUG两真实可见status/marker挂载分别验证正常和临站，真实原回执及已卸载该读数状态验证terminal；旧到站任务九阶段与原规范图先验归档，新增3同PID/token阶段完整严验，失败不冒充、亦不污染已经完全通过的旧证据。原约7秒截止的旧到站录制fixture及实际录像门不动，它不用于声称真实跨15秒，不追加等待或截图。
- **v2.35 一节自习 · 按时段分站**：只在用户已经明确选择一次性固定可用20–120分钟时，既有折叠“多站与我的旅途”内提供原生44pt预览操作：20–55分两站、一次3分停靠；56–120分三站、两次各5分停靠，剩余整分钟学习均分（如原35分＝16专注＋3停靠＋16专注），学习/停靠与总时段精确显示，实际每一站须主动继续，额外等待会延后真实抵达。既有当地绝对时刻参考不适用，绝不丢失其参考或伪称准点。用户看到具体安排才明确采用或取消，可在原来单段/真实多站草稿间撤回；单份ephemeral identity、真实前景board owner、实际当前session/arrival/task及原draft、generation/请求ID、未改目标/时间/声音/全屏选择等严格守卫，后续手改、换方案、任务变化、失去owner或状态变更拒绝旧恢复。仅本地草稿，不保存或开始、没有自动绑旧任务、无额外规则/计时/播放；真实开始仍走原独立出发与确认。新Core预算/余数/真实固定边界/绝对参考/任务及session失效合同；用既有真实35分自定义/Cancel测试原20秒绝对窗口余量，实际原生ScrollView可见入口、明确逐段预览/取消/旧回调拒绝、再次真实采用及恢复原35，原两时钟/音频/历史/票卡/目标/任务保持；新4个同PID/token阶段必须完整，若新拒绝仅真实原35安全归还可继续旧验收，原有全证据归档后单独计新门，不加原图/CI预算。
- **v2.36 散坐时预约停声 · 留在窗边**：仅已主动选择普通portrait非黑散坐、实际正在播放的已授权内置音景、真实前景当前owner、原稳定当前输出/primary及可能的secondary身份、无已定时、held/safety/retiring/solo/偏置/未完成渐起/静音、不会立即进入fade或自动静听的情形，原留白中Music上方出现低光明确44pt“X分钟后停声 · 留在窗边”，标明实际当前音源，X是原共享准备分钟数；不是绝对准点或医学承诺。实际点击只授权给当前真播放请求设置原相对停声截止，原真实scene/source/mix/output/prep/revision/live cover再次匹配并核实际gain，服务层新增existingPlaybackOnly窄门保证请求消失时也不创建Play/新播放器；既有其它开始入口默认不变。成功后结束散坐并使用原闭眼动作保留原窗景和无数字显示，拒绝闭眼就留下真的普通定时夜旅与原安全Stop，不伪造黑窗/回滚；不改变主设置、独立Focus、Apple Music、媒体、原实际声音或自动启动任何音。Core11正负合同；既有原黑散坐第一次真实返回同当前播放后的原25秒绝对恢复余量中另证实际新可见操作、原真实新截止/同原双AV和正实际gain/源/场景/Music/Focus、原Restore/Stop和撤销旧操作、原cancel-only及同原散坐重新挂载；严格新4同PID/token阶段，若未实际预约且原整个真散坐恢复保持仍可单独记录失败继续旧链，已实际预约则仅真精确同截止/双声/gain/原owner安全恢复才可继续，不降低任何原黑窗/图库门。无额外分钟等待或新增原图；原旧playing散坐的真实规范图将自然包含新的明确动作（待本轮实际图证明，不手工生成）。
- 规范合同保持原120张iPhone＋12张iPad、原真实无声H.264录像、旧同PID/token全部原业务证据和新增独立3＋4＋4阶段，24授权素材检查、48 App Swift源＋2 Widget Swift引用＋45资源；原iPhone 58/68分钟、iPad 32/40分钟有限CI硬预算，不改资源/权限/网络/新持久键/第二计时或付费。本轮候选181截图固定用例（179.437秒）＋25宿主命令（4.649秒）＝206项本地初验全部实际通过；含正式元数据的最终完整本地复核进行中；新增Swift Core合同、正式Release/DEBUG和原生验收尚未实际执行，签名真机、听感和功耗仍要分别以真实结果为准。App和Widget统一2.36.0/build100。

## v2.33.2（build99）真实Swift Core词法错误窄修
- v2.33.1/build98 正式main 9d5ca3a01114cd6123f480948dbe34db79057e48，run53136009243、job164542886678真正进入Xcode27.1构建工作流，181个截图固定用例＋25个宿主命令用例＝206实际通过，随后真实Swift Core CLI编译失败。实际诊断Tests/FocusSessionChecks.swift:3987:41：`'=' must have consistent whitespace on both sides`，新增elapsed OCR合同测试的集合声明等号仅一侧有空格。没有成功App Release/IPA；两端模拟器依赖任务未执行，没有v2.33.1的新原生截图、录屏或业务成功证据。不能据此次错误称前次几何修正已通过真实Core，最近真实已交付IPA/原生仍为v2.32（见以下历史证据）。
- 本次唯一源码修复为该测试声明的Swift等号两侧一致空格：`let elapsedObserved: Set<String> = ["00:02","00:03","00:04"]`，集合内容不变，全部12个原OCR合同断言、纯Double严格几何与真实PNG/同一实际owner观测合同不变。复核本轮前序所有新增Swift源码的已改行，未发现其他同样确定的空格错误；不更换编译器/SDK、不改业务或降低验收。本地环境未提供实际swiftc/Xcode，复核不等于编译。
- App与Widget统一2.33.2/build99，原206固定宿主用例、120张iPhone＋12张iPad规范原图、真实无声到站录屏和实际原全部同PID/token业务门、24项授权素材门、48 App Swift源＋2 Widget引用＋45资源、原iPhone58/68与iPad32/40有限CI预算全保留，无新素材、权限、额外时钟或播放改变、付费runner。当前窄修仍须真实Swift Core、Release、DEBUG与原生重验，旧宿主成功或静态核验不冒充新成功。

## v2.33.1（build98）真实Core编译失败窄修
- v2.33.0/build97 正式main 0718278da849d059f61576ad1ea7255483c06816，run53133692795、job164535679597进入Xcode27.1真实构建工作流，截图固定用例181个（96.255秒）与宿主命令25个（6.226秒）＝206全部实际通过；随后的真实Swift Core CLI编译失败。App/Core/PlaybackProgress.swift:44–54报告CGRect没有isNull/isEmpty/minX/minY/width/height等成员，随后排序闭包出现连带诊断。当前可核的正常Core入口是Scripts/check-core.sh的Foundation-only Swift 5 CLI源集合；未在该源集合发现另外声明的CGRect。不猜测具体SDK内部原因，不变更原Core工具链、不引入额外平台模块或几何shadow。此轮没有成功App Release/IPA，两端模拟器依赖任务跳过，没有v2.33的新原生图、录屏或业务验收成功证据。因此最近真实成功未签名IPA及原生证据仍是v2.32：118296322字节SHA256 65b93602760a222b5b3f58f81eb24267efa58abe064fe70514139480647796f8，iPad11/12、iPhone95/120（见下列真实诊断/录像）。
- 本次只窄修D新增Core OCR合同的矩形类型：用独立纯数值ElapsedOCRPixelRect（Double x/y/width/height、正且有限的宽高、有限端点与明确包含边界）替换该Core路径中的CGRect及其便利成员；实际Vision DEBUG路径仍仅从同一真实PNG原crop与当前boundingBox转换到真实像素值，一次不重采样，不改原图、OCR策略、两片段全量原字符、横向非重叠/邻接15%及上下边12%几何、实际同一合法mm:ss与实际mounted观察集合检查，不放松原规范。12个新增Core正负例保持同样的数值/条件，仅改用纯数值类型；原倒计时双图OCR及全部旧验收不变。无生产钟面/音频/计时/媒体/场景行为改动。
- App与Widget统一2.33.1/build98（上一正式build97真实Core编译失败）。保留原206个固定宿主用例、120张iPhone＋12张iPad规范原图、真实无声到站录屏与原全部实际同PID/token验收，24项授权素材门、48 App Swift源＋2 Widget引用＋45资源，iPhone 58/68分钟、iPad 32/40分钟有限预算；无新增资源、权限、网络、第二计时、额外付费或重试。当前修复必须再经真实Swift Core编译、Release和双端DEBUG/原生验收证实；旧成功宿主、静态语法或前版证据均不能冒充这次新构建成功。

## v2.33.0（build97）真实原生质量收口 · 雪夜展开钟面与严谨取证
- v2.32.0 正式 main 84055b51b95f4d8de14d64f445990180422dcaa7，实际 Xcode27.1/iPhoneOS27.1 Release、Swift Core 和181个截图固定用例＋23个宿主命令用例＝204成功并 BUILD SUCCEEDED。已交付未签名IPA118296322字节，SHA256 65b93602760a222b5b3f58f81eb24267efa58abe064fe70514139480647796f8。此证据不是当前v2.33的新构建或真机签名。
- 原iPad真实 DEBUG BUILD SUCCEEDED，实际11/12规范PNG，唯一缺immersive：实际诊断PID17343画面真实存在三项共享学习计划且物理已勾，原强制同PID统一日志marker未取到，xcrun查询25秒超时及后续1秒查询仍无可靠marker，不能以画面取代业务证据。实际3项capture/setup失败（原marker及缺图/总门），非整体通过。iPhone初次尚未进入步骤即排队取消，唯一一次免费重试job164511016418实际 DEBUG BUILD SUCCEEDED，严格原要求95/120规范原图、3个不属于该要求清单的原名前缀PNG及2个未验诊断，共100张PNG，25张要求缺失，7项capture/setup失败；实际原无声H.264到站录屏1320×2868、12.935秒、238帧已核验。未验/非要求图不能计为通过，不再盲重跑同源。
- 实际独立成功证据：iPhone原15阶段共享计划及两向真实操作，原sanctuary基本4阶段、原breathing8阶段、原雪卧室27阶段、真实选择助眠窗景11阶段（PID30275）、原完整夜旅旧组、雪窗暖边8阶段（PID56671）、本地影片交易与静帧13阶段（PID89795）均有真正原收据。新展开详情PID30275仍拒绝而原旧组独立保住，真实原同AV、Stop340×74pt、详情scroll404×98.33pt、第2层取消控件尚未可见；原图显示实际完整钟面和截止，钟Text实测87×38pt仍不足原98×38pt门，诊断旧describe误以44×44按钮高度判断文字可见性，不等同实际文字被遮挡。原独立安全还原真实通过。另原离座前PID25400拒绝真实单段暂停与唯一当前MusicKit owner复合条件并造成后续专注群缺失；elapsed PID84005的原无改动712×309像素crop真实观察到2个Vision识别片段，同真owner/rect/pixels及实际观察00:00至00:04，不能因人眼读数就算OCR通过。双画幅这次早在实际UI前生成fixture的ffmpeg命令30秒超时、后实际诊断截图也超时，不能归咎v2.32真实前景截图重验或当前AV产品行为。
- **iPad真实原计划原图（DEBUG/宿主）**：保留原三个实际fixture任务写入共享StudyStore、实际物理ID真toggle/isDone后才发原notice；该同一点再发独立iPad UUID token的shared-checked。须当前唯一真实foreground/key native cover、真实portrait、实际三个精确ID且仅该物理ID已完成、原today计划真实panel含该ID，唯一实际panel/stage/Music矩形在已测安全区且相互分离、真实唯一MusicKit显示owner，原session/arrival/tasks/实际sleep截止revision/双声/音量/混合/场景守恒，才发ready。宿主同PID/token原图经原像素验证发ACK，App再核原状态与同owner、真实挂载几何后发complete；严格四原阶段共同归档，任一拒绝或缺失只作失败诊断，旧非token原marker门、iPhone15阶段验收与原12张iPad规范图均不变。容器定位、ready、原图、像素和ACK/complete共享之前45秒host marker预算，不延长等待，不增加截图。
- **雪夜展开真文字**：仅已实际明确展开且符合原所有条件的160pt垂直紧凑钟，外宽仍208pt、横向原18pt padding、原52.8pt字号请求不变；垂直padding 18→5pt、内间距7→4pt、真实数字Text layoutPriority提高，释放此前紧凑垂直内容空间而非扩大probe或伪造字形。折叠原钟和其他场景原布局不变，Stop/实际≥96pt详情scroll/fallback/原雪窗及单AV、两独立计时、音频和Music不变；原实际文字≥98×38、真实text可见性/时间/绝对截止及原控件全部门保留；诊断单独报告文字真实可见性/裁切而非按钮命中框。此前原诊断图非当前候选。
- **原离座测试**：只调整DEBUG相位顺序，在原单段paused、原所有实际状态守恒时先恢复原chrome，再用原35秒normal-ready预算中的≤8秒等待唯一真实当前MusicKit显示owner、稳定实际cover和原真实暂停状态，余27秒仍核原正常布局；真实单段非route、同原owner/媒体释放/暂停/恢复等后续严验原样，失败明确区分真实owner/mount数/cover/foreground/实际paused等，不改变生产离座或隐藏私人信息行为。
- **elapsed实际像素**：原真实PNG、crop和既有一个Vision观察的判据不变、不选择最佳的不同请求、不改生产钟面。仅当实际同一固定OCR请求恰好返回全部两个原始fragment时，按真实像素box的左右顺序组合，每段仅原ASCII数字/冒号、两box真实不重叠、间距≤较短文字高度15%、两上下边误差≤12%、都在实际crop，再按原字节组合为唯一合法五字符mm:ss（秒0–59），并实在同owner/session/原始mounted观测标签中；不补冒号、改字符、挑选其他观察、不允许第三个或不齐/远离/重叠/不合法片段。新增12个真实Swift Core合同正负例待本次实际CI执行；旧实际倒计时双图OCR完全不变，原elapsed失败真图仍仅unverified。
- **双画幅源fixture（宿主）**：在实际App launch前生产原来相同的两段合成无声H.264 yuv420p（180×320、320×180，4秒、24fps、96帧），各原30秒总时限内完成ffmpeg及ffprobe真实辨认视频流、尺寸、格式、两个帧率、实读96帧和真实流/容器时长；任何额外音轨、失真或超时拒绝，不改变分辨率/内容/压缩规格、禁止Python优化模式绕过前验。成功后仅复制本次生成文件至当次真实token目录并字节cmp，实际source-ready后所有原生同PID/token AV/选择/静帧/黑窗/归还/解绑收据原样；实际App前验失败不启动该fixture，不延长App原100秒、真实截图或解码时限。宿主独立8种validator正负例在PYTHONOPTIMIZE=1下通过，实际本地两段同规格静音fixture编码与验证1.609秒通过，不是原生播放器通过或新App资产。
- 本轮保持原120张iPhone＋12张iPad规范原图、同真实业务receipt、真实无声到站录像、24项授权素材检查和48 App Swift源＋2 Widget Swift引用＋45资源；没有新素材/设置/权限、播放改动、第二时钟或付费runner。既有iPhone 58/68、iPad 32/40分钟预算不动，当前本地固定宿主用例181个截图固定用例（181.225秒）＋25个宿主命令用例（4.773秒）＝206全部实际通过（含本轮元数据的最终整批复核进行中），50 Swift语法、bash/diff与Xcode27 captured-output门本地通过（非真实Xcode）。App和Widget统一2.33.0/build97，当前新Xcode、Swift Core新增合同、原生、签名真机、听感和功耗均仍需真正证据。不把本轮质量修订、旧成功收据或诊断称作新整体验收通过。

## v2.32.0（build96）原生质量收口与真实夜旅详情可读性
- v2.31.0 正式 main 1d1cf93555494f3657e05b5d2f076db7b9fa546e（tree 4c6eeac6795b74e3741858259e001fa3e9883399），run53108001164、Release job164455403075：真实 Xcode27.1/iPhoneOS27.1、Swift Core 与181个截图固定用例（103.552秒）＋20个宿主命令用例（6.515秒）=201全部通过并 BUILD SUCCEEDED。官方artifact18388553070 ZIP118297227字节 SHA256 db618df94a5ac9adf6b666a959218f0b6a2291cdeb7768a10b020d2bec9cbcf8；实际已交付未签名IPA118295860字节 SHA256 dbbc4726f7569de59675e1b33572e0462621a98bce0e2248841f0971f72ea186，真实63项CRC、App与Widget2.31.0/95、DTXcode2710、iphoneos27.1、min27、ARM64且无embedded.mobileprovision均核验。
- 双端均实际 DEBUG BUILD SUCCEEDED；iPad164457401957 全部12/12规范2064×2752 PNG与原实际计划标记、所有原生验收真正通过，0项capture/setup失败。官方artifact18389083914 ZIP90302893字节 SHA256 dc166cfadcba8dc76724dca7db00dd2a761f849d0936f2d930cf418a20ccda63，26项CRC核验。iPhone164457401990 实际跑完整个步骤至最终图像门：86/120规范图，6张未验诊断（共92张PNG，80竖/12横），缺34张，实际7项capture/setup失败，最终门未通过；官方artifact18390763612 ZIP372279382字节 SHA256 d6e240651bb12b42aa7b586b1996394654643ea4bd7516f5ab63d7d85c57e44d，183项CRC核验。真实无声H.264到站录屏1320×2868、274帧、12.378333秒已核验。不能称iPhone整体通过或把未验诊断算作规范图。
- 实际iPhone独立原生成功：v2.30雪夜宽屏留窗 PID75072 13个原始同PID/token阶段（包括新前后真实几何、原同9:16 AV、静听释放），真实横屏原图确有钟左/完整雪窗中/原控制与Music右；v2.25自然抵达真实关联任务 PID66554 全9阶段；直启闭眼原真实Stop/恢复 PID43793 全9阶段；实际elapsed读数与原OCR PID84790 全6阶段。iPad原计划必需标记亦真实通过。与整体iPhone缺图并不矛盾。
- iPhone本轮直接证据：本地双画幅PID24848已真portrait-ready（08:01:49），原xcrun截图45秒超时（08:02:38），后真诊断图可见实际彩条片且未验；Focus场景首览PID26210已真gallery-first-look-ready（08:08:09），原截图45秒超时，随后诊断20秒超时，App原85秒ACK到期时真实四个首览可见图、Close、owner、原状态均在，未获截图ACK而诚实拒绝；不因此推断图库或本地原生播放器本体失败。晚部LocalMovieSmoke PID89550原85秒marker未到，真实诊断仍是Dashboard运行计时场景、宽日志有系统RenderBox错误但无实际业务marker，不能定位交易/AV根因或当作成功。v2.31详情PID35272在原生ready前复合拒绝，真实已挂载唯一原Stop（340×74pt）、真实独立scroll（404×98.33pt）、钟/截止/音量/深层仅取消控件各一枚且该深层控件尚未可见、原雪窗和原AV均在；未得到expanded原图，因此不推断哪个复合谓词失败。其余多个缺图为上述链式依赖、中途拒绝或最终缺图，不等同34个独立产品失效；本轮是证据驱动质量合批，不重复同源盲重试。
- **截图宿主重验**：仅已实际取得本地双画幅portrait-ready或图库first-look-ready后第一次原xcrun截图命令真实失败，才允许当次原同PID/token请求一次fresh重验。App严格重新核当时原当前界面/身份/AV或图/原状态/控件及原80或85秒ACK绝对截止、剩余至少25秒；宿主8秒有界重检/至多20秒fresh截图且不得超过其原窗口余量。真实像素或状态失败不触发重验、不延长App ACK，不允许旧图重用。原阶段、同原PID/token全部实际receipt、原两钟/双AV等严门不动；新增retry-request/ready仅当发生时需归档。
- **夜旅详情可读性**：针对v2.31已实际确认的下区空间，原160pt垂直紧凑钟在源结构下原文字可用横宽仅约100pt（160−24−36），有缩放风险，非声称该风险就是此前复合拒绝的根因。本次仅明确展开的同一真实条件布局，原时钟及绝对截止文字横向采用现有208pt普通钟宽（内部约148pt），垂直160pt、原字号请求和原Status、真实截止、原Stop/详情/音量、至少96pt实测scroll、fallback原布局、原真实外窗与单AV均不变；不压缩字号或控件，不更改任何计时、音频或场景资源。所有原实际字形/剩余秒、原Stop、真正roll/scroll owner与深层可达、原状态判据原样，另拆分真实owner/label/geometry等失败字段，并在真实拒绝时有界另存尚在当前阶段的未验诊断图及精确same-PID/token诊断。当前新真实扩展组合尚未重新原生验证。
- **独立原成功证据和严格失败归属**：原sanctuary完整真实验收、原breathing八阶段及原雪卧室全27阶段七张原图先分别严验、独立同PID/token归档；只有这些旧群全部实际完成且完成证据归档，后续失败才不再污染此前已验图，未完成/拒绝原图仍标未验。新详情在原雪卧室全组真实完成并恢复普通场景后，再明确原动作重新选择原雪下区，以当前真实恢复后的唯一新AV为基线，不声称跨旧静听原decoder同一；新原5阶段＋当前baseline/明确返回/完整关闭共9阶段与唯一新增原图仍强制。若新阶段拒绝必须计失败，记录独立拒绝、仅真实原动作关闭且当前原媒体、独立Focus、实际Sleep、双音、Music、原全部状态安全恢复证明齐全才继续剩余旧流，否则原generic failure终止且未完组不验。独立sill仅允许原整个合格aggregate，或同PID/token完整旧27阶段、原sanctuary全有效原档（含实际重试如有）、7真实旧图及原night-timeline adjustment/原图先决；sill自身原实际ROI/状态/原图全严门不变。未完成、错token、矛盾/额外阶段及缺原图拒绝。晚部本地影片仅同真实PID/token actual阶段诊断文件，宿主原marker失败后有界读取，绝不代替原marker、跳过交易或猜测生产故障。
- 仍严格120张iPhone＋12张iPad原图、原真实无声到站录屏与同PID/token原全部业务合同，原24项合法资源检查、48 App Swift源＋2 Widget Swift引用、45资源、iPhone 58/68分钟及iPad 32/40分钟等有限CI预算不变；没有新素材、权限、网络、持久状态、第二计时、媒体/音源改变或付费runner。实际本地181个截图固定用例（191.269秒）＋23个宿主命令用例（3.955秒）=204全部通过，50 Swift语法、bash/diff及Xcode27 captured-output门通过（非实际Xcode）。App与Widget统一2.32.0/build96，当前正式新Release/DEBUG、原生图、签名设备安装、听感或功耗仍待实际证据。仅因v2.31实质质量缺口收口此批，不以继续加功能掩盖未通过门。

## v2.31.0（build95）雪夜留窗、夜旅详情与真实验收修订
- v2.28.1 正式 main 453522a8890219cab7cd48d8375c247ad148672b，run53095377118，Release job164416066323 实际 Xcode27.1/iPhoneOS27.1、Swift Core 与179个截图固定用例（95.183秒）＋16个宿主命令用例（4.135秒）=195全部通过并 BUILD SUCCEEDED。官方artifact18384495658 ZIP118261477字节 SHA256 6cc9140c1d7a9db7995f6face49dcc0b47e65fc997965081d7f66ca53a35776a；实际已交付未签名IPA118261774字节 SHA256 85ea91aa887a4becc7f143b56925f94a2e605d18bf3d07be5bb7d687cedbd2c6，真实63项CRC、App与Widget2.28.1/94、DTXcode2710、iphoneos27.1、min27、ARM64且无embedded.mobileprovision均核验。新版不是重打旧IPA或同错误盲重试。
- 两端真正 DEBUG BUILD SUCCEEDED。iPhone164417984837 原生执行至58分钟步骤硬边界，官方artifact18387080640 ZIP441954889字节 SHA256 7dc3e6025cab2b68293140abb969e3a505bb29622fbbc780d83188269e19625e，209项CRC、116张原PNG尺寸核验：110张规范未标拒绝原图/119张要求，加6张未验诊断，9张规范图缺失；末端尚未执行完整总验证器，部分本地影片门未到达，不能据此断言产品失败或整体通过。真实静音H.264到站录像1320×2868、100帧、12.69秒已核验。iPad164417984873 official artifact18384792891 ZIP90301103字节 SHA256 54248ed26e92e94cbc1440f4111f4ec3f545a3c30a47d349cc5390c9b5c3ac20，26项CRC、12/12张2064×2752规范PNG均核验且末端图像验证通过，但一个必需原计划统一日志标记验证失败，整个原生作业非成功。
- 实际iPhone独立成功证据：v2.24雪夜原9:16侧窗 PID88592 原同token十一阶段、真横竖原图及静听释放；v2.26定时熄灯预约 PID43219 真原预约/Stop通过；v2.28静候续程 PID29082 真两次自然边界、两次显式继续及真实停靠历史、两张原图/12阶段通过；PID97244本段已专注真实OCR与原独立时钟/双音和恢复完整通过。原雪卧室横竖/半掩/真释放亦有PID43219真实旧组完整收据。原新助眠图库实际图和选择已显示窗雨而旧异步AppStorage仍读snow，最终业务验收拒绝；直启闭眼原恢复后复合Stop门因覆盖主页同时登记两个真实控件而拒绝；自然到站关联任务fixture错误期待countdown增加Pomodoro完成轮数，真实记录/回执仍须重验。任何未通过或未触达的组不称已通过。
- **v2.29 针对真实证据的窄质量修订**：只调整DEBUG或宿主验收：真实countdown轮数保持原值，精确新增记录start/cutoff/taskID及原回执、环境和旧回调严锁；只登记当时真正全屏原Stop、保唯一44pt可达与原动作；真实当前scene.v1与已选择窗雨的同真实bundle标准/HD当前window AV原始尺寸、解码首帧、原雪播放器释放和同双钟/无声idle共同验证，不能用旧scene副本误认，也不放松原图库无变化/旧回调拒绝。iPad原计划须先用同当前真实PID、同marker、限定45秒及该类别5分钟lookback，再允许原截图；成功路径只有所有真实Token receipts已经严验后将可选旧日志诊断限制8秒，失败原日志保持20秒、58分钟步骤/68分钟作业硬边界不变。新增真实shell调用缺失/错PID与源码negative；这些修订待正式真实重验，不做生产计时或音频修理、没有盲重跑或付费runner。
- **v2.30 雪夜车厢 · 留窗给雪**：仅用户原明确选择已有9:16雪夜侧窗、真实普通前景全屏横屏运行单段专注、普通字体、原计划与音景详情未开且实际安全几何两侧均足够≥280pt及垂直安全区≥350pt时，将原header/真实时钟/原dock/Music对齐雪窗两侧；原居中9:16开口、既有合法来源摄影加自制动效、单播放器AVLayer/Player和完整原画不移动、不裁切、不复制。任何较窄、AX、其他场景、停靠/到站/暂停、计划/详情、静听或不可用真实owner保持原布局，不新增状态或设置。旧原11阶段、两真截图与quiet释放全部保留；原同一横屏截图前后新增两真实same-PID/token几何收据，实际整组header原5控件各≥44pt容差内、互不叠，真实原Pause必须首次已经完全可见不靠滚动，原实际读数真实秒数/请求及实际矩形、原目标/Music/readout/dock各在安全两侧、不压原窗口，原两独立计时/双AV/任务/历史不变。设备真实safeInsets与布局待新原生证实，失败则严格拒绝，不伪称大横屏适配。
- **v2.31 夜旅调节不挡雪**：只在原主人真实普通已开始且仍有效的定时雪卧室 portrait windowAbove、正常字体、声音正常播放无待恢复/异常/quiet/black/still等状态，用户真实点击原“夜旅与音景”时，实际下方可用区域足够先提议160pt原SleepClockFace（原status和真实绝对停声同时保留，原折叠208pt布局不改）；原Stop和原详情/音量行完全不缩、只原细节面板独立实际ScrollView至少96pt。ViewThatFits真实测第一候选，有任何空间不足或实际条件不符就保旧全区域通常布局，绝不压缩窗/复制Stop或假装适配。新增严格原图先验后的同PID真实展开/捕获/接受/深项真实滚动/折叠5阶段；原Stop在展开前/期间/后真实唯一完整44pt，原定时/截止文字及真实秒数与原单周期读数、原雪窗口及AV身份、父窗口、双声、独立Focus/Music、原配置守恒。仅真实滚动至现有“仅取消定时”控件可见，绝不调用它，真实改变scroll offset、Stop不在该scroll且仍完全可见；外窗/上下控制分离、96pt真实视口，原选项与动作原样。新增唯一真实原图及原墙面/非空外景/下方不同界面独立验收、完整旧图/原半掩及原始释放门；不另起计时或新增场景/设置/资源。实际旧原图的下方约410pt只是边界估计，真实新SwiftUI候选尚未Xcode/原生，不能推定一定适配。
- 原119+12规范原图及旧真实同PID业务/录像全保留，新增1张独立夜旅详情规范图，当前合同120张iPhone＋12张iPad；保原24项授权素材核验、48 App Swift源、2 Widget Swift引用及45资源、CI有限58/68和32/40硬预算，无新媒体、权利变化、权限、第二定时/播放器或付费。实际本地181个截图固定用例（207.833秒）＋20个宿主命令用例（4.848秒）=201全部通过；末次仅DEBUG严验收窄guard精确合入且50 Swift语法、bash/diff-check与Xcode27 captured-output门通过（非真实Xcode），最终整批宿主将在含版本的快照复跑。 App与Widget统一2.31.0/build95，尚未真正新Xcode/DEBUG、原生图、设备签名安装、听感或功耗验证；后续实际结果如实核验、不以宿主captured-output门、源码或旧Release冒充。

## v2.28.1（build94）真实双端 Debug 编译修复
- v2.28.0 正式 main 3d8f614011b4caabfb5b7fc54369a38dbaddfa3f（tree 0597fc58cc0635990e3693193f26edec7965368f），run53092730662，Release job164407771849 真正 Xcode27.1/iPhoneOS27.1、Swift Core 与179个截图固定用例（92.426秒）＋16个宿主命令用例（4.283秒）=195全部通过并 BUILD SUCCEEDED。官方artifact18381979235 ZIP118261538字节 SHA256 0b53d9701ad94c6640e8c076f5ac69fe295c25d53c3d7d6e03cb2c7f943d2e00，实际未签名IPA118261774字节 SHA256 5f575bb1e9fefd07ba41d3e9834c1bb706aa6b78c3f1904973b699d9a2951873，真实63项CRC、App与Widget2.28.0/93、DTXcode2710、iphoneos27.1、min27、ARM64且无embedded.mobileprovision核验。
- iPhone164409923619及iPad164409923680首次真正进入Xcode27.1 DEBUG编译，但两端同样确定失败：App/UI/FocusJourneyHero.swift:1307:31，编译器报告 `value of tuple type '()' has no member 'allowsHitTesting'`。分别实际 BUILD FAILED，未到原生smoke/截图/录屏阶段；iPhone官方诊断artifact18383526282 ZIP295172字节 SHA256 9d49c05368e063731d830ad68203907c11ca4a6bbd9469e728951360fcc1c9e7，iPad官方诊断artifact18382338817 ZIP301840字节 SHA256 2cfbd6f26b805cf519ac57b3dab2b52bc4b96d87ccea0f90356fc7d25b74dc98；无这一版新原生图或新功能通过的证据。这是v2.25此前排队取消未真正编译DEBUG的新增到站任务验收代码的范围错误，不是Xcode版本错误、生产任务动作失败或计时逻辑失败。不重复同一确定错误源。最近实际原生仍以v2.22的iPhone109/111、iPad11/12验证及真实197帧、10.26秒静音到站录屏为基线。
- v2.28.1 仅在原DEBUG simulator验收中，把误附于返回Void的observe调用上的 `allowsHitTesting(false)` 与 `accessibilityHidden(true)` 移到原真正的 `NativeScrollableControlProbe` View。原挂载、原生44pt可达、真实当前owner、会话/任务/回执、原回调/业务与其它门完全不变，生产代码不改。逐审原新增相关DEBUG区域其它同类修饰位置未见同一确定问题。本次是对真实编译器错误的窄修，必须重新真实构建/验收才能证实。
- 规范合同119张iPhone/12张iPad原图、195固定用例（179＋16）、原同PID/token真实业务收据与旧真实无声到站录屏、原24项授权素材核验/48 App Swift源/2 Widget Swift引用/45资源及已有CI有限预算全部保留，未新增素材、权限或付费runner。App及Widget统一2.28.1/build94，因为v2.28.0/build93有真实成功IPA。修订发布前没有这一版的新Xcode或新原生结果，不以旧Release/Core、语法或宿主captured-output门宣称最新DEBUG、设备签名安装、听感或功耗验证。

## v2.28.0（build93）黑窗预约停声、助眠原画选窗与静候续程
- v2.25.0 正式 main c20d56db29fabbb952fee398cf026caaa647c1e9（tree ab81a29b34c94ba5dc39d7372aeb14b7f8720d16），run53082344250 首次作业排队取消，唯一一次失败阶段免费重试 Release job164384780803 真正使用 Xcode27.1/iPhoneOS27.1，Swift Core 与176个截图验证器固定用例（100.901秒）＋16个宿主命令用例（5.164秒）=192全部通过；已交付118197530字节未签名IPA，SHA256 3a76c8a4af1a4c32220b6ed9e539b216f4fdfff8d68f9df28981133aec23533d。官方artifact18379448873 ZIP118198448字节，SHA256 6b2dadaeddf30ef89f8dac8c50ce0d48abaaaeff89fa5755cafc7faa3eed4ef4；真实63项CRC、App与Widget2.25.0/92、ARM64 unsigned核验。iPad164387068273与iPhone164387068289都在队列取消、steps=null，未执行Debug编译/原生smoke，没有这一版的新原生图或新功能通过证据，不再第三次重跑。最近实际原生仍为v2.22.0双端真正DEBUG BUILD SUCCEEDED，iPhone109/111规范PNG＋3未验诊断、3项capture/setup失败（两个真实复合门与末缺图门），iPad11/12且仅宿主sleep-home采集超时；原真实无声H.264到站录像197帧、10.26秒。原四组v2.20实证质量修订及v2.21原画图库PID22718十阶段真收据通过，v2.23 OCR/直启闭眼后续修订、v2.24雪夜侧窗与v2.25自然到站关联任务仍待真正原生重验，不能将实际Release/Core成功当作这些组合通过。
- **定时熄灯 · 预约停声时刻（v2.26）**：真实主动普通定时熄灯、原实际预约截止仍有效、实际环境声音请求确在播放、同原前景全屏owner有效且真实Stop仍具有该schedule时，在原有恢复区增加低光固定当地预约日期/时间，不显示逐秒倒计时，不声称已经实际停声、测得停声或睡眠指标。原闭眼、无定时、到期、自然完成风幕、待恢复/安全异常、失去owner均无这项预约文字；原异常通知、实际44pt恢复/Stop/退出、Music与纯黑场景释放保持优先，不重新挂背景、媒体、周期读数，原定时截止不变。不新增clock、Timeline、设置、资产或播放写入。旧普通与闭眼熄灯全部真实收据及原图先归档，使用同一个仍运行的实际30分钟夜旅重复熄灯，实际挂载精确预约日期/时刻和schedule revision、同实际原owner与双AV、原独立Focus/Music/媒体卸载、恢复控件和规范黑窗原图；原随后Stop由实际原已挂载控制调用，验证拒旧及原文字撤销；既有独立自然熄灯截止 fixture 再严证实际预约文字挂载与自然风幕优先、文字完全卸载，不另启动新的计时。
- **助眠窗景先看再选（v2.27）**：仅当前普通全屏真实idle、无实际定时/环境音请求或待恢复/安全异常/现役或退休播放器、无旧自然完成回执且不是quiet、still、闭眼等特殊模式时，原生助眠场景菜单的六项纯文字选择收为一个明确的图像入口，其余原动作与实际活跃/不安全状态下的原菜单不变。复用六张既有有署名内置摄影缩略图缓存及单张有界1536px真实原画幅查看流程；注明内置静态摄影衍生图，非实时视频或未裁摄像原拍，原竖/横素材独立且按真实源比例fit，不出现车厢、B站、导入或无关媒体控制。查看、返回、关闭不切换或启动声音/计时；独立明确「使用此窗景」仅在实际原窗口/cover及其真实当前Sheet挂载身份、一次性entry lease、原scene、真实focus/timer/playback/source/layer/音量/混合与准备时长完全匹配时走原selectSleepScene及原声音跟随配置语义，退出或状态变更立即撤销；不另加持久设置或网络权限。旧实际Focus图库与原助眠/散坐/熄灯/Stop全部原收据保持，新增独立同PID真实普通已停声的原雪景，真实挂载生产菜单owner调用同一明确入口、六摄影卡与真实未选窗景静图等比fit/viewport边界、原两张规范PNG，实际返回/关闭、旧Use/entry拒绝、重新明确选择现有窗雨但真实音/独立Focus/Music/正在准备的时长守恒。原生验收不声称系统触摸注入或物理听感。
- **停靠后，仍在窗边（v2.28）**：仅同真实正常、足够空间的竖屏雨林列车已有明确clock-glance、当前有效具名多站行程中的原真实自然非末站完成，由该原运行会话、绝对截止、自然receipt和完整既有计时模型复算的实际当前session共同证明；真实等待时保留原车窗与小票组成，用「本站完成／停靠结束 · 待续程」及原具名下一段、实际计划分钟与尚未开始字样替代原钟，真正卸载原周期读数与计划dock。在原44pt安全动作位置，仅当前完整原session/receipt/owner及原FocusPrimaryControlIntent匹配时允许用户明确开始停靠或驶向下一学习站；不是自动继续、跳站、启动第二计时或伪造历史。明确开始后原紧凑真实钟恢复，末站自然到达、其他场景/quiet/still、秒表、纯目的地、暂离、AX或尺寸不足、失去当前owner等保持原正常行为。原雨林场景、几何、媒体播放器、双声、独立睡眠、Music、真实任务归属及历史不被展示改写。旧真实多站与原望窗/原图库验收先独立归档，追加同PID实际新1分钟首站、1分钟定时停靠、1分钟末站（同一个FocusSession顺序真实计时，不造时间），两张原生静态等待规范PNG及实际挂载ticket、原native next动作、真实无周期读数、相同窗景/双声/独立夜旅/Music与实际任务记录，实际首站与末站学习记录、停靠不计学习、原自然最终回执与普通界面复原、旧动作拒绝，不能代替原旧门。
- 本批v2.26候选实际本地177个截图验证器用例（216.037秒）＋16个宿主命令用例（3.698秒）=193通过；v2.27累计实际178个截图用例（232.562秒）＋16个宿主命令用例（3.557秒）=194通过，50 Swift语法、Shell/diff及Xcode27 captured-output门通过（不是真正Xcode编译）。v2.28本批最终固定验收库存179个截图验证器用例＋16个宿主命令用例=195；规范合同119张iPhone/12张iPad原图、原全部同PID/token真实业务收据、原真实无声到站录屏和原24项授权素材核验/48 App Swift源/2 Widget Swift引用/45资源严格保留，不调整整体CI预算，不使用付费runner。App及Widget统一2.28.0/build93。最终195库存不等于实际当前通过，以最终本地与真正Xcode CI记录为准；新三项没有真正本批Xcode27.1 Release/Core、DEBUG或原生验收结果，不宣称新UI、设备签名安装、实际听感或功耗已验证。原横屏沿海望窗侧区及真实控件安全空间不足，保留原横屏普通画幅；最终暗度滑块临时预览缺真正原生editing event证据，保留原Slider，均明确延期未写入本批。不做额外装饰或虚构验证。

## v2.25.0（build92）雪夜列车窗、到站完成关联任务与真实验收质量收口
- v2.22.0 正式 main ca95dcce53107cf4668ee66c42b7197c5af627ce（tree fa294169577bd1a8e315f24aa9ca86125a66ad34），run53069321046，实际唯一重试 Release job164343782697 使用 Xcode27.1/iPhoneOS27.1，Swift Core 与173+16=189固定检查通过；已交付118162901字节未签名IPA，SHA256 c182880e7baf2e10f7690951f2b9f3766adcf707252509e393cda7426084943b；官方artifact18374284648 ZIP118164302字节，SHA256 f0ccf663d6bd2814ac5f26afb0cdc9dc474a1ab7eec311b9153b77e738176150。双端真实 DEBUG BUILD SUCCEEDED，iPad实际11/12规范原图，仅宿主xcrun采集sleep-home超时，artifact18375511925 ZIP82152003字节，SHA256 775a5ccf756f2055f34863bcaa1f1854164bdefadaa611fcfc6ba6703362af0a；iPhone实际job164346324211 109/111规范原图，3项capture/setup failures（两个实际复合门拒绝及末缺图总门）；官方artifact18377621132 ZIP436818327字节，SHA256 562c9382049d3f242eec56b716e56769667fe507d17242b04b06f835ce66a115，201项CRC、112张实际PNG（109规范、3未验诊断）真实核验，原真实静音H.264到站录像1320×2868、197帧、10.26秒。原v2.20的日轨、散坐熄灯、沿海望窗及停驻车厢四组均真正通过；原画先看PID22718十阶段真实原生收据通过。开始并暂时闭眼PID43967真正开始、闭眼、采集成功，后续真实诊断图已恢复普通助眠界面（仍有29:30倒计时、03:15:02截止及可见停止按钮），但恢复/显式Stop/旧动作拒绝复合门仍失败；原已专注真实观察00:00至00:05及真实同owner原PNG像素裁区一致，人眼可辨00:03，Vision观察数0，未通过真实识别门。未把诊断原图当规范验收，不宣称两个生产功能错误已证实，不再重跑同一旧run。
- **实证原生质量收口（v2.23）**：仅修DEBUG验收。恢复正常助眠后原实际Stop改用已有可滚动原生控件探针，在同实际窗口真正滚动可达、原生控件实际显示及原准确owner/会话/双声/绝对截止守恒后才执行；保持实际停止、原Restore/Stop/Start旧意图拒绝、原已采集真图及失败分项诊断。已专注沿原精确PNG原像素裁区改为Vision单一固定fast字符识别方法，禁用语言修正，不缩放、不作多路择优、不补字，仍要求恰一真实观察及与实际同会话标签完全相符；原倒计时accurate路径不变。两项仍待真正Xcode与原生复验。
- **雪夜列车窗（v2.24）**：在原全屏专注雪景明确操作原选窗入口时，提供适合既有1080×1920竖画幅雪夜动态素材的9:16窄高侧窗，横竖设备均保持实际窗洞源画幅与resizeAspect/真实等比fit，无放大裁切或假横拍素材；原雪夜素材为既有有署名摄影加作者生成的动态雪景，非真实拍摄降雪视频。温暖车厢与真实原雪窗冷暗场景同框，窗景、真实绝对时间、目标及原安全操作保持清晰。不更改雨林、沿海、原助眠雪景、旧素材、权限或持久设置，不新建第二解码器或计时器。明确关闭、换景/quiet/真实owner失效后撤销临时框景，原普通雪景行为保持。独立新增真原生须先归档旧标准雪景，再同PID/token严验同一实际源、原native view/layer/player/队列、真实1080×1920源尺寸、9:16窗洞与视频fit边界、实际横竖两张原PNG及原真实钟、任务、历史、双声、Music与独立睡眠守恒；真实撤框、quiet释放、恢复原景新唯一AV及实际方向复原，规范图和ROI绝不以示意图代替。
- **抵达后，把这件事真正划掉（v2.25）**：仅真实单段Countdown自然抵达、同真正会话与原到站回执、同一已关联且尚未完成的实际任务，终端提供低优先级原生44pt完成关联任务动作；明确用户操作前不自动勾选，不重复暴露私密任务内容，不在quiet、暂离或其他非正常真实owner状态执行。动作需要同实际cover/窗口及真实当前挂载身份，当前原任务ID、标题、完整任务快照、会话与原回执均严格相符；删除、改名、任务已完成、旧owner/请求或其他会话拒绝。复用原任务完成/合法解除关联及历史语义，原到站回执、实际绝对截止、匿名纪念票投影、原学习历史记录、两声、独立睡眠、Music和窗景守恒；已有计划可按原方式撤销勾选。新增独立native须先归档原到站录屏、匿名票、真实任务边界及原续程/计时证据，再真正自然完成独立一分钟学习，证实精确任务真实归属及原记录，实际挂载动作与陈旧任务快照拒绝、原现场规范PNG、真实显式完成/合法unlink、旧动作拒绝及原匿名票真正重新打开关闭仍一致；不增加新时钟、媒体、设置、持久键或自动行为。
- 本合批固定验收库存176个截图验证器用例＋16个宿主命令用例=192；规范合同114张iPhone/12张iPad原图、原真实同PID/token业务证据、原真实无声到站录屏保持严门，原24项授权素材核验/48 App Swift源/2 Widget Swift引用/45资源不增减；原CI有限预算不调整、不使用付费runner。App与Widget统一2.25.0/build92。上述库存并非本批已通过的实际执行结果，以最终本地日志和实际Xcode CI为准；发布前没有本批新的真实Xcode27.1 Release/Core、DEBUG或原生结果，不把宿主captured-output门/语法检查当作真实Xcode或设备签名、物理听感、功耗证据。临站灯仍待实际越过最后一分钟的独立原生实证，不为凑数集成，不新增无关功能。

## v2.22.0（build91）原画先看、开始并暂时闭眼与实际原生质量收口
- v2.19.1 正式 main 0aace84fa5f25abcf5f7a2fc2d13055da6057591（tree72364238728d08e562728f210877b237a6fe3ce2），run53056408889，实际 Xcode27.1/iPhoneOS27.1 Release job164290653537、Swift Core 与170+16=186固定检查成功，已交付118106276字节未签名IPA，SHA256 0a11e4210258bb212f8f689b376a5e672c4687573ece93c46f4a1e320fbdba1e。官方artifact18367846379 ZIP118110417字节 SHA256 f74337a10095e0be97dd73773f07fe959f186ac0dcb1237fbc0df7fea99ab7f6；真实CRC63及App/Widget2.19.1/90、ARM64、无签名配置核验。原两项实际DEBUG访问问题修复后，两端首次真实Xcode27.1 DEBUG BUILD SUCCEEDED。
- iPhone实际job164293121489完成但未全过：101/108规范原图，6项capture/setup failures（5组实际拒绝及末缺7图门）；artifact18369783545 ZIP409547533字节 SHA256 7cbee57718a3c4dd42593b782c8c7887c2b2bd0b9f2436f83e170889f4ff02cd，196项CRC及105原PNG（101规范、4未验诊断）实际核验；原真实无声H.264到站录像1320×2868、191帧、12.24秒。实际已通过原场景首屏PID23172五阶段同PID真实摄影卡/关闭/原状态守恒；新增雪窗窗台渐落PID57446八阶段及真实双原图、额外局部亮度比0.624、周围全局0.744，原几何/AV/双声与独立时间守恒。既有实际闭眼PID31487及原准备PID30626、安静停声回执PID43547也真实通过其独立门；不将这些分组正证据误作全部原生通过。iPad首次job164293121479真实Debug成功，但实际宿主xcrun 45/60秒重复超时及32分钟预算截止；artifact18369876192 ZIP32934012字节 SHA256 7c6327c0075980ab3f8f8c208daadef25fc0e829a2d6b02a8463559f2c2fbc39，10项CRC及4张2064×2752原图真实验证（2规范、2未验诊断）；一次有界免费重试iPad job164321964785排队取消，steps=null，未执行，没有新iPad结果；不再无限重试。
- **实证质量候选（v2.20）**：仅修DEBUG验收，不把生产功能问题当已证实：行车日轨PID18885真实跨本地午夜，原诊断显示当日已存0秒/当前未存3秒；在原总时限内真实等新日再开始旧严格saved/live夹具，不改实际日裁剪。散坐熄灯PID31487已实际挂黑窗/真实44pt黑控但保留的旧View phase计算为false；改读实际当前native挂载与相同最新intent，并保原真实媒体释放、两个时钟/双声/Stop与恢复。停驻车厢PID57999初始owner复合拒绝；沿海望窗PID75825实际UIKit前景却旧环境phase inactive，原画原AV身份仍相同；两组DEBUG改读真实当前UIWindow/cover前景与原Core许可，实际生产动作、原44pt可达、真实几何/AV/历史/状态等全部严格保留，细化诊断。已专注PID86020真实原图可见完整00:02，但Vision区域识别none-or-multiple；改使用同实际原Text归一化bounds原PNG像素裁区，仍仅一次实际识别、恰一候选、精确实际观察标签，不缩放、修字、降门或动生产时钟，原倒计时双图不改。五组均待下一真实原生验收，不能宣称生产失败已修复或新候选已经通过。
- **原画先看，再选窗（v2.21）**：复用原6张实际摄影卡，每张显式44pt展开入口与真实选择按钮分开；原画幅页只展示既有授权的内置摄影衍生静图，明确非实时视频及非未裁原拍摄文件，独立竖/横素材真实EXIF方向和等比fit、完整余边，无新视频、权限、持久设置或计时。仅明确查看时加载单张有界1536px位图，返回释放，既有选景/声音跟随、仅换窗景、不定时/两个时钟/Music不变；静听不增加摄影查看树。旧gallery实际5阶段先归档，独立新同PID/token以真实未选window双画幅静图、原生实际photo/viewport四边等比和相同owner、实际原雨车厢/双AV/两钟及任务状态证明两张现场原PNG、旧back拒绝、真实返回及原已选rain实际选择noop和原gallery关闭；不以旧图、假图或新的选择逻辑取代原证据。
- **开始并暂时闭眼（v2.22）**：仅真实普通全屏空闲、全部实际环境声音播放器及退休播放器/请求为空，无待恢复/安全停止、旧回执已明确关闭或无旧回执，现有时长菜单增加明确的本次真实时长开始并隐藏倒计时动作；当前实际UIKit原cover及其真实子view、当地前景、共享真实时长、revision、scene、当前Start意图全部一致才许可同步调用原Start，紧接原闭眼动作，不另起计时、不改持久默认/音源/音量/夜窗计划、不自动播放或制造回执。若原闭眼动作不许可，明确开始的真夜旅保原普通界面与安全Stop，不暗中回滚或强制闭眼；原主Start、恢复、立即Stop、独立专注/Music及自然截止优先规则不改。原风幕三张真实原图、业务事件及停声回执先归档，独立新增同PID真实已挂载菜单同一明确命令、实际旧30分钟面对当前45分钟拒绝、恢复30分钟后一次真实绝对截止、原静态摄影和真实两实际AV、原focus/Music、实际clock/periodic/dock卸载、真实Restore/Stop与旧动作拒绝，同一现场原PNG及恢复原偏好。没有真正的医学/睡眠效果声称。
- 本合批固定验收库存173个截图验证器用例＋16个宿主命令用例=189；规范合同111张iPhone/12张iPad原图、原真实同PID/token业务证据、原真实无声到站录屏保持严门，原24项授权素材核验/48 App Swift源/2 Widget Swift引用/45资源不增减，原CI有限预算不调整、不使用付费runner。App及Widget统一2.22.0/build91。尚无v2.22的真实Xcode27.1 Release/Core、DEBUG或双端新原生结果；新版固定检查的实际执行结果以最终本地日志为准，不将语法/宿主captured-output门当作真实Xcode编译，不宣称新UI原生、签名设备、物理听感或功耗已验证。重复的夜旅装饰渐暗不接入（原全局＋新窗台局部渐暗已有实际证据），临站灯仍待真实最后一分钟边界验收，不为凑数新增资源或设置。

## v2.19.1（build90）真实双端 Debug 编译访问修复
- v2.19.0 正式 main 2aefd6420ceebd087647d68a034d621cd54d4bf1，run53052452659 真实 Xcode27.1/iPhoneOS27.1 Release job164277850287、Swift Core及170个截图固定检查（88.396秒）＋16个宿主命令固定检查（4.780秒）=186全部成功，已交付118106277字节未签名IPA，SHA256 73e6a1ab52b4d74168eab6a294dcdb7d2c3d25822bdc8c0f4b5c174f2fb727ed，官方artifact18364934031 ZIP118110461字节 SHA256 54b03f3949a314732531d99d684b014f3551a6fdf1bca6c644f8095b2f88e6df；实际ZIP CRC63项及App/Widget2.19.0/89、DTXcode2710、SDK27.1、min27、ARM64、未签名均核验。iPhone164280334556与iPad164280334698均实际进入Debug编译后失败，编译器同样报告 ImmersiveView.swift:1167:15 的 `focusIntention` setter inaccessible 与 :1298:70 的 `photoReady` inaccessible private；两端仅诊断日志artifact，没有真正开始原生smoke、没有这一版原生新图/录像或实际新功能通过的证据，不重跑同一已知失败代码。
- v2.19.1（build90）仅修这两个已证实的DEBUG访问范围错误。独立真实停驻车厢验收通过现有25分钟 `FocusSingleDeparture`、实际 `FocusDepartureTaskSelection` 与 `StudyStore.depart` 原真守门创建目标和任务归属，直接确认实际目标、任务ID，不开放任何生产字段setter；原DEBUG CabinToneSmoke保留原内部 `photoReady` private，只提供极窄同既有实际Cabin、材料、aperture、原无暂停光及原真实portrait摄影就绪的包装查询，不使用假媒体或弱判定。生产计时、实际音乐/自然声源、视觉内容和行为不变。规范合同108张iPhone/12张iPad原图、186固定宿主检查、全部原真实同PID/两端钟/音/AV、旧真实到站静音录屏、原24项素材核验/48 App Swift源/2 Widget Swift引用/45资源与原有限预算保留。App及Widget统一build90，因为v2.19.0/build89确有成功交付IPA。当前修订发布前尚无真正新的Xcode27.1 Release/Debug或原生验收结果，后续须实际完整构建及原生执行，不把本地检查或上版Release当该次Debug或签名设备验证，不额外买运行资源。

## v2.19.0（build89）雪窗窗台渐落、停驻的车厢与真实质量收口
- v2.16.0 正式 main 68798c8304bdacc0b4097fb5123b2849a98309d6，run53040610592 真实 Xcode27.1/iPhoneOS27.1 Release job164238850365、Swift Core及166+16=182固定检查成功；已交付118093987字节未签名IPA，SHA256 b7146e720711cf27b9084bcdf10ead34181d01e1f9915ecb8e63ee632196e280，官方artifact18360584784 ZIP118095807字节 SHA256 fcf0de7259401014229237526635cff89d6880d3ffdf90711b182133d8f0042b。iPad实际job164241274448成功，12/12规范原PNG、0 capture/setup failures，artifact18361442949 ZIP90299488字节 SHA256 8dfd4c062a504f49615bfe3525d2e134e11f0efa0c4e2863d97157d34daf1703，真实CRC/PIL核验。iPhone实际job164241274366 Debug编译成功并完成，4项capture/setup失败（含末缺图门）、100/103规范原PNG+2未验诊断；官方artifact18364170776 ZIP404754789字节 SHA256 3e9ea8ea599a75a44b222dfb3956e16b8e71560d69ac4d6289f9798656f87654，189项CRC及102张PNG真实验证；原真实静音H.264到站录像12.908333秒、299帧。实际新安静停声回执PID49735 token2853cea9-e434-4da4-905a-d5590bbbf142 九同PID收据与规范原图全过；原已专注PID87966七收据（实际原字节OCR、恢复与完整原钟/双声）通过；PID35828雪窗呼吸、正常雪卧室实际动态/横竖/静景/半帘、原散坐不定时及普通无定时完整通过，新增独立散坐熄灯拒绝；原HD及标准window/snow/fireplace、原沿海横竖11收据、原夜旅有效渐暗正负/真实截止和既有风幕都真正验收。余3项真实组合拒绝：场景首屏PID25897已实际显示4张摄影卡和正确选源、真实时钟/声音相同，真实诊断也看见旧“完成”按钮，但原ToolbarItem内原生关按钮probe为0；独立散坐熄灯PID35828入口及实际双声原预置通过，首次黑窗完整组合失败、无诊断原图；沿海望窗PID78204原海岸正常框和两方向均已归档，新增恢复框景/新eligible组合超时，真实诊断仍为正常沿海框景与大钟、非紧凑。不能断言实际 AV 更换、实际UI功能错误或全套原生通过；不重复重跑该旧run。
- **真实质量收口（v2.17）**：针对实际场景首屏原生关按钮无挂载，保原“完成”语义、四摄影卡排序和原所有控制，改为真实固定顶部44pt原生glass按钮，不以旧系统ToolbarItem可见截图代替实际可达与同owner关闭。未有足够证据的散坐熄灯/沿海望窗不臆改生产媒体或时间；分拆原所有强判定，增加实际窗口、控件挂载/可见、真实绝对钟、音源实际AV、原生layer与真实viewport/aperture、实际原光源identity、恢复/当前eligible的逐项诊断。黑窗失败另存真实未验图，保旧时限及全部严门。
- **雪窗窗台渐落（v2.18）**：原选择雪卧室且真实自动渐暗有效时，沿已有实际窗台暖灰反射仅局部逐渐暗下；采用同一个既有实际睡眠渐暗Timeline与同一global visual.dim，不另开钟/动画循环。原全局暗度色层及动画保持，新增衰减有界且完整位于已存在真实窗洞下方，不遮/染真实窗外，也不改变原动态AV、声音、实际独立专注和绝对助眠截止。静景、quiet/黑幕、economy、Reduce Motion、非实际前景或原功能关闭时不增加局部效果，不新开设置或素材。新增原生验收须先归档原已成功雪卧室和有效渐暗旧业务证据，再独立真实3分钟双AV截止下实际原autoDim关闭→开启→关闭，实际原生global shade/局部区域几何与同原雪窗AV、实际双声/两钟/Music及明确Stop严格同源，新增两真原图相对于相邻固定材料的额外暗度ROI（并拒仅全球变暗或过暗），不称两个原已分别通过的旧组为新组合通过。
- **停驻的车厢（v2.19）**：真正正常沉浸雨林列车单段Countdown自己的可见原主Pause明确成功，且同实际已暂停session与原活跃owner仍有效时，窗框两侧呈现无周期、低亮的局部暖灰反射，继续实际Resume、quiet、切换视觉/owner或旧请求失效后自动撤除，不重放旧Pause，不模拟实际列车移动或停止；已手开的夜读灯保持原行为，纯净、其他场景、海岸、本地/在线、真实停靠/到站、秒表和准备态不制造暂停信号。复用原Canvas和几何，没有新按钮、设置、素材、解码器或时钟。新增独立原生须归档原真实专注组，真原生44pt Pause/Resume、原历史记录实际end/恢复start和精确任务归属、实际两声与独立睡眠截止、原Music真实owner、相同实际雨林摄影/天气分支；新增三张同PID规范竖图验证真实暖边、旁侧原材料与真实纹理及复原，另在真实横屏AV完成同原层/player的实际Pause/Resume验收（无声称新横图），实际回竖屏、原quiet释放并恢复原景不自动重亮。所有失败严拒、原规范图仍独立归档。
- 本批实际v218累计168个截图固定用例（161.909秒）＋16个宿主固定用例（3.562秒）=184全部通过；最终v219累计170个截图固定用例（183.181秒）＋16个宿主命令固定用例（3.602秒）=186全部通过，50 Swift tree-sitter语法、Shell及diff-check通过；Xcode27 captured-output门通过仅为真实宿主输入验证，不等于当前实际Xcode编译。新增两项可感真实源码体验及一项证据驱动质量切片，逐锚前后SHA256/bytes/Git blob复核。规范合同108张iPhone/12张iPad原图、旧全部真实同PID/token和原无声到站录像严格保留；原24项授权素材审计、48 App Swift源、2 Widget Swift引用及45资源不变，不增加媒体、计时、权限、付费服务或全局CI预算。新版本发布前没有真正Xcode27.1 Release/Core或双端原生结果，当前186是本地实证；不宣称新组合UI、实际设备签名安装、物理听感或功耗已验证。临站灯仍缺其真正越过最后一分钟的独立原生实证，不接入。

## v2.16.0（build88）沿海望窗、安静停声回执与实际验收质量收口
- v2.13.0 正式 main be63e2ca444123d7c655cea8a5d2b32de3cc976b，run53024459196 真实 Xcode27.1/iPhoneOS27.1 Release job164185405737、Swift Core 与162+16=178个固定检查成功；已交付118058770字节未签名IPA，SHA256 a32e5a99cae5d6ff92ca5e9b1f0bc0de60d0ca397572fcd6b8f0981d7325d59c，官方artifact18352804903 ZIP118060093字节 SHA256 a275b1ad4bb8179fa9018daf13dbe30bb5a3673bce553ffa69b59ddcdf7bbfe2。iPad实际job164202274733成功，12/12规范原PNG、0 capture/setup failures，artifact18357886223 ZIP90547342字节 SHA256 9f9c3f51b3d5779c6ec664320b839b20978fff129689b908de413dad9575aca2。iPhone唯一免费重试job164202275104真实Debug编译并完成，9项capture/setup失败、末门缺21/101；官方artifact18359288710 ZIP329815685字节 SHA256 956b0b437d5682433849db2e4d306e428949a64b46ecfc53908cddd1ed29593b，实际全部164项CRC、83张原PNG（80规范、3未验诊断），原真实静音H.264到站录屏12.221667秒、265帧。实际正证据：PID67896沿海车窗横竖及同一真实AV/native layer/原画/quiet卸载11收据；PID57263单段加时取消/确认、新实际截止、旧暂停拒绝10收据及两真实规范PNG；原真实多站、雨林车窗、原soundscape、实际独立短夜到期与真实风幕三图/十业务事件（PID42545）通过。原雨林PID77848真实OCR 14:24→14:20及两侧天气通过，新的已走多远诊断可见完整00:02和标签，但该组复合门拒绝；雪窗呼吸诊断实见真实环/读数，随后economy检查失败导致后续雪窗/散坐组没有规范新图；新窗景首屏未验，不称其生产缺陷已确证。九项失败为原HD雨林真实场景marker查询窗口过短（1）、新场景首屏（1）、雪窗/呼吸组复合原生/末收据（2）、原标准window/snow/fireplace first frame（3）、新增已专注复合门（1）及末规范原图合同（1）。以上是独立确证与诊断，原生全门未过，不第三次重跑。
- **真实原生质量收口（v2.14）**：根据实际九项失败精确修订DEBUG/宿主验收，不把局部成功当全门。economy原真实预算确实禁止视频，新验收必须真实旧AV释放和原雪窗fallback、呼吸Timeline卸除、原focus/sleep/双AV/Music与原读数守恒，再真实恢复普通预算并重证新原生AV，DEBUG清理确保后续未受污染。标准摄影场景显式原workspace/来源/economy关闭和原first frame仍严格；HD原宿主日志同PID查询窗口由一分钟修至五分钟而每次命令仍有界。已走多远原字节OCR使用实际文字bounds而非多余纵向区域，原同实际时间/位置/视图owner及真实读值校验不降，拆分失败字段；窗景首屏实际摄影选择/真正picker/关闭/前景owner分项诊断，失败只存原未验图，不臆改真实生产显示。不宣称本次已经原生重验通过。
- **沿海望窗（v2.15）**：复用已存在的望窗按钮和真实沿海原画海景；只在同实际全屏、前景、非quiet/非still、真正单段专注且原生竖屏安全空间足够时，将原巨钟收为窗下清晰简短读数，真实目标、44pt安全控件、Music摘要仍可达。原16:9窗洞不移动、不裁切、不新建AV；旋转或尺寸不足、换scene/退出或真实owner失去即回原界面，不自动进望窗。原海岸横竖11真实收据/两张规范原图先归档，新增验收要求再在同PID实际原native player/layer/viewport、原绝对截止、历史任务、双AV、独立睡眠和Music严格相同的情况下，验证真实紧凑竖图的实际窗/钟不重叠及原生动作/真实旋转后恢复；原横图和旧ROI保留。没有新素材或持久设置。
- **安静停声回执（v2.16）**：原自然完成的纯黑风幕仍默认仅轻触恢复；另有明确低光44pt查看入口，只有既有真正定时自然截止、没有新播放/等待请求、真实全部环境音AV已释放且没有安全异常才展示「原定停声时刻／当前环境音已停止」。仅显示原真实预约截止当地时刻，不称设备测得实际停声时刻、睡眠质量或健康效果。查看及继续黑屏不唤醒场景/媒体或声音，不影响MusicKit、任务、历史或独立专注；明确恢复原显示，原声不自动播放；新计划/声音、owner/前景失效、旧动作与已关闭回执均拒绝，不加存储、钟、权限、资源、动画时序。新增验收须在原风幕3图、10真实业务事件与旧闭眼/熄灯真实自然结束全归档后才实际启动独立一分钟自然夜，证明已开始真实双AV、自然截止的全部释放、原两空间/场景/配置/Music owner保持、原生实际44pt三控与精确回执文字组、低光规范原图和明确关闭/再开/恢复，真正旧控拒绝。新阶段不能代替或削弱任何原实际验收，失败图仅诊断。
- 本批最终实际运行166个截图固定用例（186.321秒）＋16个宿主命令固定用例（3.681秒）=182项全部通过，全部50 Swift tree-sitter语法、Shell及diff-check通过；Xcode27 captured-output门通过仅是宿主输入验证，不等于当前实际Xcode编译。两个新增可感体验和一项证据驱动质量切片均已独立逐锚、前后SHA256/bytes/Git blob核验，当前真实新合同103张iPhone/12张iPad规范原图、真实同PID/token/原生状态及原无声到站录屏全部严格保留，新增停声回执独立规范图/低光负例；原24项授权素材审计、48 App Swift源、2 Widget Swift引用及45资源不变，不另增媒体、解码器、钟或新权限，不更改既有有限CI预算。新版本发布前尚无真正Xcode27.1 Release/Core或双端原生结果，当前182通过是本地宿主实证，不宣称新UI、真实设备签名安装、物理听感或功耗已验证；临站灯及雪卧室局部落灯方案仍待对应真实证据，不为凑数集成。

## v2.13.0（build87）已走多远、散坐熄灯与窗景先行
- v2.10.1 正式 main ad082ca0e9b3c4105bd9548b40bbcc58669c441c（tree48409a02d1b8f6d14fb4694707a8eb11fd744941）实际 run53013875738 首次及唯一一次免费失败阶段重试均在队列取消、steps=null；最新 build164161338400 cancelled，simulator164168410578 skipped。修订没有真正执行 Xcode 或原生验收，没有 v2.10.1 IPA；不能把队列取消当作代码错误或编译修复成功，不第三次重跑。当前合批保留 v2.08–v2.10 的既有候选及 v2.10.1 三处明确类型边界修订，真实上一个成功交付仍为 v2.07.0。
- **已走多远（v2.11）**：普通或全屏正常非短布局的单段实际Countdown，原SF Pro Rounded主钟是明确可点击的44pt以上控制；默认剩余，用户点按后显示本段真正已专注秒数，再点恢复。不是秒表模式，不新增时钟、Timeline或持久键，不移截止、任务、历史、两声音及原进度；实际pause、到期、换会话、离开前景、纯净/静听等回原读数。原真实雨林天气双原图及完整倒计时OCR收据先独立归档，再于同PID明确启动真25分钟单段与原环境双AV/独立睡眠实际截止；真实可见钟面点击、旧回调拒绝、原字节同实测Text bounds的DEBUG Vision核验实际已专注读数、明确恢复及再次旧回调拒绝。原倒计时、双AV与实际截止/scene精确不变；Core真实确定性暂停/继续/过期/非单段负例。
- **窗边散坐也能熄灯（v2.12）**：在现有明确选择的不定时散坐内，实际无cutoff、无等待恢复、同真实前景owner时原有声音操作旁增加一枚可达44pt关灯/恢复控件。黑窗真正互斥卸原摄影/动态媒体、Canvas及原周期读数，保原紧凑MusicKit摘要、返回与Stop/Play，无新增声音、时钟、模式存储、资产或权限；不是设备息屏、物理节能测量或睡眠疗效。真实新截止、系统等待、owner失效或退出等使原优先级恢复。旧散坐和普通无定时/等待/原全部睡眠收据先归档，再同PID真无定时双AV、黑窗真实原图及中心黑像素、旧真实媒体归零、实际恢复新的唯一旧来源媒体，真实于黑幕Stop/Play与旧回调拒绝、新真实cutoff覆盖黑幕且原新双AV守恒，最后真正Stop。
- **窗景先行（v2.13）**：正常全屏「沉浸场景」把已有六张原合法摄影缩略卡及高清控制提升到来源/模式之后，下面才是既有车厢与专注展示、只换窗景、雨林来源，所有原选项、音景跟随、控件动作及素材不变；静听原无图片列表保持。不加选项、付费资源或新解码器。已测原真实灯/玻璃雨痕控制因布局更深而由真实UIKit scroll揭示，实际native前景和祖先裁切、完整44pt点击仍严格，真实来源先证后在原25秒合计预算内证可达；原行为和图片ROI不降。原focus全过程真实验收归档后同PID真实原scene picker进入、前两真实照片分支完整可见、原source/实际controller和key window、真实首屏图及实际完成关闭，原focus/历史/任务、两钟、双AV、MusicKit及原雨林车厢媒体精确不变。
- 本批较 v2.07 继续原已知合法场景/六自然音源、原24项素材审计、实际真到站录屏和所有原正负守门，无新资源/权限/外部服务。实际本地 v2.11 首轮174固定用例（158/172.718秒 +16/3.085秒）及 v2.12 的176固定用例（160/185.511秒 +16/3.129秒）已通过；v2.13 三项合批实际162个截图固定用例（181.241秒）+16个宿主命令用例（3.007秒）=178项全部通过，50 Swift语法、Shell、diff-check及Xcode27 captured-output门通过；其后独立追加7个精确守门锚（真实双AV就绪后冻结playback原状态、原gallery来源先证再在原25秒合计预算内实际滚动揭示、实际key window及呈现中的盖层），逐文件前后SHA256/Git blob及50 Swift语法已复核。最终发布合批将再次完整实际运行178宿主固定用例；已通过的178是追加守门前的宿主结果，不等同本批实际Xcode27.1、双端原生验收或设备实测。规范合同101张iPhone/12张iPad原图、原实际录屏、既有有限预算均保持。临站灯、雪窗局部落灯仍待其对应真实native证据，未接入；用户仍可继续使用已交付v2.07。

## v2.10.1（build87）实际 Release 编译修订
- v2.10.0 正式 main c1eaee2a5231acce1edc5e86330c783e28709b79，实际 run53003998099 首次 Release 排队取消未执行；唯一免费失败阶段重试 job164132608850 已实际使用 Xcode27.1/iPhoneOS27.1，Swift Core 通过，156个截图固定用例（81.348秒）与16个宿主命令用例（4.377秒）全部通过，但 Release 应用编译失败（exit65）。官方 Swift 诊断：Dashboard.swift:1790:9、FocusJourneyHero.swift:860:25、ImmersiveView.swift:2257:16 均为 `failed to produce diagnostic for expression`，发生在新增加时回调所在的三处共享视图构建表达式。编译器未给出确切内部原因；没有成功的 v2.10 IPA，双端未实际原生验收，不第三次重跑同一失败作业。
- v2.10.1（build87）仅拆开上述三处具体视图类型与可选 `@MainActor` 加时回调：以明确定型子视图和具名动作方法隔离编译器推断，保留全部真实 owner、当前工作区、原绝对截止、实际历史/任务/独立声音及 quiet 守门，原真实加时/沿海取景/旧98张iPhone与12张iPad规范截图、172固定用例、原录屏和24项授权素材合同不变；无新功能、资源或权限。修订源码仍需实际 Xcode27.1 编译及完整原生验收，不声称已经成功或原生通过。

## v2.10.0（build87）沿海车窗、延长当前一程与真实原生质量收口
- **实际质量修正（v2.08）**：根据v2.07真实原生日志与原诊断图，原完整多站第一站真实0:00、已完成待续程，但无法确定旧组合门具体失败字段；仅在原80秒上限内等待所有真实history首尾、同真实arrival与原两钟双AV/车厢/Music/native owner同时成立，再实际明确开始停靠。逐字段实际诊断，保留后续全部真实早停/末站计时/历史、原有完整回执等门；不把真实诊断当全程验收。呼吸验收以当前实际挂载全屏父级、canonical原设置及同owner、新旧真实44pt控件、原视觉呼吸两相与单一Timeline及所有抑制门为依据，不再查已过时的异步View副本。今夜选择验收以原真实Dashboard同native UUID实际前后场景/工作区及canonical一致替代旧View副本，保持全部静音、原两AV/独立截止、音源和legacy字段精确谓词。原失败证据保留，不擅改生产声、景、时间。
- **沿海车窗 · 夜海（v2.09）**：仅正常全屏专注、当前明确选择现有合法夜海且列车窗景开启时，用户主动选临时沿海车窗；默认关闭，恢复全景、quiet/静景、换景、owner失效或退出撤回。原夜海是已授权摄影底图＋原创动态水波，不声称实拍海景。横屏与竖屏均按原1920×1080精确16:9横向窗洞，保留全构图，不把横片塞入狭长雨林窗造成大幅裁切；原真实单一SceneBackdrop/同URL、单AV、原实际媒体预算与摄影回退、原创静态车厢材质保持。原雨林窗/原导入影片/官方播放器、雨林专属读灯/雨痕/望窗逻辑均不扩张；无新资源、权限、持久键、镜头或钟。实际验收保原标准夜海图/同player证明先归档，才由同PID原Gallery可见44pt动作明确取景，真实竖横native layer/videoRect/实际窗洞、同原AV/两个独立钟/双环境音及MusicKit、两张新规范图；明确退出同原player，再开后真实静听卸除车厢与AV layer/items、原两钟音不变；恢复未框景新原player并返回竖屏。无原生通过预告。
- **延长当前一程（v2.10）**：正常单段实际活动Countdown原主控新增小44pt“加时”，打开一张真正原生确认页，明确再加5或10分钟、总时长和再次出发沿用调整后长度，最高240分钟。仅同一真实session/startedAt/当前绝对deadline、真实native可见owner和仍有效确认页、当前空间且非静听可用；已过截止先真实reconcile、旧owner/取消/暂停/其他模式/多站/失效拒绝；旧请求不覆盖较新的真实截止。只增加已存在的countdownMinutes，不额外保存一套偏好或另建计时器、不重启时间；原实际已发生/elapsed/任务/目标/历史与独立sleep cutoff、双AV、场景及MusicKit守恒。原通知generation撤掉旧定时并仅用现有已授权的schedule及Live Activity/foreground ticker刷新，不请求新权限、不宣称系统实送。真实验收在旧到站录像/receipt/onward全部归档之后，同PID真实已开启5分钟单程→真实确认/取消/旧回调拒/再次确认→实际截止延后5分钟且原始start/历史/任务/独立声钟/雨林窗口及音乐证明不变，新增实际确认及活动钟面两张图和后续真实明确暂停/实际记录prefix/旧请求拒绝；过期等由真实Core确定性负例验证，绝不假造实际系统时间。
- 实际本地全部50 Swift语法、Shell/Python及156个截图固定用例（178.490秒）+16个宿主命令用例（3.081秒）共172项成功；Xcode27 captured-output门槛为真实宿主输入测试，不等同实际Xcode编译。保留每项原正负门、现98张iPhone/12张iPad规范原图、原实际原生到站无声录屏、原授权资源与24项素材审计、既有有限预算；没有新下载、第三声/第二解码器、计时器、权限或付费资源。以上是 v2.10.0 发布前本地候选的实际检查；其后实际 Release 失败见 v2.10.1 编译修订记录。新沿海取景、加时及三项实际质量修正仍未原生验证。独立临站灯和雪窗局部落灯设计仍需对应真实native证据，未集成；保守不堆叠。

## v2.07.0（build86）常用旅途、先静一下、完整钟面与实际终局
- **收藏我的多站旅票（v2.05）**：在已有多站出发台内，明确选择保存至最多3张本地旅票；与最多6张旧单段票分开，使用独立版本化本地键。保存用户明确填写的票名、原准备中的目标及有效站序、每段学习/停靠时长；不保存任务ID、历史、实际截止、声源或播放。复用先预览完整站序、总学习和停靠时长，明确使用才填入新的无关联准备草稿，不自动出发、开声或改变任何现有真实钟；删除须确认。损坏或未知schema不覆盖、旧owner/准备/会话变更拒迟到操作，不改变原备份格式和旧单票。
- **先静一下（v2.06）**：已有真实双环境音混音器内，实际当前稳定播放时提供44pt明确静音，直接把用户原持久总音量设为0%，不是另一路隐式增益。原来为0不提供误导恢复入口；只有同当前可见owner、两个原AV身份、原音源/输出/修订与真实睡眠截止、安全原播放条件都仍相同时，用户明确点击才恢复之前正音量。关闭面板后继续保留0%，不自动复原。换声、重新开始、改变实际截止/音量/输出、系统中断、试听、偏置、渐弱/安全停止均撤销旧恢复，独立专注、真实sleep截止及原MusicKit状态不变；无第三声源、无额外钟/新持久键，不声称物理听感。
- **始终完整的清晰钟面（v2.07）**：依据v2.03实际同一雨林竖屏两帧中一次末位瞬态缺失、下一次完整的证据，但不推断系统根因。专注/助眠主数字保SF Pro Rounded、monospacedDigit、一行缩放及原AX真实完整时长，通过整串identity transaction更新，不再进行逐位替换动画；原轨道、车窗、FocusDial、到站halo、呼吸、睡眠渐暗及0.5/1秒原刷新策略保留。不新建计时器、修改真实截止或改变任何音景，小时/跨整分标签仍使用同真实原秒数与既有各自取整。原雨林竖屏两张实际原始PNG及两侧真实天气变化门不减：新增同PID/token真实可见Text挂载连续三个实际递减秒值；宿主原字节逐一cmp复制；仅DEBUG模拟器以Apple Vision在实际native文字bounds读取两张原图完整数值并核实同一未变更session、绝对deadline、明确递减观测；缺位、重复、倒序、无相邻真秒值及陈旧/失败阶段严拒，识别失败留诊断不伪造成功。生产无Vision调用、无新轮询。
- 继续保留2.04已源码接入的匿名到站票与三组实际质量修正。新的多站票和静音/恢复原生fixture分别添加1张真实规范图及原同PID/native owner、实际双钟/双AV守恒、旧回调拒绝；主数字复用原雨林两张并强化确认，没有新增PNG或额外录屏。独立临站灯、雪窗局部落灯设计和未证明的活动专注加时/海岸列车仍未集成，不把概念图当真实功能。原授权媒体、24项素材审计及现有原生视听守门不改，不声称签名设备、物理听感或新版本原生完整通过。
- 实际本地50 Swift语法、Shell/Python及152个截图固定用例（166.135秒）+16个宿主命令用例（3.355秒）共168项成功；Xcode27 captured-output门槛为宿主输入验证，不等同真实Xcode编译。真实验收合同94张iPhone/12张iPad规范原图和同PID/token、原必要实际原生到站静音录屏与原旧正负门槛不变；本次新增Core断言。正式 main 1205d6bcd0616344cc5028f52587859631332cfe，run52983213618，实际 Release job164072957273 成功（Xcode27.1/Swift Core/168固定检查），已交117986823字节未签名IPA，SHA256 d513af676f4b679327fa194d575b037d1de7924e01ac460982d5fa55d9d81566；官方artifact18336853797 ZIP117990769字节 SHA256 2199990e5eb5c802c52101c890fb022f5534724e5a40111aab3c4559ec19088c。iPad实际job164072957408成功，12/12规范原PNGs，官方artifact18338074278 ZIP90296297字节 SHA256 d9b221c256c689ccf6517b9e005678d206840eaf3e6f033e50d9bd3825577dd9，已核ZIP CRC/PIL。iPhone实际job164072955998真实Debug编译成功并完成，最终6项capture/setup失败、77/94规范原图和3张诊断；官方artifact18343946440 ZIP315918680字节 SHA256 264238f5fc3914ef9a3e6d19e2831dc32556777b36e652d2dcd868aed8899301，全部80张PNG实际PIL/CRC及SHA通过。真实H.264无音轨到站录屏9.698333秒/159帧/1320×2868。实际四项正证据：PID54936多站命名及收藏/取消/预览真实保存/使用准备19收据、PID54407静音12收据（原双AV、0/恢复、旧截止与owner拒绝、关闭保0和Stop）、PID56642匿名到站票7收据及原目的地/继续出发、PID69633同真实旧雨林5收据和完整OCR 13:58→13:51，29个真实递减观测值从844到816，原窗景两侧实际天气及同session/原真实截止守恒；原本地静景13收据实过。其余失败不能以部分成功掩盖：首次完整多站真实第一站到站但组合门拒绝，未进入真实停靠；呼吸真实新控件已挂且显示新值、旧View读值仍false，影响整个雪夜组；今夜收藏精确guard仅boundScene失败，其余真实字段（含storedScene）成功，诊断原图已返回雨林静音准备。未重跑旧run或把诊断当canonical，不宣称整个矩阵、签名设备或物理声音通过。

## v2.04.0（build85）到站纪念票、原生质量修正与实际终局
- **匿名到站纪念票**：仅原全屏当前真实自然完成的单次倒计时，在原到站回执文字位提供44pt明确入口。静态暖纸票、SF Pro Rounded专注分钟与原创矢量车窗，不显示任务、目标、个人信息、日期或文件路径；不持久保存、分享或导出。原任务/历史、当前真实回执、唯一专注计时、独立助眠截止及双环境音和MusicKit不改，不将多站最后一段冒充整程，也不把休息/暂停或计划当完成。真实旧owner/回执/会话变化、离开前景或关闭时撤销，原再次出发/归航等操作保留。
- **原生可达性质量**：目的地菜单与视觉呼吸展开区域在真实短屏滚动容器内，旧DEBUG挂载探针会丢弃视窗外控件；新增仅DEBUG模拟器的单一真实UIKit滚动探针，动作仍须44pt完整可见/前景窗口/祖先不裁切、同真实会话与媒体证据，分阶段精确日志。今夜安排的旧组合校验在原有限等待内逐项同时核对真实dismiss、静音、无截止、同timer/revision、原历史/声源/音量、legacy dim和原scene/workspace，以匿名失败字段定位，未绕过既有断言或猜测生产错误。
- **实际宿主回执修复**：修正本地影片13个真实phase列表中的shell行续接错误，新增直接执行真实命令片段的完整/每个缺失phase负例，不能因分行截断或旧图假通过。新到站票仅在旧自然到站截图和真实录屏先通过后，追加真实同PID入口、原两AV和绝对sleep cutoff、原readout/Music owner同一身份、实际票页/Close与图像ACK、重复/旧owner拒绝共七个回执；独立暖纸及原矢量窗图像门槛，原全部原生证据保留。
- 与v2.03相同的授权资源、实际单媒体及独立环境音不变，不新增视频、解码器、计时、权限或网络。实际本地全部50 Swift语法、Shell/Python及148个截图固定用例（162.556秒）+14个宿主命令用例（3.591秒）共162项通过；Xcode27 captured-output门槛通过并不等于当前Xcode编译，原24项素材审计合同保留；真实合同92张iPhone/12张iPad规范原图及原真实到站录屏。正式 main b1bd085eaddc8e9c54ad024fc32a7f2333baed53，实际 Release job163997390625 Xcode27.1/Swift Core 与162项固定检查成功；已交117840478字节未签名IPA，SHA256 d1b030713c70e1dc99ad7559e81159d8421f3d8d6379c0c68c10613b1a7074b2，官方artifact18331048966 ZIP117847006字节 SHA256 bd8ebdfecdd9a3c63435d60416ed14ad92597cc0962d71afc336af652f826c76。两个原生模拟器作业首轮与唯一一次免费失败阶段重试均排队取消、steps=null；重试run52968190398的iPhone164015198989和iPad164015199460未实际运行。没有该版真实新原图、录屏或新票/质量流程原生证明，不重跑第三次。

## v2.03.0（build84）六窗迁移与真实终局
- 逐步替换六种标准动态背景与12张标准静帧、6张标准缩略图，并将高清雨林更新为独立真实热带雨林横竖摄影。窗雨、溪流、壁炉保留真实实拍；雨林、雪夜、夜海诚实标注真实摄影与原创天气/水波动画。已有4K窗雨及瀑布保持原身份。
- 按实际源像素计算等比裁切；保留原70%裁切门槛，支持真实横竖比例、节能、静听和独立环境声。两份高清雨林构图不同，竖向继续使用原实时天气，不增加影片或解码器。新媒体合计节省7,897,469字节。
- 正式 main 3c11ef281e98a23c417980a7dc91907bd02b1407，run52951574996，实际 Release job163942268567 成功（Xcode27.1/Swift Core及159固定检查），已交付117786357字节未签名 IPA，SHA256 b5e91cf44820fd1895e9b3b721de7ea6879e9996c4795b2f7c85c19e92fe534a。iPad163949412641排队取消、steps=null，没有该版iPad实际验收。
- iPhone163949412739 真实 Debug 编译成功且进入原生模拟器，但最终7项 capture/setup 失败：91张应有规范原图中59张canonical、另17张诊断/未验证图。官方ZIP18328900697（302002726字节、SHA256 3b5b1ce56617b46b664b0e586af5a21bf48d22056dc498b0022dd424168c2322）已实际SHA/CRC及PNG核验。真实单段自然到站、原到站录像11.11秒/159帧/1320×2868、具名多站及余程/完整行车回执、今日记录、原生横竖计划、多站编辑、双画幅本地片、混音试听/现有双AV声道偏置、归航短休、原夜窗三阶段及真实雨景等留有成功证据；不等于整套通过，不宣称真机物理听感。
- 未通过的组包括目的地纯读数/呼吸原生控件、收藏的真实今夜安排精确守恒组合，以及授权本地单片验收宿主 shell 断行；原组内已拍真实图仍作未验证诊断。超时收藏图显示真实助眠准备30:00并静音，单独字段原因仍需下一次严格诊断；雨林两帧一张数字末位瞬态缺失、下一张完整，不误判为真实截止或排版已错。
- 2.00–2.02 原为未集成的独立设计探索；本次2.04仅把其中匿名到站票重新接入已验证的真实单段终点。临站灯与落灯仍未集成，不能当作正式功能。


## 1.99.0 — 2026-12-28（未定时的夜晚、一眼看懂窗景、今夜准备只有一份；含原未构建v1.90/v1.91）
- **未定时的夜晚（v1.95）**：普通助眠主页及正常全屏仅在真实无定时截止、环境音实际播放或等待系统恢复且非自然完成/明确短休草稿时，以静态 SF Pro Rounded “不定时”或“等待恢复”替换拟定分钟大数字；实际活动截止、已完成00:00、真正静音的下一次准备及原短休选定分钟维持原读数。原真实停止/取消等待与开始按钮、原声音状态、闭眼、静听、静景、原散坐、实际自然完成幕和两钟不改，不新增模式/播放请求/时钟、周期刷新。AX亦不再读未开始的虚假倒计时。原显式散坐全部门结束后，同PID原真实定时双AV→真实仅取消截止→原普通舞台实际无数字/零periodic、原44pt Stop及真规范图/ACK、同双AV及原scene/MusicKit/focus不变→实际Stop回真实静音准备；再通过原共同恢复hold夹具与真实取消截止证明等待文字/无播放器/实际取消恢复，原所有截图及录屏合同保留，不宣称设备物理听感。
- **一眼看懂窗景（v1.96）**：普通环境面板与原沉浸场景共用一个静态真实来源说明，替换无条件“实拍场景·离线循环”和原重复标签，分别表述自适应原雨林、内置实拍/摄影底图、原生绘制、已选授权本地影片（原真实fit/fill状态）与已选官方B站播放器（联网），无效选择明确说明，静景尊重原本地单帧/内置照片回退，静听区分原自动夜窗与手动；仅既有确定原生视频预算禁止时标注“视频暂不启用”。不称已呈现真实首帧或已联网成功，不把原生AV预算套进官方Web、不显示文件名/路径/链接，不增请求、资源/解码、计时、设置或源状态写入；原全部动作仍可用。追加同PID原列车动态横竖及真实原静景画面、原native媒体/两钟双音不变时实际挂载来源行，以及原授权单本地实际环境工具的来源挂载收据；原真原图/全部旧收据和截止保持。
- **今夜准备只有一份（v1.97）**：独立修复原普通准备的陈旧动作漏洞，实际别处只改既有默认时长时，旧revision本身不变化，原显示分钟可能被陈旧菜单或Start继续使用。现在记录实际展示的默认分钟和原schedule revision，实际MainActor选择/Start时同步重读原UserDefaults canonical分钟、原revision和实际无截止；拒陈旧修改与出发，fresh只调用原有合法准备或统一真实相对Start，不前移或改变既有revision、不新增持久/共享状态、时钟/确认流程。原绝对时间编辑、一次性短休、显式收藏动作、活动定时与Stop、听觉恢复及原AV不改。原生同PID原准备页真实改时长但revision仍同，实际旧choice及旧Start均拒且两钟/声音不动，fresh恢复；原普通夜旅实际可见44pt Start以真实当前显示分钟进入原处理，实际相对截止与持续分钟上下界严格，后原native捕获/仅取消/停止及held原行为全部保持。

**v1.99 质量收口（build83，合批原未构建 v1.90/v1.91 与新增 v1.95/v1.96/v1.97 五项实质体验）**：v1.94 两次队列取消，非实际构建失败；本次提交新增三个独立真实源码切片而非重跑原未启动提交。保原授权资源、一个专注真实计时与一个独立助眠截止、真实双AV及用户数据；不复制媒体或增加网络权限。新增1张普通无定时规范图及3个固定截图检查；原新来源说明和真实准备实际收据、所有原旧截图/同PID/token/真实到期无声录屏严格不减。本地实际全部50 Swift grammar、Shell/Python语法及146个截图固定用例＋13个宿主命令用例成功（159项，最终132.748秒）；原48 App Swift源、2 Widget Swift引用、45资源不变，真实合同91 iPhone/12 iPad规范原图及真实原录屏，维持原iPhone步骤58/job68、iPad步骤32/job40分钟与有限宿主命令，不掩盖失败或付费。多站收藏v1.87、真实活动专注加时v1.92、海岸列车窗景v1.93仍待对应实际原生/媒体/历史门证明而延期，v1.98仅质量终审不造功能。发布前没有 v1.99 实际 Xcode27.1 Release/Core 或双设备新Debug运行；不声称真正原生/签名设备、物理听感及功耗已验证。

**v1.94.0 实际终局（build82）**：正式 main ce1764cea8bd6cbe8cf672257189d6f2a65bc822，run52166371538。首次 Release 排队取消（steps=null），唯一一次免费失败阶段重试 Release job161324752865 同样从 queued 转为 terminal cancelled（steps=null），模拟器job161330677225 skipped，均未进入 Xcode/Core、iOS构建或实际原生运行，无该版新IPA、原图或录屏。停止第三次重复重跑，不把队列取消误记为实际编译或功能错误。源码保留原 v1.90 原画检票及 v1.91 只用今夜安排两个实质切片并进入下一批；最后实际交付仍为 v1.89.0/build81 未签名125544107字节IPA，实际 Xcode27.1 Release/Swift Core、139+13=152固定用例成功，但该版双模拟器都在队列取消（steps=null），无新原生图或签名设备结论。

## 1.94.0 — 2026-12-28（原画检票、只用今夜安排）
- **原画检票（v1.90）**：在现有环境控制及场景选择内，仅用户已明确选择并合法验证的单一本地自备影片可显式打开原画票。读取原 AVAssetTrack 的真实 naturalSize 和 preferredTransform，真实旋转后像素、原横竖方向与可切换9:16/16:9示意，分别展示完整保留与等比填满的居中静态几何及保留画面比例；示意不是当前实际窗洞、画质评分或播放效果承诺。不读取或展示多余元数据、文件名/路径、不创建帧解码器/网络请求、不改原fit/fill、文件关联、双画幅或授权、双音/时钟/场景。原选择、实际前景窗口、工作区/原文件及新旧请求严守，变更/关闭/静听/静景撤销，迟到结果不能显示。新增同PID真实现有AV层/presentationSize/videoRect、原生票页两示意和真实规范图/ACK、原源尺寸和保留比例固定负例、陈旧选择/关闭后原AV及原声和两钟保持；所有旧本地影片与双画幅验收原样。
- **只用今夜安排（v1.91）**：原音景收藏的“仅使用”菜单新增 sleep-only 明确动作，只在实际无活动截止、无播放请求/待恢复、无任何主/叠/退场 AV 播放器及自然完成幕时可用，暂限内置当前场景。仅把收藏已有时长、渐弱秒数及非nil自动渐暗字段写入下次准备；不应用原收藏窗景、手动暗度、混音/主音量/声源、自动黑窗、真实两钟或当前 MusicKit，绝不自动启动。原现有 schedule revision 前移一次撤旧相对/准确时间与播放准备，不新增时钟/持久键。真实现有原生44pt selective菜单、实际应用/dismiss/原收藏页重挂载；同PID验证保存字段、legacy nil保留、旧收藏改删/owner及旧出发草稿拒绝、真实新45分钟绝对截止和两个原播放身份、活动及无定时但声音仍播/真实待恢复均拒绝且原实际截止不改；不把拟定时间当真实截止。
- **条件延期（v1.87、v1.92、v1.93）**：多站收藏及活动专注加时需独立真实原生/历史/回执证据；海岸列车窗景虽可考虑复用现有合法海景，但须先有真实手机媒体/owner和实际窗口几何连续性证明。未实现，不计实质更新。

**v1.94 质量收口（build82，合批 v1.90、v1.91 两项实质；v1.92/v1.93 延期）**：原始 v1.89 实际 Release/Core 成功而双设备未启动，不把队列取消或候选新断言当新原生通过。两项真实源码候选守住已有文件授权、单媒体、真实双 AV、单一专注与单一助眠截止、当前预设、前景及原生owner，旧全部严格原图/收据/录屏不减少。新增1张原画票规范图及4个截图验证器固定用例，原音景图与同PID实际新菜单操作、旧原业务证据均保；本地实际全部50 Swift grammar、Shell/Python语法与143个截图固定用例＋13个宿主命令用例成功（156项，127.052秒）。原48 App Swift源、2 Widget Swift源引用、45资源不变；真实合同90 iPhone / 12 iPad规范原图及原真实无声到站录屏，保持iPhone步骤58/job68、iPad步骤32/job40分钟与原每次有限宿主命令，不放宽预算或付费。该批两次实际在排队取消，未执行 Xcode27.1 Release/Core 或实际双端模拟器，见上方真实终局；只完成候选源码与本地严格检查。

**v1.89.0 实际终局（build81）**：正式 main 8bd24c1fafa20e0f89034514075d8d6af07b3a1f，run52157092660，实际 Release job161290216103 成功，真实 Xcode27.1/Swift Core、139 个截图验证器固定用例及13个宿主命令用例全部通过。官方125544107字节未签名IPA已核验交付。iPad job161292266460、iPhone job161292266465 均在队列取消、steps=null，未实际进入 Debug 或模拟器，没有该版原生截图、录屏或双端新验收证据；免费重试未获接受，不无限重复，不将队列中止描述为项目编译或功能错误。原无数字、半帘、离座及多站/回执新 iPhone 严格验收仍待实际运行，真实签名设备、物理听感及硬件功耗均未验证。

## 1.89.0 — 2026-12-28（只看目的地、半掩的雪窗、暂离座位）
- **只看目的地（v1.85）**：原内置离线高铁真实有限学习进行中，用户明确从当前全屏场景菜单/原望窗长按入口选择，只留侧边 SF Pro Rounded 真目的地和实际具名本站，移除整个周期数字读数与实时进度，不新计时、不暂停、不伪造移动/秒数。与原望窗小钟共用一个互斥 cover 状态，原44pt暂停、显示计时、退出与原 MusicKit 摘要保留，原窗洞和媒体/双音/独立睡眠/任务及历史不变。实际暂停/自然到站、原 owner/切空间/后台/静听及大辅助字号条件变化即离开临时模式，绝不自动重进。追加原同 PID 实际原生44pt入口、横竖两张目标牌规范图、零真实 Timeline/读数挂载、原单视频/照片、恢复唯一原读数、实际暂停与另明确开始真实一分钟首站自然到达后的原60秒历史和当前真实回执守门。
- **半掩的雪窗（v1.86）**：已有内置雪景卧室的普通可见全屏，原助眠场景菜单临时明确半掩或拉开（默认关）。原静态 Canvas 在真实旧窗洞左右各约18%画暖灰褶皱、布帘内边/接触阴影，中间至少64%原真实雪枝及窗台保持，不添加影像/滤镜/时钟/动态循环/持久偏好或声景；静态仍使用原实际照片。原两 AV 声音、真实停声时刻/独立专注、原 dim 和 MusicKit 不变。关闭/切景/切空间/后台/非实际 owner、闭眼、静听、原主动/自然熄灯、AX 边界撤临时帘。追加原同PID两方向同原实际 AV、真实窗洞、播放进度及当前真实菜单动作；原竖版静图作参考、新竖版半帘及横版静态开/掩三张严格原图，同实际媒体身份、两侧暖帘实差/中央外壁不变、明确恢复、原主动熄灯和静听分别真卸整树、复原不重播帘，原钟和双音严守。
- **暂离座位（v1.88）**：仅原内置离线高铁真实已暂停的有限单段学习，排除空闲、自然完成、多站、秒表和休息，用户明确选择暂停 dock 的44pt按钮或纯净长按入口。显示通用‘座位暂留·已暂停 / 本程为你保留’，真正卸载窗景/Canvas/媒体及周期读数，原真实私人目标、停靠书签、任务/历史完全保留但不在离座屏显示；原真正44pt回座/Resume/退出仍能使用，回座本身不启动计时，只有用户现有真实继续动作才续程。保原 MusicKit 播放及授权 owner，只在明确离座期间将歌曲/歌手/封面换成通用信息隐藏状态，实际已授权且正在播放才显示播放中，普通界面恢复真实音乐摘要；不变更外部播放。原真实双音、两钟/配置、原 scene/quiet/still 不因离座改变；新实际会话/状态、owner、后台/空间变更撤临时选择。原独立真实单段暂停的同PID fixture 加入真实44pt动作、真黑规范图、零 Timeline/媒体和私人数据视图、同实际原播放 owner、原双声及暂停/历史精确保持；横向实际旧视频彻底卸载、新唯一视频恢复、回座仍暂停、原Resume真继续并拒旧动作，非原新硬件电耗证据。
- **收藏我的多站旅票（v1.87）延期**：现有多站编辑和最近计划、原单段收藏仍可用；原 iPhone 多站/本程行车回执的严格实际原生证据尚未恢复，暂不新建多站收藏数据/事务，不把计划当实现。

**v1.89 质量收口（build81，合批 v1.85、v1.86、v1.88 三项实质体验；v1.87 延期）**：原中止的 v1.84 双次 iPhone 队列取消不视为产品错误，保 v1.83 的原真实票页、夜窗等失败诊断与严格原判定，没有削弱任何旧原生 gate。三项新体验只在现有生产 owner 的实际显式动作中改变临时呈现，并拥有真实同 PID/token 的正向、清除和拒旧意图证据；新无数字、半帘及离座的媒体、时钟、声音不变和私密信息实际挂载边界逐项核对。针对最近真 iPhone v1.79.1 实际约41分钟的基准，v1.84 新增三种真实体验与一分钟实际渐弱，v1.89 再新增6张规范图、多次真实横竖恢复和一分钟自然首站；保持有界每次命令、真实原生/截图/录屏与失败即拒规则，iPhone 步骤预算52→58分钟、job62→68分钟（仍有10分钟构建/上传余量），iPad 原32/40分钟不变，不用时限掩盖实际失败、不额外购买资源。原48 App Swift源、2 Widget Swift源、45资源不变；本地50 Swift grammar、Shell/Python语法及139截图验证器固定用例＋13宿主命令用例实际通过（152项，最终隐私 guard 后218.297秒）；合同89 iPhone/12 iPad 原始规范图及原真实到站无声录屏仍严格。该批发布前没有真实 Xcode27.1 Release/Core 或双端 Debug 执行结果；其后实际 Release/Core 成功、双端队列取消，见上方实际终局。

**v1.84.0 实际终局（build80）**：run52148853592 真实 Xcode27.1 Release/Core、128个截图固定用例＋13个宿主用例成功，125477939字节未签名 IPA 已核验交付。iPad 实际 Debug 原生运行成功，12/12规范原图、0 capture/setup failures。iPhone 首次队列取消且 steps=null，唯一免费补跑 job161267257117 再次在队列取消且 steps=null，均未进入 Debug 或真实模拟器；停止第三次重复重跑。本次没有新 iPhone 原图、真实录屏或原生正反向收据，不能断言 iPhone 通过或代码有错；新玻璃雨痕、声道平衡、呼吸及原多站/回执验收仍待真 iPhone。无签名设备、实际听感、功耗结论。

## 1.84.0 — 2026-12-28（玻璃雨痕、靠窗听雨、缓缓呼吸）
- **玻璃雨痕（v1.80）**：真实内置雨林高铁全屏的一次临时近窗选项，原场景菜单内实际 44pt 开关默认关。现有静态 Canvas 在原真实窗洞内两侧绘少量细水珠与雨痕，中心保持清楚；不新增逐帧驱动、素材、持久偏好或解码器，不伪称实拍近窗雨滴。原户外动态、横竖真实画幅、原窗洞和媒体身份、原夜读灯、两钟/双声/MusicKit/任务不改；外部影片、B站、静听/后台/切空间/离开全屏不保留。新增原同 PID 竖版静景关/开原图与真实横向 AV 原图，四区局部变化、中央与车内不变、真实开关及同原媒体、黑窗零静图/AV 实际释放与恢复新单 AV 的严验。
- **靠窗听雨（v1.81）**：原混音菜单明确选择居中、轻偏左或轻偏右（现有两 AVAudioPlayer.pan = 0/−0.16/+0.16），须两现存自然声均实际播放且原增益稳定、两文件各二声道、当前已验证输出确为单一已知双声道且系统 Mono 关闭；不能验证则拒绝偏置，不把普通双声道平衡称空间音频或实际物理听感。只属于同一真实前景窗口/工作区/场景/播放身份和配置的临时 lease；关闭菜单可在原有效播放保留偏置，旧菜单授权随原 owner 撤销。新意图、设备/路由/Mono/实际声道变化、窗口/场景丢失、单层试听、渐弱/截止、中断或播放器替换均恢复居中，不将偏置传给新声音；不写增益、音源、计时、系统音频路由、权限或持久字段。新增独立同 PID 真实 stereo 能力、实际二 AV pan/原增益/双钟/当前播放关闭保留、旧意图拒绝、显式截止变更及真实渐弱前归中/实际硬停止和原生图；若模拟器实际输出不满足条件，正向验收严格失败，仅记录诊断，不伪造可用输出。
- **缓缓呼吸（v1.82）**：原夜窗既有呼吸提示偏好仍默认关闭，展开夜旅设置的一次明确 44pt 动作，原全屏正常可见读数周围用同一个原显示 Timeline（请求 15fps），细微的4秒舒展、6秒放松及低干扰文字；无新计时器、强度设置、音频或健康疗效承诺。实际静听/黑幕、闭眼/不定时、纯净隐藏、后台/非原 owner、展开面板、减少动态效果/节能/高温与大辅助字号不播放额外呼吸动画，回原静态读数；原始截止、声音、媒体、原音乐及独立专注不变。新增同 PID 真实44pt 控件、实际同一 Timeline 两相位/实际钟面与原 AV 和双声、真实新图、各抑制与恢复和明确关闭严验。

**v1.84 质量收口（build80，合批 v1.80–v1.82 三项实质体验；v1.83/v1.84 仅确证质量与终审）**：依据 v1.79.1 真实模拟器终局，今日轨迹 PID17222 的实际数据行和原状态符合，但实际关闭控件挂载数为0；完整行程及余程各自真实复合断言失败，旧日志不足以断定同一产品原因。三种原只读票页采用等义固定顶部实际 44pt glass 关闭动作、保原内容/语义及真实 dismiss；余程与完整行程新增分项实际数据、真实原生控件/关闭/原 owner 状态独立收据，失败图仍只能作诊断。夜窗 PID39717 实际 black-ready 后宿主截图命令45秒超时，后续仍无图片，不能判定产品 scene 错；只在第一次真实命令/文件失败且同 PID/token 原实际黑窗或恢复、对应原 native mount、真实截止和全部原状态可继续严格核实的情况下，允许一次有界实际截图补验，绝不以旧图、通用显示或旧日志作通过。原全部同 PID/原生状态/图片/ROI 与录屏门不减。上轮实际 iPhone 用时约41分钟，新增短暂静态画面和呼吸动作及约一分钟真实 stereo 渐弱验收，继续使用 iPhone 52分钟原生步骤/62分钟 job、iPad 32/40分钟和原每次有界命令，暂不放宽整体预算。原48 App Swift源、2 Widget Swift源、45资源不变；本地全部50 Swift grammar、Shell/Python 语法及128截图验证器固定用例＋13宿主命令用例实际通过（141项，最终 guard 后178.325秒），新实际合同 83 iPhone / 12 iPad 规范原图和原真实到站无声录屏。此前发布前尚未真实编译；其后实际 v1.84 Release/Core 与 iPad 已成功，双次 iPhone 队列取消无真实运行，见上方终局；不声明签名设备、实际听感或硬件功耗完成。

**v1.79.1 实际终局（build79）**：run52135182729 真实 Xcode27.1 Release/Core、116 个截图固定用例＋13 个宿主用例成功，125441863 字节的未签名 IPA 已核验交付。iPad 实际 Debug 与 12/12 规范原图均通过，0 capture/setup failures。iPhone 首次队列取消未启动，唯一补跑 job161220006874 真实 Debug 编译并运行，终态 6 capture/setup failures，末门禁缺8张（完整行程回执、今日轨迹、多站编辑横屏、余程、提前停靠、多站、夜窗黑屏与恢复）。实际 PID54045 原单层试听同一 token 的十条真实原生/宿主收据全过，含同一真实双 AV、选层增益、恢复、关闭及原 Stop；PID26374 本地双画幅真实横竖、旧 AV 释放、实际静景/黑窗/返回/解除及原文件检查均通过，宿主截图检查亦通过。真实到站录屏宿主验证 12.79 秒、277 帧、1320×2868。iPhone 最后上传 artifact 的 CreateArtifact 接口连续五次超时失败，官方无可下载的该端 PNG 或录屏；以上成功仅据实际同 PID 日志和宿主检查，不称目视已下载 iPhone 图、全套原生通过、签名真机、实际听感或硬件电耗。

## 1.79.1 — 2026-12-27（仅编译热修）
**v1.79.1 编译修复（build79）**：v1.79.0 的真实 run52132455142 / build161202266087 已终止。实际 Xcode27.1、116 个固定截图验证用例、13 个宿主用例以及真实 Swift Core 检查均通过；随后 Release 在 `SleepTimerControl.swift:450` 无法找到仅在 DEBUG 条件定义的 `NativeControlMountProbe`，并于 :417 报告类型检查超时，构建失败，模拟器跳过，没有 v1.79.0 IPA 或新原生图。只把通用 UIKit 挂载探针本体开放给正式编译（原窗内、实际 bounds 最小值、拆除及原弱 owner 安全判断完全保留），附近全部 DEBUG 业务证据依旧条件编译；将原混音设定比例行分成独立 View 并显式构造字符串以降低实际报告的类型推断复杂度，文案、布局、播放与验收行为不变。本次修复此后实际 Release/Core 已成功，双端 Debug 终局见上方 v1.79.1 真实记录。因 v1.79.0 无成功 IPA，修复版保 build79；原 78 iPhone / 12 iPad 规范原图、116+13 固定用例及原真实到站无声录屏门槛不变。

## 1.79.0 — 2026-12-27（本程行车回执、听清这场雨、我的双画幅窗景）
- **本程行车回执（v1.75）**：沿用原真实终点回执/余程的44pt原生只读入口。仅本次进程内第一站明确真实出发且所有实际自然到站、实际提前停靠或续站均可由原会话与真实 FocusRecord 完整核对时，显示完整旅程各段的实际学习/停靠和总学习时间；最多7个真实阶段，休息、等待与暂停不计学习。记录只驻内存，原最后一站回执、历史及归属不改，不从计划伪造累计，不新增持久结构或第二时钟；跨进程恢复、缺证、过期/冲突回退原末站。原生验收新增一条真正两段各60秒的自然旅程和一次真实提前停靠，原生回执各行及总量、同原终点/窗景/音乐/两钟双声与原任务历史，真实一张新规范图；不得拿过去回填的fixture充当完整实程。
- **听清这场雨（v1.76）**：原混音sheet单个44pt临时试听菜单，只允许真实稳定、不同且有正增益的两个现存自然声播放器，用户明确选原混音/只听主音景/只听叠加音景；只把未选层的原增益目标置零，已选层仍为原 master×blend×实际截止包络，不放大、不重启或新增声源/计时、权限或持久偏好。原渐入/渐弱边界、真实截止/安全中断、配置/音量/场景/工作区/外出后台或真实原生owner离窗撤销试听，并恢复当前实际原配比而非缓存旧值。用真实弱 UIKit owner、会话 revision 与AV身份拒绝陈旧动作。新增同PID原真实静音→明确两声/实际截止→主声实际gain和原生图片→叠声→原混音→原生关闭并实见UIView离窗/恢复→实际旧Stop验证；独立专注、原音乐owner、原照片与任务不变，仅验证AVAudioPlayer gain属性，不宣称实际听感。
- **我的双画幅窗景（v1.77）**：用户已明确导入一段本地视频后，可再从 Files 选择一份方向相反的自备影片。真实 AVAssetTrack naturalSize 与 preferredTransform 判方向，近方形、同方向、受保护或外部引用/无效资产不配对；两份已验证自备应用副本合计不超过原300MB，复制前按原主文件实际大小保留剩余额度。保旧主文件 AppStorage、fit/fill、原独立自然声与两真实计时；只新增一条与原主UUID绑定的规范原子可选关联，不进学习备份、收藏或网络，不自动改用本地影片。与原单一lease/授权快照共同提交或撤销；主片替换/移除前须明确解除搭配，解除只删已明确关联的补充App副本，损坏关联仅解除不猜删，原文件与其他副本不动。实际窗洞几何只选一段合适的影片，稳定原UIView/AVLayer先detach、停旧player、清队列/looper再构建新URL；同URL画幅调整不重启，静景选对应实际代表帧，静听首分支不解析任一文件。无新内置媒体：原生fixture仅由host生成两段短小静音原创测试图案，真正本地复制、方向/旧授权拒绝、两真实方向AV尺寸/同层及旧AV实际释放、静帧/黑窗/回归与明确解除/原件不变，新增两张未经本轮原生执行的规范图。

**v1.79 质量收口（build79，合批v1.75–v1.77三项实质体验；v1.78/v1.79仅真实质量与终审）**：依据v1.74实际iPhone日志，早停的实际native按钮/确认出现两次，原DEBUG隐藏Dashboard和真实全屏动作竞争；仅实际全屏原44pt挂载、原UIKit presenter/cover及单次claim可触发测试确认，真实dismiss且同原cover保留后才允许后续验收，不为通过而强行重开。原命名路线editor改不可变一次sheet(item:)请求，实际原board弱身份和请求随同载入；真实输入/取消/保存原状态不减。今日行车记录原失败为真实trace-ready复合guard被拒，不据此推断产品未显示；逐项native实际几何、真实数据/原同一owner/捕获/关闭的独立同PID收据及失败诊断加严，实际时间记录case先于后续回填时间fixture。新双画幅失败只在实际诊断尝试后、同PID核实本fixture自己创建的关联和真实本地AV卸载才允许安全清理，始终失败、不冒充规范图；原所有媒体/旧marker、三阶段自然幕、真录屏门禁不降。按v1.74 iPhone实际约36分钟与新增真正2分钟行车和独立试听/双画幅场景，iPhone原生步骤45→52分钟、job55→62分钟，iPad原32/40分钟及每次真实收据和有界命令不变。原48 App Swift源、2 Widget Swift源、45资源不变；本地50 Swift语法、shell/Python语法与116截图固定用例＋13宿主用例（129项）已实际通过候选检查，最终合批发布以guard后完整复验为条件。新实际合同78 iPhone/12 iPad规范原图及原真实到站录屏，其后真实 v1.79.0 Xcode27.1 Core/116+13 通过，但 Release 编译失败，该次 v1.79.0 没有成功 IPA 或新原生图；此后 v1.79.1 真 Release、iPad 真实全过及 iPhone 部分成功/失败见实际终局，不称签名设备、硬件功耗或实际听感实证。

**v1.74.0 实际终局（build78）**：run52121699738 / build161167840848真实Xcode27.1 Release/Core及104+13固定用例成功，官方未签名IPA 125325728字节已核验交付。iPad161169929727真实Debug运行成功，12/12规范图、0 capture/setup failures；iPhone161169929904真实Debug编译并运行，官方artifact17982119682 ZIP261772214字节、SHA256 1fbfd25c8c9e1a6ad2bcd7de6409d681f5db6cc9b238bd6255de76baae5d9c1a，实际核验68/74规范PNG＋4诊断/未验图，4 capture/setup failures（含末检查缺6张），未全过。真实车内夜读灯横竖ROI均通过（竖向局部亮度61.99→82.19、暖度差29.33，对侧0%；横向73.68→89.41、暖度差26.86，对侧0%）；实际不定时窗边散坐两AV全过，抵达短休及夜窗、原归航/本地静帧/三阶段wind-down与原十事件的真实收据全过；真实到站录屏10.626667秒214帧1320×2868 H264无音轨。PID21670实际旧停靠/书签横竖/原短停后两次native确认记录，后下一站菜单nativeMenus=0且immersive=false（未证正式用户版会自行退出）；PID38330原35分钟、归属、取消及当地时刻真实通过后命名editor缺所请求测试action；PID43809今日行车记录trace-ready复合验收被拒，无规范图、具体合取谓词旧日志未提供。以上三项加末规范图检查失败，旧三张多站和新余程/原出发台、日轨迹需新批严格复验，不把诊断图升为规范图。

## 1.74.0 — 2026-12-27（今天的行车记录、窗边散坐、车内夜读灯）
- **今天的行车记录（v1.70）**：原专注进度工具内的44pt只读入口，真实已保存 FocusRecord 与当前实际已发生学习截至快照汇成当日覆盖。按本地 Calendar 截断今日日界和当前时刻、处理跨午夜及夏令时、导入记录重叠去重并明确覆盖不等于原统计；不推断休息/未来、不显示私密任务内容、不修改学习历史、真实焦点或任何音频。安静的实际比例轨、已记录与当前新增覆盖分列、快照时刻及可见时间段，大字保文本，关闭可重新查询，无新持久键或实时钟。原生真实生产开始/暂停形成记录、真实续程及同原媒体/音源/睡眠截止/任务和音乐owner，捕获实际 sheet 内容/合规时段/关闭及一张新规范图。
- **窗边散坐 · 不定时（v1.71）**：原全屏助眠场景菜单的一次临时选择，仅在真实无活动停声时刻、未待恢复、非静听/黑幕、当前实际owner允许时进入。真正卸载准备大读数、原周期读数与普通dock，保原窗景、原44pt返回/Play或Stop/退出、真实无自动停声提示、输出和异常状态、紧凑MusicKit。只选择散坐或返回不启停，原真实声景/音量/默认/独立专注不变；若其他明确旧入口安装真实新截止，普通钟自动恢复并保原两声player，旧不定时Stop不可误停新计时。原真实助眠验收后同PID实际静音进入、明确Play两AV/no deadline、真图、主动Stop、返回、再进入和真新截止及旧动作拒绝，保持同原媒体和音乐身份。
- **车内夜读灯（v1.72）**：原全屏内置雨林高铁场景gallery单个44pt临时开关，默认关闭。暖灰局部反射池只绘既有静态Canvas，严格偶奇裁剪在完整原窗矩形之外，左侧座椅镜像时仍不改变实际窗景；无新shader、媒体、decoder、设置、系统亮度或声音。外部影片、B站、静听、切空间/后台或离开cover不保留此灯。保原SF Pro Rounded真实时钟/竖轨/目标/计划和两真实计时。原实际横竖望窗各自同原native AV view/layer/player或实际竖版photo ID、窗洞、原tone、双AV/两钟/历史及MusicKit，真正已挂gallery开灯后同构图各取一张新图，固定窗外右侧局部亮度/暖度与另一侧不变负例，显式关闭真恢复原材料和媒体，实际UIKit gallery关闭确认后才验收。

**v1.74 质量收口（build78，合批v1.70–v1.72三项实质体验，v1.73/v1.74仅确证质量与终审）**：依据v1.69真实终态，旧wind-down三个画面、实际截止与幕和完成ACK已发生但共享host log查询40秒超时；十项原真实业务事件现在各从原实际断言/幕挂载位置发同PID/token独立收据（包括两原AV实际渐弱trace、真实硬截止、旧Play/Stop拒绝与三阶段可见和恢复），所有十个原门槛、三张原真图/ACK及原自然闭眼/熄灯阶段严格保留，统一日志保诊断。下一站和到站短休的DEBUG登记改用真正已挂UIKit视图自身 bounds/窗口与原44pt实际控件；真实Clock Text随native生命周期更新，取消/准备/实际owner/原声与配置错误给细分诊断。Custom duration 的DEBUG选择和原真实board弱身份冻结在同一个一次请求内，必须从实际挂载子编辑器到当前前景 UIKit 呈现链、确认实际子owner/值Text、同原板真实dismiss；原Apply/Cancel与当前草稿及真实状态守门不减。除确保原下一站菜单最小44pt之外，不凭复合失败猜测生产功能或改计时/音频。该批发布前的真实归因尚待原生。候选当时已实际完成全50 Swift语法、Shell/Python语法与104个截图验证器固定用例＋13宿主命令用例（117项，86.584秒），原48 App Swift源、2 Widget Swift源、45资源不变，候选规范74 iPhone/12 iPad原图及原真实到站录屏和全部旧门槛。发布时尚未完成实际Xcode/Core及双端Debug；该批此后的真实结果见v1.74实际终局，不冒称双端通过、真实签名设备、听感或硬件电耗实测。

**v1.69.0 实际终局（build77）**：run52110113966，真实Xcode27.1 Release/Core及93+13固定测试成功，官方未签名IPA 125251529字节已交付。iPad161136424812真实Debug运行成功，12/12规范图、0 capture/setup failures；iPhone161136424775真实Debug编译并运行但终态失败，官方artifact17978388396 ZIP237159252字节、SHA256 b7cd594c8e1094261984b807c459958b9ac9403b184f8963294d8dfe3f261602，实际完整核验61/70规范PNG、7诊断/未验图，7 capture/setup failures，末检查缺9张。原实际短停/具名站/短停后轨道、正常原归航（PID38717）、睡眠转场、原雪窗闭眼/主动熄灯（PID16968真实ready/complete和规范图）、本地影片静帧/真黑（PID55929）、普通标准场景/静听与真正到站录屏7.70秒122帧1320×2868 H264无音均有真实证据。缺失的原多站/余程四图：PID18739真实下一站菜单登记nativeMenus=0、matching=0而原stop和focus状态相同，不能推定产品按钮未显示；原35分钟时长PID35489已创建25分钟请求但子editor未验证/dismiss，原真实25板、目标/任务、时钟和声音保持；PID38717原Homeward真通过，但随后实际新短休选择/取消组合验收失败，第二次native cover onDismiss真实发生，约25秒后失败，未确知组合谓词。wind-down PID23904真active、curtain、dismissed图各自通过严格同PID ACK和complete，因最后宿主xcrun统一日志超时40秒十项旧marker未能读取，三张改为未验图，不能宣称该整组或本版iPhone完全通过。故新余程和到站短休仍待完整实际新验收；原黑幕/录屏等真成功也不等同原生全门禁、签名设备或真实功耗。

## 1.69.0 — 2026-12-27（余程、到站短休、今夜熄灯）
- **看看余程（v1.65）**：真实多站旅途中原轨道入口打开44pt可达的只读旅票，现有真实具名站、当前段剩余、已过/提前停靠、未开始学习与停靠分列。只在真实运行且当前截止有效时显示条件最早抵达（之后各段自然结束即手动继续、没有额外等待或暂停）；暂停、等待、实际抵达不预测。标明本次快照时刻、不是第二个实时钟；关闭可重新查看，原目标/任务/历史和真实会话、截止、声景/双音与MusicKit不被改变。真实同PID实际44pt菜单、五站点实际Text、原未来计划调整及短停后的计算、原生sheet/关闭与真图片及原媒体/所有者不变门槛。
- **到站歇一会儿（v1.66）**：真实终点、原未在定时/待恢复、内置稳态或真静音时，原归航入口明确选择5/10/15分钟本次短休准备；有现夜旅保留原归航动作，外部媒体、自然黑幕、转场、安全待恢复不提供新路径。真实全屏dismiss后到原SleepStudio准备，原默认不改、可取消，原主动作再次明确开始才调用现有唯一SleepTimer。捕获真实原receipt/session、当前场景/音源/播放器、revision和默认；旧UUID、他窗/后台及更改情境拒旧操作。原归航截图后同PID真实静音选择/取消、实际未定时两AV选择10m、拒旧Start、新真实准备PNG及明确原Start后的真实600s截止、原两AV和专注回执/历史保持，未经新Xcode验证。
- **今夜熄灯（v1.67）**：真实活跃助眠、用户明确选择原场景或原闭眼/隐藏控件菜单，一次cover内原生短暂黑屏，真正互斥卸载景窗/媒体/天气/Canvas、渐暗与大/周期读数。保原44pt恢复/Stop/退出、紧凑MusicKit及原真实声音例外caption，不改任何音量、场景、原quiet/still、真实截止或另一钟；没有触发系统亮度、播放或停止。主动恢复原普通/纯净或闭眼，原自然到期幕优先；原实际AV卸载后恢复可创建一个新AV，绝不要求或宣传跨卸载同player。原雪景/闭眼实证后同PID实际媒体/读数卸载、原双音/截止与MusicKit owner、严格新黑屏真PNG、原普通与闭眼回归；原wind-down全部通过后额外一个真实一分钟原timer验证自然幕、拒旧恢复/Stop与显式完成后恢复，尚待实际运行。

**v1.69 质量收口（build77，合批v1.65–v1.67三实质体验；v1.68/169仅真实质量）**：针对v1.64实际终态，淡过probe区分真正外层SceneBackdrop的稳定逻辑owner与可能随照片/视频条件树重建的native探针；严格要求唯一实际挂载且同逻辑owner、两个真实旧层固定scale=1及实际释放；不改生产淡过。下一站菜单probe用每个实际native44pt挂载实例，严格唯一匹配、真实动作与详细拒因；原35分钟自定义editor等待真实UIKit子sheet及当前原板、值Text/明确动作和原同一板dismiss，保原取消/具体时刻和历史声音检查，详细apply拒因；不无证改生产。标准场景只缓存同设备/同App已真实解析存在的data目录，保持每次独立随机token、当前真实PID、实际画面与ACK；无可信PID的host launch明确失败、不盲重试。原全部ROI、原真录屏、状态/截止/双音、媒体门槛不降低。新增余程、短休、熄灯三张iPhone规范PNG及相应3×3负例，固定93截图fixture＋13宿主共106项，70 iPhone/12 iPad真实PNG合同，保48 App Swift源、2 Widget Swift源、45原资源，无新增素材、权限、持久字段或计时器。v1.69当时待真实构建，现实际Release已交、iPad完整通过但iPhone终态未全过；详见当前v1.69实际终局，不用旧图冒充新图或签名真机、真实硬件耗电/听感。

**v1.64.0 实际终局（build76）**：run52099912124 / Release161098171840实际Xcode27.1/Core、84+13与Release成功，官方未签名IPA 125120483字节已交付。iPad161099776753实际Debug运行成功，12/12规范图、0 capture/setup failures，真实望窗及闭眼例外fixture；iPhone首次161099776740排队取消未实际运行，单次补跑161105967808 Debug编译成功并真实运行，最终52/67规范PNG与12诊断/未验PNG、8 capture/setup failures（含末检查缺15图），artifact17975381805，未全过。原望窗纵横真原图、实际归航主页、原本地静帧pair/真黑卸载与恢复、原wind-down三个阶段及渐弱、实际到站录屏8.24秒95帧1320×2868 H264无声有证据；短停与具名站等先行阶段真发生。原睡眠新转场确有两原层固定scale及释放、唯一新海景且原状态没变，但native探针旧身份不符；下一站实际菜单/明确动作复合guard失败；原35分钟自定义未形成实际新板；标准壁炉启动有PID但宿主容器查询超时、后续Reset/Quiet-focus无可信launch PID，三图缺失而不可判定产品失败或通过。闭眼雪窗诊断图有真实隐藏读数，但同组后续转场失败仍非规范图。上述本轮精确源码质量修订不等同新原生通过。

## 1.64.0 — 2026-12-27（望窗、离站、闭眼安心；合并v1.60、v1.61、v1.63）
- **望窗时刻（v1.60）**：正常的内置离线高铁全屏实际学习/休息或受保护暂停时主动选择，原窗洞、媒体及侧轨数据保持，既有唯一读数变为座椅对侧的小型 SF Pro Rounded 真实时钟、目标和当前具名站，不另设钟或虚构进度。原44pt Pause/Resume、退出、恢复与紧凑MusicKit摘要保留，原计划展开/过滤暂隐藏并恢复，不修改偏好；quiet、较大辅助字号、非内置列车、待续程/到站或不再符合条件回原界面。原真图之后的同PID具名任务及双AV、真实截止和同方向原原生播放器/照片天气、窗洞、单读数、音乐owner、布局安全及横竖原图验收保留。
- **真正离站的短反馈（v1.61）**：明确成功出发或下一真实学习段才生成内存一次性视觉token；原状态Label原生0.12秒展开、0.28秒回落，只微小描边与缩放，不等待动画才开真实计时，不制造窗外运动、轨道进度或再播到站。普通Pause/Resume、休息、自然tick、恢复/编辑、非可见owner不触发；实际quiet/低耗/减少动效/非前景/AX大字号/望窗及已覆盖编辑抑制。真实原生测试将观察同一关键帧正值→零一次，以及隐藏出发恢复不重播、实窗横竖复原后仍一次，原两钟/声音和媒体保持。
- **闭眼时的真实声音例外（v1.63）**：闭眼状态原44pt恢复按钮只在真实等待系统恢复建议或已安全停声时显示一行低干扰说明，辅助功能读真实原因及有无取消实际定时；正常播放（包括音量设为0）、手动停声/无声或原自然结束黑幕不造提示。无新声音操作、时钟、持久偏好、联网、通知或高频动画。新严格同PID native测试通过真实两AV及真实原截止，明确fixture输入原生产暂停/安全停止路径，而非伪造硬件通知；实际待恢复时保截止、两播放器释放，安全拒恢复实际停声及取消本次截止、不伪自然完成，真实UIKit caption、关闭/恢复且原scene/music/focus不动，恢复不自动播放。
- **v1.62 站点任务换乘暂缓**：现已有学习计划中的明确当前任务关联/取消，未来下一站单独归属需求会引入跨段身份和确认；在能原子保存真实历史与任务归属且不重复当前计划操作之前，不为版本号新增此功能。

**v1.64 真实质量收口（build76，合批v1.60、v1.61、v1.63）**：本批恢复前版实际未纳入的四处DEBUG挂载/actor预检锚（不冒称上版已含）。按v1.59真机型模拟器终态收束：第二实际早停路线传入原相同两站名，故先站/短停历史和真实实际期限等旧门槛不动；首个真实渐弱trace只对该被记录的原真实截止/两AV要求旧gain正证据，第二真实闭眼自然到期独立验证。Apple官方UserDefaults argumentDomain明确命令行值覆盖应用域；移除仅两项已证有冲突的DEBUG可编辑初值argument，模拟器App启动种标准defaults，实际偏好写入、同原SceneBackdrop native owner、两轮旧照片固定scale=1挂载消失与Local实际静帧→真黑零静图/AV释放→原授权动态恢复严格不变；仍待新实测，未断言正式用户版故障根因。命名子editor等待原UIKit父sheet实际清空、同owner dismiss/文本真实插入/取消保存及原状态，扩展真实失败诊断。归航用原真实按钮挂载、请求、binding、确认cover结束、实际clear presenter、sleep stage与图片后ack同PID/token保存原receipt/真实focus/夜旅revision/声音意图等全快照；原统一日志保诊断，绝不是缺日志就放行。保48 App Swift源、2 Widget源、45原资源；不新增视频/音频/第二AV或新持久字段。固定84截图fixture＋13宿主（97项本地）及50 Swift语法、bash检查；新增严格规范67 iPhone/12 iPad原生PNG合同，所有原到站真录屏、ROI及同PID/token门槛不降低。该版后续实际结果见v1.64终局记录；没有据此宣称签名真机/音乐权限、硬件功耗或听感实测。

**v1.59.0 实际终局（build75）**：run52086574177 / Release161071625522实际Xcode27.1 Core、81+13和Release成功，官方未签名IPA 125069095字节已交付。双原生Debug编译成功；iPad161073284797实际11/11规范图、0 capture/setup failures；iPhone161073284789终态7 capture/setup failures（50/65规范图、15诊断/未验图，官方artifact17971135773），未全过。真实座位左右/清晰横竖窗景、真实到站录屏12.068秒181帧1320×2868无声均有证据；实际闭眼原PNG虽清楚隐藏读数，但后续sleep转场门失败，该同组图不提升为规范图。具体：实际淡过旧照片Mount未观测，第二实际早停路线没有传入旧期望具名站，第二独立闭眼自然截止已有停止双AV/caption之外的原黑幕正证据却误入首个已清空gain trace，命名取消旧父板等待未证子editor/取消，归航宿主统一日志等待超时（实际诊断截图已到助眠主页27:18），Local转静后quiet虽true但真诊断图仍车厢静帧、黑Mount0/staticMount1；最终15规范图缺失总验收失败。所有真实通过项保持，缺失门槛本批源代码修复/收据更严后仍须实际重新验收，不以产物或诊断图冒充通过。

## 1.59.0 — 2026-12-27（看窗、续站、闭眼休息；合并 v1.55–v1.57）
- **我的车厢视角**：原右侧座椅保持默认；明确选择左侧座椅只反射静态车内饰面、窗框及原座椅（绝不镜像窗外实拍或用户影片），窗景优先不绘制座椅。真实居中窗洞、方向正确原画、竖轨/读数/计划/两钟与音景不变，原离线列车实际适用的主页/全屏场景内一个共享44pt小菜单，静听、其他场景、B站不加载新内容。一个本地视觉偏好、零新增媒体/播放器；新增横竖同PID实际Canvas挂载、同原native AV view/layer/player或原摄影分支与同aperture，原两真实AV和两clock不变，旧灯光门槛后左座椅真PNG两侧非窗外区像素实差、无座椅/原默认同实际媒体恢复，严格证据待真原生。
- **调整还没开始的下一站**：真实正在/暂停停靠或自然完成等待且紧接实际未开始学习站时，可在既有小Menu明确±5/10分钟（1–180）。仅当前旅途一项未来学段计划变，自己的原站名、目标、全部原已完成/当前段、当前截止与历史任务、原保存出发方案不变；真实到期先核，旧菜单拒绝。原非终点实际回执仅在确切验证同一授权改动后重新绑定，原完成日期、时长和目标不改；本地旧Codable形状不改、备份冻结副本，绝不自动出发。真实原短停图与旧证据之后，独立真实具名任务和双AV/夜旅，实际全屏Menu同owner动作2→7分钟、拒旧操作，另一次明确离站才获得真实420秒期限、原历史和声景不变。
- **暂时闭眼，不再盯着倒计时**：正常助眠全屏原场景Menu里明确进入，也可长按原眼睛按钮（原一键纯净保留），仅真实活跃助眠且原安全Stop可用；一次cover短暂状态，无新持久键/时钟。真正卸载大数字ClockFace、周期TimelineView、呼吸环和普通dock；原窗景、静景/静听/原适时渐暗、两真实时钟/声音、MusicKit原UI owner及紧凑音乐摘要不改变，保44pt退出/恢复和真实Stop。原自然结束黑幕优先，明确恢复原之前正常/纯净读数、不再开声；未启用黑幕时直到主动恢复保持不显示大数字。双端新增真正闭眼PNG与同PID原实际clock/periodic移除、原scene和music owner同身份、真实双AV/deadline/revision和独立focus不变，严格一次宿主失败才复验重拍；原截图及真实winddown三阶段之后，另一次实际1分钟生产启动/闭眼/真实自然截止与旧Stop拒绝/明确恢复静态读数的同PID证据。未宣称全部渲染停止或硬件电耗/物理听感。

v1.58只做候选真实源码/调用/类型预检，未因版本号增加产品功能。v1.59按v1.54.1实际双端Debug失败精确修复一处后缀解析：明确原3项String array、仅真实train append原6项，原同PID完整证据不减。候选另把新Canvas和Menu DEBUG onAppear实际挂载owner与同owner更新绑定、回调明确MainActor。全50 Swift源/测试审阅未见其它同类无空格行末运算符；真实下次Xcode/Debug为准。保48 App Swift源、2 Widget源、45原资源，只有列车视角一新本地视觉偏好，闭眼与下一站编辑不新增持久字段；固定81+13及规范65 iPhone/11 iPad真图、真实原到站录屏、原ROI及同PID/token全门槛。v1.59.0 build75后来实际Release/Core成功并交付IPA，iPad实际11/11通过，iPhone实际50/65与7失败，详细终局及修订见当前v1.64质量记录。

前版实际终局：v1.54.1 build74真实Xcode27.1 Release/Core和76+13固定测试成功，已交付未签名IPA。run52081167403官方实际Release job161049948965日志确认IPA125034371字节、原资源122239713字节；官方ZIP artifact17965390808，125047098字节，SHA256 e0b5511ccf6d0246e8d298635ac11f906696971ae07eca87aa147364b02bdb41。首次双原生sim在队列取消，未实际执行；仅一次重跑iPhone161049895536/iPad161049895277，二者实际进入Xcode27.1 Debug编译，都因WorkspacePreviewDriver.swift:1001:95的换行“+ is not a postfix unary operator”失败，未真正启动原生smoke或取得规范截图；两个小型日志/诊断artifact不代表真实画面通过。v1.59仅修正已确证的DEBUG数组构造，保同PID三项真实雨林及六项列车geometry/route证据原顺序和所有真实门槛。

## 1.54.1 — 2026-12-27（站名CSV隐私测试类型修复，build74）
- v1.54.0 Xcode27.1 Core实编译失败：`Data.contains(String)` 类型错误（run52079560580 / job161032825063；模拟器161035355005跳过），没有该版新IPA或原生截图。
- 仅将实际CSV Data严格UTF-8解码为String（无效即失败），保原私密站名不存在断言并验证第二个私密站名；不改生产代码、测试目标或真原生门槛。保build74。真实Release/Core如后述成功，双模拟器首次队列取消、唯一重跑实际Debug编译失败，没有规范原生截图。

## 1.54.0 — 2026-12-27（有自己的站名，也有自己的夜晚；合并 v1.50、v1.51、v1.53）
- **给自己的专注旅途命名站点**：原2–4站编辑器内可选折叠站名，最多24字符且限UTF-8字节、非法控制/换行拒绝，全空归旧nil，旧Codable/本地备份继续兼容且非法数据拒绝。实际明确保存才记住路线；原站数/时长/真实停靠、目标、学习记录与单一clock不变，读数只突出真实当前和下一站，仍显示站序，宽屏不把长名塞满小站；私密名称不进入Live Activity、通知或CSV。原生真实输入取消/保存、实际旧路线/时钟/声音不变，真实当前等待/停靠/下一学习站的同PID Text确认。
- **抵达之后，主动再专注一小段**：正常全屏真实自然终点现有低优先行提供明确开始5/10/15分钟选项，打开不启动，保原再次出发、换目的地、归航。真实到站原任务ID与名称/明确目标仅内存快照；旧任务改名/完成/删除/改选，旧receipt或session均拒绝复用，不偷偷转移归属。沿现有FocusDepartureIntent与原StudyStore单计时器开启新single倒计时，原历史/任务和另一助眠绝对截止、双AV/原声音不改变；旧真录屏/旧边界先验后同PID真实菜单及新300秒截止、拒旧重复。
- **下次新助眠，柔和起声**：原结束渐弱Menu内一个可选默认关闭的8秒设置；仅用户明确全新idle有定时助眠捕获该偏好，未播放/仅改设置不会开声，已经播放/等待恢复加定时不重启。真实原deadline-duration推导开始，现有AV gain ramp取实际8秒entry与原exit较小值，原唯一sleepTask只在这8秒早阶段有界≤1秒且原边界最终tick，随后恢复既有频率，原硬截止、停止/取消、原输出授权/中断、双声及Apple Music不改变；渐入阶段不称稳定或允许截止调整。Core真数学/重叠和零音量，原实际原生先验后实际两个AV目标命令/身份、原截止、既有双声新挂定时不重入、显式立即停声严格证明。没有测量物理听感或硬件功耗。
- **v1.52 独立窗景记忆延期**：实际源码中共享scene.v1同时用于声音跟随、保存窗景和既有本地/B站异步授权；不在未经完整隔离及实际原生验证的情况下添加可能自动加载已存媒体或暗改音源的快捷字段。后续进行显式离线原景选择与原授权/声音隔离的安全分阶段设计。

v1.54 quality 按v1.49真实终局：床边音量单一native sheet(item)请求身份、真实UIKit窗口和Text/Slider双AV严格确认，真实首失败细化并保留，不改变实际音频功能；全屏计划以实际弱owning UIWindow和该scene/app真实foreground为主、同原cover/modal/状态严格，不把旧SwiftUI环境值或其他活跃窗口当权限。Local movie纯黑保同一空host而非父分支重建，黑分支先于授权文件解析、无cabin/媒体，静图0/AV0/真黑严格并在失败时真实同PID诊断截图，未声称旧实际画面已确认。Sleeping淡出原scale/时长不变，真实native cached Image与根的独立非零window挂载及卸载证据、具体失败字段。横向两种雨林用原真实first-frame/poster/geometry/车厢实际route证据同PID/token、真实同层player及有限一次宿主截图错误复验重拍，原真实hold/ROI/夜灯、录屏和旧marker保留。保48 App Swift源、2 Widget源、45资源，新增默认关闭的柔和起声单项本地偏好；全部原严格76+13、62+10规范PNG与实际原到站录屏、ROI及同PID/token门槛不放松。v1.54.0 build74实际进入Xcode27.1 Core，但站名隐私测试误对Data调用contains(String)导致编译停止（run52079560580 / job161032825063；模拟器161035355005跳过），无该版新IPA/真图。v1.54.1保留build74，仅修正测试：必须有效UTF-8解码真实CSV并核验两私密站名均不存在；生产源码和全部严格76+13、62+10及原录屏不变。v1.54.1 build74真实Xcode27.1 Release/Core和76+13固定测试成功，已交付未签名IPA。run52081167403官方实际Release job161049948965日志确认IPA125034371字节、原资源122239713字节；官方ZIP artifact17965390808，125047098字节，SHA256 e0b5511ccf6d0246e8d298635ac11f906696971ae07eca87aa147364b02bdb41。首次双原生sim在队列取消，未实际执行；仅一次重跑iPhone161049895536/iPad161049895277，二者实际进入Xcode27.1 Debug编译，都因WorkspacePreviewDriver.swift:1001:95的换行“+ is not a postfix unary operator”失败，未真正启动原生smoke或取得规范截图；两个小型日志/诊断artifact不代表真实画面通过。v1.59仅修正已确证的DEBUG数组构造，保同PID三项真实雨林及六项列车geometry/route证据原顺序和所有真实门槛。

前版真实结果：v1.49.0 build73 真实 Xcode27.1 Release/Core 和76+13成功（run52072675900，build161010859699），已交付官方核验未签名IPA124968810字节，SHA256 dc7788578b11f881aa3e9ee161e5113307bd292a67fead67c511c3e8bb88152f，官方ZIP17961227423，原资源122239713字节不变。实际Debug双端均运行但未完整通过：iPhone161012380235真实48/62规范图、10 capture/setup失败，iPad161012380194真实8/10规范图、3失败。iPhone实际快速添加前置owner的旧环境active=false、其他具体owner字段真；原两张几何图未成为规范图。真实bedroom、pure、床边音量先验后助眠旧照片fade复合证据拒绝，具体字段未知。真local两静帧及AV释放后黑0/静图1，未拍到实际切黑画面，不能推断真实用户黑窗内容。独立rain及train landscape实际原first-frame/poster/safe geometry/rail marker存在，前者宿主截图失败无文件，后者宿主窄log query超时，均未获真规范图。iPad真实原独立sleep和截止/双声及主图接受，后active bedside复合拒绝，具体字段未知。真实iPad独立夜窗规范图与focus/audio/cutoff保持、iPhone三阶段winddown真实自然截止及普通树卸载/恢复、真实v147调整停声并复原及旧等截止revision取消拒、真零master保持原双音与截止、独立雨林portrait双图和13.02秒186帧真静音到站录屏（1320×2868）均取得。官方双ZIP及原图校验；不冒称完整双端、真实签名设备、物理听感或电耗实测。

## 1.49.0 — 2026-12-27（夜幕真正落下；合并 v1.45–v1.48）
- **真正关灯**：自然结束且原明确启用黑幕时，实际移除背景媒体、车窗/卧室、普通倒计时和可见音乐条，黑幕仅保原轻触恢复；保持原全屏与已打开的音乐/音景native presenter owner、独立focus和MusicKit用户意图，绝不自动开启。原三阶段实际自然截止/停止/黑图/恢复，实际Scene/Readout/Music可见挂载从1→0→1、同一个音乐呈现owner全程不变的严格同PID门槛；尚不承诺硬件耗电下降。
- **床边音量**：正常助眠全屏现有折叠行加入44pt的真实设定音量入口，现有同一master slider放入短native sheet，移除重复展开slider；零设定不自动停止/开始、未播放时不唤醒声音，原独立音源、两实际player、停声截止、Apple Music均不被音量编辑改变；真实原生sheet挂载/0/恢复与真实两player或idle证明，纯净/黑幕不新增可见按钮。
- **只调整本次停声**：仅实际正在稳定播放的定时、尚未进入任何当前/目标渐弱渐暗自动静听阶段，现有展开停声区给明确−5/+5/+10分钟和本地目标时刻。保原真实开始与唯一绝对截止、原1–180分钟边界、双音音量/来源/原默认与另一钟；先自然到期核对，旧owner/配置/revision/播放输出不符拒绝。旧Stop、调整、Cancel-only即使恢复完全相同旧deadline仍拒旧revision；fresh取消仍保声音。原真实同PID时间线、两原player、改动及恢复、自然截止和旧意图门槛。
- **睡前窗景淡过，不前冲**：原0.52秒旧缓存照片淡出保留，助眠不再额外缩放，Focus原轻微1.018不变；原动态视频单decoder/原合法素材、静听/静景/Reduce Motion/低耗门槛保持。新实际两次旧照片挂载、scale=1及真实消失的同PID证据，不改变原明确用户选择声音行为。

v1.49候选针对v1.44真终局质量收口：原四项实质切片外，仅用真实Dashboard cover Binding作为全屏计划操作owner并细分快速添加前置拒绝、保真实native输入/取消/保存及两钟双声；所有孤立夜窗DEBUG先真实启动长独立focus、原严格状态不减；独立雨林真mounted同PID/token有限一次实际截图宿主失败复验与重拍、210秒有限窗口、原2图和双侧ROI全保；本地静图/黑窗改DEBUG原生UIKit child window与实际非零几何的独立生命周期证据，不改变产品静听渲染或把旧失败猜作已确认问题，仍实际要求真黑挂载、静图及AV移除和合法原文件恢复。原48 App Swift源、2 Widget源、45合法资源和已有持久键不变；保76+13及iPhone62/iPad10全部规范原图、原严格真实到站录屏和同PID/token/ROI门槛。v1.49.0 build73 真实 Xcode27.1 Release/Core 和76+13成功（run52072675900，build161010859699），已交付官方核验未签名IPA124968810字节，SHA256 dc7788578b11f881aa3e9ee161e5113307bd292a67fead67c511c3e8bb88152f，官方ZIP17961227423，原资源122239713字节不变。实际Debug双端均运行但未完整通过：iPhone161012380235真实48/62规范图、10 capture/setup失败，iPad161012380194真实8/10规范图、3失败。iPhone实际快速添加前置owner的旧环境active=false、其他具体owner字段真；原两张几何图未成为规范图。真实bedroom、pure、床边音量先验后助眠旧照片fade复合证据拒绝，具体字段未知。真local两静帧及AV释放后黑0/静图1，未拍到实际切黑画面，不能推断真实用户黑窗内容。独立rain及train landscape实际原first-frame/poster/safe geometry/rail marker存在，前者宿主截图失败无文件，后者宿主窄log query超时，均未获真规范图。iPad真实原独立sleep和截止/双声及主图接受，后active bedside复合拒绝，具体字段未知。真实iPad独立夜窗规范图与focus/audio/cutoff保持、iPhone三阶段winddown真实自然截止及普通树卸载/恢复、真实v147调整停声并复原及旧等截止revision取消拒、真零master保持原双音与截止、独立雨林portrait双图和13.02秒186帧真静音到站录屏（1320×2868）均取得。官方双ZIP及原图校验；不冒称完整双端、真实签名设备、物理听感或电耗实测。

前代真实结果：v1.44.0（build72）真实 Xcode27.1 Release/Core 及76+13通过（run52066707095，build160991884170）；已实际交付未签名IPA 124936069 字节、SHA256 1845171880c2cddfbb9bb06bb91d8c1f2fa44a1f10a751968d63452053387713，资源122239713字节不变。真实 native Debug 双端均运行但未全过：iPhone160993396909 56/62规范原图、6 capture/setup失败（真实计划横竖与筛选通过，但quick-add owner/双声复合前置拒绝，故2图未成为规范图；独立雨林原照片/天气真实挂载后宿主45s截图超时，缺2图；本地真静帧两图和原AV释放通过，但随后黑窗/静图挂载证据拒绝，2图未成为规范图，无实际黑窗诊断图）；iPad160993396968 9/10规范原图、2 capture/setup失败（夜窗实黑、声音请求与截止保持，但独立focus未保持运行且改变，拒绝该图）。官方原图与ZIP实际校验；iPhone真静音到站录屏1320×2868、11.498333秒、181帧，原standard ocean、night-window-home规范图恢复。不是完整双端成功，也未实测物理音频听感、设备功耗或签名安装。

## 1.44.0 — 2026-12-27（不必离开自己的座位；合并 v1.40–v1.42）
- **同一次窗边计划，不因横竖屏丢失**：实际全屏只持有一份短暂可见意图和筛选，首次测量沿用原宽屏偏好或窄屏关闭默认，明确打开、关闭及选择范围在本次任意几何变化中留存；纯净只暂隐藏，复原原选择。只用户明确宽屏操作写原宽屏偏好，无新持久键；原任务打勾、计时、声音和MusicKit不改。真实旧沉浸图ACK后，实际iPhone横屏宽度阈值/同一个原选择和实际单挂载计划、stage与音乐安全区互不覆盖；有旧宽默认故意不一致、真实纯净复原、明确宽关闭跨真portrait仍关、原筛选和两个独立真实状态保留；新横PNG及负例待实际验证。
- **不离开旅途，随手添加作业**：仅已展开辅助计划时一个原生44pt小加号。真实稳定全屏root持有短暂草稿ID，原生单输入和明确添加/取消，切空间、后台、退出、纯净或关闭计划撤销旧请求；原StudyStore共享标题校验，未设截止/估时不猜、未来筛选不跳，当前目的地和任务归属、学习历史、专注/助眠与声音不被添加动作改动。原计划几何与图先验之后，独立真实两钟/两AV的原生文字输入、明确取消与明确添加、旧ID拒重复及原场景状态同PID门槛；不声称已实际强制转屏原生添加sheet本身。
- **真实的混音设定**：原一个比例区只显示实际配置主/叠层的互补增益比例，0、近0、近满和未知准确；单源不假报比重，顶原音源tiles继续显示实际播放/等待恢复/下次选择，配置与实际不一致有清晰说明，不把设定当实际响度。原引擎/声音/音量/真实截止、原滑杆和明确选择不改变。原真实混音成功/停止后追加真实双声音与独立实际睡眠，read-only替代visual参数（不偷换实际场景或音源）证实际原两录音和配置不同、真实原hold途径待恢复无player和原配置保留、恢复原无声显示；不冒称物理音量或真实硬件。
- v1.43：无确证新实图或真实媒体/资源缺陷，延期不盲改。v1.40–v1.42静态审查未发现确证需额外修订的参数次序或生命周期错误；仍需真实Core/Debug/原图验收，语法不是编译。
- v1.44：v1.44.0（build72）是基于v1.39.2已真实交付和双端终态证据后的独立合批，包含v1.40–v1.42三项实质体验，v1.43当前无确证新视觉/媒体问题而延期，v1.44质量收口。原48 App Swift源、2 Widget源、45资源、用户原合法媒体和既有持久键保持；原v1.39.2实际74固定验证器+13宿主、iPhone61/iPad10规范原PNG全保，本批再加一张真实沉浸计划横屏原图和两条独立缺图/错误方向验证，预期76+13及真实iPhone62/iPad10、全旧有界录屏与native receipt/动态静态ROI严门槛。v1.44.0（build72）真实 Xcode27.1 Release/Core 及76+13通过（run52066707095，build160991884170）；已实际交付未签名IPA 124936069 字节、SHA256 1845171880c2cddfbb9bb06bb91d8c1f2fa44a1f10a751968d63452053387713，资源122239713字节不变。真实 native Debug 双端均运行但未全过：iPhone160993396909 56/62规范原图、6 capture/setup失败（真实计划横竖与筛选通过，但quick-add owner/双声复合前置拒绝，故2图未成为规范图；独立雨林原照片/天气真实挂载后宿主45s截图超时，缺2图；本地真静帧两图和原AV释放通过，但随后黑窗/静图挂载证据拒绝，2图未成为规范图，无实际黑窗诊断图）；iPad160993396968 9/10规范原图、2 capture/setup失败（夜窗实黑、声音请求与截止保持，但独立focus未保持运行且改变，拒绝该图）。官方原图与ZIP实际校验；iPhone真静音到站录屏1320×2868、11.498333秒、181帧，原standard ocean、night-window-home规范图恢复。不是完整双端成功，也未实测物理音频听感、设备功耗或签名安装。 本批v1.44质量收口只按v1.39.2真证据：本地静帧与黑窗实际独立挂载ID记账，过时图像回调不能覆盖真正黑树证据，保原实际媒体安全、静态双图和真卸载/原文件动态恢复，失败分字段；独立首页夜窗DEBUG先建立真实长期focus与双声音、当前真实绝对截止及实际黑树、同PID真PNG后验，不将旧组合失败猜作某字段；四standard HEVC原视频实际首帧、可见原生AV层/player/文件/静音身份和画面ACK，host失败只一次原PID重新确认重拍，原日志继续输出并诊断。原全屏夜窗与iPad合同保留，无新规范图或媒体。v1.44前72产品精确锚在官方e78dfe9全部重放，本地原76+13已实际通过；真实Release已经交付；双端完整规范验收如上未全过。
- 前版实证（待正式重基）：v1.39.0（build71）正式a0c7fc73c9454cd2b091cdd89b3fe2d41e7c3f62，本地74+13通过，原run52056482992实际Xcode Core测试变量重复编译失败，无IPA。v1.39.1同build热修后run52059837165/job160970112812真实Core/74+13通过，其后实际iOS编译因AVURLAssetShouldSupportAliasDataReferencesKey不可用失败，sim跳过。v1.39.2（build71）正式main e78dfe9cbbbe93d112f6a0d46b8f09f4312cb854，仅移除不可用macOS选项并保真实forbidAll/授权/受保护内容限制，无外部媒体fallback；run52060420704真实Release160971924818成功，Xcode27.1/SDK27.1/DTXcode2710、真实Core及74+13通过。已实际交付124895828字节未签名IPA SHA256 6f236045c52f445732c598029ad9524292851d78a62cfe9d2dcab84c694bbe09，主App+Widget 1.39.2/71、ARM64、无profile；官方artifact17956770121 ZIP124910563字节 SHA256 17575ad6e2677f8c8c377cc35c41e38e5f57aa2fe9c99d9c63f84ae29c318894，完整核验。iPad160973226537真实SUCCESS、10/10规范原PNG、0失败；官方artifact17957810204 ZIP59538929字节 SHA256 e4dd4d4144549cd23967acc133ce8a4ad9f8da029c69715a807f3072dd9ca03f 已实际核SHA/CRC/PIL。iPhone160973226545真实Debug和实际原生执行终态FAILURE，6 capture/setup失败、57/61规范PNG，另2张静景未验及1张诊断图；官方artifact17957838846 ZIP217584235字节 SHA256 53dd9e9d260188ec6f5e5b6818e38f917a21b0923e714b5605f7dc51e7cbe858，完整核验。真实卧室新横屏窗洞/原生视频与读数几何、书签横竖/静听/缩短停靠、全屏夜窗8收据与恢复、单段草稿、新当地时刻及其余实际成功图有确证；原到站录屏实际silent H264，11.328333秒/114帧/1320×2868重新核验。缺4张规范图：night-window-home、standard-ocean、local-movie-still及second。PID23110真实黑树挂载并有01:24仍活动黑屏诊断图，但原复合状态拒绝，具体失败维度未知；PID38832海景宿主45秒xcrun截图及最终日志缺失，不宣称原生首帧通过；PID51033真实自备本地影片事务/fit-fill同一原player/layer、实际静帧解码及同帧完整→填满、原两帧严格差异验证及ACK已实成，随后黑窗卸载组合谓词拒绝，完整静景组和动态恢复未通过，两张未验图不计正式。iPhone非完整通过，最近完整双端仍v0.73.2，不把旧图或诊断图代替本次未通过状态；真实签名设备、授权Apple Music、物理听感/耗电仍待验证。
- 原创路线见 [不必离开自己的座位](Docs/SeatContinuityRoadmap.md)。

## 1.39.2 — 2026-12-27（真实iOS SDK本地静帧编译修复）
- v1.39.1正式main d9c2873e8d696dcabfb70127ee2be9a4c19d98e7，run52059837165/job160970112812实际Xcode27.1/SDK27.1，真正74个固定截图验证器、13个宿主用例及Core FocusSession/SleepTimer/StudyTask/Music playback/backup全部实际通过（2026-12-27 05:01:17 UTC）；其后实际iOS Release编译在App/UI/RainVideoBackdrop.swift:378:13失败，原因AVURLAssetShouldSupportAliasDataReferencesKey在iOS不可用，sim160971190205 skipped，无新IPA或实际原生图。v1.39.2（build71）只移除新增本地静帧解码器的不可用macOS别名选项；Apple官方AVAssetReferenceRestrictions.forbidAll只允许当前容器内部媒体，AVURLAssetReferenceRestrictionsKey对已解析别名和URL引用同样执行限制，禁止类型会导致实际资产属性加载失败（https://developer.apple.com/documentation/avfoundation/avassetreferencerestrictions 、https://developer.apple.com/documentation/avfoundation/avurlassetshouldsupportaliasdatareferenceskey 、https://developer.apple.com/documentation/avfoundation/avurlassetreferencerestrictionskey）。保持实际isFileURL及授权所有者、.forbidAll选项和实际referenceRestrictions硬校验、受保护内容拒绝、有界取消和原静态回退，不引入外部引用或网络，不改原用户媒体、生产计时/声音、任何验收。原未成功产包，沿用build71，四配置1.39.2/71。该热修随后真实Release/Core成功并交付v1.39.2未签名IPA124895828字节；实际iPad 10/10全过、iPhone 57/61图与6失败，完整双端未全过，具体正式run52060420704终态见v1.44前版实证；不冒称实际签名设备、物理听感或功耗通过。

## 1.39.1 — 2026-12-27（真实Core局部变量编译修复）
- v1.39.0（build71）正式main a0c7fc73c9454cd2b091cdd89b3fe2d41e7c3f62、tree ca7cce292abd13c0859b591e223f10edbc712cb0，27/27远端文本逐字核验、50项Swift语法与shell、74固定截图验证器及13宿主本地实际通过。实际run52056482992首Release从队列取消，原授权一次重试真实进入Xcode27.1/SDK27.1，build160965884412在Tests/FocusSessionChecks.swift:2882的Core编译失败：局部midnight与同main第1548行变量重复声明；实际simulator160966624069 skipped，无v1.39.0 Release IPA或新原生图，不称实际Core完成。v1.39.1（build71）仅重命名新增当地时刻参考用例中的局部变量及原断言引用、保原真实输入/两个边界断言和全部生产源码；原未成功产包，沿用build71，四配置1.39.1/71。v1.39.1正式main d9c2873e8d696dcabfb70127ee2be9a4c19d98e7，run52059837165/job160970112812实际Xcode27.1/SDK27.1，真正74个固定截图验证器、13个宿主用例及Core FocusSession/SleepTimer/StudyTask/Music playback/backup全部实际通过（2026-12-27 05:01:17 UTC）；其后实际iOS Release编译在App/UI/RainVideoBackdrop.swift:378:13失败，原因AVURLAssetShouldSupportAliasDataReferencesKey在iOS不可用，sim160971190205 skipped，无新IPA或实际原生图。v1.39.2（build71）只移除新增本地静帧解码器的不可用macOS别名选项；Apple官方AVAssetReferenceRestrictions.forbidAll只允许当前容器内部媒体，AVURLAssetReferenceRestrictionsKey对已解析别名和URL引用同样执行限制，禁止类型会导致实际资产属性加载失败（https://developer.apple.com/documentation/avfoundation/avassetreferencerestrictions 、https://developer.apple.com/documentation/avfoundation/avurlassetshouldsupportaliasdatareferenceskey 、https://developer.apple.com/documentation/avfoundation/avurlassetreferencerestrictionskey）。保持实际isFileURL及授权所有者、.forbidAll选项和实际referenceRestrictions硬校验、受保护内容拒绝、有界取消和原静态回退，不引入外部引用或网络，不改原用户媒体、生产计时/声音、任何验收。原未成功产包，沿用build71，四配置1.39.2/71。该热修随后真实Release/Core成功并交付v1.39.2未签名IPA124895828字节；实际iPad 10/10全过、iPhone 57/61图与6失败，完整双端未全过，具体正式run52060420704终态见v1.44前版实证；不冒称实际签名设备、物理听感或功耗通过。

## 1.39.0 — 2026-12-27（窗与声音，各自安静；合并 v1.35–v1.38）
- **自己的影片也能静景**：合法用户App副本的实际原生早期代表帧，以原宽高、现fit/fill及列车窗洞展示；优先真实静态 frame、未就绪/资源压力回原内置照片，非假装冻结离开时瞬间。只在可见本地选择异步取有界像素和有界时间，禁外部引用/受保护帧、内存警告/静听/后台即卸载，无新文件、权限、视频或音频请求；原真实计时、音景与本人原件不动。实际同PID待验证一个AV释放、原生静帧/同帧fit-fill、两张静图安全ROI、静听卸载与动态返回。
- **只用收藏自然声**：原收藏单一“仅使用”菜单分原窗景/自然声两项，仅选合法内置主/叠音及混音，保持实际原窗景、总音量、渐弱、截止、原专注和其他音乐；无声只设置下一次拟声音，待恢复无player不自行恢复，已播放仅原真实请求与原已验证输出可显式交叉淡化，旧owner、音频身份、会话截止/回执及实际收藏变更拒绝。原完整组合及显式恢复跟随不变。
- **按今日时刻准备整分钟**：原自定义单段中的原生可选今日时刻只计算真实剩余整分钟，1–240、同日、明确时区及无歧义/跨时钟变化；实际应用/出发前再次核对，过期不自动改时长或启动。它不是闹钟；暂停会推迟实际抵达，唯一原FocusSession仍通过明确出发才运行真实倒计时。
- **到站回执明确时长归属**：实际多站末站回执明确“末站专注”，中站“本站专注”，停靠“本次停靠”；真实已有记录才是学习总量，不把末站分钟当全程。普通倒计时/番茄、真实终点和VoiceOver一致，原记录不变。
- v1.39：v1.39.0（build71）是基于v1.34.1同树正式源码的独立合批，包含v1.35–v1.38四项实质能力及按前版真机型证据质量收口；原48 App Swift源、2 Widget源、45资源预期不变，不加媒体或持久键。保全部原真实iPhone59/iPad10、69+13、短受控录屏及原严格native状态，本批再增加两个真实本地影片静帧截图、五条固定验证器用例，目标74+13及真实iPhone61/iPad10。新本地静帧、选择性音景、当地时刻参考及末站措辞均属于现有真实单时钟和场景/音频机制；该版实际Core出现局部变量重名编译错误，见下方实证；热修真实Xcode/Core与双端正式验收、签名设备、真实硬件听感/耗电仍须核验，未宣称本版IPA或新原图。 v1.39质量收口仅针对真实已证实：卧室内嵌雪窗关闭子场景的safe area扩展，不改变窗洞/同一原player或严格几何误差；原生单段草稿重开等待真实onDismiss、DEBUG请求唯一身份、原35/40和当地时刻严格核对；iPhone多站每个原真实业务/原生输入/挂载/确认marker保留并附精确本PID/token收据，原1分钟停靠必须实际截止前截图ACK，提前续站图后核原状态；静听原黑树和真实两钟/声音状态重新佐证后只允许一次有界同PID重拍，原黑图检查不减。原完整到站录屏、换目的地、夜窗、iPad全部严门槛、原媒体/资源不变；原生质量修订尚未实际执行，待热修真正Release/双端验收。 v1.39.0（build71）正式main a0c7fc73c9454cd2b091cdd89b3fe2d41e7c3f62、tree ca7cce292abd13c0859b591e223f10edbc712cb0，27/27远端文本逐字核验、50项Swift语法与shell、74固定截图验证器及13宿主本地实际通过。实际run52056482992首Release从队列取消，原授权一次重试真实进入Xcode27.1/SDK27.1，build160965884412在Tests/FocusSessionChecks.swift:2882的Core编译失败：局部midnight与同main第1548行变量重复声明；实际simulator160966624069 skipped，无v1.39.0 Release IPA或新原生图，不称实际Core完成。v1.39.1（build71）仅重命名新增当地时刻参考用例中的局部变量及原断言引用、保原真实输入/两个边界断言和全部生产源码；原未成功产包，沿用build71，四配置1.39.1/71。v1.39.1正式main d9c2873e8d696dcabfb70127ee2be9a4c19d98e7，run52059837165/job160970112812实际Xcode27.1/SDK27.1，真正74个固定截图验证器、13个宿主用例及Core FocusSession/SleepTimer/StudyTask/Music playback/backup全部实际通过（2026-12-27 05:01:17 UTC）；其后实际iOS Release编译在App/UI/RainVideoBackdrop.swift:378:13失败，原因AVURLAssetShouldSupportAliasDataReferencesKey在iOS不可用，sim160971190205 skipped，无新IPA或实际原生图。v1.39.2（build71）只移除新增本地静帧解码器的不可用macOS别名选项；Apple官方AVAssetReferenceRestrictions.forbidAll只允许当前容器内部媒体，AVURLAssetReferenceRestrictionsKey对已解析别名和URL引用同样执行限制，禁止类型会导致实际资产属性加载失败（https://developer.apple.com/documentation/avfoundation/avassetreferencerestrictions 、https://developer.apple.com/documentation/avfoundation/avurlassetshouldsupportaliasdatareferenceskey 、https://developer.apple.com/documentation/avfoundation/avurlassetreferencerestrictionskey）。保持实际isFileURL及授权所有者、.forbidAll选项和实际referenceRestrictions硬校验、受保护内容拒绝、有界取消和原静态回退，不引入外部引用或网络，不改原用户媒体、生产计时/声音、任何验收。原未成功产包，沿用build71，四配置1.39.2/71。该热修随后真实Release/Core成功并交付v1.39.2未签名IPA124895828字节；实际iPad 10/10全过、iPhone 57/61图与6失败，完整双端未全过，具体正式run52060420704终态见v1.44前版实证；不冒称实际签名设备、物理听感或功耗通过。
- 前版实证（待正式重基）：v1.34.1（build70）正式修复原v1.34.0 Core辅助函数参数顺序错误（原run52048489126/Release160933646084真实Xcode27.1 Core失败，无IPA）。正式热修533f8eecbf25bcdd7813dcbe9e1028e4ba4a946b、同树完整验收提交f3aa09b6b5048ff74bb603a7cc66d336dbbdbdba，均为tree e381641ce239978b7cfcbd20b7366bb5e4ef8688。真实Xcode27.1 Release/Core job160935450193成功，已交付124819914字节未签名IPA；同树完整run52049647397 Release160937402909实际成功，iPad160939018699从队列取消（steps null，无Debug或新图），iPhone160939018718真实完成Debug和模拟器但终态FAILURE，6 capture/setup failures，48/59规范PNG、另5张诊断或未验PNG。官方artifact17953024303 ZIP204568425字节 SHA256 e47457a6b1d97ae40f34f8adb3fe7eb244af0397e866b7aab3ad47db3cbb6c7a，SHA/CRC/PIL已核验。原生卧室PID17750纵屏正确，横屏同一实际原player/layer/UIView及读数/控件分离，但实际AV宽459pt与窗洞439.76pt不符，严格拒绝；完整新卧室和助眠图组未通过。PID20372实际原生书签输入、横屏及回纵屏均通过，晚上传的实际日志证实真实停靠03:49:24.478已开始、原历史不变，宿主窄查询25/25/3秒超时，未获实际停靠和缩短图。PID31728原真实目标、计划剩余、关联及35分钟应用通过，第二次实际40分钟取消门槛拒绝，未能确定是草稿还是原生sheet转场未完成，不宣称取消通过。PID43530真实静听黑树和原状态已验证，宿主xcrun截图45秒超时无图。PID23541真实自动夜窗、恢复与完整收据通过；PID34185到站后换目的地、取消和原双音/两钟完整8收据通过。真正到站录屏23,175,444字节、12.75秒、211帧、1320×2868，独立ffprobe核验通过。原窗景收藏、票卡、动态雨/列车、本地媒体等真实已有门槛均有成功证据；不宣称整体通过或iPad新验收。此前v1.29 iPad真10/10成功、iPhone部分失败，最近完整双端仍v0.73.2；本批待新原生验收、实际签名设备和物理听感。
- 原创路线见 [窗与声音，各自安静](Docs/WindowSoundRoadmap.md)。

## 1.34.1 — 2026-12-27（真实Core编译修复）
- v1.34.1（build70）仅作上述实际Swift Core编译修订：按真实辅助函数声明顺序调用 cover、after、editor，原“有新编辑器阻止旧目的地请求”的 false 断言及其全部输入/生产逻辑不变。未成功产出 v1.34.0 IPA，因此同批构建号70保留，四配置1.34.1/70；后续v1.35起的候选未合入。保原48 App Swift源、2 Widget源、45资源，真实69+13、iPhone59/iPad10规范原图、原录屏7–21秒及全部旧新增真实收据严门槛，后续真实Xcode27.1 Release/Core已成功并交付124819914字节未签名IPA；同树完整native run52049647397的iPhone真实Debug部分失败、iPad排队取消，具体实证见本版上方 v1.39 前版实证。

## 1.34.0 — 2026-12-27（每段旅途都是自己的；合并 v1.30–v1.33）
- v1.30：原目标出发台一次性1–240分钟精确自定义，本次单段不保存票卡，原实际任务归属与必要确认、真截止优先；原native board+原实际ticket case验证选择/取消、真实35分钟新段与真实history/两原声音，新增同PID真实收据。
- v1.31：真实正常全屏终点次级“换目的地”，同真实receipt/session/owner与实际cover结束、UIKit presenter清空才打开原出发台，无自动开始。原到站截图和必需短录屏之后实际打开/取消原板，原真实历史与两真实音源和截止守恒，恢复测试原无声后再执行原任务边界。
- v1.32：原收藏卡仅窗景恢复已合法内置画面字段，不应用原组合声音、夜旅或暗度参数；实际跟随原声独立（playing/pending/idle拟源），已独立声保留；外部雨选择不隐式开启或替换、旧收藏/实际声音及新截止拒旧意图。实际同PID原收藏验证和真实界面正例。
- v1.33：现归属菜单仅真实任务有效计划估时减原已有实际专注记录，非运行且正1–240分钟才可一键准备，不表示完成或启动。真实旧估时/会话/receipt/草稿过期拒，实际40分钟草稿/真实UI/恢复原25收据保原所有旧图。
- v1.34：v1.34.0（build70）合批v1.30–v1.33四实质体验切片及v1.34按v1.29真实设备证据质量收口。仍48 App Swift源、2 Widget源引用、45原资源及四配置1.34.0/70；保69原固定截图验证器+13宿主、全部真实iPhone59/iPad10原图、原短到站有界实际录屏、原动态/静态/夜色与所有严格native状态、同PID/本轮token收据。只在原夜旅host截图超时时同PID/token实际双音/原截止/已挂载原雪场景重新核对后一次有界捕获，原照片ACK和后续全部状态仍验；iPhone自动夜窗真实黑分支与恢复原场景的原生收据替代窄宿主日志单点，原真实双声音、两钟和两张图逐项证明，明确原图ACK后才恢复。原到站录屏只增加4秒有界command启动余量，仍严格真实7–21秒/真实视频帧尺寸判定及200MiB安全上限，不降门槛。书签原生横屏仍未证实具体失效字段，本轮不盲改用户生产主持；DEBUG等待实际键盘layout guide/控制器过渡结束，补同PID/token分阶段实际几何/原controller/原生draft相等/错误域码诊断及不计规范图的失败画面，原真实两方向/草稿/取消门槛仍在。临时单段、终点换目的地、收藏只用内置窗景和真实计划剩余参考皆明确用户选择，保单真实专注计时、原学习历史/归属、独立助眠截止与原声音、合法媒体授权，不新增持久字段、资源或第二钟。正式 main 7f0f520b64757bbd91eecb9a597be68a21237e2a（tree 0600ae8de82e4a109d0f084542c1ab9777f4c4d7）24/24远端逐字核对、50项Swift语法/shell及69+13本地实过。真实 GitHub Actions run52048489126 / Release job160933646084 已进入Xcode27.1真实Core编译，Tests/FocusSessionChecks.swift:1211:67 因调用本地测试辅助函数的Swift参数顺序（editor 在 cover 前）失败；后续 Release 与双端 simulator 跳过，无本版新IPA或原生图。该实际编译错误并非队列取消，不冒称本版Core通过、原生验证或真机签名。 真实前版v1.29证据见下节；原创路线见 [每段旅途都是自己的](Docs/MyJourneyRoadmap.md)。

## 1.29.0 — 2026-12-27（静静调整，不打断旅途；合并 v1.25–v1.27）
- v1.25：计时设置旧draft无真实编辑不应用，真编辑逐字段差量，冲突拒绝，原实际会话/回执与自然截止、必要原生确认严格，非重置只修改实际选定衔接规则。原7秒真实到站图/录屏及双播放器任务边界同PID验证旧设置不覆盖、旧确认拒绝、真实新设置同秒保原历史及实际audio。
- v1.26：现有场景选择器显式只换内置窗景并保持原跟随的实际环境音，使用已有独立源偏好，直到用户明确恢复跟随；真active/待恢复且当前owner/scene/source/revision、原两player与cutoff逐项复核，原官方/本地外部媒体不误启动。原实际soundscape收藏同PID验证真实双玩家和pending请求及原截止，明确调用真实共同中断pause路径作为fixture而非系统通知，实际新scene与原声、原独立focus守恒。
- v1.27：原快模式/预设及自定义sheet携实际mode/range/原真实session/receipt，旧确认与迟到sheet不改后来真实旅途，真实截止优先，明确同真实当前确认仅一次配置提交。原双实际声音任务fixture中真新旧暂停、原59秒已学习状态的真实续程剩余1秒及自然到站，同真实cutoff/实际记录证明旧mode/custom不改，原图/录屏/markers不减。
- v1.28：基于双端真实Debug执行，修正准备/助眠/专注纯净和票卡的宿主日志查询单点失败（原事件源严格同PID/token逐字收据与实际截图ACK，不伪造log，新增5宿主聚合测试）；Phone使用真正顶层UIKit全屏书签，真实原生键盘输入和同一个原生控制器两轴/草稿/取消严格验；卧室右区对齐实际窗洞并新增分步真实诊断。仍需真实新Xcode与两端复验。
- v1.29：v1.29.0（build69）已正式提交：main dd5470646438fb8925ab19a4283161890275f8f6，tree 7f60c390916e83d3b920bd31b098775f5f829026，24个远端文本逐字核对、完整50项Swift语法和shell、69原固定截图验证器+13宿主用例实际通过。原48 App Swift源、2 Widget源、45资源。原三实质v1.25–v1.27、v1.28真实宿主收据/Phone顶层全屏书签及卧室窗洞边界可靠性改动见本轮历史。正式 Release job160911162999 实际 SUCCESS，Xcode27.1/SDK27.1、真实Swift Core、69+13门槛实际过。未签名 IPA124756102字节 SHA256 0d98b0330abbc689d9ca2590c8dc75f898ee240e98591e54243e7c6acd8dbe65，内嵌资源122239713字节未变；官方 artifact17948039201 ZIP124769943字节 SHA256 a6862e9ec1d6ef9fce2fdb41af2318c8f0f828403f0df50999714a4793a5d2b9，实际完整长度/SHA、内外CRC、应用+Widget1.29.0/69 SDK27.1 ARM64未签名已核验并交付。真实 iPad160913112746 全程 SUCCESS，官方10/10原PNG、0 capture/setup failures 已验证。iPhone160913112735 实际 Debug 编译、运行终态 FAILURE（8 capture/setup failures，官方48/59规范原PNG、另1夜窗诊断PNG，11必需图缺）；官方 artifact17950955897 ZIP164876903字节 SHA256 9ded63ff5ec41328cc95aa11e958cb65a4d08e9c1fa3370a1d08f6d8da114e34，完整SHA/CRC/PIL核验。PID13364 原夜旅/普通雪场景 native readiness 真收据已到，但原 screenshot host 超时45s且无文件；卧室、纯净夜旅后续真实画面未完成。PID14622 真实多站书签横屏阶段拒绝原生guard，具体几何/身份/草稿失效字段无法从超时的宿主日志证实，不能称此原生通过。PID17243 实际恢复场景与原声音/截止的两个真实marker在02:34:17–18Z已发生，但窄宿主查询两次超时，恢复图缺。PID28357 真实自然抵达回执、halo及最终PNG已过；真实录屏1320×2868/141帧/6.588333s，低于原7秒最低门槛而失败并按规定删除，后续完整任务边界未执行。原票卡、真实迟到拒绝、本地影片等多项实际通过不代表完整iPhone门槛。 真实前版v1.24证据见下节；原创路线见 [静静调整，不打断旅途](Docs/UnbrokenJourneyRoadmap.md)。

## 1.24.0 — 2026-12-27（每次出发都在掌握中；合并 v1.20–v1.22）
- v1.20：实际普通主控先前无参toggle在自然到期后可反向开始计时/清回执，改明确渲染的真实FocusPrimaryControlIntent及原snapshot/真实截止优先；旧休息Skip同原休息快照而非自然到点后虚假跳过。原纯净受限动作复用守护，原实际七秒到站图/录屏/halo及同PID已见正常Pause、旧真实到期命令/休息与双音/真实学习历史守恒，旧marker不减。
- v1.21：真实出发台原目标下单行现有待办归属或不关联，显式草稿不编辑原session；同原任务ID/标题/未完成及原确认严格复核，成功才在不运行的局部FocusSession副本选择并走原program/ticket/route；旧记录仍原任务。旧实际出发台原图加真实归属安全几何/实际Menu渲染并恢复；原票卡同PID真实新旧关联时间、改名/完成/删除拒绝；最终原37分钟票卡显式解绑。
- v1.22：既有总音量为设定，不是物理响度；真0/正的不足1%/未知、真实正在播放/等待系统建议/安全停止/未播不混同。原实际睡眠时钟状态修真正在播且正音量才呈现渐弱，截止已到未核不称已完；零不停止、原实际deadline不改。原夜旅真实双player同PID验证零增益设定与原截止/真实状态行、恢复同原players/正值；原安全marker保留。
- v1.23：实际v1.19双端未通过Debug编译而无新图，视觉改动延期，不对未验卧室短横/车厢/目标首屏盲调或新增背景素材。
- v1.24：v1.24.0（build68，main b65f5d545ba94b34dca9764ab44bb632498c1a9d，tree 951cc371bc4bdf15fd5d08de71641e3b80fad2ac，run 52036073993）正式提交23个远端逐字相符文件，实际完整50项Swift语法（应用/Widget及Core tests）、shell、69固定截图验证器与8宿主用例均通过；48 App Swift源、2 Widget源引用、45资源及四配置1.24.0/68。正式 Release job160893712548 实际 SUCCESS，Xcode27.1、SDK27.1、真实Swift Core、69+8原构建门槛均实际通过。未签名IPA124678536字节 SHA256 25b1e8abdaa4d1e85968430aab320e62941bebdce0b0f51d2eb84f737807874a；内嵌资源122239713字节不变，官方 artifact17947330336 ZIP124693565字节 SHA256 a6eee3ce20429574f087c6b75ca122562b347eed33ead6a1814b4c0e13166079，已正式核官方完整长度/SHA、双层CRC、主程序与Widget1.24.0/68、实际SDK27.1/ARM64、unsigned，用户已交付。iPhone160896787128 与 iPad160896787138 均已真实完成 Debug 编译及实际模拟器执行，但两端最终 FAILURE，不能表示整个矩阵通过。iPad官方 artifact17946992423 ZIP66769689字节 SHA256 d764a5bfa8469c70bb6fd08a968dd15217e234b0564ebbfe22895b74564af906，经完整CRC/SHA/PIL验证10/10原图；真实专注纯净、助眠准备、助眠全屏原截止/纯净Stop和停靠均有原same-PID phases，但两个最终宿主log查询30/45秒超时status124、无对应.log，产生8门槛失败。iPhone官方 artifact17947873605 ZIP178433083字节 SHA256 29a29e01ede5b9632705b783c64b9ceca61f422644451515ddefa9c97dd8a90b 经实际CRC/SHA/PIL验证46/59要求原图（另3张诊断或未验图），14失败/缺13图。PID14201原清洁车厢四个实际marker、PID39659真实37分钟票卡启动及原旧/新确认和归属均在稍后完整运行日志中明确出现，早期窄宿主log查询超时；其诊断图不代替正式。PID18246真实新卧室竖屏原播放器/几何已验，但组合横屏门槛拒绝，完整卧室组未验，不将竖屏诊断当正式。PID19285实际原生键盘输入成功，但 UIKit 明确拒绝横屏（portrait-only有效支持），未获得真正横屏编辑图。真实已通过的包括新出发台、实际淡化四阶段与旧Stop拒绝、真实wind-down、旧Pause/休息skip保护、原雨林/车厢动态和静景、新旧本地影片事务；实际到站录屏重新核验9.883333秒/199帧/1320×2868。独立原图复核动态雨林左2.016%/右2.208%，动态车厢3.437%/1.877%，静景四区0.000%，横竖夜灯两侧确有预期暗化。真实新Release已交付、两端部分实际证据有价值，但无全套通过、无签名硬件或物理声音/功耗验证。 v1.24 已合批，v1.20–v1.22三个实际产品切片，v1.23因v1.19两端实际Debug编译失败未获新窗图，明确延期而不盲调，v1.24质量收口。仍是48 App Swift源、2 Widget源引用与45资源，四配置1.24.0/68，原69固定截图验证器+8宿主用例、iPhone59/iPad10真实PNG、原必要有界实际录屏及全部旧门槛不减。三项使用原真实Store/session、原实际出发台、原第二助眠截止与两玩家做明确动作与只读音量投影；无新持久偏好、第二时钟、授权或媒体。三实质cut累计15源文本、18项Swift语法、shell与69+8实际本地通过。对本轮已确证 DEBUG 编译再窄修 SleepWindDownView：同一MainActor上先同步计算原unchanged谓词和diagnostics，再将Bool/String交给OSLog，无异步放宽；同时本轮v1.22的DEBUG预期待实际正增益 listening/dimming 字符串统一新readout语义，真实同一实际clock/dim branch/两个声音及原阶段、失败门槛不变。最终修订后真实本地与Release/Core已通过，设备终态见上方实证，不宣称签名设备、物理听感或耗电测量。 真实前版v1.19证据见下节；原创路线见 [每次出发都在掌握中](Docs/ControlledDepartureRoadmap.md)。

## 1.19.0 — 2026-12-27（先选一个目标，安静地走完；合并 v1.15–v1.18）
- v1.15：重设计真实出发台，目标首屏、所选时间真实摘要及原4方案，票卡/路线/声音/全屏折叠但不丢实际选择，普通高窗口安全原生主操作，短横/键盘/AX滚动。保持 v1.11 原真实出发draft/确认；既有真实focus-routine同PID图用实际目标、主按钮和摘要挂载安全边界+原真idle/独立状态ACK。
- v1.16：手机主/全屏准备时钟同原菜单显式选择时长、编辑稿确认与活动/陈旧revision拒绝，真正未开始截止明确；不自动启停原声音，实际截止和主动Stop保持。原两端sleep-home真实准备状态拍摄后实际选择45/30、陈旧选择拒绝、恢复原草稿及同一原独立专注/声音/场景。
- v1.17：现真实运行停靠为暖、自然站点等待含真实下一站、手动暂停为冷，普通运行/真实抵达原色。只改真实显示，现站/下一站不重复，宽屏当前休息与等待改可读真实glance，原路线比例/历史/实际时钟不变。真实休息1s无数字滚动、正常0.5s，短促≤0.22s且服从原减少动效/静听。原multi-route/Pure同PID真实mount、原截止及停靠标记保留。
- v1.18：正常全屏实际未连接/拒绝/受限/已授权无曲采用单一小玻璃状态条，原显式授权与设置/打开面板≥44pt，AX大字纵排；已授权真实曲目原metadata/控制/进度、纯净summary和主页不变。7项Core显示状态断言，不伪造系统授权或Apple Music曲目；签名设备仍待验证。
- v1.19：v1.19.0（build67，main 1a511764db35b23031ee62b6975d134aad8e6d41，tree 4d0dd01563721d98634c66e4c0738ce1960110e5，run 52034072662）正式提交19个远端逐字相符文件、23项实际Swift语法、shell、69固定截图验证器及8宿主测试通过。48 App Swift源、2 Widget源引用、45资源及四配置1.19.0/67。实际Release job160887185568 SUCCESS；真实Xcode27.1、SDK27.1及Core/69+8原构建门槛通过。独立核验官方实际编译日志00:59:51 UTC，IPA归档无错误，未签名IPA124653675字节 SHA256 42b566caf0afbf1cae947d9b56236ddd4bc3ee92a531a8a66cfb5f6f5308845a，资源122239713字节不变；官方 artifact17945109791 ZIP124668600字节 SHA256 2290d64b0016704b7e8b6df511574ff5661affb27ed3814d6775cd0f80ba6321。实际官方ZIP及IPA双层CRC、长度与SHA及主程序/Widget1.19.0/67、DTXcode2710、SDK27.1、min27.0、ARM64、unsigned已核验，用户已交付。实际iPad160890340495/iPhone160890340496 均终态 FAILURE。本人独立复核两份官方完整真实job日志，iPhone 01:02:53 UTC、iPad 01:03:13 UTC，实际 Debug Swift 编译同一 App/UI/SleepWindDownView.swift:84:215 `escaping autoclosure captures non-escaping parameter 'unchanged'`（既有 dimmer DEBUG 失败诊断在 OSLog 插值 autoclosure 中捕获同步非escaping谓词）；两端实际xcodebuild exit65，未进入本次真实设备截图、录屏或状态验证，无新卧室/目标板等图。原Release真实成功及已交付不等于双设备通过，最近完整双设备仍 v0.73.2。 v1.19 四个源码切片完成：完成 v1.15–v1.18 四个有实际内容的产品源码切片及 v1.19 质量收口，原48 App Swift源、2 Widget源引用与45资源保留，四配置升至1.19.0/67，原69固定截图验证器+8宿主用例及iPhone59/iPad10真实图片、原录屏与全部已有门槛不减。新目标/时长选择复用既有真实同PID原图，真实准备状态、可见几何、修改确认与原时钟/声音保持可测；停靠/暂停/等待投影只读，完整音乐控制不变。未新增资源、第二时钟、授权或持久偏好。四实质cut累计实际本地23项Swift语法、shell及69+8通过。本轮真实v1.14 Debug 编译错误已针对性补丁：票卡实际独立睡眠/双播放器保持的局部同步谓词标为@MainActor，另本轮两处新增原生准备谓词明确相同actor隔离，原实际调用已经@MainActor，真实快照、全部marker、原图和门禁不变。正式本地、Release/真实Core已实际通过，设备结果见上方实证；不宣称签名MusicKit、物理听感或硬件耗电已验证。 真实前版v1.14证据见下节；原创路线见 [先选一个目标，安静地走完](Docs/IntentionFirstRoadmap.md)。

## 1.14.0 — 2026-12-27（安静地出发与归航；合并 v1.10–v1.13）
- v1.10：实际普通音景toggle旧Stop先tick导致到期后动态判断为idle并重新播放，改明确可复核原显示动作及真实revision/deadline，旧Stop绝不转为Play、旧Play决不切断新声。真实wind-down同PID追加旧Play拒绝保持双player与真实deadline、真实自然截止黑幕后旧Stop拒绝。
- v1.11：暂停会话确认绑定原FocusSession与完整draft/票卡/路线；真实tick再严格核原状态，编辑删除/新暂停/改变显式声音与全屏/未确认皆拒绝。原实际ticket-run真实启动暂停、原两个玩家与独立截止守恒，新鲜正确确认才启动原37分钟；原图和真实goal gate保留。
- v1.12：原主Stop、无定时小Stop及菜单Stop改为同一captured explicit command，清晰区分现声音定时、等待恢复仅加截止、即时结束。原真实夜旅取消仅定时→附加另一个真实截止旧Stop拒绝→重新取消仅定时→当前无定时真Stop，保同两玩家与旧marker；原fixture显式新音源之后旧Stop拒绝。
- v1.13：根据真实v1.04 1320×2868纵屏原窗约y22–46%且钟跨窗台，明确卧室全屏普通字号改上方稍高1.28:1真实外景/下方原钟控，短横左1.62:1实际窗/右主钟控，暖材质静态轻微漫射，AX/展开设置/主页保持原灵活布局。原雪松实拍循环及匹配静景、完全静听、一个实际decoder均不变。新增actual same-PID真实原AV从纵到横再返纵、同一player进度、真实窗/控制的全局空间安全和同原实际deadline/两声，原静景四ROI及暖材质阈值不变，1张必需真实横图。
- v1.14：真实质量收口。v1.09.0（build65，main 44264b4d2744b545988ee7344210ff052f0e7e49，tree 2a071c76c3bd005b7d1cc99ccaf814bfb2c6c23f，run 52025879333）实际提交23个远端逐字相符文件，14 Swift语法、shell、66固定截图验证器与4宿主用例实际本地通过，原48 App Swift源、2 Widget源引用、45资源、四配置1.09.0/65。正式 Release job160860617992 实际 SUCCESS，Xcode27.1、真实Swift Core、66+4及原构建门槛均通过；未签名IPA124553402字节 SHA256 8c57b5e1f88e6b01db5e1a88f309428688928a0a2195c6899d2cdc47dcfee7a5，资源122239713字节不变。官方artifact17942089625 ZIP124568110字节 SHA256 fcacc3b7e7e61eeaed4c8998b168816915eae2a549c168a3837da1c72e985d2b，主程序/Widget 1.09.0/65、实际SDK27.1/ARM64/min27.0、无签名配置已核验交付。iPad160861965004 与 iPhone160861964914 均真实完成 Debug 构建并进入模拟器，但均终态 FAILURE，最近完整双模拟器仍 v0.73.2。iPad官方ZIP已完整核验8/10实际2064×2752图片；PID11077 原真实dock/纯净暂停与续程、focus-pure真图成功，PID14390 原多站自然到达/实际停靠、PID15799自动夜窗成功；PID13415宿主xcrun查询25s及runtime15s/sample8s超时，缺 sleep-sanctuary 与 sleep-pure 两图、3个capture/setup failures，未取得该PID实际业务证据，不能断言产品通过或失败。iPhone日志/host真验证：PID15097原正常dock/纯净/AX5和完整ACK成功；PID17413真原雪窗、动态/静图、quiet卸载及原睡眠pure/AX5成功；PID19526真实native text input focus及原draft文字插入成功，但UIKit拒landscape（实际控制器支持portrait），无法完成原旋转；PID25522原真实相对及exact cutoff通过，已见matchingClock=true/periodicCount=1但原主钟阶段综合证明未通过，未产新夜旅图；PID31239实际渐弱/原截止自然停声/黑幕三真图与全部ACK成功；PID35045 实际新收藏雨量/光照/车窗、雪窗/旧nil与外部排除、原两声音和截止/独立focus均过；PID35971真mixer两声音及状态通过。00:04:53 recorder started 后原shell无界wait阻塞，45min整个step在00:27:02超时、后续completion-task边界/快捷键/雨车等本轮未运行，不能声称 v1.05任务边界或v1.06安全fixture本轮真实完成；官方手机部分artifact17943703515达2592321204字节，未完整下载或冒称全图核验。最近真实已交付v1.09，签名设备、真实耳机/来电、物理听感、VoiceOver及能耗仍独立验证。 v1.14.0（build66，main 42137cf5f382ae47ef80eeea35467b2857cfbc41，tree eb070ebd5614102c0d5d707bf9e7d5d09c1c7291，run 52032361439）已实际提交28个远端逐字相符文件，20 Swift语法、shell、69固定截图验证器及8宿主用例实际本地通过。原48 App Swift源、2 Widget源引用、45资源及四配置1.14.0/66。正式 Release job160881629496 实际 SUCCESS，Xcode27.1、SDK27.1、真实Swift Core及69+8原构建门槛全部实际通过；未签名IPA124598224字节 SHA256 e1a28fe96b0b8be5091e3446259c1da2e7f77a3d6df428f6ddbdffcec42e9577，内嵌资源122239713字节不变。官方artifact17945201947 ZIP124612752字节 SHA256 b789319dc416d8c3ca57fb2fd238d83c65dd98cd2bcdd83a91ba43d7fad7d2d6，已实际核验并交付。iPad160882987567 与 iPhone160882987544 实际进入Xcode Debug 编译，均终态 FAILURE，未实际运行模拟器截图捕获。本人复核官方两份真实完整job日志：iPad 00:46:42 UTC、iPhone 00:47:05 UTC 均在 App/UI/WorkspacePreviewDriver.swift:1174:31 与 :1174:64 报同一票卡 DEBUG 局部谓词从非隔离上下文读取 main actor-isolated sleepTimer、同步调用 previewSleepControlAudio()；xcodebuild exit 65，未产生本次真实新设备图，不得宣称修订卧室横窗、睡眠握手、真实书签旋转、渐暗主阶段、受控录屏或完整双设备已通过。原正式Release没有该DEBUG代码且真实成功，已交付不等同双端验收；最近完整双模拟器仍 v0.73.2。 v1.14.0（build66）已合批，v1.10–v1.13 四个实际源码改进、v1.14质量收口。原48 App Swift源、2 Widget源引用、45资源，四配置1.14.0/66；原66固定截图与4宿主用例、iPhone58/iPad10严格合同全部保留，追加实际雪卧室横图为iPhone59/iPad10，及3个独立checker负例（69固定截图+8宿主，原4宿主不减、另4实际有界录屏helper用例）。新增真实旧命令/出发确认、同PID双播放器/两个原时钟不动、卧室真实旋转同一AV及实际几何/暖室/静景四ROI验收；已实际本地验证四主体cut及iPad睡眠握手修订（20 Swift语法、shell、69+4）。根据真v1.09结果，本批再补一个真实用户产品呈现修复：iPhone immersive 停靠书签稳定原生fullScreenCover、iPad保原sheet，原实际native输入/未保存draft/横竖取消门槛不减；其余均DEBUG/host窄修，iPad原真实启动和可见cutoff绑定同PID/deadline文件ready/ACK，真实dim branch复用时同步真实deadline并记录明确各项实际匹配，两个真实录屏都改前台会话独立进程组有界SIGINT/最终强制清组、真正解码帧/时长/尺寸及200MiB防失控，失效生成片明确失败并不进入成功证据；原视频、实际任务与原图门槛全保。正式合批已实际完成Release Xcode/IPA；两个Debug job为上方确证编译错误，未运行本次实际截图。无新外部素材、权限、持久设置或第二时钟；物理听感、签名MusicKit及设备能耗仍独立验证。1.14仅开发编号，不表示签名上架。 详见 [安静地出发与归航](Docs/SafeDepartureRoadmap.md)。

## 1.09.0 — 2026-12-27（旅途有始有终；合并 v1.05–v1.07）
- v1.05：真实活动目标被打勾前先核实际截止；已到原截止则先用旧真实目标构造抵达回执，改名/标题编辑亦先自然核对。早期任务完成同Date结束原关联学习interval但保持原deadline、仅实际学习；不更改原用户明确intention/多站计划/备份或外部通知。Core和原真实七秒到站/halo/原录屏+原final图后同PID真实后续Store操作fixture，任务名不记录日志。
- v1.06：只有现有真实安全停止执行并释放原两声音后才向已有展开音景/夜旅一行投影匿名当前原因；真正活动截止同时取消才说明，重复旧事件、真实到期和显式新行为严谨区分，不自动恢复或通知。原同PID night-timeline旧图及所有cancel/stop完成后，明确fixture注入原因至真实共用停止，实际两player、真截止、原一行挂载及显式新播放清原因；不模拟真硬件或系统耳机通知，原WindDown实际自然完成检查不留安全说明。
- v1.07：原明确内置收藏 capture/apply 保存新增optional雨林光照/雨量、正确scene/workspace的列车和卧室窗样式，旧/精选nil不覆盖，explicit false有效、非法值与外部媒体选择不捕获这些新项。原用户影片路径/URL/静听/当前timer不收藏；原卡片替换现有caption，不开新播放器或自动换space。原真实soundscapes同PID追加本地隔离store保存重载、实际共享选项修改后显式还原、旧nil兼容、不自动播放，及显式测试开始后的真实两音/截止/focus保持。不是新窗视觉已经验证。
- v1.08：审查暂停的 MusicKit 进度与外部 seek；系统播放器播放时间真实get/set，不能假定暂停状态不变时外部位置变化自动通知。保原已限定可见/授权/前台进度刷新；签名设备未测不盲改周期。卧室短横也因先前实际新纵图未得到而延期，无新增源码或图片。
- v1.09：质量收口。v1.04.0（build64，main bb223d9db41f3c6edeede2775c77a0b54c14cfa3，tree 1ee3800322bb89b0cd6d7ab1efb7f15d503310d8，run 52015106473）实际提交17个远端逐字相符文件，9个Swift语法及shell、66固定截图验证器与4宿主用例实际本地通过，48 App Swift源、2 Widget源引用、原45资源及四配置1.04.0/64，项目母版真实生成相符。合批包含上次队列取消的v0.95–v0.99全部源码和v1.00–v1.02三个独立改进；真实 Release job160826221454 实际 SUCCESS，Xcode 27.1、实际Swift Core、66 checker+4宿主均实际通过。未签名 IPA 124545233 字节，SHA256 0d5a14741d91c05051654cecf95e0af6fc4224bc842bae7704cb99d519b6cd7b，资源122239713字节不变；官方 artifact17938477826 ZIP124560529字节 SHA256 84b0a4ca66131e63f2b45124b9fe41aae2be2b3303adddb90c55c8799d3f46ec，完整核验主程序/Widget 1.04.0/64、SDK27.1/ARM64、无签名配置，已交付。iPad job160830974111、iPhone job160830974198 首次均在队列取消、未开始真实 Debug；唯一免费 retry iPad160837823899 与 iPhone160837824173 都实际运行 Debug，终态 FAILURE，不能声称完整双端通过。iPad 核实9/10张实际2064×2752图，正常全屏24:54及原dock真实可见、实际助眠pure stop及多站、夜窗均有真实成功证据；缺 focus-pure 图，5个capture/setup failures。iPhone 核实52/58张实际1320×2868合同图（横屏真实2868×1320），16个capture/setup failures；同一 focus-pure 握手拒绝（含AX5），continuation editor 拒绝后缺多站3图，compact 夜旅utility的dim-steady握手拒绝而缺1图。其余实际证据：PID16416 原雪景、卧室动态/静图、真实纯净/AX5与stop完成；PID20557 原绝对截止前双实际播放器收到正确ramp、最终零目标、真实自然停止与黑幕三图完成；PID39349 原竖雨双图，动态train、静景四ROI0.000%、横竖夜色双侧及雪窗静景四ROI均独立复验通过；PID44682 本地视频真实过期授权拒绝、旧副本保留及新合法事务成功。旧版整体仍失败，修订 fixture 尚需新实际原生验证；最后完整双模拟器仍 v0.73.2，最近实际交付 v1.04。签名设备、物理听感及能耗未验证。 v1.09.0（build65，main 44264b4d2744b545988ee7344210ff052f0e7e49，tree 2a071c76c3bd005b7d1cc99ccaf814bfb2c6c23f，run 52025879333）实际提交23个远端逐字相符文件，14 Swift语法、shell、66固定截图验证器与4宿主用例实际本地通过，原48 App Swift源、2 Widget源引用、45资源、四配置1.09.0/65。正式 Release job160860617992 实际 SUCCESS，Xcode27.1、真实Swift Core、66+4及原构建门槛均通过；未签名IPA124553402字节 SHA256 8c57b5e1f88e6b01db5e1a88f309428688928a0a2195c6899d2cdc47dcfee7a5，资源122239713字节不变。官方artifact17942089625 ZIP124568110字节 SHA256 fcacc3b7e7e61eeaed4c8998b168816915eae2a549c168a3837da1c72e985d2b，主程序/Widget 1.09.0/65、实际SDK27.1/ARM64/min27.0、无签名配置已核验交付。iPad160861965004 与 iPhone160861964914 均真实完成 Debug 构建并进入模拟器，但均终态 FAILURE，最近完整双模拟器仍 v0.73.2。iPad官方ZIP已完整核验8/10实际2064×2752图片；PID11077 原真实dock/纯净暂停与续程、focus-pure真图成功，PID14390 原多站自然到达/实际停靠、PID15799自动夜窗成功；PID13415宿主xcrun查询25s及runtime15s/sample8s超时，缺 sleep-sanctuary 与 sleep-pure 两图、3个capture/setup failures，未取得该PID实际业务证据，不能断言产品通过或失败。iPhone日志/host真验证：PID15097原正常dock/纯净/AX5和完整ACK成功；PID17413真原雪窗、动态/静图、quiet卸载及原睡眠pure/AX5成功；PID19526真实native text input focus及原draft文字插入成功，但UIKit拒landscape（实际控制器支持portrait），无法完成原旋转；PID25522原真实相对及exact cutoff通过，已见matchingClock=true/periodicCount=1但原主钟阶段综合证明未通过，未产新夜旅图；PID31239实际渐弱/原截止自然停声/黑幕三真图与全部ACK成功；PID35045 实际新收藏雨量/光照/车窗、雪窗/旧nil与外部排除、原两声音和截止/独立focus均过；PID35971真mixer两声音及状态通过。00:04:53 recorder started 后原shell无界wait阻塞，45min整个step在00:27:02超时、后续completion-task边界/快捷键/雨车等本轮未运行，不能声称 v1.05任务边界或v1.06安全fixture本轮真实完成；官方手机部分artifact17943703515达2592321204字节，未完整下载或冒称全图核验。最近真实已交付v1.09，签名设备、真实耳机/来电、物理听感、VoiceOver及能耗仍独立验证。 详见 [旅途有始有终](Docs/ArriveWithIntentionRoadmap.md)。

## 1.04.0 — 2026-12-27（坐稳再出发；合并 v1.00–v1.02）
- v1.00：实际源码确证异步文件导入只比旧 filename，可能在工作区/静景/静听或选择改变后迟到选中新影片及退休旧副本。现原生 importer 单回调token、真实当前18项共享视觉快照和owner eligibility、单调撤销、共享 process lease/旧指针同步校验；只有显式确认且同授权的同步有效commit可退休旧 app copy，拒绝后仅清本次候选，原件永不改删。系统 picker 短暂 inactive 不误撤，旧 callback 无法授权新请求；真实后台/离开/新编辑撤旧scope。Core 覆盖真实defaults组合、旧确认与changed→same/新ID，原实际文件 fixture 从原合法静音片完整copy+AV验证后实际变更画幅再恢复仍拒绝，验证候选清理、旧copy、同一共享选择、两真 timer/两原声音player身份及全部原 fit/fill/cabin gate。签名 Files provider 真实取消尚待手测。
- v1.01：已有展开音景标签改为已选背景，原生视频预算明确禁止才补“视频暂不启用”；32个预算组合×三选项Core，不推断实际photo/weather首帧或B站状态，保现有原生媒体/官方播放器、视觉和声音。只复用原系统通知监听方式，没有新增持久状态、周期或解码器。
- v1.02：活动助眠的中间时点是按当前设置推算的安排，不能冒称系统实际执行历史。原一行标题及定时开始/停声截止更准确，VoiceOver说明。Core证实设置可移动过去的计划日期但原真实起点/截止不变，组边界与下次预览不虚构；原实际同PID夜旅case追加真实标题/截止Text挂载marker，原五边界及双声音/渐暗/黑窗/取消/停止门禁保留，无新图。
- v1.03：真实审读当前卧室单SceneBackdrop和原短横布局。真实新卧室 portrait 未验，不盲改原1.62:1窗口、静态前景、短横或伪加动态装饰；等待实际图再决定真实横屏层次及必要一张图。
- v1.04：质量收口。v0.99.0（build63，main ab8b633b85667f120e6785a495f70388c3922678，tree a933abb98df61df37fcff7afd54113186d372550，run 52010791397）实际提交19个远端逐字相符文件，9个Swift语法及shell、66固定截图验证器和4宿主命令用例实际本地通过。原48 App Swift源、2 Widget源引用、45资源及四配置0.99.0/63，项目母版真实生成相符。首 Release job160812424651 从 queued 直接 terminal cancelled（steps null），模拟器 job160818001075 skipped；唯一一次免费失败阶段重试 Release job160818901491 同样从 queued 直接 terminal cancelled（steps null），模拟器 job160824366243 skipped。两次均未实际进入 Xcode、无该版 IPA、Debug模拟器或新原图，不是已证实的编译或功能失败。停止第三次重试，下一正常合批保留全部v0.95–v0.99源码及原iPhone58/iPad10真实原图合同。截至v0.99队列终止时，最后真实交付为 v0.94，最近完整双设备为 v0.73.2；v0.94两次双设备也均在队列取消，当时无新版实际原生截图。源码/候选原生QA及Core用例不等于实际Xcode/模拟器、物理听感或签名设备验证。 v1.04.0（build64，main bb223d9db41f3c6edeede2775c77a0b54c14cfa3，tree 1ee3800322bb89b0cd6d7ab1efb7f15d503310d8，run 52015106473）实际提交17个远端逐字相符文件，9个Swift语法及shell、66固定截图验证器与4宿主用例实际本地通过，48 App Swift源、2 Widget源引用、原45资源及四配置1.04.0/64，项目母版真实生成相符。合批包含上次队列取消的v0.95–v0.99全部源码和v1.00–v1.02三个独立改进；真实 Release job160826221454 实际 SUCCESS，Xcode 27.1、实际Swift Core、66 checker+4宿主均实际通过。未签名 IPA 124545233 字节，SHA256 0d5a14741d91c05051654cecf95e0af6fc4224bc842bae7704cb99d519b6cd7b，资源122239713字节不变；官方 artifact17938477826 ZIP124560529字节 SHA256 84b0a4ca66131e63f2b45124b9fe41aae2be2b3303adddb90c55c8799d3f46ec，完整核验主程序/Widget 1.04.0/64、SDK27.1/ARM64、无签名配置，已交付。iPad job160830974111、iPhone job160830974198 首次均在队列取消、未开始真实 Debug；唯一免费 retry iPad160837823899 与 iPhone160837824173 都实际运行 Debug，终态 FAILURE，不能声称完整双端通过。iPad 核实9/10张实际2064×2752图，正常全屏24:54及原dock真实可见、实际助眠pure stop及多站、夜窗均有真实成功证据；缺 focus-pure 图，5个capture/setup failures。iPhone 核实52/58张实际1320×2868合同图（横屏真实2868×1320），16个capture/setup failures；同一 focus-pure 握手拒绝（含AX5），continuation editor 拒绝后缺多站3图，compact 夜旅utility的dim-steady握手拒绝而缺1图。其余实际证据：PID16416 原雪景、卧室动态/静图、真实纯净/AX5与stop完成；PID20557 原绝对截止前双实际播放器收到正确ramp、最终零目标、真实自然停止与黑幕三图完成；PID39349 原竖雨双图，动态train、静景四ROI0.000%、横竖夜色双侧及雪窗静景四ROI均独立复验通过；PID44682 本地视频真实过期授权拒绝、旧副本保留及新合法事务成功。旧版整体仍失败，修订 fixture 尚需新实际原生验证；最后完整双模拟器仍 v0.73.2，最近实际交付 v1.04。签名设备、物理听感及能耗未验证。 详见 [坐稳再出发](Docs/SettleInRoadmap.md)。

## 0.99.0 — 2026-12-27（最后一口安静；合并 v0.95–v0.97）
- v0.95：原正渐弱使用当前 smoothstep 作为未来0.95秒目标存在时间滞后；在原已开始的正渐弱区，原一秒唤醒目标对齐实际 ramp 终点、最后≤1秒按真实剩余clamp，末段目标归零，原硬截止自然停止。原用户即时音量/混音/crossfade时长仅真正临近正渐弱截止时限幅，不修改原音源、0秒硬停、仅取消或系统中断与实际播放意图。Core覆盖所有正渐弱选项及末段边界，原真实 wind-down PID 的两原AVAudioPlayer调用target/duration、相同截止和原三图/真实硬停严格验收；仅实际观察末段归零才额外记录，不把API参数当实时PCM或听感。
- v0.96：以原规范化base/final范围判断真正可渐暗；相等/倒置无需Timeline/虚假渐暗状态或时线，原明确选择不自动改。正常真实五边界、视觉暗度、自动静听、声音及结束幕保持。从原 night-timeline 真实同PID/原图新增实际生效调暗、无效范围下真正挂载静态分支/实际状态Text与真实时间线不再假称渐暗、no-dim原图及恢复原五边界和原真实cancel/stop。实际两播放身份和两独立timer全程不变。
- v0.97：确定的小型授权竞态修复，B 站编辑器持有原明确输入解析任务；取消、改输入、失效owner、换空间/场景、已有媒体选择变更（即使后来恢复）均单向废止该临时授权；完成前仍核实际sheet/current scope。正常用户明确应用保原官方播放器和已有actor；未增加持久键、联网请求、媒体下载或文件处理。18个确定性Core授权边界不联网，真实签名联网行为未验证。跨空间独立记忆仍待完整安全迁移，不假称完成。
- v0.98：卧室短横真图和UI调整留待实际新portrait证据，本批不增加猜测性材质、测试启动或伪图；已有安全方向计划另记。
- v0.99：质量收口。v0.94.0（build62，main 329f04610bca52d87e1e228f51f9f5121be8410b，run 52003930208）实际提交24个精确源文本，14个Swift语法及shell、65个截图验证器固定用例和4个宿主命令测试本地通过；48 App Swift源、2 Widget源引用、原45项资源、四配置0.94.0/62，真实母版项目生成相符。首 Release job160790395719 从 queued 直接 cancelled（steps null），模拟器 skipped；随后一次免费失败阶段重试的真实 Release job160796309100 实际 SUCCESS，Xcode 27.1 Release/Core、65个固定截图验证器及4个宿主命令测试实际通过。未签名 IPA 124502746 字节，SHA256 e20219e3a674b663fbb7d076a1b5395d27cbd6657b11558101f9cab9028b761b，资源122239713字节不变；官方 artifact17934757356，ZIP124518301字节、SHA256 1eabdf5927f6346c7a50a9090fe6fbc43a258bb6367a12d41656ee9be06f6c26，真实完整校验，主程序/Widget 0.94.0/62、SDK27.1/ARM64、无签名配置，已交付。该 Release 成功后的 iPhone job160797635779、iPad job160797635802 都从 queued 直接 terminal cancelled（steps null）；仅一次免费失败阶段重试复用已成功 Release，iPhone job160804647904、iPad job160804648107 也均从 queued 直接 terminal cancelled（steps null）。四个设备 job 均未进入真实 Debug 构建/模拟器验收，无 v0.94 新设备截图或运行证据，未证明新卧室雪窗、车内光色、纯净控制等原生挂载，不是已证实的编译或功能失败；停止第三次重试，下一批保全部旧门禁。最近实际交付为 v0.94，最近完整双设备仍 v0.73.2；签名设备与实际听感/功耗仍待独立验证。 v0.99.0（build63，main ab8b633b85667f120e6785a495f70388c3922678，tree a933abb98df61df37fcff7afd54113186d372550，run 52010791397）实际提交19个远端逐字相符文件，9个Swift语法及shell、66固定截图验证器和4宿主命令用例实际本地通过。原48 App Swift源、2 Widget源引用、45资源及四配置0.99.0/63，项目母版真实生成相符。首 Release job160812424651 从 queued 直接 terminal cancelled（steps null），模拟器 job160818001075 skipped；唯一一次免费失败阶段重试 Release job160818901491 同样从 queued 直接 terminal cancelled（steps null），模拟器 job160824366243 skipped。两次均未实际进入 Xcode、无该版 IPA、Debug模拟器或新原图，不是已证实的编译或功能失败。停止第三次重试，下一正常合批保留全部v0.95–v0.99源码及原iPhone58/iPad10真实原图合同。截至v0.99队列终止时，最后真实交付为 v0.94，最近完整双设备为 v0.73.2；v0.94两次双设备也均在队列取消，当时无新版实际原生截图。源码/候选原生QA及Core用例不等于实际Xcode/模拟器、物理听感或签名设备验证。 详见 [最后一口安静](Docs/LastQuietRoadmap.md)。

## 0.94.0 — 2026-12-27（窗光与真实夜旅；合并 v0.90–v0.93）
- v0.90：原雨林阴雨/日光/夜色与既有场景暗度只联动原创车厢静态内饰材质；默认原色，夜色暖墙/冷布料，本地用户影片仅服从原暗度，不加推断滤镜。既有真实横/竖高铁进程内增加同一原native外景、暗度复核、恢复与两张实际夜色图门禁。
- v0.91A：现有音景摘要和混音表单只读真实播放主源/实际叠音、待系统恢复及下次选择，7项纯核心边界，原实际混音同PID多3条严格状态/挂载 marker。无播放器、权限、计时、持久或媒体选择变更。独立跨空间画面记忆因现有全局外部媒体及旧状态快照风险，完整审核后延期；安全迁移设计另记，不虚称已实施。
- v0.92：可选助眠卧室雪夜窗景，默认关闭，只在原雪夜场景菜单。重用 Natallia Vlasenko 原许可静音雪夜松枝影片、同源静态摄影及独立原自然音，不新增素材、不添加任何雪粒天气、不虚称新实拍飘雪。原创静态暖灰墙、深窗槽、帘布、窗台，横向实际窗口按尺寸保比例；只显式选择该景时优先原实拍，退出还原原共享设置，静景及经济预算保原照片，静听与自动黑窗移除实际房间和全部媒体。既有 iPhone sleep-sanctuary 同PID实际原雪图、真相同原AV层/player时码推进、静景两张真正照片及静止背景、黑窗释放与恢复精确双音/两计时；未增加额外模拟器启动，原全部门禁保持。
- v0.93：审计发现先前候选的条件房间容器会令普通雪夜与其他助眠场景切换时卸载原 SceneBackdrop、丢失已有单媒体缓存摄影交接。改一份稳定原 scene identity，惰性几何容器只在显式卧室时绘前景，静听没有实际 Canvas/AV/照片，强化原生实际前景挂载和卸载证据；不添加未经实图证明的装饰或动效。
- v0.94：质量收口。v0.89.0（build61，main b7f77ebe6f78da7782a42e06a2b522705f4b1607，run 51999528574）已真实提交源码：实际本地13个修改Swift文件语法、shell语法、56个截图验证器固定用例及4个宿主命令测试通过；以修订checker对官方 v0.84 两对原列车PNG复算，动态双侧3.565%/4.835%、4个静景区均0.000%，这只是旧原图的真实离线复验，不是 v0.89 模拟器通过。首 Release job160776228448 与同run唯一一次免费失败阶段重试 Release job160782685408 均从 queued 直接 terminal cancelled（steps null）；重试模拟器 job160788506792 skipped。两次均未实际进入 Xcode、未运行模拟器、无该版 IPA 或新的实际截图，不是证实的编译代码错误。该次停止第三次重试；截至该队列中断时，最后已交付是 v0.84 未签名IPA，最近完整双设备为 v0.73.2。 v0.94.0（build62，main 329f04610bca52d87e1e228f51f9f5121be8410b，run 52003930208）实际提交24个精确源文本，14个Swift语法及shell、65个截图验证器固定用例和4个宿主命令测试本地通过；48 App Swift源、2 Widget源引用、原45项资源、四配置0.94.0/62，真实母版项目生成相符。首 Release job160790395719 从 queued 直接 cancelled（steps null），模拟器 skipped；随后一次免费失败阶段重试的真实 Release job160796309100 实际 SUCCESS，Xcode 27.1 Release/Core、65个固定截图验证器及4个宿主命令测试实际通过。未签名 IPA 124502746 字节，SHA256 e20219e3a674b663fbb7d076a1b5395d27cbd6657b11558101f9cab9028b761b，资源122239713字节不变；官方 artifact17934757356，ZIP124518301字节、SHA256 1eabdf5927f6346c7a50a9090fe6fbc43a258bb6367a12d41656ee9be06f6c26，真实完整校验，主程序/Widget 0.94.0/62、SDK27.1/ARM64、无签名配置，已交付。该 Release 成功后的 iPhone job160797635779、iPad job160797635802 都从 queued 直接 terminal cancelled（steps null）；仅一次免费失败阶段重试复用已成功 Release，iPhone job160804647904、iPad job160804648107 也均从 queued 直接 terminal cancelled（steps null）。四个设备 job 均未进入真实 Debug 构建/模拟器验收，无 v0.94 新设备截图或运行证据，未证明新卧室雪窗、车内光色、纯净控制等原生挂载，不是已证实的编译或功能失败；停止第三次重试，下一批保全部旧门禁。最近实际交付为 v0.94，最近完整双设备仍 v0.73.2；签名设备与实际听感/功耗仍待独立验证。 详见 [窗光与真实夜旅](Docs/WindowLightingRoadmap.md)。

## 0.89.0 — 2026-12-27（夜行座位，不失控；合并 v0.85–v0.88）
- v0.85：隐藏原全屏 dock 后仅真实相关时保44pt玻璃专注暂停/继续、夜旅立即停声。真实自然截止优先、同快照/旧动作拒绝，独立另一空间与音源不动；等待/空闲不发车，实际完成黑幕仍模态。原普通图后同PID真实隐藏、原动作、两播放器身份和实际截止、恢复dock均严格验证。
- v0.86：同一自适应原生 Layout 按实际三组 intrinsic width决定单行或分行，尽量居中，极窄拆组；大字与原退出/恢复/纯净安全控制不相挤。iPhone同真PID普通纯净图后追加实际220pt受限AX5头栏、布局实际放置几何、原确切状态与独立正向原图，不冒充真实系统分屏或真机VoiceOver。
- v0.87：停靠书签原请求移至稳定首页/全屏表面，旋转、宽度或任务视图重排不再把编辑器挂在易卸载子树；保存仍原会话快照，换空间撤首页旧请求。现有真多站等待原书签后打开实际 native sheet、真实 UIKit 横屏与文本焦点、真原图、恢复竖屏、取消并保持原cue/route/独立助眠/双实际播放器及计划布局，然后继续原真实停靠和早续；不替换原验证。
- v0.88：正常动效保0.5秒请求，纯净/静听/减少动态或经济低耗专注请求1秒、去连续数字/轨道过渡；原一次真实到站halo、真实截止、后台/覆盖停止刷新和用户明确选的背景、可选呼吸保持。助眠原1秒，仅纯净连续数字过渡关闭；同真PID实际读数挂载对应确切 resumedAt，不声称实测能耗。
- v0.89：质量复核强化原 native UITextInput 真实插入及原文本与SwiftUI binding逐字一致，真实横屏/拍后和 portrait 返程重焦、一次性token防重建、取消不写。基于当前官方有效窗口几何API，非假键盘图。v0.89 真实QA修复只针对有据的两项：普通竖雨仍由原实际HD照片/天气 mounted branch 发logger，并以同PID/随机token、真实UIKit竖向普通窗口、未改变的原native尺寸/动态状态发有限独立file ready→严格真实两帧和原双侧ROI→ack→同一mounted任务complete；该case的原日志查询仅有限诊断，不替代真实PNG或弱化其它任何gate。列车动态/静态改共享真正无遮挡的四ROI（保原两上区、右下避开计时末位和标题；四区数不减），原双侧动态阈值0.3%及每静区0.15%严格原样；新增静态真下区运动拒绝、原数字区域变化不误判、普通竖图错误比例/中央单动拒绝的固定用例。没有改生产渲染、计时、自然声、原资源或新权限。v0.89.0（build61，main b7f77ebe6f78da7782a42e06a2b522705f4b1607，run 51999528574）已真实提交源码：实际本地13个修改Swift文件语法、shell语法、56个截图验证器固定用例及4个宿主命令测试通过；以修订checker对官方 v0.84 两对原列车PNG复算，动态双侧3.565%/4.835%、4个静景区均0.000%，这只是旧原图的真实离线复验，不是 v0.89 模拟器通过。首 Release job160776228448 与同run唯一一次免费失败阶段重试 Release job160782685408 均从 queued 直接 terminal cancelled（steps null）；重试模拟器 job160788506792 skipped。两次均未实际进入 Xcode、未运行模拟器、无该版 IPA 或新的实际截图，不是证实的编译代码错误。该次停止第三次重试；截至该队列中断时，最后已交付是 v0.84 未签名IPA，最近完整双设备为 v0.73.2。 原45资源不变。详见 [夜行座位，不失控](Docs/PureControlRoadmap.md)。

## 0.84.0 — 2026-12-27（一扇窗，三个状态；合并 v0.80–v0.83）
- v0.80：动态/静景/静听直接三选一，原生菜单及大字适配，保原两空间设置与自动夜窗恢复；追加实际同 PID 黑→静景→动态证据。
- v0.81：单一夜旅准备菜单与条件停声时间示例；相对/精确开始共用真实截止安装，活动、陈旧跨窗开始拒绝，主动作不在临界变成停止；继续保原立即停止/仅取消真实双音。
- v0.82：紧凑旅途真实站序一次呈现、清晰真实下一步和计划时长，宽屏/主钟/目的地及辅助语义保留；横竖真PID原几何再加摘要门禁。
- v0.83：先真实自然到期、显式同当前停靠快照确认才提前续程；实际停靠秒在旧路线可选有界字段，轨道未用比例不填、不虚称休息或学习完成；正常下一学习站真截止，备份与旧Data兼容，原学习历史/完成数与音景助眠不动。原多站真图后同PID增加真实原生确认、实际状态、缩短轨道及附加竖图。
- v0.84：已确证旧停靠确认在实际状态变化或界面消失时清除，防下一停靠重现陈旧请求。v0.80–v0.83 四个实质源码切片及 v0.84 陈旧停靠确认清理合批发布。针对 v0.79 已证实宿主超时，iPhone 有界 smoke 步45分钟、job55分钟（iPad原32/40分钟），真实方向查询与批量真实设备命令有界，不修改生产渲染器、原同PID、原图、实际截止、双侧天气/静景门禁。v0.84.0（build 60，run 51991468550，Release job 160750466289）已实际通过 Xcode 27.1 Release/Core、44个截图验证器固定用例及4个宿主命令测试；已交付未签名 IPA 124456560 字节，SHA256 c46f2047e42a35c8098bc9efa50571618b257fd83588a064a3d0d33c4beacedc，内嵌资源122239713字节。官方 artifact 17929365472 ZIP124472121字节，SHA256 96a4faf6d6d86ca5307022f2721a88e95608e8a9b0c95f27715a69335c94c781，已校验主App及Widget版本0.84.0/60、SDK27.1、ARM64。2026-12-27 北京时间，v0.84 的首 iPhone job160751744973 与 iPad job160751745039 均从 queued 直接 cancelled、未运行模拟器；仅一次原免费失败阶段重试，iPad job160758324089 实际终态 SUCCESS，8张2064×2752原图、0 capture/setup failures，official artifact17930274682 ZIP51881264字节，SHA256 401bea103b39d8579aba8cf762479207e677bbdf2827d21d95102234be5b5fa2 已完整校验。iPhone job160758324325 实际终态 FAILURE（2 capture/setup failures，并非整个 smoke 步超时），official partial artifact17930668374 ZIP166465889字节、SHA256 a83122ce3d257e794c9deb2bcf63a0e763b6e03e5e366a3c76d907c56f878eb4 已完整校验，46张PNG含45张普通原图和1张诊断图。唯一缺必需普通 rain-portrait 两帧：PID38852 的窄宿主日志查询两次status124/40秒，原真实运行时诊断日志证实19:29:59.925已出现原HD竖图+天气挂载marker，诊断原图1320×2868实际11:11、原型天气与清晰按钮，单图不能替代两帧。其余实际同PID新门禁：18525首真实停靠00:56及后续原生确认提前离站、新学习段与未填短停轨道，21125相对/精确真实停声、拒旧/活动和双音取消/停止，40243实际横景、41406真实动态→黑→静景→动态及原状态，43577实际本地影片失败保旧/陈旧拒绝/验证后替换和同一player/layer画幅链均真证据。原最终批量checker因缺普通竖图对提前退出，不能称全部ROI原来通过；独立实际官方train两对PNG复查发现旧右下静区8.75565%变化来自大号末位数字而非叶片，采用真正无遮挡固定四区并保原阈值后，实际动态两侧3.565%/4.835%，4静区均0.000%，新checker离线真实原图通过。故 v0.84 整体非双设备全过，最近完整双设备仍为 v0.73.2；不再重跑旧批、不以诊断图或旧图替代。

## 0.79.0 — 2026-12-27（可控窗外与质量收口；合并 v0.75–v0.76）

- v0.75：真实应用副本 UUID/路径安全、同目录暂存和原子移动、实际副本影音可播放校验、跨窗唯一事务租约、原新指针对照；旧副本需显式确认替换且新副本选中才移除，独立移除同样确认。失败、取消、陈旧意图保旧；不删原文件、不改系统备份默认。
- v0.76：各空间独立可选静态照片（默认动态），无 AV/Web 与天气 Timeline/Canvas 循环；高铁静态车厢、方向照片和原动态来源选择保留，静听优先。原 train portrait 同 PID 追加随机 token 确认真实两动态帧→两静景帧→恢复动态，静景窗内四区域严格静止门禁，原双侧动态验收不减。
- v0.77 延期：现有路线的计划位置和完成轨道无法诚实区别提前结束停靠；不新增误标完成的功能。安全设计待真实质量确认。
- v0.78：实际向用户交付的 v0.73.2 IPA 六个原许可自然音逐声道解码，12通道数字满幅削波0，最大绝对DC .0000321、峰 .519989，所有环口局部P99以下；不重新压缩、不虚称真机听感。见 [质量证据](Docs/QualityEvidence79.md)。
- v0.79.0（build 59，run 51981671200，Release job 160719343445）实际 Xcode 27.1 Release/Core、42个截图验证器固定用例及4个宿主命令测试通过；已交付未签名 IPA 124412912 字节，SHA256 3a7649776b593ab713e1798dd3c7711b855a9b53bb8e1e8636c273fbc5c793a2，资源122239713字节。官方 artifact 17925258467 ZIP124429274字节，SHA256 956915cd256afba564e2b3694f695c7b53e9cd16332124c616e2c9721ecebe9f，已真实核验归档、主App及Widget版本0.79.0/59、SDK27.1及ARM64。2026-12-27 北京时间，iPad job 160724800882 实际终态 SUCCESS，8 张原始 2064×2752 PNG、0 capture/setup failures；官方 artifact 17925594405 ZIP51859830字节，SHA256 c170caa147e82bb4c4e9b33914386f9e02767e2021e639aad681df502c37c040 已校验。iPhone 首 job 160724800865 从队列取消（未开始），仅一次免费重试 job 160734274785 实际进入 Xcode27.1 Debug/模拟器但 smoke 步在32分钟超时，终态未全过；官方 partial artifact 17928346919 ZIP153345453字节，SHA256 313fb06f93e46e3a196d0a7e313a2be717cb7d556a5a4909fc23ea1d1d86aaf7 已完整校验83文件、42张部分原图。普通横视频真实首帧/安全主钟及竖屏动态两帧通过，第二次列车横屏 PID44826 的三次日志查询均宿主status124，诊断宿主也超时，无成功查询，不能判断该次产品首帧是否就绪；后续 PID47116 列车竖屏动态两帧及第一张实际静景成功，整步超时前未完成第二静帧、动态恢复及本地影片事务。因此不宣称 v0.79 双设备全过；最近完整双设备仍为 v0.73.2，不用旧图或 partial 图替代当次门禁。 无新增生产媒体。

## 0.73.2 — 2026-12-27（纯几何值类型编译修复）

- v0.73.1（build 57，run 51974207420，Release job 160695755810）拆分类型检查后，实际 Core 编译在 App/Core/FocusSession.swift:675 进一步报告 CGRect 初始化器不接受参数，仍未产生 Release、IPA 或模拟器验收。v0.73.2（build 58）将纯预期等比几何改为自有 Double 值类型，仅在真正 AVPlayerLayer 比较时转换 CGFloat；四个几何值、真实原生层测量、同一播放器/层身份、全部原门禁与资源不变。v0.73.2 实际 Xcode 27.1 Release/Core（run 51975123650，job 160698631734）与39个截图验证器固定用例、4个宿主命令测试通过；未签名 IPA 124383464 字节、内嵌资源122239713字节已交付，SHA256 3d163f7d58cf07de0601b94f7614e9a21607b66da7fda50ee565382b35718d20。iPad job 160702094086 真实终态 SUCCESS，8张2064×2752原图，0 capture/setup failures；高铁新窗槽、座椅、扶手与真实主钟/路线可读性已在该设备图中核验。iPhone job 160702094084 真实终态 SUCCESS，0 capture/setup failures，最终官方日志44张真原图验收（竖1320×2868、横2868×1320）；官方 artifact 17924906231，ZIP158770623字节，GitHub公布SHA256 712bceee122464e6133c01414bf694951243c909eef0956918a1852d5c1f087b。双设备及整个实际工作流均成功。

## 0.73.1 — 2026-12-27（真实构建编译修复）

- v0.73.0（build 56，run 51973330234，Release job 160692994173）实际进入 Xcode 27.1，Core Swift 编译在 App/Core/FocusSession.swift:667 的 CGRect 组合表达式触发类型检查超时，未完成 Release、IPA 或模拟器验收；模拟器未执行。v0.73.1（build 57，run 51974207420，Release job 160695755810）拆分类型检查后，实际 Core 编译在 App/Core/FocusSession.swift:675 进一步报告 CGRect 初始化器不接受参数，仍未产生 Release、IPA 或模拟器验收。v0.73.2（build 58）将纯预期等比几何改为自有 Double 值类型，仅在真正 AVPlayerLayer 比较时转换 CGFloat；四个几何值、真实原生层测量、同一播放器/层身份、全部原门禁与资源不变。v0.73.2 实际 Xcode 27.1 Release/Core（run 51975123650，job 160698631734）与39个截图验证器固定用例、4个宿主命令测试通过；未签名 IPA 124383464 字节、内嵌资源122239713字节已交付，SHA256 3d163f7d58cf07de0601b94f7614e9a21607b66da7fda50ee565382b35718d20。iPad job 160702094086 真实终态 SUCCESS，8张2064×2752原图，0 capture/setup failures；高铁新窗槽、座椅、扶手与真实主钟/路线可读性已在该设备图中核验。iPhone job 160702094084 真实终态 SUCCESS，0 capture/setup failures，最终官方日志44张真原图验收（竖1320×2868、横2868×1320）；官方 artifact 17924906231，ZIP158770623字节，GitHub公布SHA256 712bceee122464e6133c01414bf694951243c909eef0956918a1852d5c1f087b。双设备及整个实际工作流均成功。

## 0.73.0 — 2026-12-27（自己的窗外，明确的时刻；合并 v0.70–v0.73）

- v0.70：用户导入静音本地影片安全默认完整等比画幅、暗色留边与透明区域；显式填满则保原照片透明底图和可能裁切的旧方式。同URL只更新实际 AVPlayerLayer gravity，不重复 decoder、播放器或重启声音；生效只在真实本地来源且实际首帧全呈现后卸载覆盖底图，失帧恢复。原内置/在线/低耗/静听不改。
- v0.71：同一 localMoviePresentation 选择追加明确车窗内完整/填满；仅用户明确选择、有效本地影片、专注雨林及列车样式开启时框入真实窗洞，新导入不自动框；固定同一 scene/player/layer 实际尺寸切换，原真实车厢、原始雨景、轨/主控/窗洞门禁保持，助眠、黑窗、外链不加前景。
- v0.72：既有助眠夜旅与音景菜单原生日历+时间picker，只在有效1–180分钟内明确开始并安装原单一绝对截止；非未来或旧revision、活动会话不能重置，跨午夜明确日期不自动顺延。慢速播放准备尊重原真实截止，原音频/渐弱/自动静听/取消/立即停声及专注、MusicKit 独立保持。无系统闹钟、持久新键或后台时钟。
- v0.73：同一多站准备页明确计划学习/停靠/合计及参考出发时刻、每段立即手动续程才可能最早预计抵达；跨日、暂停等待则更晚，不虚构实际未来截止，不新增永久界面、计时或记录。
- 本批真实局部验收安排：同一 iPhone 实际本地导入用已有许可静音雨林源，原全景fit/fill/fit与实际列车窗洞fit/fill/fit必须同一实际AVPlayer和layer、native videoRect/viewport，先前原图经随机 token/PID确认才进入第二原图，严格保留全部旧检查；原夜旅真 case 添加实际具体 cutoff 与拒绝过期/旧/active草稿，同时保原真实两播放器、五实际边界及取消/停止握手。
- v0.69.0（build 55，run 51968701859）首个 GitHub Actions Release job 160678372371 从 queued 直接 canceled；原授权免费 Actions 同一提交重试 build job 160684992046 也从 queued 直接 canceled，模拟器 job 160690596363 skipped。两次均未实际进入 Xcode，无 v0.69 IPA、验证日志或新车厢原图，不是已证实代码错误，也没有实际新编译成功。停止重复重试，后续 v0.73 合批包含全部 v0.69–v0.73 源码；该次队列中断时的最后可验证交付为 v0.65。 本批 build 56，15个修改 Swift 文件语法、shell、39图片验证器固定用例、4宿主命令固定测试已实际通过；v0.73.0（build 56，run 51973330234，Release job 160692994173）实际进入 Xcode 27.1，Core Swift 编译在 App/Core/FocusSession.swift:667 的 CGRect 组合表达式触发类型检查超时，未完成 Release、IPA 或模拟器验收；模拟器未执行。v0.73.1（build 57，run 51974207420，Release job 160695755810）拆分类型检查后，实际 Core 编译在 App/Core/FocusSession.swift:675 进一步报告 CGRect 初始化器不接受参数，仍未产生 Release、IPA 或模拟器验收。v0.73.2（build 58）将纯预期等比几何改为自有 Double 值类型，仅在真正 AVPlayerLayer 比较时转换 CGFloat；四个几何值、真实原生层测量、同一播放器/层身份、全部原门禁与资源不变。v0.73.2 实际 Xcode 27.1 Release/Core（run 51975123650，job 160698631734）与39个截图验证器固定用例、4个宿主命令测试通过；未签名 IPA 124383464 字节、内嵌资源122239713字节已交付，SHA256 3d163f7d58cf07de0601b94f7614e9a21607b66da7fda50ee565382b35718d20。iPad job 160702094086 真实终态 SUCCESS，8张2064×2752原图，0 capture/setup failures；高铁新窗槽、座椅、扶手与真实主钟/路线可读性已在该设备图中核验。iPhone job 160702094084 真实终态 SUCCESS，0 capture/setup failures，最终官方日志44张真原图验收（竖1320×2868、横2868×1320）；官方 artifact 17924906231，ZIP158770623字节，GitHub公布SHA256 712bceee122464e6133c01414bf694951243c909eef0956918a1852d5c1f087b。双设备及整个实际工作流均成功。 45资源与原源文件名册不变，无新增素材或真机硬件结论。

## 0.69.0 — 2026-12-26（列车质感与诚实收工，合并 v0.66–v0.69）

- v0.66：原保护结束/重置确认仅展示打开时真实本段累计学习时间，实际保存仍截至用户确认；停止不伪造抵达或增加完成轮数。实际未到终点、已到截止的旧快照、路线待续/休息/停靠、正计时及既有原历史分别核验；未新增按钮、持久状态、历史或计时。
- v0.67：现有工作区胶囊在另一空间真实运行时显示低优先实际截止或正计时文字；含休息/停靠区别、跨日、未启动/暂停/等待/已到期不显示虚构活动；大辅助字号保持原圆点和完整 VoiceOver。仅使用原真实 JourneyEndpoint 与原导航绑定，不远程启停、不进入纯净全屏。已有真实 Live Activity 返回案例追加同 PID 未选助眠空间实际截止文字挂载，不替换原状态比较。
- v0.68：仅已展开音景与夜旅控制显示静屿环境音真实播放/未播/等待系统恢复建议，以及匿名真实输出类型。既有实际播放器启动、系统路由事件与前台刷新读取；没有设备名称、UID、新权限、日志明细、持久化或轮询。原输出身份安全检查、中断、助眠截止及 Apple Music 独立保持。真实混音两播放器同 PID 追加输出类别匹配实际路由、真实停止清除旧状态，核心检查未知、外部输出和等待行为；真机耳机/来电/蓝牙仍待实测。
- v0.69：基于实际 v0.65 iPhone 横/竖高铁原图：过厚均匀窗框、低层次座椅与平面长条纹视觉需要改善。原创静态曲面暖灰不等深窗槽、透视窗台、低强度玻璃反光、冷蓝软包和独立头枕、接触阴影、织物短线与立体扶手；窗洞几何不变，座椅始于屏高46%以下且旧雨双ROI最下不超过43.1%，原侧轨/主时钟/主操作安全验收不变，不新增媒体或动画时钟。真实新材质须下一次原图复核。
- v0.65.0（build 54，run 51962741745）实际 Xcode 27.1 Release/core 已通过；未签名 IPA 124318410 字节，内嵌资源 122239713 字节，已交付。iPhone job 160660229399 实际终态 SUCCESS，0 capture/setup failures，官方 artifact 17919067765 共42张原图及实际录屏，ZIP 158053665 字节、SHA256 36d5b84084600defc11dcfb40783dd69d2379246adda6bbbe02b30440fb4e4db 完整校验。真实 Live Activity 返回 PID41086 同一初始快照、实际助眠 cover、实际返回专注舞台和已清除 UIKit presenter、全部原保护状态相等成功；不等同签名真机的系统入口。高铁横屏 PID43874 真窗洞、实际内窗媒体几何、实拍首帧/海报卸载、侧轨钟面主操作分离通过，2868×1320 原图；竖屏 PID44583 两张1320×2868原图及窗内两侧实际天气变化左2.297%/右5.681%通过。iPad job 160660229431 从队列取消，未实际启动，无真实截图或状态验收，整个工作流不是双设备全过。 本批 build 55，累计9个修改 Swift 文件语法、shell、36个图片验证器固定用例及4个宿主命令固定测试实际通过；第四切片调整同一既有车厢 Swift 文件。新核心测试、Xcode/Core、原完整双设备门禁和新严格状态核验仍待真实运行。v0.69.0（build 55，run 51968701859）首个 GitHub Actions Release job 160678372371 从 queued 直接 canceled；原授权免费 Actions 同一提交重试 build job 160684992046 也从 queued 直接 canceled，模拟器 job 160690596363 skipped。两次均未实际进入 Xcode，无 v0.69 IPA、验证日志或新车厢原图，不是已证实代码错误，也没有实际新编译成功。停止重复重试，后续 v0.73 合批包含全部 v0.69–v0.73 源码；该次队列中断时的最后可验证交付为 v0.65。 资源与源文件名册不变，不声称新节能或新车窗实拍素材。

## 0.65.0 — 2026-12-26（雨夜列车窗景；合并 v0.62–v0.65）

- v0.62A：内置不透明电影真实首帧的层可见性完成后才卸载被覆盖的摄影/Canvas，旧URL/失去首帧恢复与导入视频海报安全；照片缓存向上分为128像素档，不降低原画质目标或原2200/4096上限。
- v0.62B：只让实际可见的前台焦点、助眠读数/呼吸/统计继续定期更新；隐藏主页保留局部编辑状态但停掉重复展示刷新。展开 MusicKit 播放页不再让底栏重复轮询，后台不定期读取进度，跨后台未完成的拖动不误seek；不改变实际系统播放。
- v0.63：模拟器真实日志查询/诊断具备单命令时限和失败退出，成功查询的同PID实际先前证据不因滚动窗口消失，失败输出另存；最终仍需要实际新查询，保留全部相片及状态门禁。旧本地生成输出归档，不能当作本次图；4个便携命令测试及签名真机对照手册。
- v0.64：可选的一句停靠书签，真实有进度的学习暂停或实际中途等待才可保存、编辑或清除，继续/结束/换目标清除，旧会话请求拒绝。无新计时、笔记列表、自动采集或外部请求，原同一原子会话持久化兼容；主动剥离学习备份导出及导入，锁屏/通知/快捷指令/CSV/日志无私文。原真实多站验收追加书签实际保存/挂载和真实续程清除。
- v0.65：按用户最新反馈，原创高铁风格车窗/座椅、头枕、窗下水平内饰及暖冷静态反射，按实际窗口方向保留现有真实高质雨林。单一实际场景限于窗洞，纵向保持已核实摄影与实时天气（非实录影片），横向实拍；不是高铁实拍、没有新资产。可关闭恢复原画、其他场景及外部视频保持原控件、纯黑静听不挂载车厢。共享左侧竖轨准确呈现真实比例、实际停靠、暂停及终点，中心大钟/目标/截止/当前下一站和右侧计划保持优先，秒表无虚构固定终点；大字号与静听沿原可读方式。
- v0.65 真实回归窄修（仅 DEBUG）：v0.61 iPhone真实从助眠 cover 返回专注，但旧捕获视图循环最终状态确认超时。把同一初始完整快照交给当前实际挂载的助眠与返回专注舞台，UIKit已清除presenter、桥已消费、原真实focus/sleep/播音/场景/音景和静听设置全部一致才通过；不减少任何原状态断言，不以旧图或系统入口假证明。
- 原横竖雨林帧及双侧天气门槛不减；新iPhone列车横/竖/第二原图，真实内部窗洞尺寸、窗外媒体、真实多站侧轨与短横主操作安全、内窗两侧雨雾实际变化；原iPhone/iPad纯净全屏检查追加真实车厢挂载。无额外第三方音乐、权限或计时调度，资源原量。build 54；本批本地23个 Swift 文件语法、shell、36截图固定用例与4宿主命令固定测试实际通过。v0.65.0（build 54，run 51962741745）实际 Xcode 27.1 Release/core 已通过；未签名 IPA 124318410 字节，内嵌资源 122239713 字节，已交付。iPhone job 160660229399 实际终态 SUCCESS，0 capture/setup failures，官方 artifact 17919067765 共42张原图及实际录屏，ZIP 158053665 字节、SHA256 36d5b84084600defc11dcfb40783dd69d2379246adda6bbbe02b30440fb4e4db 完整校验。真实 Live Activity 返回 PID41086 同一初始快照、实际助眠 cover、实际返回专注舞台和已清除 UIKit presenter、全部原保护状态相等成功；不等同签名真机的系统入口。高铁横屏 PID43874 真窗洞、实际内窗媒体几何、实拍首帧/海报卸载、侧轨钟面主操作分离通过，2868×1320 原图；竖屏 PID44583 两张1320×2868原图及窗内两侧实际天气变化左2.297%/右5.681%通过。iPad job 160660229431 从队列取消，未实际启动，无真实截图或状态验收，整个工作流不是双设备全过。

## 0.61.0 — 2026-12-26（无扰旅途；合并 v0.59–v0.61）

- v0.59：防误重置保护真实运行、暂停进度和未结束路线，使用系统确认，空闲不多加操作；实际 StudyStore 先处理真实自然到期，再核验用户明确确认的同一完整会话。较早确认无法擦除新段或真实完成回执；原有学习记录及独立睡眠/声音保持。
- v0.60：即时环境音停止不增加确认；在原夜旅设置与旧菜单明确仅取消当前定时但保留原声音意图，说明恢复所选音量与自动静听解除。实际截止已经到期先自然完成，旧操作不取消替换定时；取消后仍直接可停声，睡眠计时与音频等待语义准确。
- v0.61：原来已存在的实时活动以固定私密安全阶段显示真实运行、暂停、等待续程或到截止待同步，实时显示结束不等于真实计时完成。关闭偏好时首次清理遗留活动，重复不需要 IPC；默认偏好、push:nil 保持。系统真实活动点击的既有 NSUserActivityTypeLiveActivity 复用原短效前台桥，只打开当前焦点，不自动开始/续程/规划。当前助眠全屏先真正关闭再切空间。
- 新核心状态断言、真实重置确认图与同 PID 拒绝、现有夜旅原活跃图后 PID/token 真实双层音频取消/停止、原快捷指令真实助眠全屏关闭后回到专注状态门禁；所有旧截图和 marker 均保留，无额外新 CI、数据上传、计时器、媒体或权限。
- 构建号 53。整个合批源码本地16个 Swift 文件语法、shell语法及32个图片验证器固定用例实际通过。v0.61.0（build 53，run 51957295279）已通过真实 Xcode 27.1 Release/core 与32个截图验证器固定用例；未签名 IPA 124242780 字节，SHA256 5e83bb14c71fc69616bff26de071c03c4455630ddcf7f766b04f50e9f901e493，内嵌资源122239713字节，已交付。iPad job 160647095925 真实8张2064×2752原图及全部严格门禁通过；iPhone job 160647095849 真实终态 FAILURE（2项：Live Activity 返回后的统一状态检查超时、缺必需 protected-shortcut.png）。实际 PID36354 已于14:30:50呈现助眠全屏，14:30:51真实返回专注；诊断原图为普通专注主页、计时真实继续，主线程样本正常空闲循环而非死锁；旧 launch-only 捕获视图的等待循环仍耗满20秒，原最终保护快照未被证明，不能据实际导航推断全部状态保持，也不等同于已实测锁屏/灵动岛系统触碰。实际归航 PID27472 完整同PID真实关闭及独立睡眠/音频不变成功；真实短横 PID40152 主钟86pt、主操作64pt、舞台346pt且互不遮挡，原2868×1320横向实拍首帧/截图通过；PID41143 两张1320×2868纵构图天气实际通过。运行/重置保护真实确认、多站停靠及当前下一站、实际夜旅五边界及取消定时保留双播放/立即停止释放两播放器均通过（PID32344、16069、19999）。 锁屏/灵动岛原生系统入口仍须签名后的真机独立验证。

## 0.58.0 — 2026-12-26（真实夜旅安排、专注截止与短横屏；合并 v0.55–v0.58）

- v0.55：只在已有「渐暗与结束方式」展开区显示实际夜旅安排。运行取真实 SleepTimer 截止及本段时长，未开始或已结束只示例下次相对设置；同一时刻合并起点、自动渐暗、自动静听、环境音渐弱。0秒渐弱、短会话、手动静听和本次恢复均正确区分。
- v0.56：紧凑手机、大字号或窄窗口无需横向滚动寻找当前站，直接显示实际当前站、下一站及真实计划时长；较宽界面保留完整实际路线及辅助语义。真实本站完成等待续程、停靠、暂停与最终抵达不混淆。
- v0.57：正在运行的专注旅途与助眠展示真实本地截止时刻，跨日标注日期。多站仅当前站或停靠结束，最终运行段才有全程终点截止；等待续程、暂停、秒表与未开始不假定何时抵达。黑窗与渐弱重叠、环境音中断等待恢复、自然结束仍明确区分。
- v0.58：依据 v0.54 的真实短横屏原图（2868×1320），主钟被底部四项工具和音乐信息挤出可视区域；重做短宽主页为左侧紧凑主舞台、右侧玻璃辅助区/MusicBar，展开功能独立滚动。修正归航夹具初始全屏重复请求的确定性缺陷及实际关闭生命周期交接，原同 PID 真实状态快照不放宽。真实横屏必须在截图前证实钟面及主要操作完整位于左可视区、互不重叠且不被右区遮挡；竖屏两帧须在左右固定背景区域分别具有显著像素变化，拒绝只改中央计时数字或单侧。
- 三项展示均为只读投影，横屏与导航只改实际展示/交接，不新增计时器、周期刷新、媒体、持久键或权限；原任务、声音、Apple Music、官方外链播放及隐私边界不变。新增纯核心测试与同 PID 真实 UI 检查：实际夜旅设置挂载、当前停靠及下一站、专注和助眠实际截止标记；仅增加一张真实夜旅安排截图。
- 构建号 52。v0.55–v0.57 本地 Swift 语法、shell 语法与 28 个图片验证器固定用例已通过；本批新增2个负例和实际归航/横屏几何状态门禁，累计 12 个 Swift 文件语法、shell 语法及 30 个固定用例已通过；实际 v0.54 两张竖屏原图双侧背景门禁已通过。实际 Xcode 27.1 Release/core 已通过，未签名 IPA 124205972 字节（内嵌资源122239713字节）已交付。run 51954658368 的 iPhone 160635368720、iPad 160635368633 两项独立模拟器作业均在未实际开始的队列阶段取消，无实际截图/日志；完整工作流未通过，不能宣称功能失败或已证明横屏及归航修复。签名后真机仍待验证。

## 0.54.0 — 2026-12-26（归航、圆润旅途及独立横竖窗景；合并 v0.50–v0.54）

- v0.50 真实回归修复仅 DEBUG：实际打开音景工具区与混音表单，校验已选独立环境音、两个真实播放器播放及停止、仍挂载表单和同 PID 截图。保留原 v0.49 风幕阶段握手及所有严格门禁。
- v0.51 自然完成产生只读抵达回执，使用前序真实绝对截止与本段实际时长；明确区分停靠、学习、番茄休息和终点，不记录重复历史、不自动勾选作业、不为秒表制造终点。
- v0.52 在真实终点且不存在运行/暂停保护旅途时，可主动归航至助眠准备或当前夜旅；首页及全屏回到唯一 Dashboard 导航，保留已有独立助眠截止、声音、场景、专注与 MusicKit。
- v0.53 响应用户要求，主计时采用系统 SF Pro Rounded 及等宽数字，克制的真实正/倒计变化；清晰的比例站点、学习段/停靠段、真实出发和抵达。尊重纯净/减弱动态。
- v0.54 响应用户的雨林构图要求：按真实 viewport 选择方向正确的媒体；横屏优先既有 2304×1214 实拍循环，竖屏使用 2160×3840 原生纵构图摄影与实时雨雾，常见长屏保留约 82% 原纵构图宽度（旧横视频约 24%），极端比例等比适配不拉伸。并非新的原生竖屏实拍；未找到符合许可和质量的竖屏影片，保留未来独立资源槽，无新增二进制资源。详见 Docs/RainOrientation.md。
- 核心新断言，真实自然完成、主动归航、混音已挂载、真实横/竖窗口与纵向动态天气两帧；原有门禁全部保留。构建号 51；API、音源、权限、持久键及业务时钟不新增。实际 Xcode 27.1 Release/core 已通过，未签名 IPA 124142014 字节已交付。iPhone 实际终态失败2项（PID24198真实全屏已关闭但归航未切助眠、缺必需归航图），iPad 作业取消，未证明双设备完整通过。混音修复与横/竖两个独立媒体分支确实通过同 PID 实测，实际短横主钟布局暴露遮挡，已纳入下一批修复。实际设备验证仍待。

## 0.49.0 — 2026-12-26 (夜旅可靠性、低耗与辅助功能)

- 迁移到 iOS 27 音频生命周期事件：系统中断保存本次真实播放意图及双层声景位置，系统建议恢复后仍校验同一输出及真实助眠截止；停止、输出断开、未知输出或过期均不自动播放。移除弃用的中断枚举；来电、蓝牙和锁屏实际行为待真机验证。
- 闲置辅助时钟和后台助眠读数停止周期刷新；自动渐暗只在临近实际截止的渐暗窗口安排周期更新，严重/临界温度时原生天气冻结。原始高清资源和播放声音保持不变，实际功耗收益待测。
- 非阻塞通知协调补齐固定 ID 异步添加的迟到回调顺序、真实剩余时长、首次遗留清理、重复空态取消去重及授权错误 generation 保护。新增可控回调核心用例，不假定系统通知实际送达。
- 计时读数使用与视觉一致的中文时分秒辅助语义；辅助大字体时主操作独占一行、原有时长预设和模式改为易读菜单，助眠时长预设、渐弱与呼吸控件提高至至少 44pt；自然完成的纯黑幕为独立可恢复的辅助导航区域。
- v0.48 实际 iPad 八图通过，但 iPhone 风幕阶段的三个截屏都已错过真实状态，完整 smoke 失败。v0.49 的仅 DEBUG 模拟器夹具按每次唯一 token 和同一真实 PID 使用阶段握手：实际双层环境音与同一自然截止、真实黑幕挂载、截图通过原门禁后的确认及实际恢复都必须成立；迟到或错误截图标记为无效诊断图。不改生产计时或降低任何图片门槛。
- 不新增媒体资源、业务计时器、持久化键、权限或系统亮度操作。实际 Xcode 27.1 Release、Swift core 及 20 个固定图片用例已通过，iPad 八图与独立 smoke 实际通过；iPhone 风幕三张实图及同 PID 七个真实阶段 marker 全通过，但整个 iPhone smoke 因原混音 DEBUG 音景控件未挂载、两个播放 marker 缺失而仍失败。真机设备验证见 Docs/DeviceValidation.md。

## 0.48.0 — 2026-12-26 (聚焦舞台精修与结构拆分)

- 根据 v0.47 双设备实际模拟器图调整玻璃标签对比、全屏控件、计划栏密度及手机辅助计时，保持真实窗景、居中目标和计时主操作。
- 计时设置、环境控制和 DEBUG 预览驱动拆为独立模块，保留全部持久化键、真实状态及原有 marker。
- 专注与助眠共享短状态反馈；真实到站仅一次精致渐变环。在后台、静听或减弱动态时取消非必要装饰。
- 修正黑窗截图验证固定采样区域，避开实际控制舱，同时保留原黑色阈值、多窗口负例及同 PID 渲染树移除门禁。

## 0.47.0 — 2026-12-26 (聚焦舞台)

- 重新组织首次打开的视觉层级，居中的目标、时间与唯一主操作；辅助功能通过原生玻璃工具舱按需展开，iPhone/iPad及全屏助眠保持一致。
- 修复现场发现的通知 IPC 阻塞主线程：固定通知 ID 的请求由单一后台串行 worker 处理，按实际截止时间与最新 generation 排期；核心计时不等待通知服务。保留真实状态和同 PID 验收，系统通知实际送达仍需真机验证。

## 0.46.0 — 2026-12-26 (Windowline 重构第二阶段)

- 专注首页和全屏共用计时读数与操作；严格区分旅途、进度线、环形和极简样式。多站旅途和静听仍使用真实旅程状态。
- 专注/助眠全屏共用窗景工具栏和玻璃音景区；横屏、竖屏和 iPad 计划栏独立留位，纯净模式保留真实时间、音乐文字及退出/恢复入口。
- 维持 B 站官方播放器与离线切换，不覆盖播放器；保留独立助眠截止、自动夜窗和本次恢复、结束幕、呼吸及音景设置。没有新增媒体、权限或第二个播放器。

## 0.45.0 — 2026-12-26 (Windowline 重构第一阶段)

- 重做专注和助眠首页：连续窗景、紧凑导航、单一计时主操作；iPhone 按需展开次要区域，iPad 使用独立计划栏，Apple Music 保留底部空间。
- 抽离窗景布局、专注展示与准备、学习计划栏；共用原有专注及助眠状态机。折叠区域不挂载细节，任务列表只汇总一次专注时长，不再为每项任务单独更新。
- 保留旅票、多阶段旅程、计时设置、动效偏好、不计休息的统计及助眠自动静听。

## 0.44.0 — 2026-12-26 (内部迭代)

- 助眠新增夜旅阶段提示，以及最后 2 / 5 / 10 / 15 分钟自动静听黑窗（默认关闭）。
- 前台和全屏共用助眠的绝对截止时间及原睡眠唤醒循环；黑窗移除场景、缩略图及视频渲染，本次恢复后不会再次进入，手动静听和音频设置保持独立。
- 自然截止保留已黑的背景，避免突然变亮；可恢复背景，不改系统亮度或锁屏状态。

## 0.43.0 — 2026-12-26 (内部迭代)
- App Intents 原生快捷入口：规划、开始25分钟、返回原旅途，前台一次性请求，保持现有运行/暂停/中间站及音景；不暴露用户目标。
- 保护过期请求、正在编辑的表单与后台旅途；加入快捷请求纯状态测试及应用内真实交接测试（系统 Siri/快捷指令需要真机另验）。
- 拆分设备模拟器验收，构建后并行独立 iPhone / iPad，分别检查对应真实画面和日志，不以超时掩盖缺失。

## 0.42.0 — 2026-12-26 (内部迭代)
- 多站旅途规划：2–4个自定义专注站点、可选0–30分钟公用停靠、全程与学习时间预览、上次路线本地复用。单一绝对时间状态机持有当前站和暂停进度；明确续程、末站自然完成抵达、真实停靠不计学习。
- 主页和全屏自动显示旅途路线、当前站和续程动作，锁屏及通知仅提供通用阶段信息；替换路线需确认，后台不自动补记或续程。
- 兼容旧持久化与本地备份；损坏路线不会续跑或虚增历史。新增路线状态机与实际模拟器首站等待/显式停靠回归入口，待合批编译。

## 0.41.0 — 2026-12-26 (内部迭代)
- 自定义旅途票卡：保存最多六张常用专注目的地，可编辑名称、1–240分钟与目标；一键选票、明确出发、保留沉浸与声音选择。
- 复用既有绝对时间状态机和任务归属；收藏编辑不启动或打断当前专注，运行中拒绝替换，暂停进度须确认。
- 新增本地序列化、校验、容量、运行保护、实际截止与抵达回归测试；Xcode编译待批量验收。

## 0.40.0 — 2026-12-26 (内部迭代)
- 四个标准背景（窗雨、雪夜、夜海、壁炉）采用 HEVC (hvc1)，保留1080p原生像素、24fps和时长，逐场实际全帧及局部对比筛选；雨林、溪流、4K及六种无损音保持原文件。
- 严格补齐模拟器验收：首屏排除状态栏后的内容检测，实际遇到白屏可有限重试而不能当成通过；四个标准新视频要求真实AVPlayer首帧就绪和截图；继承v0.38移除失败掩盖，保留诊断产物。

## 0.39.0 — 2026-12-26 (内部迭代)
- 专注旅途与助眠独立静听模式：纯黑背景完全移除实拍视频、照片、实时天气、B站网页和无用动效。保留真实计时、目标、环境音和必要控件，选择一键可恢复，不启动音频、不改变既定截止或场景。
- 静听模式停止音乐进度轮询与30FPS图形刷新、睡眠光环，只保留必要的一秒时间更新及真实音乐状态；缓存及时清理。加入两种静听实机模拟器截图门限与状态回归断言。

## 0.38.0 — 2026-12-26 (内部迭代)
- 专注旅途成为默认新计时样式：出发、途中、终点和番茄停靠，目标优先采用本次意图或已选任务，真实时间驱动简洁轨迹；正计时不捏造终点，暂停固定进度，完成后抵达。
- 首页和沉浸全屏共享一条轻量路线，纯净模式保留目标，原实拍背景、音乐与可快速勾选任务仍可使用；传统光环和其他样式保留。图形每0.5秒更新而非持续30fps。
- 修复 v0.37 批量模拟器超时被 continue-on-error 掩盖的问题：iPad+ iPhone完整验收使用更合理的时间预算，实际失败必须显式失败，保留诊断产物。

## 0.37.0 — 2026-12-26 (内部迭代)
- 专注计时改为按绝对截止调度，长时间计时每60秒才进行一次后台状态检查，正计时取消无效轮询；临近截止精准唤醒，系统时钟调整立即重新计算。原视觉计时进度、归零、番茄自动切换与锁屏通知保持独立。
- 助眠稳定播放阶段每30秒检查，渐弱时每秒更新并在真实截止停止；调整渐弱偏好或系统时钟即重新调度。编辑学习计划一次提交，避免多次全量持久化。

## 0.36.0 — 2026-12-26 (内部迭代)
- 原生4K窗雨和溪流重新压缩为兼容iOS的HEVC (hvc1)，留存原画面分辨率、24 fps、时长及静音循环；雨林和六种无损环境音保留原文件。
- 设备发热、低电量、手动节能或离开页面时主动释放本地/联网视频播放资源；发热时减少天气动效，临界温度与减弱动态效果停止天气运动、内存告警清空闲置摄影缓存，不修改用户选中场景/音源。

## 0.35.0 — 2026-12-26 (内部迭代)
- 睡前渐暗流程：同一助眠绝对截止驱动 5/10/20/30 分钟渐暗、可调结束暗度、可选结束纯黑屏（默认关闭，轻触恢复），不修改系统亮度；自然结束停止视频与两层环境音，不影响专注或 Apple Music。
- 呼吸光环加入更轻柔的旋转流光和阶段状态；低电量/减弱动态效果优先。自定义助眠收藏可保存渐暗偏好，纯黑屏仍需明确开启。
- 批量模拟器验收加入真实临近助眠截止、两声源停止、纯黑屏、恢复界面日志和截图；核心测试覆盖渐暗、可选黑屏及旧收藏兼容。
- 摄影背景按实际屏幕像素解码，节能模式降低解码尺寸、控制缓存内存，保留高清原始素材。

- 助眠截止优先于场景切换、音频准备和系统中断恢复，避免迟到回调误消掉自然结束提示。

- 批量构建验收严格要求两种设备、助眠三阶段截图和高清动态两帧，缺失或异常画面明确失败。

## 0.34.0 — 2026-12-26 (内部迭代)
- 专注仪式：15 分钟轻量冲刺、25 分钟番茄、50 分钟深度心流、90 分钟长时阅读，一键开启；可写简短本次意图，选择是否进入沉浸、是否播放当前环境音。运行中不能误替换，暂停进度需要确认，历史与已选作业 attribution 保留。
- 全屏电影式计时盘：默认真实进度流光光环，可在全屏切换经典进度或纯净数字；低功耗和系统减弱动态效果优先，现有已验证完成涟漪、右侧学习计划、MusicKit保留。

## 0.33.0 — 2026-12-26 (内部迭代)
- 专注和助眠六组精选声景与24个本地自定义收藏：组合场景、画质、独立音源、双层混音、总音量、应用内调暗、助眠时长与渐弱，首页及沉浸全屏可访问。
- “使用组合”只恢复设置，正在播放时按原助眠截止平滑切换，静音时绝不自动重播；助眠组合另有显式开始入口，已有助眠计时时禁止误重置。
- 架构新增纯 ScenePreset 模型、持久化 ScenePresetStore、共享视觉设置 ScenePresetCoordinator 与原子音景应用接口；不保存外部影片链接或学习任务。

## 0.32.0 — 2026-12-26
- 围绕专注和助眠重构首页：双主空间原生玻璃切换器、分离自适应布局与核心领域状态、专注页面保留全部计时及辅助计划。
- 独立助眠空间：真实环境音截止、原始时长进度光环、15/30/45/60/90分钟、自定义1–180分钟及渐弱方式、可选柔和呼吸光环、应用内调暗，不改变学习计时或Apple Music。
- 单独的助眠全屏空间，支持纯净控件、快速场景与混音切换；转场仅针对轻量位移/透明度/选中态，减弱动态效果、节能及低电量优先。

## 0.31.0 — 2026-12-26
- 高清场景包：窗雨与瀑布溪流新增原生3840×2160静音实拍循环（重新选材而非放大），保留标准场景切换；实拍片源、海报和缩略图逐个校验。
- 高清雾林使用原始3311×4967实拍摄影裁切成2160×3840竖屏/3200×1800横屏，叠加实时多层雨丝和雾光；明确区分摄影实时渲染与实拍视频，仍可恢复旧动态雨林。
- 首页/全屏画廊切换高清场景，标注原生4K；节能、低电量和减弱动态效果优先。CC BY-SA派生视频与海报按同许可署名，雾林为CC0。

## 0.30.0 — 2026-12-26
- 沉浸全屏新增学习计划：iPad 与宽屏右侧常驻玻璃任务栏，窄屏 iPhone 可点击顶部清单按钮打开右侧紧凑任务栏，计时器仍清晰可见；纯净模式隐藏。
- 今日/未来/全部筛选，完成进度与圆形勾选、划线即时同步首页，不必退出全屏；计时、背景与底部 Apple Music 信息保持独立。

## 0.29.0 — 2026-12-26
- 自定义双层环境音：可将雨林、窗雨、雪夜、夜海、溪流与壁炉中两种不同环境音混合，实时调节比例、统一总音量。
- 同一音源自动去重；静音、系统中断和助眠定时不会因调整混音而意外重启，结束渐弱同时作用于两层。
- 首页及沉浸模式共享原生混音面板；配比本地保存，Apple Music 与学习计时不受影响。

## 0.28.1 — 2026-12-25
- 修复沉浸计时完成预览停在最后一秒的风险：统一由窗口生命周期持有一个实际计时协调器，不随首页/全屏切换停掉；先提交完成状态再安排触觉反馈。
- 简化一次性光效任务的生命周期，取消过期重复动画；CI 增加真正完成状态与光效日志及结束后截图检查。

## 0.28.0 — 2026-12-25
- 专注与倒计时真实完成时新增一次性流光涟漪和粒子亮点，首页与沉浸共用，不遮挡控制，不在高频计时期间闪烁。
- 尊重系统减弱动态效果、节能、低电量与动效开关；过期后台恢复、休息结束和手动跳过不触发庆祝，新增纯核心触发边界测试。

## 0.27.0 — 2026-12-25
- 视觉场景画廊：首页六种真实实拍静帧缩略图，沉浸顶部原生弹层带真实预览与玻璃选中描边，适配 iPhone 抽屉与 iPad 锚定弹窗；选择时动态背景持续可切换，计时窗口内不中断。
- 轻量预览从已授权静帧缩小生成且校验SHA256，不启动额外视频解码。保留离线雨林、已导入本地及已配置 B 站视频入口，并让音乐封面动效也遵守低电量。

## 0.26.0 — 2026-12-25
- 按用户要求增强原生流光动效：六场景切换使用单解码器与上一场景摄影帧的0.52秒淡化，快速重复切换可中断，不锁定操作。
- 重新设计计时环刻度、渐变进度和端点流光，单调真实时间更新；卡片首次入场有轻微非均匀层次，计时按钮/场景和时长选中态、全屏音乐封面有短促反馈，标题居中。
- 新增流光动效开关，系统减弱动态效果、低电量或节能均优先；不增加视频解码器或降低原有素材画质。采用项目级固定版本 Matt Pocock 与 Emil Kowalski 技能，文档和测试同版保存。

## 0.25.0 — 2026-12-25
- 性能：未运行学习计时停止不必要的250ms轮询；进行中仍保障结束和番茄自动衔接，后台按绝对截止恢复。闲置统计与作业时长刷新降低频率。
- 动态视频仅在播放意图变化时调用 play/pause，切换视频时尽量避免重复设置全局音频会话，减少与 Apple Music/独立环境音的干扰；六段真实视频质量不变。新增播放意图状态测试。

## 0.24.0 — 2026-12-25
- 新增按倒计时、专注、短休息、长休息区分的更多时长预设，包含常用考试75/90/120/150分钟；菜单直接自定义分钟数。
- 防止误重置：运行中禁止切换计时模式或时长，暂停且已有进度时选择不同设置需确认，同一预设不改变已有进度。

## 0.23.0 — 2026-12-25
- 沉浸全屏新增顶部场景菜单，可直接选择六种背景，不退出全屏。支持切至离线雨林、已导入本地视频、已添加 B 站官方播放器。
- 首页和沉浸全屏共享持久化场景选择，切换不重置专注计时或助眠截止，仍可选择独立声音。纯净模式保留静态场景标题，隐藏菜单。

## 0.22.0 — 2026-12-25
- 助眠定时增加 5、10、180 分钟预设，以及 1–180 分钟的自定义时长；可选择立即停止或 15/30/60/120 秒柔和渐弱，渐弱偏好本地保存。
- 修复截止后切换场景可能意外重启环境音的边界情况：自动切换严格尊重绝对助眠截止时间；新定时或手动播放才允许恢复。Apple Music 与专注计时不受影响。

## 0.21.0 — 2026-12-25
- 今日和最近7天的科目专注分布；以实际记录和当前作业归类，支持查看全部科目。未分类、未关联、已删除作业单列，不丢失专注时长。
- 作业预计剩余时间统计改为一次遍历历史记录，提高长时间使用后的性能。

## 0.20.0 — 2026-12-25
- 作业详细添加：一次录入标题、科目、备注、重要度、截止日期和预计分钟数；快捷添加保留。
- 每项显示已专注/预计分钟及进度条，预计时间耗尽不自动勾选完成；统计当前列表未完成任务预计剩余时间，未知估时数量单列。
- 可选手动、截止日期、重要优先排序，不改变用户手动顺序；手动模式仍可置顶。旧任务及备份迁移无需手动操作，备份拒绝非法估时；新增核心统计与排序测试。

## 0.19.0 — 2026-12-25
- 补齐夜海与森林溪流真实动态视频：真实满月、海浪及苔藓岩石间水流，24fps 无音轨平滑循环。六种内置场景均支持无需联网的实拍动态背景。
- 使用视频匹配摄影帧与原生实时光影；真实海浪视频稳定夜空时单独检测海浪区域实际帧差，其他场景仍按全画面检查。所有授权来源入库、无原声。

## 0.18.0 — 2026-12-25
- 新增三种实拍动态循环：夜窗真实雨滴、雪夜松枝真实落雪、炉中燃烧火焰（全无音轨、24 fps，平滑首尾过渡）。与雨林共四种实拍视频，均离线；夜海与溪流仍使用摄影+实时光影。
- 动态视频加载前和停止时使用来自同一视频的匹配摄影帧，支持切换光影渲染；低电量/节能时改为 15 FPS 动态光影，尊重系统减弱动态效果与后台状态。
- 新增视频完整性、时间帧、静音轨和运动/循环缝合验证；三种新视频以本地固定分片组装，无需第三方网络。

## 0.17.0 — 2026-12-25
- 独立音景：可让任意场景画面配任意自然环境声，或自动跟随画面；切换画面时若音源相同不重启，助眠截止时间不变。主界面和全屏均有快捷声音来源选择。
- 用户明确指出雨林不应有阳光：移除当前晴天 HDRI，改用真实阴雨森林高清 2304×1214 24fps 视频，去音轨、调色并在 26.5 秒循环接缝交叉淡化，原片无直射阳光；阴雨帧实时天气备用。新增阴雨、原片、夜色三种光照。保持减弱动态效果与后台暂停。
- 根据 v0.16 真实截图提高沉浸计时字体可读性，轻量中心光罩保留背景，底部 MusicKit 信息栏不变。
- 新增独立音景选择状态的核心测试。

## 0.16.0 — 2026-12-25
- 用户反馈背景简陋：默认切换六种真实摄影质感背景；雨林采用 Poly Haven CC0 实拍 360° HDRI，经过曝光、色彩与雨天光影调校，以 Metal 实时透视相机运算；无法使用 Metal 时有匹配方向的摄影板。
- 窗雨、雪夜、夜海、溪流、壁炉采用经过许可证核验的真实照片，分别裁切手机竖屏/宽屏，实时动态雨丝、空气雾光、雪花、水面高光和暖火光。保留原生插画切换、本地视频与 B 站官方播放器。
- 全屏沉浸底部新增紧凑 Apple Music 当前歌曲、专辑封面、艺术家及播放控制；默认展示，纯净模式可隐藏，不覆盖官方视频控制。
- 优化资源：单张雨林 GPU 纹理、缓存摄影板、离开首页时释放背景与 MusicKit 显示，统一暗度和节能设置；明确摄影来源和许可，动态光影是程序渲染，不声称完整 3D 模型。
- Debug 定义修复实际全屏截图 smoke 的启动参数；照片资源固定保存于私有仓库及 SHA256 manifest，CI 不必重复请求第三方图库，避免网络限流。

## 0.15.0 — 2026-12-25
- 新增 B 站官方外链播放器雨声背景模式：支持 BV 号、完整视频链接和 b23.tv 分享链接；应用内提供无音乐雨声搜索入口，由用户明确选择。
- 本地原生渲染、本地用户视频和官方联网视频三种来源独立切换。只使用 B 站公开文档的播放器，默认静音，系统允许时自动播放（减弱动态效果下手动开始）；不提取媒体流、不下载视频、不绕过站外播放、会员或地区限制，保留原始播放器控件与原视频入口。退出/后台时停止加载，网络错误可尝试重载或一键切回离线。
- 沉浸全屏重新适配横竖屏、安全区和宽度；纯净模式减少控件干扰，视频舞台与计时界面分区以保留可交互的视频控件。
- 雨林增加静态树皮细节、风向统一的渐弱雨丝；按四个深度档批量绘制雨尾/雨尖，将逐粒绘制合并为 8 次 Canvas 描边。增加节能帧率/粒子适配和背景暗度可调；保留减弱动态效果。纯核心测试新增 BV/URL 安全解析与默认静音验证。

## 0.14.0 — 2026-12-25
- 用户要求真实、高质助眠声：采用明确获准使用的真实自然现场录音，雨林为原生 48 kHz 双声道实录，统一处理为 Apple Lossless 48 kHz 离线循环，保留原始录音带宽。
- 场景从三种增至六种：雨林、窗雨、雪夜、夜海、溪流、壁炉；新场景有各自原生动态绘制、静态模式与低电量帧率适配。
- 环境音最长 110 秒：4–5 秒交叉淡化、去低频杂音、声音电平匹配与瞬态保护；雪夜为实录风声加原创空气层。所有声音无网络播放，不含音乐。
- 设置新增录音出处、作者、CC0、公共领域与 CC BY 3.0 许可链接，注明编辑；生成脚本锁定原始文件 SHA256，并校验 ALAC 编码、采样、时长、电平、峰值和接缝。
- 保持原 iOS 27 Liquid Glass 计时和学习功能；新选择器适配手机和宽屏。

## 0.13.0 — 2026-12-25
- 修复计时设置进入时自定义长休、组轮数、自动衔接未正确回显的问题。只调整视觉、通知、每日目标或自动衔接不会重置当前计时。
- 通知权限显示实际 iOS 状态、静默/禁用声音提示和系统通知设置入口；授权后按现有截止时间恢复后台提醒。
- 前台自然完成提供可关闭的触感提示，过期后返回不重复提示；仍使用系统本地通知，不伪造权限状态。
- 增加设置草稿与重置判断测试；Xcode 27.1 构建成功（run 51786040393），已交付。通知和触感效果需真机验证。

## 0.12.0 — 2026-12-25
- 环境声响应 iOS 电话、Siri 等音频中断，仅在系统许可且助眠截止时间未到时恢复播放。
- 耳机或蓝牙输出断开时安全停止，不自动切到扬声器；媒体服务重置后需手动重新播放。
- 在等待恢复期间可以手动取消；切换场景不会提前恢复声音。助眠定时保持原绝对截止时间，超时不再恢复。
- 增加核心恢复状态测试；Xcode 27.1 编译成功（run 51785548993），已交付。硬件中断、拔耳机、蓝牙断连需真机验证。

## 0.11.0 — 2026-12-25
- 设置新增离线学习数据备份：JSON 保存任务、计时状态、学习历史和每日目标；反复测试安装前可以导出。
- 不影响运行中的计时，备份冻结独立副本；恢复前校验版本、文件大小、任务 ID、内容与时间范围，需要明确确认替换当前数据，恢复后计时暂停。
- 导出最近 30 天真实专注分钟和完成轮数的 CSV，可供 Numbers/Excel 分析，无任务标题。
- 备份不包含视频、歌曲或账号信息，完全通过用户选择的系统本地文件保存/导入。
- 增加备份往返、实时计时不受影响、日期统计、CSV、文件损坏/版本/重复任务 ID 校验测试。Xcode 27.1 核心检查和 IPA 编译成功（run 51784633723），已交付。

## 0.10.0 — 2026-12-25
- Apple Music 底部栏新增真实播放进度、点击封面与歌曲信息打开完整播放界面；宽屏可上一首。
- 展开面板展示实时授权的歌曲/艺术家/封面、上一首/播放暂停/下一首及时间进度，可在已知且有效时长的歌曲中拖动定位。
- MusicKit 缺失时长、NaN 或直播媒体不伪造进度；拖动过程中换歌不会误定位新曲。授权拒绝提供系统设置入口。
- 新增纯核心播放时间与边界检查，保持环境音和系统 Apple Music 独立处理，不下载或代理受保护音乐。
- Xcode 27.1 核心检查与 IPA 编译成功（run 51783894132），未签名 IPA 已交付；真实 Apple Music 播放功能需要授权设备验证。

## 0.9.0 — 2026-12-25
- 新增 WidgetKit / ActivityKit 锁屏实时活动和 iPhone 灵动岛计时界面，设置内显式开启，默认不自动创建锁屏活动。
- 通过系统动态计时 Text 显示倒计时或正计时，暂停保持静态时间，重置/完成清理活动；串行合并快速状态更新，避免旧更新覆盖新状态。
- 默认只展示模式、阶段和时间，不暴露任务名称或备注；无推送服务或远程数据传输。
- 新增原生 WidgetKit 扩展目标与自动嵌入，构建验证 .appex 包含在 IPA 中，安装时主 App 和扩展均需签名。
- Xcode 27.1 核心检查及 IPA 编译成功（run 51783064487），主 IPA/Widget 扩展包结构已确认并交付；锁屏和灵动岛实际展示需真机支持。

## 0.8.0 — 2026-12-25
- 完整番茄钟循环：默认 25 分钟专注、5 分钟短休、每 4 轮进入 15 分钟长休，规则及快捷时长可自定义。
- 计时主界面显示当组轮数，长休/短休标识与跳过休息按钮；全屏模式同步。
- 前台自动衔接阶段是可选设置，默认关闭；仅准时、前台完成才自动启动下一阶段，后台长时间离开时不会虚增学习时长。继续使用绝对截止日期计时和系统通知。
- 增加状态机测试：长休触发、跳过休息、新组、前台自动衔接、后台回归不自动计时。
- 每版本仍编译 IPA；模拟器截图仅在视觉影响提交标记 [preview] 或手动运行时执行，减少不必要的私有 Actions 消耗。本版含可见界面变更并执行模拟器。
- 核心检查与 Xcode 27.1 IPA 编译通过（run 51782331790），未签名 IPA 已交付。

## 0.7.0 — 2026-12-25
- 根据 v0.6 iPhone/iPad 实拍模拟器截图精简手机端布局：151pt 计时环、紧凑头部与间距、短快捷按钮；宽屏保留完整双栏。
- Apple Music 栏从滚动浮层改为独立底部区域，手机使用更紧凑封面尺寸，避免遮挡滚动内容。
- 内容卡片双层通透材质、弱化边框、设置可调雾化；启用系统增强对比度自动增加遮罩；真实 Liquid Glass 交互控件保留。
- 雨林增加板根、自然树枝和叶片连接、雨湿水面细纹，背景模式菜单使用场景配色。
- Xcode 27.1 核心检查、IPA 和 iPhone/iPad 模拟器截图均通过（run 51781244010），均已交付。

## 0.6.0 — 2026-12-25
- 学习计划新增“设为当前专注”，主计时和全屏沉浸显示任务名；任务行显示实际投入分钟。
- 运行中切换任务按精确时间切分学习记录，不重置计时、不虚增时长；休息阶段不计入工作，勾选完成或删除时解除关联。
- 新增针对任务归属、时间切分、截止点和休息的核心检查，保持旧版数据兼容。
- Actions 新增真实 iOS 27 模拟器启动和 iPhone/iPad 截图生成步骤，IPA 与模拟器预览产物分别保存，失败如实记录。
- Xcode 27.1 iOS 27.1 SDK 核心检查与 IPA 编译成功（run 51779143989），IPA 已交付。初次模拟器成功启动 App，但 iPhone Duo 的两块显示屏导致 screenshot 命令歧义，未生成截图；修复后同一版本 CI（run 51779966560）成功，iPhone 与 iPad 均实际启动且截图已交付，不重复发布 IPA。

## 0.5.0 — 2026-12-25
- 雨林背景改为原生实时 2.5D Canvas 渲染，五层森林景深、渐变树干和枝叶、近景叶片摇摆、雾气与积水涟漪、三层雨滴。
- 细雨、稳雨、大雨视觉密度可切换；自动尊重系统减弱动态效果、低电量模式（降至 15fps）以及 App 前后台状态，保持离线。
- 新增本地雨林视频背景选项，导入设备 MP4/MOV/M4V（上限 300 MB）到 App 沙盒；AVQueuePlayer + AVPlayerLooper 静音循环，环境声与 Apple Music 独立。无视频时原生渲染依然可用。
- 主页面与全屏沉浸不重复播放/渲染；低对比中央区域留给计时器与文字。
- 静态检查和 Xcode 27.1 CI 构建成功（run 51778579281），未签名 IPA 已交付；真实设备视觉/帧率、后台混音待验证。

## 0.4.0 — 2026-12-25
- 学习计划新增九学科分类、备注、截止日期、重要标记、今日/未来/全部筛选；过期未完成任务仍在今日，完成状态和日期可靠保存。
- 任务清除限制在当前筛选列表，并增加用户确认；新版 Codable 可读取旧版任务。
- 倒计时与番茄阶段增加快捷时长选择；运行中锁定，避免误重置。
- Apple Music 栏固定在底部，可在滚动学习计划时持续显示当前播放。
- 增加任务截止日期、今日/未来筛选、完成日期与持久化检查。静态检查及 Xcode 27.1 CI 构建通过（run 51777894817），未签名 IPA 已交付。

## 0.3.0 — 2026-12-25
- 新增夜海场景：月光、海平面与低成本动态波纹，24 秒原创建浪立体声循环。
- 新增与学习计时器独立的助眠定时（15/30/45/60/90/120 分钟），最后 30 秒曲线渐弱，结束后停止环境音；全屏界面同样可设置。
- 环境声开播与换场景交叉淡入淡出 0.8 秒，不影响系统 Apple Music 的播放状态；刷新时校验助眠截止时间，避免切回 App 后超时仍播放。
- 追加助眠计时精确截止、淡出曲线、取消恢复测试；全屏计时到点状态更新。
- 雨林/雪夜继续采用程序化场景；摄影背景生成额度暂未恢复，不冒充真实图片。静态检查与 Xcode 27.1 CI 编译通过（run 51776696722）；未签名 IPA 已交付，后台音频待真机实测。

## 0.2.0 — 2026-12-25
- 新增今日专注时长、每日目标、七日统计与今日番茄钟轮数，时间按实际专注区间记录；跨午夜按本地日历分配，不统计番茄休息阶段。
- 暂停、恢复、重置、超时、模式切换及重启能够保留有效专注区间；v0.1 数据兼容，不虚构历史时长。
- 学习任务支持编辑与置顶。
- 增加全屏沉浸模式，与主页共享计时器和环境音。
- 扩充状态机检查，覆盖跨午夜、暂停、重置、晚恢复、休息不统计、旧版数据迁移。
- Xcode 27 workflow 从源码自动生成原始环境资源，避免把大二进制直接提交 Git 仓库。
- 静态检查与 GitHub Actions Xcode 27.1 编译通过（run 51776202506），未签名 IPA 已发给用户。

## 0.1.0 — 2026-12-25
- 首版 SwiftUI 学习仪表盘与宽屏双栏布局。
- 按绝对日期计算的三模式计时、阶段切换与暂停恢复；本地任务和计时状态持久化。
- 程序化雨林、雪夜背景动画及原创立体声循环环境音。
- MusicKit 当前播放显示及基础控制。
- 完整 Xcode 工程、资产、核心状态机检查、Xcode 27 专用 GitHub Actions workflow。
- Xcode 27.1 / iOS 27.1 SDK Actions 构建成功（run 51775691768），未签名 IPA 已发给用户；未在真机运行验证。

## 下一轮候选
- 首先核实可能的 Swift 编译警告和边界；增强后台计时的通知和重启恢复行为。
- 优化背景的视觉层次、雨滴动效/雪景窗户构图及低性能设备开销。
- 提升专注记录（按日统计实际学习时长与完成轮数）、快捷时长和任务编辑能力。
- 检查 MusicKit 在真实设备上实时刷新和无授权时的状态、音频中断处理。

### 静态验证记录
- `python3 Scripts/check_structure.py`：通过（35 个工程对象、源码及资源引用、scheme、Info.plist、图标、24 秒立体声资源、Xcode 27 workflow 与 shell 语法）。
- Xcode 27 / Swift 编译器在本机不存在，未运行 `FocusSessionChecks` 或 iOS 编译；脚本已配置在首次 CI 执行。
