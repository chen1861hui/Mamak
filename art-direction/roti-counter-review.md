# 第一张 roti 的美术与操作提案

本轮评审的是下一版 Windows 试玩的方向。先打磨两个人合做第一张单的几分钟。理想的一幕是朋友在出餐口说「01 桌的好了没？」，掌铁板的人低头挑一下饼，看见底面的焦斑，就知道能不能装盘。

## 在铁板前能看见什么

![黄昏时从铁板看向出餐口的概念图](roti-counter-target.png)

这张图用来决定机位、材质和明暗。它是生成的概念图，图里的人物、街景与光照精度高于当前实机。具体落地时把细节预算集中给离玩家最近的四件东西：有厚薄变化的饼边、薄刃木柄铲、有油膜的黑铁板和绿边搪瓷盘。

把现有铁板转向客席，在身前留半高出餐台。左手边放面团，右手边是盘和单夹。低头看到饼与铲尖，抬头看到队友和桌号。两个人各站出餐台一侧就能交盘，收银队伍沿侧面走。独立店屋保留通风侧墙和临街入口，未来的雨棚与露天桌沿门前两侧扩展，中间留作通道。

午后用侧光照出面皮上的褶；黄昏让门外偏暖，灶台灯管逐渐接手；晚上从桌号、纸单到灶边仍有一条连续的工作光。铁板中央用较暗的油亮面托出饼色，不锈钢只在卷边与磨痕处出亮线。先用当前店屋、一个工位、一张桌子分别截午后和夜景，比对同一块饼的熟度是否容易辨认。

## 一张单怎样经过两个人的手

| 玩家想做的事 | 输入提案 | 玩家怎么知道做成了 |
| --- | --- | --- |
| 听单、传单 | 面向客人点 E，客人说「Roti kosong satu」。纸单模式再点 E 记单，到出餐口点 E 夹单。记忆模式可以直接回厨房 | 纸面大字先写 01，再写餐名、数量和客制要求。队友从另一侧可读，瞄准纸单会放大字。后续平板沿用同一信息顺序 |
| 揉面、甩饼 | 点 E 取一份面料。按键模式每点一次 E 推压回折一次；手势模式按住左键向上推、拉回、松手。揉好后，分别用 E 或横划甩开 | 面料先摊开，折回时变厚，三次后收成较光滑的面团。松开左键后恢复转头 |
| 下锅、翻面 | 拿生饼对准空铁板点 E。翻面可按住左键上划，或点 E 触发同一动作 | 面团落铁时响一下，饼边渐干、起泡。铲尖先入饼底，手腕转动，另一面落回铁板。提前翻可以翻回补煎，烧焦才消耗该份材料 |
| 取饼、交接 | 两面熟后空手点 E 拿起，可直接送桌或放在出餐口，也可到盘叠装盘。拿着空盘时可从铁板直接装饼。F 预览摆放，R 旋转，左键确认 | 队友能看见手里或台面上的熟饼有没有盘子。吃完后只留下实际用过的餐具 |
| 送餐、收款 | 核对桌牌后点 E 上餐。客人吃完走到 BAYAR，面对柜台点 E 收款 | 放错桌时盘子留在手里，可继续送。收款时单据盖上已付，双方营业额只增加一次 |

「厨房操作」每人二选一。揉面、甩饼、翻面跟随当前设置。取放物品和点单共用 E。启动手势时暂时固定视角，松开后恢复自由观察。设置目标是让玩家仅凭当前动作提示即可操作。

## 翻饼的三个接触点

![动作稿，从左到右分别为入铲、翻转、落饼](roti-turn-study.png)

第一轮试调沿用约三分之二秒的一次翻面。图中三格对应同一次输入，手和镜头各自独立。

| 段落 | 暂定节奏 | 实机要表现的细节 |
| --- | --- | --- |
| 入铲 | 0–0.15 秒 | 铲尖贴铁滑入，先抬起近处饼边，远端仍贴着铁板，听见短刮声 |
| 翻转 | 0.15–0.45 秒 | 手腕翻过，饼沿铲缘弯曲，在半空短暂露出底色。可用三个预制饼形插值 |
| 落饼 | 0.45–0.66 秒 | 饼角稍晚落下，铲子从侧面退开，煎声恢复。另一面接触铁板时开始计它的火候 |

## 下一份值得试玩的版本

当前试玩中，铁板朝向客席，厨师与跑桌店员可以隔台交接。收银屏朝店员，BAYAR 标识朝顾客。下一轮按第一天完整营业验收，从顾客进门、点单、制作、交接、付款一直检查到离店。柜台位置、交互提示和路线由开发侧先自测，集中评审实际手感与经营节奏。

试玩时重点看三件事。第一次站到备料台前能否看出该怎么揉？只用所选的厨房操作能否完成揉面到翻饼？空手从铁板拿饼后，是否能很自然地选择送桌、交给朋友或找一个盘子？

<details>
<summary>概念图生成提示词 · 内置 ImageGen</summary>

**铁板机位**

Landscape gameplay art target, single coherent first-person view from a roti cook's eyes in a small freestanding Malaysian mamak shop. Achievable carefully art-directed indie PC real-time 3D asset modelling, believable human scale, modest polygon budgets with softly beveled edges, locally worn roughness, clear gameplay silhouette. Eye height 1.65m, moderate first person field of view, slight downward angle. At the lower right one workman's hand grips a short wooden-handled broad steel turner with its thin blade visibly slipping under one corner of a single folded, layered roti kosong on a dark seasoned round flat griddle. Keep the roti on the plate of iron, only its edge is lifting. Lower left a lightly oiled stainless prep table and small tray of dough balls. Upper right of the pass a small clipped off-white handwritten slip '01 / roti kosong x1' and a stack of cream enamel plates with green rims. The freestanding single-storey shop opens out beyond this cooking island: a runner in a dark green apron reaches the pass, table 01 and a narrow strip of empty forecourt visible behind, pale celadon lower wall tiles, modest red stools, terrazzo, plain steel pillars, tropical street at dusk. Daylight falls from the frontage, a practical neutral tube light keeps the roti golden and clearly readable, gentle specular highlights on steel. Ordinary busy neighbourhood supper, inviting and tactile. Sharp playable midground, quiet enough to see the next action. A plausible Godot game still, restrained environmental detail, original architecture. No UI, collage, title, logos, exaggerated cartoon, exaggerated lens blur, dramatic sparks, or photographic bokeh. Widescreen.

**翻饼分镜**

Wide horizontal three-panel game animation reference sheet. Three equal landscape frames arranged left to right, with narrow neutral gutters. A practical mid-budget indie PC game made using conventionally modelled 3D assets and roughness maps, natural realistic proportions, restrained soft lighting, clearly game-rendered and uncartoonlike. Camera looking diagonally down at the exact same round black flat roti griddle on a brushed steel countertop, from the cook's first-person view, same crop, same kitchen, same spatula and single square folded roti in all panels. The pastry roughly 20 cm across on the 55 cm diameter griddle. A small area of pale green tiles in background. The study shows three distinctly different successive beats in one low, controlled hand turn. LEFT: steel spatula enters from lower right, tip slides flush along the iron under near edge of the pale top side, far side of roti still lies flat. MIDDLE: spatula has tilted upward, the flexible roti is up on one edge at about 70 degrees just a few centimetres above the iron, browned underside clearly facing camera, curved silhouette demonstrates weight and slightly folded edge. RIGHT: roti has landed flat browned side UP, far corner relaxing, spatula is withdrawing sideways and the wooden handle stays in shot. Limit scene to one natural human hand at most per frame, simple clean chamfered shapes, matte background. This image is for an animator to distinguish blade contact, turn, and landed state at a glance. No text, numbers, captions, arrows, motion trails, dramatic flames, airborne high tosses or movie camera effects.

</details>
