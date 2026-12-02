# Kedai Mamak 场景美术交接

**本页为选图前的历史基线。** 用户已选 V3 城市街角双层店屋。现行坐标见 [layout-v3.md](layout-v3.md)，资产目录见 [LIBRARY.md](../game/art/LIBRARY.md)，室内实机结果见 [HANDOVER.md](../HANDOVER.md#场景美术更新)。

**当时停在选图。** 协调 session 正安排生成四组概念方向。用户选定方向、协调者提供选中图的路径后，再开始修改场景。请以选中图确定配色、材质风格、光照和造型；已有参考图用于核对物件比例、空间与操作视角。

## 已完成与现场文件

| 项目 | 当前状态 |
| --- | --- |
| 工作树 | `C:\Users\pc\orca\workspaces\Mamak Game\scene-art`，分支 `scene-art`；基线 `111a7ee`。直接打开这棵工作树可读取全部未提交文件。 |
| 引擎 | 已成功执行首次导入。非无头实机确认为 Godot 4.7.2、Windows Forward+、RTX 5060 Ti。 |
| 修改前截图 | `C:\Users\pc\orca\workspaces\Mamak Game\scene-art\shots\before` 下六张 1280×720 JPEG 均可解码。由原版 `qa/business_shots.gd` 生成，六张全部 PASS、进程正常退出。`save.txt` 是本轮截图用存档。 |
| 纹理草稿 | 暂停前生成了 `game/art/terrazzo.png`（水磨石底色）和 `game/art/surface-grain.png`（RGB 分别是大尺度色差、细孔、拉丝）。均为原创 640×640、未提交、未绑定。等风格定案后再决定是否采用。 |
| 游戏状态 | 模型、场景脚本、材质绑定、光照及玩法仍与基线一致。after、额外截图、PCK 大小、最终回归及根交接文档的完工记录均待做。 |

**跨工作树接手**时，Git 只带走已提交的文件。需要基线截图或草稿时，从上面的原工作树读取或复制。旧 worker 的 Orca task/dispatch ID 属于原会话，不应在新会话里用于汇报。

## 从哪里看起

先读根目录 `HANDOVER.md` 的经营流程、数值和工程入口表，以及 README「美术与实机基线」和 `art-direction/roti-counter-review.md`。现版 `HANDOVER.md` 没有单列「风格与空间」标题，空间方向见 README 的美术段落和上述评审文档。`art-direction/roti-counter-target.png` 展示了铁板、木柄铲、搪瓷盘、订单和客席的位置关系，`roti-turn-study.png` 给出铲尖与饼接触的三个时刻。另四张 PNG 是室内外、黄昏、雨天和分时段参考。

| 基线图 | 现场观察 |
| --- | --- |
| `carry-crate-to-bowl.jpg`、`bowl-stocked.jpg` | 空碗渲染得像带平盖的容器。满碗时六个面球可见。两图适合核对改模后空、满能否一眼分清。 |
| `purchase-computer.jpg` | 采购屏文字可读，键盘轮廓像平板。画面同时包含桌沿、墙砖和地面。 |
| `abang-delivery.jpg` | 侧面可见搬箱人、车轮和货斗，背后沿街卷闸几乎处于同一平面。 |
| `sign-buka.jpg`、`closing-count.jpg` | 可检查入口挂牌、临街轮廓和夜间整体亮度。结算面板遮住部分工位，需要另外拍一张营业中夜景来验纸单。 |

## 施工范围与约束

优先顺序为手边的面团、饼、铲、铁板、盘与工作台 → 店屋和工作光 → 顾客、abang 与多人替身 → 街道。独立单层店屋保留两侧墙、开放前脸、双坡金属屋顶和门前扩建空间。厨师朝客席，收银屏朝员工，顾客在对面排队。工作台不加用途标签。日照随原营业时钟走，黄昏至夜间都要能看清饼面和夹单的字。

| 文件 | 可编辑范围 |
| --- | --- |
| `game/stall_art.gd` | 店屋、街道、工位、食物、厨具、餐桌和箱子的可视模型。`plate()` 与 `_bake_roti_mesh()` 已有自建网格。 |
| `game/worktop.gdshader`、`game/flatbread.gdshader`、`game/prep_dough.gdshader` | 外观与材质。保留火候和揉面状态的调用接口。 |
| `game/customer.gd`、`game/stall_daylight.gd` | 人物模型与视觉姿态、日照及灯具。保留共用的人物接口和时钟推进数值。 |
| `game/delivery.gd`、`game/service.gd` | 送货只动 `build()` / `_pose()` 的视觉部分。服务只动 `build()`、`_build_sign()`、`_build_computer()` 中的建模。 |
| `game/stall.gd` | 必要时只改 `_dish()` 等纯视觉 helper。新增原创无品牌资源放 `game/art/`。 |

- 保留全部 `art.surface(...)` / `StaticBody3D` 的位置、尺寸、标签、朝向和交互形状，包括各工位、碗和盘叠、桌及桌号、单夹、收银屏、采购电脑、挂牌、墙、地面、顾客以及 `spawn_dish()` 的物品。`shift_network.gd`、`diner.gd`、揉面行为、存档、网络逻辑及 `qa/*` 均不改。
- 员工沿侧墙走 `x≈-4.7, z=-1.5..4.5`，顾客从 `x≈-2.57` 的前左入口进店，在 `(x,z)=(-2.77,4.5)` 排队。新网格须让出这些路线和收银转角。
- 保留 `Paper`、`Ink`、`Front`、`Back`、`Item`、`Dough`、`Food` 子节点，以及 `stations` 中的 `prep/grill/plate`。`bowl_balls` 的六个节点通过显隐显示库存。烹饪代码通过饼的首个子节点材质设置 `toast` 和 `char_amount`。
- 按主题在自己的分支小步提交，不推送、不改 main。截图、存档和截图辅助脚本保持在本地。

## 风格定案后的验收

以下 PowerShell 命令均从工作树根目录运行。新工作树先导入一次。原工作树可复用现有 before。

```powershell
$godot = "$env:TEMP\mamak-godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path game --import
```

改完后，用新的输出目录及独立存档拍六张同机位图，勿用 headless。

```powershell
$env:MAMAK_SHOTS = (New-Item -ItemType Directory -Force shots/after).FullName
$env:MAMAK_SAVE = Join-Path $env:MAMAK_SHOTS 'save.txt'
& $godot --path game --fixed-fps 60 --resolution 1280x720 --script "$PWD\qa\business_shots.gd"
```

再拍三张额外实机图。可选黄昏煎饼、夜间饼面与已夹上的订单、从街上看开放前脸与客席。若将截图脚本复制到 `qa/` 以外，记得把其中相对加载的 `autopilot.gd` 指回原文件。交付时记录机位、时刻和拍摄方法。

最终整合者在同一版本导出并检查 PCK（目标约 150 MB 以内），确认 5060 Ti 上的实际渲染表现。完整回归只在最后运行一次，约 12 分钟；多个 session 不得并行占用其 UDP 27418。

```powershell
New-Item -ItemType Directory -Force build | Out-Null
& $godot --headless --path game --export-pack "Windows Desktop" "$PWD\build\scene-art.pck"
Get-Item build/scene-art.pck | Select-Object Name,Length
powershell -ExecutionPolicy Bypass -File qa\regress.ps1 -Log build\regress-scene-art.log
```

通过标准为回归结果原文 `ALL GREEN`。最终在根目录 `HANDOVER.md` 末尾追加中文「场景美术更新」，列明改动及位置，向协调者交付提交列表、修改文件、回归原文、PCK 大小及 before/after 绝对路径。
