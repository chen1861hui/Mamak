# Kedai Mamak 开发交接 · 2026-12-03（V3 街角店屋）

本版把 Codex 的室内和 Antigravity 的街景合到 `main`。Windows 试玩包支持单人到四人在同一间店从订货、做饼、跑桌一路做到收档。下一轮先和朋友集中试玩动线和忙闲节奏，再决定数值调整。

## 本版打开能怎么玩

| 环节 | 当前实机行为 |
| --- | --- |
| 店屋 | 两层店屋的转角铺位，室内 12.0 m × 9.6 m。主街（+Z）和支街（+X）两侧敞开，L 形五脚基连通两边。共 11 张桌，室内 01–06、五脚基 07–08 已开放，支街雨棚下的 09–11 为锁定扩建桌。客人从两街进来，吃完去 BAYAR 付款，再从最近的街道离开。尺寸、碰撞和路线以 [layout_v3.gd](game/layout_v3.gd) 和 [V3 坐标表](art-direction/layout-v3.md) 为准。 |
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
| 地面层室内 | Codex 维护 [game/art/](game/art/)、[stall_art.gd](game/stall_art.gd) 的室内分支及圆饼、折饼模型。室内 01–06 使用不锈钢桌和红绿塑料椅，水磨石地面、浅绿墙砖、铁板、菜单灯箱、饮品台、咖喱展柜和收银屏都已接入。素材见 [室内 CREDITS](game/art/CREDITS.md)。 |
| 街景与照明 | Antigravity 维护 [game/street/](game/street/)、[stall_daylight.gd](game/stall_daylight.gd)、[street_preview.gd](qa/street_preview.gd) 和 [stall_art.gd](game/stall_art.gd) 中的外部装饰调用。最终版采用奶油色（`#f6f1e0`）外墙、绿色（`#227a46`）腰线及浅灰和奶油色邻店。邻店立体收银台、五脚基柱脚与护墙、侧挂招牌、垃圾桶、通勤摩托和远处公寓已合入，HDRI 和全局照明随时间变化。素材见 [街景 CREDITS](game/street/CREDITS.md)。 |
| 人物 | 顾客、abang、联机替身和路人使用 [person_mh.gd](game/people/person_mh.gd) 的三款写实 MakeHuman/MPFB 人物。联机替身以工位决定外观并保留围裙与工位号码。人物署名见 [人物 CREDITS](game/people/CREDITS.md)，导出的 PCK 包含该文件。 |
| 共享布局与逻辑 | 主线统筹维护 [layout_v3.gd](game/layout_v3.gd)、[布局说明](art-direction/layout-v3.md)、[stall.gd](game/stall.gd)、[service.gd](game/service.gd)、[shift_network.gd](game/shift_network.gd) 与 [回归脚本](qa/regress.ps1)。需要调整碰撞、桌号或路线时，先在共享布局里对齐，再同步室内外外观。 |

## V3 街角店屋发行记录（人物接入前）

下载本地 [KedaiMamak-Windows.zip](build/KedaiMamak-Windows.zip)，解压后运行 `KedaiMamak.exe`。压缩包包含同目录下的 `KedaiMamak.exe`、`KedaiMamak.pck`、`Godot-Licenses.txt`，三项均与 build 中的文件逐字节核对。Godot 4.7.2 标准版 Windows x64，渲染方式为 Forward+。本机没有导出模板，沿用了现有 4.7.2 发行 EXE，重新导出 PCK。

- ZIP 大小与 SHA-256：80475433 字节，SHA-256 为 `9c0472dd662fa8837befa9539f1acce8a24a61e92586209e287367a1621ef92e`。
- 源码回归：49 组、722 项检查通过，0 项失败，`ALL GREEN`。见 [源码日志](build/regress-source.log)。
- PCK 回归：49 组、722 项检查通过，0 项失败，`ALL GREEN`。见 [发行日志](build/regress-release.log)。
- EXE 启动：使用临时存档，无头启动 300 帧后正常退出，日志中未见脚本错误。见 [启动日志](build/release-smoke.log)。
- 非无头实机抽查：在最终外墙调色前的合并版 `ed47ebd` 上，RTX 5060 Ti、Vulkan Forward+，街景脚本在 1664×936 下每个机位采样 30 帧。19:00 街角 5.45 ms（183.3 FPS），19:00 铁板 5.56 ms（179.8 FPS）。见 [街景预览日志](build/street-preview.log)。

回归包含练习和三条出餐路线、完整营业日、限额和结业、洗盘、客人流失、双街动线、正常退出与强退恢复，以及同机 ENet 实时联机。四名玩家完成营业，验证房主重启、朋友逆序重连、工位和手持物恢复、第 5 人被拒、房主开第 2 天。实体多机和跨家庭网络仍待实测。

下列截图都取自 `ed47ebd`。最终外墙与邻店配色修订随 `bbfbef3` 合入，待恢复窗口模式测试后再补拍和重测帧率。

- 街景：[街角黄昏](build/street-corner-dusk.png)、[街角夜景](build/street-corner-night.png)、[支街](build/side-street.png)、[五脚基](build/five-foot-way.png)。
- 店内：[夜间铁板](build/interior-griddle-night.png)、[黄昏收银](build/interior-cashier-dusk.png)。
- 营业：[采购电脑](build/purchase-computer.jpg)、[后巷卸货](build/abang-delivery.jpg)、[搬箱](build/carry-crate-to-bowl.jpg)、[料碗](build/bowl-stocked.jpg)、[挂牌](build/sign-buka.jpg)、[打烊结算](build/closing-count.jpg)。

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

## 下一次从哪里开工

1. 先在不同实体电脑上完成一次局域网试玩，收集后门、跑桌、洗盘、收银的操作反馈，再定节奏和数值。
2. 等用户确认 `people` 分支的写实人物后，再验证替换模型的尺寸、坐姿、围裙识别和联机替身。
3. 异地联机继续评估 EOS 房间码。之后推进 roti telur 与客制单、员工、洗碗机和可购买的扩建座位。
