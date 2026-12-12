# Kedai Mamak 开发交接 · 2026-12-03（V3 街角店屋 · 店铺电脑系统 & BAYAR POS 收银）

本版在 V3 街角店屋与 3 位铁板/双面单夹/手势揉面基础上，进一步合入了**厨房店铺电脑系统 `Sistem Kedai`**（采购、员工、扩建、账本四应用）、**BAYAR POS 收银与 DuitNow QR 扫码收款**、**雇佣 NPC 收银员与洗碗工**（含收银台互斥占锁策略），以及 **ENet 快照超 MTU 自动回退可靠传输** 修复（`c0eef28`），并已完成全量回归与 Windows 试玩包重新打包。Windows 试玩包支持单人到四人在同一间店从订货、做饼、跑桌、雇佣员工、扩建雨棚一路做到收档。下一轮先和朋友集中试玩动线、收银与经营数值，再推进后续功能优化。

## 本版打开能怎么玩

| 环节 | 当前实机行为 |
| --- | --- |
| 店屋 | 两层店屋的转角铺位，室内 12.0 m × 9.6 m。主街（+Z）和支街（+X）两侧敞开，L 形五脚基连通两边。共 11 张桌，室内 01–06、五脚基 07–08 初始开放，支街雨棚下的 09–11 可在电脑「扩建」购买解锁。客人从两街进来，吃完去 BAYAR 付款，再从最近的街道离开。主街、支街两侧五脚基和后巷可步行，路缘空气墙（`PlayableBounds`）在两处斑马线留出过街通道。车辆会为房主和联机玩家让行。尺寸、碰撞和路线以 [layout_v3.gd](game/layout_v3.gd) 和 [V3 坐标表](art-direction/layout-v3.md) 为准。 |
| 店铺电脑系统（`Sistem Kedai`） | 对准厨房左后角电脑按 E 打开系统桌面（[computer_os.gd](game/ui/computer_os.gd)），同一时间限一位玩家操作，期间营业时间照常推进且人物原地不动，按 Esc 或「关闭」释放终端；购物车与在途订单全店共享并写入存档。包含 4 个应用：<br>• **采购 (`Bekalan`)**：共享购物车（带版本号防重复结账），单次/累计在途上限 4 件（`MAX_IN_TRANSIT = 4`）并实时显示订单号与 ETA。可订购 **面料箱**（`Tepung roti`，6 份需揉面，**RM 4.80/箱**）、**成品面团箱**（`Doh siap`，6 份已折好、倒入碗内取出即可甩饼，**RM 7.20/箱**，合 RM 1.20/份）及 **备份盘子**（`Pinggan`，**RM 1.00/个**，搬至盘叠补入，盘架上限 18 个）。abang 仍沿后巷卸货到后门外。<br>• **员工 (`Pekerja`)**：第 2 天起开放招聘（`STAFF_UNLOCK_DAY = 2`），工资在收档时统一结算（当日曾聘用过的岗位即使中途解雇仍计当日工资；聘用时校验钱箱余额覆盖今日应付工资）。可聘 **收银员 (`Juruwang`) RM 3.00/天**、**洗碗工 (`Pencuci pinggan`) RM 2.50/天**。<br>• **扩建 (`Perluasan`)**：一次性支付 **RM 18.00** 购买**支街雨棚 (`Kanopi Jalan Sisi`)**，解锁支街雨棚下 **09–11 桌**（切换绿牌与开桌摆设），客人自动入座并随存档与联机同步。<br>• **账本 (`Buku kira-kira`)**：记录当日实时流水及历日收档汇总（营业日、营业额、采购支出、工资、流失人数、开档钱箱、当前/收档钱箱），并跨重开保存。 |
| BAYAR 收银与 POS 流程 | 收银台仅限员工内侧操作（防顾客侧误触），配备实时 `POS BAYAR` 屏幕（显示单号、桌号、餐品、应收、付款方式与后方排队）、顾客侧显示屏、粉色 DuitNow `QR PAY` 立牌与状态灯、可滑出分格钱箱抽屉（蓝/绿/红纸币槽）、热敏小票机及地面无碰撞 `BAYAR 排队首格` 标识。按单号确定性混合**现金**（奇单，需找零）与 **DuitNow QR 电子钱包**（偶单，即时入账，也可直接对准 QR 立牌按 E 一键扫码）。打开 POS 浮层（[pos.gd](game/ui/pos.gd)）支持按键（`1–6` 选 RM 0.10/0.20/0.50/1.00/5.00/10.00，`Backspace` 撤回，`C`/`0` 清零，`E`/`Enter`/`Space` 确认，`Esc` 取消）和鼠标点击双模式，并按模式各显示一次新手提示。现金单设 25 秒找零限时与少找/多找校验；结账后弹出热敏小票、QR 绿灯闪烁（扫码时）、客人头顶浮现 `Terima kasih!` 离店，保证单笔仅入账一次。 |
| NPC 员工与收银台占锁策略 | 由房主驱动（[shop_staff.gd](game/shop_staff.gd)）：<br>• **洗碗工**：自动巡检开放桌位（含 09–11 扩建桌）的脏盘，放入蓝筐，在中间洗槽擦洗 3 次，从沥水架取净盘归还盘叠。解雇时安全归还手持盘。<br>• **收银员与占锁策略（busy-lock `收银中`）**：NPC 收银员复用与玩家完全一致的房主权威 POS 结账 API（`start_sale` → `give_change`/`scan_qr` → `complete_sale`，含小票弹出与 `Terima kasih!`），采用互斥占锁：NPC 结账期间玩家在柜台看到「收银中」且不可打断或重复收费；玩家已占用柜台时 NPC 原地等待直至空闲；解雇 NPC 或联机玩家断线时自动释放占锁且不扣费。 |
| 3 烤位铁板 | 铁板改为整张铸铁台面，支持左、中、右 3 个独立烤位（[grill_slot.gd](game/grill_slot.gd)）。每个烤位独立计时、受热、翻面与烧焦，底部火候条、HUD 百分比与锅铲均跟随准星瞄准的烤位；焦饼支持在手持盘子等物品时直接按 E 清除而不丢弃手持物。全部烤位状态随联机同步并写入存档（兼容旧版单锅存档恢复至中位）。 |
| 双面多单单夹 | 铁板后沿上方设置 1.96 m 绿色 `PESANAN` 双面单夹挂轨，按开放桌数最多同时挂出全部开放桌纸单（每张显示单号、桌号与餐品）。厨师侧与出餐/大堂侧双面均清晰可读（非镜像），上餐或客人超时离店后自动撤单，并随营业状态同步与存档。 |
| 揉面与手势跟随 | 两张工作台均可揉面与交接，Q 可拿起揉到一半的面团并保留折数。开启「厨房操作 · 鼠标手势」后，按住左键推压、拉回回折或横向甩饼时，面团实时跟随鼠标拖拽方向与幅度形变（[prep_dough.gd](game/prep_dough.gd)：推压扁平前移、回折抬起卷曲、横划拉宽变薄），松手达标后才提交动作；幅度不足时自动回弹并提示。 |
| 移动、冲刺、跳跃与视角晃动 | 支持 `WASD` 行走、`Shift` 冲刺（1.6× 步速，搬运面料箱/成品面团箱/盘子箱时不可冲刺）与 `Space` 单次跳跃（撞齐空气墙、不可跨过铁板台面或餐桌，暂停或打开电脑/POS 时不排队）。行走/冲刺带有第一人称视角晃动（自由摆放、手势拖拽、电脑及 POS 期间自动稳住视角），暂停/开档菜单提供「视角晃动」开关并持久化保存在 `user://controls.cfg`。 |
| 挂牌与打烊 | 在收银柜后侧员工通道按 E 翻 BUKA/TUTUP，翻动后冷却 1.5 秒。第 1 天接待 3 位教学客人，第 3 位进门后自动翻 TUTUP，最后一位离店后结算。第 2 天起约每 24 秒来一位，可提前翻牌停止接客，22:00 自动停接新客。收档结算扣除当日工资并写入账本。 |
| 出餐与洗盘 | 绿色盘叠起始有 6 个干净盘（可采购扩容至 18 个）。客人吃完会留油污脏盘，清掉后桌子才能再坐人。右后角双槽台的蓝筐可排 6 个脏盘，按 E 放入后自动逐个送到中间洗槽。对准洗槽按 E 擦洗 3 次，或按住左键左右换向 3 次。净盘自动上架，对准左侧沥水架按 E 取盘。架满 6 个时洗好的盘子留在洗槽等空位。洗净后可装盘或补回盘叠，也可以直接送饼。盘数、容量、水槽和擦洗进度随营业状态同步与存档。 |
| 客人耐心 | 第 2 天起开启。门口等位 60 秒、入座待听单 45 秒、等餐 100 秒。等候时头顶心情条由绿转黄再转红。超时客人会离店、释放桌位、撤掉纸单并计入结算与账本的流失人数。已上餐或排队付款的客人会完成交易。 |
| 四人联机与 MTU 快照修复 | 房主加最多 3 位朋友，局域网 IPv4、ENet、默认 UDP 27418。每台电脑的 `user://player.cfg` 保存随机玩家令牌，房主存档也记录令牌和工位；重连按令牌找回原工位和手持物，第 5 人见到店满提示；电脑、POS、员工与雨棚全部由房主权威裁决并在断线时自动释放终端与收银台占锁。针对繁忙店铺快照超出单包 MTU 的问题，[shift_network.gd](game/shift_network.gd) 对 ZSTD 压缩后的快照按 1300 字节阈值自适应发送：`<= 1300 B` 走通道 2 的 `unreliable_ordered`（`receive_world`），`> 1300 B` 自动回退同通道的 `reliable`（`receive_world_reliable`），避免大快照在不可靠分片下丢失或同步停滞。 |
| 存档 | V3 使用 `SAVE_VERSION = 2`（向下兼容不含电脑字段的旧版 V2 存档，自动补默认值与货车旧货物格式）。营业中定期自动写盘，房主可用 Esc「存档并退出」后从「多人开店 · 继续存档」重开。 |

每位玩家可单独选择按键或鼠标手势，并可在菜单独立开关「视角晃动」。操作表、教学和营业细节见 [README](README.md)。

## 美术进度与文件分工

| 范围 | 负责人和修改入口 |
| --- | --- |
| 地面层室内与近景细节 | Codex 维护 [game/art/](game/art/)、[stall_art.gd](game/stall_art.gd) 的室内分支及圆饼、折饼模型。已完成第一人称近景细化（`6ca5013`、`0f4a358`）：补齐台面微磨砂/拉丝不锈钢着色器、铸铁板油膜与烤痕、水磨石磨损图与铜条压边、瓷砖踢脚/顶角线、PVC 线管、排气扇、香料架、糖浆架、餐具/纸巾盒、咖喱柜暖光及水槽下水配件。素材见 [室内 CREDITS](game/art/CREDITS.md)。 |
| 街景、遮挡与边界 | Antigravity 维护 [game/street/](game/street/)、[stall_daylight.gd](game/stall_daylight.gd)、[street_preview.gd](qa/street_preview.gd) 和 [stall_art.gd](game/stall_art.gd) 中的外部装饰调用。采用奶油色（`#f6f1e0`）外墙、绿色（`#227a46`）腰线及浅灰和奶油色邻店；`b7c3c7f` 接入贴齐路缘与后巷的 `PlayableBounds` 空气墙以及 360° 街景远景遮挡（主街、支街、后巷各方向无穿帮空洞）。素材见 [街景 CREDITS](game/street/CREDITS.md)。 |
| 室内曝光与光照校准 | 针对室内先过曝后偏暗的问题，在 [stall_daylight.gd](game/stall_daylight.gd)、[stall_art.gd](game/stall_art.gd)、[tile_finish.gdshader](game/art/tile_finish.gdshader)、[brushed_steel.gdshader](game/art/finishes/brushed_steel.gdshader)、[interior.gd](game/art/interior.gd)、[mamak_sky.gdshader](game/street/mamak_sky.gdshader) 与 [street_architecture.gd](game/street/street_architecture.gd) 完成曝光与室内日光灯均衡校准：保留隔绝开放天空环境光的室内 `ReflectionProbe`（`InteriorProbe`，`interior = true`、`box_projection = true`、`UPDATE_ONCE`、`AMBIENT_COLOR`）与全局 AgX 曝光（`0.92–1.00`，对比度 `1.32`），并将 5 盏室内日光灯保持 24 小时档口常亮均衡照度（`1.12 + 0.82 * practical`、`omni_attenuation = 1.28`、餐区范围 `7.2 m` / 厨区阴影灯范围 `6.6 m`、`light_size = 0.18–0.20`），同时适度抬高 `InteriorProbe` 室内环境光与反射强度（`ambient_color_energy = 0.36–0.42`、`intensity = 0.96–0.84`）。实机亮度均值落入目标区间且无泛白过曝：`interior-cook` 0.4163（>0.85 占 1.51%）、`interior-pass` 0.4938（2.08%）、`interior-cashier` 0.4554（0.53%）、`table01` 0.5530（0.77%）、`checkout` 0.4661（0.82%），同时保持街景外观与夜间烤饼、纸单可读性。 |
| 人物 | 顾客、abang、联机替身、雇佣员工和路人已全面接入 [person_mh.gd](game/people/person_mh.gd) 的 7 款写实 MakeHuman/MPFB 人物（含 `short_older_woman` 马来西亚阿姨低髻盘发重做）：`short_older_woman`（娇小微丰 50 多岁阿姨，1.56 m，27,673 面）、`young_woman`（纤细匀称 20 多岁华裔女生，1.62 m）、`older_man`（清瘦匀称 60 多岁华裔大叔，1.67 m）、`regular`（中等壮实 40 多岁印裔大叔，1.69 m）、`heavy_uncle`（宽厚丰腴 40 岁末大叔，1.72 m）、`office_worker`（匀称精干 30 岁初上班族，1.74 m）与 `slim_young_man`（高瘦 20 多岁巫裔青年，1.79 m），并按体型校准坐姿抬升、围裙前胸厚度与工位号高度。材质着色器（[shirt_tint.gdshader](game/people/shirt_tint.gdshader)、[hair_cutout.gdshader](game/people/hair_cutout.gdshader)）已同步升级。人物署名见 [人物 CREDITS](game/people/CREDITS.md)，导出的 PCK 包含该文件。 |
| 共享布局与逻辑 | 主线统筹维护 [layout_v3.gd](game/layout_v3.gd)、[布局说明](art-direction/layout-v3.md)、[stall.gd](game/stall.gd)、[grill_slot.gd](game/grill_slot.gd)、[prep_dough.gd](game/prep_dough.gd)、[service.gd](game/service.gd)、[computer_os.gd](game/ui/computer_os.gd)、[pos.gd](game/ui/pos.gd)、[shop_staff.gd](game/shop_staff.gd)、[shift_network.gd](game/shift_network.gd) 与 [回归脚本](qa/regress.ps1)。需要调整碰撞、桌号或路线时，先在共享布局里对齐，再同步室内外外观。 |

## V3 街角店屋发行记录（含店铺电脑系统、NPC 员工/雨棚扩建、BAYAR POS 收银与 r1 玩法/精简界面/音频）

下载本地 [KedaiMamak-Windows.zip](build/KedaiMamak-Windows.zip)，解压后运行 `KedaiMamak.exe`。压缩包包含同目录下的 `KedaiMamak.exe`（109,268,480 字节）、`KedaiMamak.pck`（96,264,052 字节）、`Godot-Licenses.txt`（99,915 字节），三项均与 build 中的文件逐字节核对一致。Godot 4.7.2 标准版 Windows x64，渲染方式为 Forward+。沿用现有 4.7.2 发行 EXE，重新导出 PCK 并打包。

- ZIP 大小与 SHA-256：124505976 字节，SHA-256 为 `bc6c8d30e72dce3cef1d9f5d2366e3cdc2e34814ab5f528b37109c54a95c7374`。
- 源码回归：58 组、1089 项检查通过，0 项失败，`ALL GREEN`。见 [源码日志](build/regress-source.log)。
- PCK 回归：58 组、1089 项检查通过，0 项失败，`ALL GREEN`。见 [发行日志](build/regress-release.log)。
- EXE 启动：使用临时存档，无头启动 300 帧后正常退出（退出码 0），日志中未见脚本错误。见 [启动日志](build/release-smoke.log)。
- 非无头实机抽查：窗口实机执行 [qa/street_preview.gd](qa/street_preview.gd)（27 张，1664×936，街角黄昏 188.5 FPS / 5.30 ms，室内铁板黄昏 174.6 FPS / 5.73 ms；退出时 Godot 报告 7 个纹理 RID 未释放，见[街景日志](build/street-preview-r1.log)）与 [qa/gameplay_shots.gd](qa/gameplay_shots.gd)（14 张，1280×720 及桌面 1920×1080，44 项断言全绿，见[实机日志](build/gameplay-shots-r1.log)），共 41 张核验截图汇总至 [r1 核验截图](build/review-r1/)。

r1（基线 `1b1a568`）合入首轮玩法打磨（重叠服务教学、工资底线保护与联机厨房认领标记）、精简 HUD/BAYAR POS/店铺电脑文案，以及 CC0 程序化音效与 3D 音频系统（含菜单音频设置、联机音频状态同步与工位认领音效，`audio/CREDITS.md` 已随 PCK 打包）。

回归包含练习和三条出餐路线、3 烤位独立受热/翻面/清焦饼、双面多单单夹、手势拖拽实时形变、视角晃动与设置持久化、Shift 冲刺/Space 跳跃与碰撞边界、完整营业日、限额和结业、洗盘、客人流失、双街动线与空气墙边界、**BAYAR POS 收银（找零盘/少找多找/撤回清零/QR 扫码/排队与收银中占锁/小票弹出/Terima kasih）**、**店铺电脑（桌面/混合购物车与在途 ETA/聘雇收银员与洗碗工/购买雨棚开放 09–11 桌/账本结转/旧存档兼容）**、**首轮经济/高峰客流（`economy`、`rush`）与音频设置验证**、正常退出与强退恢复矩阵（含 `mid_sale` 找零中途退出与强退恢复），以及同机 4 进程 ENet 实时联机（含主机重启、逆序重连、工位与手持物恢复、第 5 人被拒、大快照超 MTU 可靠回退及第 2 天开档）。实体多机和跨家庭网络仍待实测。

v7 将可步行范围延伸至主街与支街对面的五脚基，两处斑马线有车辆让行，并开放通往西侧装货卷帘门附近的后巷及支街北段。厨房采用双槽不锈钢水槽，配有右侧脏盘周转盆、中间洗涤槽和左侧六位净盘架。窗口实机以 1664×936 拍摄两侧五脚基、斑马线、西侧步道、装货卷帘门、支街北端双向视角，以及洗碗工在岗和无人值守时的满载水槽。街角黄昏 176.0 FPS（5.68 ms），室内铁板黄昏 174.9 FPS（5.72 ms）。退出时 Godot 报告 7 个纹理 RID 未释放。见 [v7 核验截图](build/review-v7/)及[截图日志](build/street-preview-v7.log)。

v6 核验截图存放在 `build/review-v6/`（由 [gameplay_shots.gd](qa/gameplay_shots.gd) 生成）：

- 店铺电脑系统（1280×720，桌面另含 1920×1080）：[桌面 1280×720](build/review-v6/computer-desktop-1280x720.png)、[桌面 1920×1080](build/review-v6/computer-desktop-1920x1080.png)、[采购（混合购物车与在途 ETA）](build/review-v6/computer-purchasing.png)、[员工（收银员与洗碗工在岗）](build/review-v6/computer-staff.png)、[扩建（购买雨棚前）](build/review-v6/computer-expansion-before.png)、[扩建（购买雨棚后）](build/review-v6/computer-expansion-after.png)、[账本（收档后）](build/review-v6/computer-ledger.png)。
- 店内与室外实景（1280×720）：[NPC 收银员当班](build/review-v6/inworld-npc-cashier.png)、[NPC 洗碗工当班](build/review-v6/inworld-npc-dishwasher.png)、[支街雨棚 09–11 桌（解锁前）](build/review-v6/inworld-awning-before.png)、[支街雨棚 09–11 桌（解锁后）](build/review-v6/inworld-awning-after.png)。
- BAYAR 收银与 POS（1280×720）：[员工侧收银台与 POS 屏/QR 立牌](build/review-v6/cashier-till-staff-view.png)、[POS 浮层（找零盘、钱箱滑开与地面首格排队）](build/review-v6/cashier-pos-overlay.png)、[结账弹出小票与客人「Terima kasih!」](build/review-v6/cashier-receipt-thanks.png)。

先前 v5 铁板/单夹/手势与街景室内留档存放在 `build/review-v5/`，v4 人物抽查留档存放在 `build/review-v4/`。

`build/` 由 Git 忽略，换电脑时请复制 ZIP。源码打开 [project.godot](game/project.godot) 后按 F5。下面从仓库根目录执行，`MAMAK_SAVE` 可为手动验证指定临时存档。

```powershell
$godot = "$env:TEMP\mamak-godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path game --import
powershell -ExecutionPolicy Bypass -File qa\regress.ps1 -Godot $godot -Log build\regress-source.log
& $godot --headless --path game --export-pack "Windows Desktop" ..\build\KedaiMamak.pck
powershell -ExecutionPolicy Bypass -File qa\regress.ps1 -Godot $godot -Pack build\KedaiMamak.pck -Log build\regress-release.log
```

## 和朋友优先试什么

1. 四人跑第 1 天与第 2 天。两人轮流在 3 位铁板与两张工作台做饼，一人跑桌收盘并盯双面单夹，一人在 BAYAR 收银（体验现金找零盘与 DuitNow QR 扫码）并在电脑混合下单（面料箱、成品面团箱与备份盘子）。
2. 第 2 天起在电脑「员工」聘用收银员与洗碗工，体验 NPC 自动收银（及玩家靠近时的「收银中」占锁）与自动收桌洗盘，测试购买 RM 18.00 支街雨棚解锁 09–11 桌后的客流与动线。
3. 对比按键模式与鼠标手势模式下的揉面/甩面与 POS 收银手感，核对收档扣除工资后「账本」中营业额、支出、工资、流失人数与余额结转是否清晰。
4. 房主在铁板煎饼、电脑有购物车/在途订单、收银找零途中或洗盘途中存档退出，重开后让朋友换顺序加入，确认多烤位火候、单夹、电脑、POS、员工与雨棚状态无缝恢复。
5. 评估现有价格（面料箱 RM 4.80、成品面团 RM 7.20、盘子 RM 1.00、收银员 RM 3.00/天、洗碗工 RM 2.50/天、雨棚 RM 18.00）与客流节奏是否合适。

## 后续优化（用户已提出）

1. ~~铁板改成整张台面、可同时煎多张饼。~~（已完成：3 个独立烤位，含独立翻面、火候条与联机/存档同步）
2. ~~揉面和甩面动作优化并跟随手势。~~（已完成：手势拖拽实时形变与防误触提交）
3. 场景建筑和招牌继续优化。
4. ~~采购电脑改成打开系统界面，在里面采购、请人、扩建等。~~（本版已完成：`Sistem Kedai` 桌面与采购/员工/扩建/账本四应用，含成品面团、备份盘子、NPC 收银员/洗碗工与支街雨棚 09–11 桌解锁）
5. ~~收银优化。~~（本版已完成：BAYAR POS 找零盘、DuitNow QR 扫码、钱箱滑出/小票弹出/Terima kasih 反馈、队列首格标识与 NPC/多人收银中互斥占锁）
6. ~~单夹支持多张单同时显示。~~（已完成：双面 `PESANAN` 挂轨支持全部开放桌在单同时显示）

## 下一次从哪里开工

1. 先在不同实体电脑上完成一次局域网四人试玩，收集店铺电脑、BAYAR POS 收银、NPC 员工、支街雨棚扩建与 3 位铁板并发协作的实际反馈，再微调节奏与经营数值。
2. 推进剩余「后续优化（用户已提出）」项：继续深化场景建筑与招牌表现。
3. 异地联机继续评估 EOS 房间码，并与 roti telur、客制单、饮料台（teh tarik）和洗碗机等经营扩展统筹设计。
