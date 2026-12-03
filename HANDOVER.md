# Kedai Mamak 开发交接 · 2026-12-03（V3 街角店屋）

本版已将室内第一人称细节、360° 街景遮挡与空气墙边界、室内曝光与材质响应修正，以及 7 款不同身高体型的 MakeHuman 写实人物与皮肤/眼睛/发丝着色器修正全部合入 `main` 并重新打包。Windows 试玩包支持单人到四人在同一间店从订货、做饼、跑桌一路做到收档。下一轮先和朋友集中试玩动线和忙闲节奏，再推进后续功能优化。

## 本版打开能怎么玩

| 环节 | 当前实机行为 |
| --- | --- |
| 店屋 | 两层店屋的转角铺位，室内 12.0 m × 9.6 m。主街（+Z）和支街（+X）两侧敞开，L 形五脚基连通两边。共 11 张桌，室内 01–06、五脚基 07–08 已开放，支街雨棚下的 09–11 为锁定扩建桌。客人从两街进来，吃完去 BAYAR 付款，再从最近的街道离开。可活动范围四周设有贴齐路缘与后巷的无形空气墙（`PlayableBounds`），全视角远景建筑与招牌已补齐 360° 遮挡。尺寸、碰撞和路线以 [layout_v3.gd](game/layout_v3.gd) 和 [V3 坐标表](art-direction/layout-v3.md) 为准。 |
| 采购与后门送货 | 开档有 RM 10.00，面料碗是空的。左后角采购电脑每次订一箱（6 份，RM 4.80）。abang 开蓝色货车沿后巷送到右后角的后门外，玩家搬箱倒入面料碗。 |
| 挂牌与打烊 | 在收银柜后侧员工通道按 E 翻 BUKA/TUTUP，翻动后冷却 1.5 秒。第 1 天接待 3 位教学客人，第 3 位进门后自动翻 TUTUP，最后一位离店后结算。第 2 天起约每 24 秒来一位，可提前翻牌停止接客，22:00 自动停接新客。 |
| 出餐与洗盘 | 绿色盘叠起始有 6 个干净盘。客人吃完会留油污脏盘，清掉后桌子才能再坐人。拿脏盘到右后角水槽，按 E 放入，按键模式再按 E 擦洗 3 次，或按住左键左右来回擦洗，最后按 E 取出。洗净后可装盘或补回盘叠，也可以直接送饼。盘数、水槽和擦洗进度随营业状态同步与存档。 |
| 客人耐心 | 第 2 天起开启。门口等位 60 秒、入座待听单 45 秒、等餐 100 秒。等候时头顶心情条由绿转黄再转红。超时客人会离店、释放桌位、撤掉纸单并计入结算的流失人数。已上餐或排队付款的客人会完成交易。 |
| 四人联机 | 房主加最多 3 位朋友，局域网 IPv4、ENet、默认 UDP 27418。每台电脑的 `user://player.cfg` 保存随机玩家令牌，房主存档也记录令牌和工位。朋友重连时按令牌找回原工位和手持物。第 5 人会见到店满提示。只有房主写营业存档和开下一天。 |
| 存档 | V3 使用 `SAVE_VERSION = 2`。遇到旧版店面存档，开档菜单明确提示重新从第一天开档。营业中会定期自动写盘，房主可用 Esc「存档并退出」后从「多人开店 · 继续存档」重开。 |

每位玩家可单独选择按键或鼠标手势。两张工作台均可揉面与交接，Q 能拿起揉到一半的面团并保留折数。操作表、教学和营业细节见 [README](README.md)。

## 美术进度与文件分工

| 范围 | 负责人和修改入口 |
| --- | --- |
| 地面层室内与近景细节 | Codex 维护 [game/art/](game/art/)、[stall_art.gd](game/stall_art.gd) 的室内分支及圆饼、折饼模型。已完成第一人称近景细化（`6ca5013`、`0f4a358`）：补齐台面微磨砂/拉丝不锈钢着色器、铸铁板油膜与烤痕、水磨石磨损图与铜条压边、瓷砖踢脚/顶角线、PVC 线管、排气扇、香料架、糖浆架、餐具/纸巾盒、咖喱柜暖光及水槽下水配件。素材见 [室内 CREDITS](game/art/CREDITS.md)。 |
| 街景、遮挡与边界 | Antigravity 维护 [game/street/](game/street/)、[stall_daylight.gd](game/stall_daylight.gd)、[street_preview.gd](qa/street_preview.gd) 和 [stall_art.gd](game/stall_art.gd) 中的外部装饰调用。采用奶油色（`#f6f1e0`）外墙、绿色（`#227a46`）腰线及浅灰和奶油色邻店；`b7c3c7f` 接入贴齐路缘与后巷的 `PlayableBounds` 空气墙以及 360° 街景远景遮挡（主街、支街、后巷各方向无穿帮空洞）。素材见 [街景 CREDITS](game/street/CREDITS.md)。 |
| 室内曝光与光照校准 | 针对室内先过曝后偏暗的问题，在 [stall_daylight.gd](game/stall_daylight.gd)、[stall_art.gd](game/stall_art.gd)、[tile_finish.gdshader](game/art/tile_finish.gdshader)、[brushed_steel.gdshader](game/art/finishes/brushed_steel.gdshader)、[interior.gd](game/art/interior.gd)、[mamak_sky.gdshader](game/street/mamak_sky.gdshader) 与 [street_architecture.gd](game/street/street_architecture.gd) 完成曝光与室内日光灯均衡校准：保留隔绝开放天空环境光的室内 `ReflectionProbe`（`InteriorProbe`，`interior = true`、`box_projection = true`、`UPDATE_ONCE`、`AMBIENT_COLOR`）与全局 AgX 曝光（`0.92–1.00`，对比度 `1.32`），并将 5 盏室内日光灯保持 24 小时档口常亮均衡照度（`1.12 + 0.82 * practical`、`omni_attenuation = 1.28`、餐区范围 `7.2 m` / 厨区阴影灯范围 `6.6 m`、`light_size = 0.18–0.20`），同时适度抬高 `InteriorProbe` 室内环境光与反射强度（`ambient_color_energy = 0.36–0.42`、`intensity = 0.96–0.84`）。实机亮度均值落入目标区间且无泛白过曝：`interior-cook` 0.4163（>0.85 占 1.51%）、`interior-pass` 0.4938（2.08%）、`interior-cashier` 0.4554（0.53%）、`table01` 0.5530（0.77%）、`checkout` 0.4661（0.82%），同时保持街景外观与夜间烤饼、纸单可读性。 |
| 人物 | 顾客、abang、联机替身和路人已全面接入 [person_mh.gd](game/people/person_mh.gd) 的 7 款写实 MakeHuman/MPFB 人物（含 `short_older_woman` 马来西亚阿姨低髻盘发重做）：`short_older_woman`（娇小微丰 50 多岁阿姨，1.56 m，27,673 面，采用 `elvs_50s_updo` 塑形为自然低中髻盘发并去除贴图烘焙横条高光、加入纵向灰白发丝）、`young_woman`（纤细匀称 20 多岁华裔女生，1.62 m）、`older_man`（清瘦匀称 60 多岁华裔大叔，1.67 m）、`regular`（中等壮实 40 多岁印裔大叔，1.69 m）、`heavy_uncle`（宽厚丰腴 40 岁末大叔，1.72 m）、`office_worker`（匀称精干 30 岁初上班族，1.74 m）与 `slim_young_man`（高瘦 20 多岁巫裔青年，1.79 m），并按体型校准坐姿抬升、围裙前胸厚度与工位号高度。材质着色器已同步升级与修正：[shirt_tint.gdshader](game/people/shirt_tint.gdshader) 加入衣衫着色遮罩、近景毛孔微法线、皮肤次表面散射、眼球湿润清漆高光与哑光织物微纹理，并收紧皮肤 T 区油光（粗糙度 `0.56–0.78`、降低室内日光灯下的塑料油亮感）；[hair_cutout.gdshader](game/people/hair_cutout.gdshader) 启用 MSAA alpha-to-coverage 羽化发丝/眉形，并将双叶 Kajiya-Kay 各向异性发丝高光改为按发色着色且能量守恒封顶，消除深色头发在室内灯光下的泛白眩光。人物署名见 [人物 CREDITS](game/people/CREDITS.md)，导出的 PCK 包含该文件。 |
| 共享布局与逻辑 | 主线统筹维护 [layout_v3.gd](game/layout_v3.gd)、[布局说明](art-direction/layout-v3.md)、[stall.gd](game/stall.gd)、[service.gd](game/service.gd)、[shift_network.gd](game/shift_network.gd) 与 [回归脚本](qa/regress.ps1)。需要调整碰撞、桌号或路线时，先在共享布局里对齐，再同步室内外外观。 |

## V3 街角店屋发行记录（含阿姨盘发重做、室内日光灯均衡亮度、7 款写实人物、空气墙遮挡与第一人称细节）

下载本地 [KedaiMamak-Windows.zip](build/KedaiMamak-Windows.zip)，解压后运行 `KedaiMamak.exe`。压缩包包含同目录下的 `KedaiMamak.exe`、`KedaiMamak.pck`、`Godot-Licenses.txt`，三项均与 build 中的文件逐字节核对。Godot 4.7.2 标准版 Windows x64，渲染方式为 Forward+。沿用现有 4.7.2 发行 EXE，重新导出 PCK 并打包。

- ZIP 大小与 SHA-256：124059742 字节，SHA-256 为 `43db831abb917d50884a2624baf54524ea5c57475e00a90c1fcadf7039da242b`。
- 源码回归：49 组、743 项检查通过，0 项失败，`ALL GREEN`。见 [源码日志](build/regress-source.log)。
- PCK 回归：49 组、743 项检查通过，0 项失败，`ALL GREEN`。见 [发行日志](build/regress-release.log)。
- EXE 启动：使用临时存档，无头启动 300 帧后正常退出（退出码 0），日志中未见脚本错误。见 [启动日志](build/release-smoke.log)。
- 非无头实机抽查：RTX 5060 Ti、Vulkan Forward+，依次窗口实机执行 `tools/art/interior_views.gd`（4 张室内亮度图：`interior-cook` 均值 0.4163 / >0.85 占 1.51%，`interior-pass` 0.4938 / 2.08%，`interior-cashier` 0.4554 / 0.53%，`interior-night-ticket` 0.3688）、`qa/stall_smoke.gd --order --order-photo --cashier-photo`（53 项检查全绿，`table01` 0.5530 / 0.77%、`checkout` 0.4661 / 0.82%）与 `qa/people_preview.gd`（1664×936，11 张人物队列/坐姿/近景肖像/步态图）；先前街景脚本在 1664×936 下 19:00 街角 5.55 ms（180.2 FPS）、19:00 铁板 5.56 ms（180.0 FPS，见 [街景预览日志](build/street-preview.log)）。

回归包含练习和三条出餐路线、完整营业日、限额和结业、洗盘、客人流失、双街动线与空气墙边界、正常退出与强退恢复，以及同机 ENet 实时联机。四名玩家完成营业，验证房主重启、朋友逆序重连、工位和手持物恢复、第 5 人被拒、房主开第 2 天。实体多机和跨家庭网络仍待实测。

最新核验截图存放在 `build/review-v4/`：

- 室内亮度与实机就餐/收银：[煎饼位](build/review-v4/interior-cook.jpg)、[出餐位](build/review-v4/interior-pass.jpg)、[收银位](build/review-v4/interior-cashier.jpg)、[夜间纸单](build/review-v4/interior-night-ticket.jpg)、[01 桌就餐](build/review-v4/table01.jpg)、[收银结账](build/review-v4/checkout.jpg)。
- 队列、坐姿与步态：[身高体型队列](build/review-v4/01-lineup.png)、[柜台视角坐姿](build/review-v4/02-seated-from-counter.png)、[侧视椅面贴合](build/review-v4/02b-seated-fit.png)、[步态落地](build/review-v4/10-walking.png)。
- 7 款近景面部/发丝肖像：[regular](build/review-v4/03-regular.png)、[young_woman](build/review-v4/04-young-woman.png)、[older_man](build/review-v4/05-older-man.png)、[slim_young_man](build/review-v4/06-slim-young-man.png)、[heavy_uncle](build/review-v4/07-heavy-uncle.png)、[short_older_woman](build/review-v4/08-short-older-woman.png)、[office_worker](build/review-v4/09-office-worker.png)。

曝光修正与街景核验截图存放在 `build/review-exposure/`：

- 室内近景：[煎饼位](build/review-exposure/interior-cook.jpg)、[出餐位](build/review-exposure/interior-pass.jpg)、[收银位](build/review-exposure/interior-cashier.jpg)、[夜间纸单](build/review-exposure/interior-night-ticket.jpg)。
- 室内黄昏/夜间：[黄昏铁板](build/review-exposure/interior-griddle-dusk.png)、[夜间铁板](build/review-exposure/interior-griddle-night.png)、[黄昏收银](build/review-exposure/interior-cashier-dusk.png)、[夜间收银](build/review-exposure/interior-cashier-night.png)。
- 街景与遮挡：[街角黄昏](build/review-exposure/street-corner-dusk.png)、[街角夜景](build/review-exposure/street-corner-night.png)、[支街](build/review-exposure/side-street.png)、[五脚基](build/review-exposure/five-foot-way.png)。

`build/` 由 Git 忽略，换电脑时请复制 ZIP。源码打开 [project.godot](game/project.godot) 后按 F5。下面从仓库根目录执行，`MAMAK_SAVE` 可为手动验证指定临时存档。

```powershell
$godot = "$env:TEMP\mamak-godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path game --import
powershell -ExecutionPolicy Bypass -File qa\regress.ps1 -Godot $godot -Log build\regress-source.log
& $godot --headless --path game --export-pack "Windows Desktop" ..\build\KedaiMamak.pck
powershell -ExecutionPolicy Bypass -File qa\regress.ps1 -Godot $godot -Pack build\KedaiMamak.pck -Log build\regress-release.log
```

## 和朋友优先试什么

1. 四人跑第 1 天。两人轮流做饼，一人跑桌收盘，一人采购和收银。留意后门搬箱、五脚基跑桌、出餐台拿放和柜台翻牌时是否互相挡路。
2. 第 2 天故意积几只脏盘，让一桌等餐。在心情条变红时分人洗盘、补餐和收款，核对顾客离店后纸单是否撤走、结算的流失人数是否正确。
3. 房主在朋友手持面团、另一个人正洗盘时存档退出。重开后让朋友换顺序加入，确认原工位、手持物和洗盘进度接得上。
4. 第 2 天提前挂 TUTUP，送走最后一位客人再核对钱箱、剩余面料、盘子和在途货。记录第一天 3 位客人、第二天客流、等候时长及现有价格是否合适。

## 后续优化（用户已提出）

1. 铁板改成整张台面、可同时煎多张饼。
2. 揉面和甩面动作优化并跟随手势。
3. 场景建筑和招牌继续优化。
4. 采购电脑改成打开系统界面，在里面采购、请人、扩建等。
5. 收银优化。
6. 单夹支持多张单同时显示。

## 下一次从哪里开工

1. 先在不同实体电脑上完成一次局域网试玩，收集后门、跑桌、洗盘、收银与写实人物表现的实际反馈，再定节奏和数值。
2. 按「后续优化（用户已提出）」排期拆分：优先推进整张台面多饼铁板、单夹多单显示、揉面/甩面手势跟随与收银流程优化，再接入采购电脑系统界面（采购/请人/扩建）与场景建筑/招牌深化。
3. 异地联机继续评估 EOS 房间码，并与 roti telur、客制单和洗碗机等经营扩展统筹设计。
