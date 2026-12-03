# Kedai Mamak 开发交接 · 2026-12-03（V3 街角店屋）

本版已将新玩法扩展（整张台面 3 烤位铁板、双面多单 `PESANAN` 单夹、手势拖拽实时形变揉面/甩面、第一人称行走视角晃动及设置开关、`Shift` 冲刺与空格跳跃）与先前的室内第一人称细节、360° 街景遮挡与空气墙边界、室内曝光与日光灯均衡校准、以及 7 款 MakeHuman 写实人物全部合入 `main` 并重新打包。Windows 试玩包支持单人到四人在同一间店从订货、做饼、跑桌一路做到收档。下一轮先和朋友集中试玩动线和忙闲节奏，再推进后续功能优化。

## 本版打开能怎么玩

| 环节 | 当前实机行为 |
| --- | --- |
| 店屋 | 两层店屋的转角铺位，室内 12.0 m × 9.6 m。主街（+Z）和支街（+X）两侧敞开，L 形五脚基连通两边。共 11 张桌，室内 01–06、五脚基 07–08 已开放，支街雨棚下的 09–11 为锁定扩建桌。客人从两街进来，吃完去 BAYAR 付款，再从最近的街道离开。可活动范围四周设有贴齐路缘与后巷的无形空气墙（`PlayableBounds`），全视角远景建筑与招牌已补齐 360° 遮挡。尺寸、碰撞和路线以 [layout_v3.gd](game/layout_v3.gd) 和 [V3 坐标表](art-direction/layout-v3.md) 为准。 |
| 3 烤位铁板 | 铁板改为整张铸铁台面，支持左、中、右 3 个独立烤位（[grill_slot.gd](game/grill_slot.gd)）。每个烤位独立计时、受热、翻面与烧焦，底部火候条、HUD 百分比与锅铲均跟随准星瞄准的烤位；焦饼支持在手持盘子等物品时直接按 E 清除而不丢弃手持物。全部烤位状态随联机同步并写入存档（兼容旧版单锅存档恢复至中位）。 |
| 双面多单单夹 | 铁板后沿上方设置 1.96 m 绿色 `PESANAN` 双面单夹挂轨，按开放桌数最多同时挂出 8 张纸单（每张显示单号、桌号与餐品）。厨师侧与出餐/大堂侧双面均清晰可读（非镜像），上餐或客人超时离店后自动撤单，并随营业状态同步与存档。 |
| 揉面与手势跟随 | 两张工作台均可揉面与交接，Q 可拿起揉到一半的面团并保留折数。开启「厨房操作 · 鼠标手势」后，按住左键推压、拉回回折或横向甩饼时，面团实时跟随鼠标拖拽方向与幅度形变（[prep_dough.gd](game/prep_dough.gd)：推压扁平前移、回折抬起卷曲、横划拉宽变薄），松手达标后才提交动作；幅度不足时自动回弹并提示。 |
| 移动、冲刺、跳跃与视角晃动 | 支持 `WASD` 行走、`Shift` 冲刺（1.6× 步速，搬运面料箱时不可冲刺）与 `Space` 单次跳跃（撞齐空气墙、不可跨过铁板台面或餐桌，暂停时不排队）。行走/冲刺带有第一人称视角晃动（自由摆放与手势拖拽期间自动稳住视角），暂停/开档菜单提供「视角晃动」开关并持久化保存在 `user://controls.cfg`。 |
| 采购与后门送货 | 开档有 RM 10.00，面料碗是空的。左后角采购电脑每次订一箱（6 份，RM 4.80）。abang 开蓝色货车沿后巷送到右后角的后门外，玩家搬箱倒入面料碗。 |
| 挂牌与打烊 | 在收银柜后侧员工通道按 E 翻 BUKA/TUTUP，翻动后冷却 1.5 秒。第 1 天接待 3 位教学客人，第 3 位进门后自动翻 TUTUP，最后一位离店后结算。第 2 天起约每 24 秒来一位，可提前翻牌停止接客，22:00 自动停接新客。 |
| 出餐与洗盘 | 绿色盘叠起始有 6 个干净盘。客人吃完会留油污脏盘，清掉后桌子才能再坐人。拿脏盘到右后角水槽，按 E 放入，按键模式再按 E 擦洗 3 次，或按住左键左右来回擦洗，最后按 E 取出。洗净后可装盘或补回盘叠，也可以直接送饼。盘数、水槽和擦洗进度随营业状态同步与存档。 |
| 客人耐心 | 第 2 天起开启。门口等位 60 秒、入座待听单 45 秒、等餐 100 秒。等候时头顶心情条由绿转黄再转红。超时客人会离店、释放桌位、撤掉纸单并计入结算的流失人数。已上餐或排队付款的客人会完成交易。 |
| 四人联机 | 房主加最多 3 位朋友，局域网 IPv4、ENet、默认 UDP 27418。每台电脑的 `user://player.cfg` 保存随机玩家令牌，房主存档也记录令牌和工位。朋友重连时按令牌找回原工位和手持物。第 5 人会见到店满提示。只有房主写营业存档和开下一天。 |
| 存档 | V3 使用 `SAVE_VERSION = 2`。遇到旧版店面存档，开档菜单明确提示重新从第一天开档。营业中会定期自动写盘，房主可用 Esc「存档并退出」后从「多人开店 · 继续存档」重开。 |

每位玩家可单独选择按键或鼠标手势，并可在菜单独立开关「视角晃动」。操作表、教学和营业细节见 [README](README.md)。

## 美术进度与文件分工

| 范围 | 负责人和修改入口 |
| --- | --- |
| 地面层室内与近景细节 | Codex 维护 [game/art/](game/art/)、[stall_art.gd](game/stall_art.gd) 的室内分支及圆饼、折饼模型。已完成第一人称近景细化（`6ca5013`、`0f4a358`）：补齐台面微磨砂/拉丝不锈钢着色器、铸铁板油膜与烤痕、水磨石磨损图与铜条压边、瓷砖踢脚/顶角线、PVC 线管、排气扇、香料架、糖浆架、餐具/纸巾盒、咖喱柜暖光及水槽下水配件。素材见 [室内 CREDITS](game/art/CREDITS.md)。 |
| 街景、遮挡与边界 | Antigravity 维护 [game/street/](game/street/)、[stall_daylight.gd](game/stall_daylight.gd)、[street_preview.gd](qa/street_preview.gd) 和 [stall_art.gd](game/stall_art.gd) 中的外部装饰调用。采用奶油色（`#f6f1e0`）外墙、绿色（`#227a46`）腰线及浅灰和奶油色邻店；`b7c3c7f` 接入贴齐路缘与后巷的 `PlayableBounds` 空气墙以及 360° 街景远景遮挡（主街、支街、后巷各方向无穿帮空洞）。素材见 [街景 CREDITS](game/street/CREDITS.md)。 |
| 室内曝光与光照校准 | 针对室内先过曝后偏暗的问题，在 [stall_daylight.gd](game/stall_daylight.gd)、[stall_art.gd](game/stall_art.gd)、[tile_finish.gdshader](game/art/tile_finish.gdshader)、[brushed_steel.gdshader](game/art/finishes/brushed_steel.gdshader)、[interior.gd](game/art/interior.gd)、[mamak_sky.gdshader](game/street/mamak_sky.gdshader) 与 [street_architecture.gd](game/street/street_architecture.gd) 完成曝光与室内日光灯均衡校准：保留隔绝开放天空环境光的室内 `ReflectionProbe`（`InteriorProbe`，`interior = true`、`box_projection = true`、`UPDATE_ONCE`、`AMBIENT_COLOR`）与全局 AgX 曝光（`0.92–1.00`，对比度 `1.32`），并将 5 盏室内日光灯保持 24 小时档口常亮均衡照度（`1.12 + 0.82 * practical`、`omni_attenuation = 1.28`、餐区范围 `7.2 m` / 厨区阴影灯范围 `6.6 m`、`light_size = 0.18–0.20`），同时适度抬高 `InteriorProbe` 室内环境光与反射强度（`ambient_color_energy = 0.36–0.42`、`intensity = 0.96–0.84`）。实机亮度均值落入目标区间且无泛白过曝：`interior-cook` 0.4163（>0.85 占 1.51%）、`interior-pass` 0.4938（2.08%）、`interior-cashier` 0.4554（0.53%）、`table01` 0.5530（0.77%）、`checkout` 0.4661（0.82%），同时保持街景外观与夜间烤饼、纸单可读性。 |
| 人物 | 顾客、abang、联机替身和路人已全面接入 [person_mh.gd](game/people/person_mh.gd) 的 7 款写实 MakeHuman/MPFB 人物（含 `short_older_woman` 马来西亚阿姨低髻盘发重做）：`short_older_woman`（娇小微丰 50 多岁阿姨，1.56 m，27,673 面，采用 `elvs_50s_updo` 塑形为自然低中髻盘发并去除贴图烘焙横条高光、加入纵向灰白发丝）、`young_woman`（纤细匀称 20 多岁华裔女生，1.62 m）、`older_man`（清瘦匀称 60 多岁华裔大叔，1.67 m）、`regular`（中等壮实 40 多岁印裔大叔，1.69 m）、`heavy_uncle`（宽厚丰腴 40 岁末大叔，1.72 m）、`office_worker`（匀称精干 30 岁初上班族，1.74 m）与 `slim_young_man`（高瘦 20 多岁巫裔青年，1.79 m），并按体型校准坐姿抬升、围裙前胸厚度与工位号高度。材质着色器已同步升级与修正：[shirt_tint.gdshader](game/people/shirt_tint.gdshader) 加入衣衫着色遮罩、近景毛孔微法线、皮肤次表面散射、眼球湿润清漆高光与哑光织物微纹理，并收紧皮肤 T 区油光（粗糙度 `0.56–0.78`、降低室内日光灯下的塑料油亮感）；[hair_cutout.gdshader](game/people/hair_cutout.gdshader) 启用 MSAA alpha-to-coverage 羽化发丝/眉形，并将双叶 Kajiya-Kay 各向异性发丝高光改为按发色着色且能量守恒封顶，消除深色头发在室内灯光下的泛白眩光。人物署名见 [人物 CREDITS](game/people/CREDITS.md)，导出的 PCK 包含该文件。 |
| 共享布局与逻辑 | 主线统筹维护 [layout_v3.gd](game/layout_v3.gd)、[布局说明](art-direction/layout-v3.md)、[stall.gd](game/stall.gd)、[grill_slot.gd](game/grill_slot.gd)、[prep_dough.gd](game/prep_dough.gd)、[service.gd](game/service.gd)、[shift_network.gd](game/shift_network.gd) 与 [回归脚本](qa/regress.ps1)。需要调整碰撞、桌号或路线时，先在共享布局里对齐，再同步室内外外观。 |

## V3 街角店屋发行记录（含 3 位铁板、双面多单单夹、手势跟随揉面/甩面、冲刺跳跃与视角晃动）

下载本地 [KedaiMamak-Windows.zip](build/KedaiMamak-Windows.zip)，解压后运行 `KedaiMamak.exe`。压缩包包含同目录下的 `KedaiMamak.exe`、`KedaiMamak.pck`、`Godot-Licenses.txt`，三项均与 build 中的文件逐字节核对。Godot 4.7.2 标准版 Windows x64，渲染方式为 Forward+。沿用现有 4.7.2 发行 EXE，重新导出 PCK 并打包。

- ZIP 大小与 SHA-256：124061193 字节，SHA-256 为 `71683a351027c7dabfdfd32b21304e288172ace386bd2f1f2d87236010061e9b`。
- 源码回归：50 组、815 项检查通过，0 项失败，`ALL GREEN`。见 [源码日志](build/regress-source.log)。
- PCK 回归：50 组、815 项检查通过，0 项失败，`ALL GREEN`。见 [发行日志](build/regress-release.log)。
- EXE 启动：使用临时存档，无头启动 300 帧后正常退出（退出码 0），日志中未见脚本错误。见 [启动日志](build/release-smoke.log)。
- 非无头实机抽查：RTX 5060 Ti、Vulkan Forward+，1664×936，依次窗口实机执行：
  - `qa/street_preview.gd`（16 张：19:00 街角 5.53 ms / 180.7 FPS，19:00 铁板 5.56 ms / 180.0 FPS，含 3 饼铁板黄昏/夜景、出餐侧双面单夹夜视图与 7 张 360° 遮挡图，见 [街景预览日志](build/street-preview.log)）；
  - `tools/art/interior_views.gd`（4 张实机室内图：煎饼位、出餐位、夜间纸单、收银位）；
  - `qa/gameplay_shots.gd`（7 张新玩法专项核验图，19 项断言全绿：3 位铁板生饼/单面熟翻面中/双面熟与静止火候条、双面单夹 4 单厨师侧与出餐侧视角、练习模式手势按住拖拽时的推压/回折/横向甩饼实时形变）。

回归包含练习和三条出餐路线、3 烤位独立受热/翻面/清焦饼、双面多单单夹、手势拖拽实时形变、视角晃动与设置持久化、Shift 冲刺/Space 跳跃与碰撞边界、完整营业日、限额和结业、洗盘、客人流失、双街动线与空气墙边界、正常退出与强退恢复，以及同机 ENet 实时联机。四名玩家完成营业，验证房主重启、朋友逆序重连、工位和手持物恢复、第 5 人被拒、房主开第 2 天。实体多机和跨家庭网络仍待实测。

最新核验截图存放在 `build/review-v5/`：

- 新玩法专项（[gameplay_shots.gd](qa/gameplay_shots.gd)）：[3 位铁板与中位翻面](build/review-v5/gameplay-griddle-flip.png)、[3 位铁板三阶段与火候条](build/review-v5/gameplay-griddle-three-stages.png)、[单夹厨师侧（4 单）](build/review-v5/gameplay-tickets-cook-side.png)、[单夹出餐侧（4 单）](build/review-v5/gameplay-tickets-pass-side.png)、[手势推压中](build/review-v5/gameplay-dough-mid-push.png)、[手势回折中](build/review-v5/gameplay-dough-mid-fold.png)、[手势横向甩饼中](build/review-v5/gameplay-dough-mid-stretch.png)。
- 室内实机视角（[interior_views.gd](tools/art/interior_views.gd)）：[煎饼位](build/review-v5/interior-cook.jpg)、[出餐位](build/review-v5/interior-pass.jpg)、[收银位](build/review-v5/interior-cashier.jpg)、[夜间纸单](build/review-v5/interior-night-ticket.jpg)。
- 街景、双面单夹与 360° 遮挡（[street_preview.gd](qa/street_preview.gd)）：[街角黄昏](build/review-v5/street-corner-dusk.png)、[街角夜景](build/review-v5/street-corner-night.png)、[五脚基](build/review-v5/five-foot-way.png)、[支街](build/review-v5/side-street.png)、[黄昏铁板](build/review-v5/interior-griddle-dusk.png)、[夜间铁板](build/review-v5/interior-griddle-night.png)、[夜间出餐侧单夹](build/review-v5/interior-order-rail-night.png)、[黄昏收银](build/review-v5/interior-cashier-dusk.png)、[夜间收银](build/review-v5/interior-cashier-night.png)，以及 7 张 `occlusion-*.png` 全方向遮挡核验图。

先前 7 款人物肖像/队列与就餐抽查留档存放在 `build/review-v4/`。

`build/` 由 Git 忽略，换电脑时请复制 ZIP。源码打开 [project.godot](game/project.godot) 后按 F5。下面从仓库根目录执行，`MAMAK_SAVE` 可为手动验证指定临时存档。

```powershell
$godot = "$env:TEMP\mamak-godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path game --import
powershell -ExecutionPolicy Bypass -File qa\regress.ps1 -Godot $godot -Log build\regress-source.log
& $godot --headless --path game --export-pack "Windows Desktop" ..\build\KedaiMamak.pck
powershell -ExecutionPolicy Bypass -File qa\regress.ps1 -Godot $godot -Pack build\KedaiMamak.pck -Log build\regress-release.log
```

## 和朋友优先试什么

1. 四人跑第 1 天。两人轮流在 3 位铁板与两张工作台做饼，一人跑桌收盘并盯双面单夹，一人采购和收银。留意后门搬箱、五脚基跑桌、出餐台拿放和柜台翻牌时是否互相挡路。
2. 对比按键模式与鼠标手势模式下的揉面推压/回折/横划手感，同时体验 Shift 冲刺、Space 跳跃及「视角晃动」开关是否顺手。
3. 第 2 天故意积几只脏盘，让多桌同时在单夹挂单并让一桌等餐。在心情条变红时分人洗盘、补餐和收款，核对顾客离店后单夹纸单是否自动撤走、结算的流失人数是否正确。
4. 房主在铁板同时煎多张饼、朋友手持面团、另一个人正洗盘时存档退出。重开后让朋友换顺序加入，确认多烤位火候、单夹、原工位、手持物和洗盘进度接得上。
5. 第 2 天提前挂 TUTUP，送走最后一位客人再核对钱箱、剩余面料、盘子和在途货。记录第一天 3 位客人、第二天客流、等候时长及现有价格是否合适。

## 后续优化（用户已提出）

1. ~~铁板改成整张台面、可同时煎多张饼。~~（本版已完成：3 个独立烤位，含独立翻面、火候条与联机/存档同步）
2. ~~揉面和甩面动作优化并跟随手势。~~（本版已完成：手势拖拽实时形变与防误触提交）
3. 场景建筑和招牌继续优化。
4. 采购电脑改成打开系统界面，在里面采购、请人、扩建等。
5. 收银优化。
6. ~~单夹支持多张单同时显示。~~（本版已完成：双面 `PESANAN` 挂轨支持最多 8 张在单同时显示）

## 下一次从哪里开工

1. 先在不同实体电脑上完成一次局域网试玩，收集 3 位铁板并发做饼、双面单夹协同、手势揉面、冲刺/视角晃动与后门/洗盘/收银的实际反馈，再定节奏和数值。
2. 推进剩余「后续优化（用户已提出）」项：收银流程优化、采购电脑系统界面（采购/请人/扩建）以及场景建筑和招牌深化。
3. 异地联机继续评估 EOS 房间码，并与 roti telur、客制单和洗碗机等经营扩展统筹设计。
