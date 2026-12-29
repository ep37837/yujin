# 余烬

一个用 **Godot 4.8** 做的 **2.5D 动作肉鸽原型**：3D 场景 + 倾斜向下的斜俯视相机（类似《哈迪斯》的视角），主角用朝向相机的 `Sprite3D` 精灵，**怪物已换成真正的 3D 模型**（可转向 + 骨骼动画，暂定占位模型，缺失时自动回退到 `Sprite3D` 贴图），移动与战斗判定都在 XZ 水平面上进行。**局内房间采用「2D 手绘底图 + 手绘立牌式 3D 布景」**：5 大层的手绘场景铺满全屏（粗黑墨线 + 平涂赛璐璐），房间放大到 36×19m、镜头拉远并轻微跟随主角形成视差，地面再立一层按主角 2.35m 校准的**手绘道具立牌**（石柱 / 火盆 / 宝箱 / 商店摊位 / BOSS 巨门，5 大层各一套共 25 张透明手绘素材，用广告牌 shader 始终正对镜头）+ 屏幕暗角来撑起纵深（见「局内场景」一节）。
一局流程：**主菜单 → 局外营地**（5 层营地，和 5 个大层一一对应；可和 NPC 互动成长、在商店买武器、用传送石碑在已打通的层间传送、走进「远征之门」出征）→ 开局五选一武器 → 每个「小层」是一张以撒式网格房间地图（5~8 间房，右上角小地图）→ 清空战斗房开门、逛商店/宝箱房 → 打到最深处 BOSS 房 → 三选一**海克斯**（蓝/紫/金三档，每格可刷新一次）→ 下一小层；每 3 个小层进入下一个大层，5 个大层依次为王国、精灵之森、矮人国、女巫谷、魔王城，打完魔王城大 BOSS 即通关。每局结束（死亡 / 通关 / 暂停中返回营地）本局剩余金币会存入营地，进度的读写见下方「存档与局外营地（E 部分）」。

![主菜单](docs/screenshots/title.png)

![战斗画面](docs/screenshots/battle.png)

## 怎么运行

- **直接玩**：双击项目根目录的 `启动游戏.bat`（会调用 `D:\tools\Godot_v4.8-stable\Godot_v4.8-stable_win64.exe`），进入主菜单后点「进入营地」。
- **用编辑器打开**：运行 Godot 编辑器 → 导入 → 选择本目录的 `project.godot` → 按 `F5` 运行。
- Godot 便携版位置：`D:\tools\Godot_v4.8-stable\`（官网 4.8 稳定版，无需安装）。
- 存档文件：Windows 下在 `%APPDATA%\Godot\app_userdata\余烬\save.json`（`user://save.json`），主菜单的「重置存档」可清空（需点两次确认）。

## 操作方式

| 操作 | 按键 | 说明 |
|---|---|---|
| 移动 | `W A S D` 或 方向键 | |
| 普攻 | 鼠标左键 或 `J`（按住连击） | 朝鼠标所指的地面方向攻击；命中积攒**能量** |
| 特攻 | 鼠标右键 或 `K` | 消耗**蓝条**，每把武器不同 |
| 防御 | 按住 `L` | 移速降低，**只能挡蓝光攻击**，挡下后进入「防反」 |
| 大招 | `U`（能量满 100 时可用） | 清空能量，释放武器专属大招 |
| 闪避 | `空格` | 带无敌帧，可躲红光 / 蓝光，但没有收益 |
| 过门 | 走到发光的石门前 | 房间清空（或本来没怪）才能通过；站在门边自动切到相邻房间 |
| 拾取 / 购买 | 走近宝箱结晶 / 商店商品 | 宝箱结晶自动拾取；商店金币够就自动购买 |
| 选择武器 / 海克斯 | 鼠标点击卡片（或「选择这张牌」按钮），或按 `1 ~ 5` / `1 ~ 3` | 海克斯面板上点「刷新（剩 1 次）」把这一格换一次 |
| 死亡 / 通关后重新开始 | 点击按钮，或按 `R` | 回到开局五选一武器 |
| 结算面板返回营地 | 点击「返回营地」 | 结算面板上（死亡 / 通关都可）回到局外营地 |
| 暂停 | 局内 `Esc` | 打开暂停面板（继续游戏 / 返回营地）；暂停中再按 `Esc` 继续 |
| 局外移动 / 交互 / 返回主菜单 | `W A S D` / `E` / `Esc` | 靠近 NPC、传送石碑、武器祭坛、远征之门时按 `E`；`Esc` 先关对话框，再按回主菜单 |
| 主菜单 | 回车 / 空格，或点击按钮 | 「进入营地」/「重置存档」/「退出游戏」 |

## 已实现的肉鸽要素

### 怪物 3D 模型（美术实验 · 暂定占位）

怪物外观已经从「永远正对相机的 `Sprite3D` 纸片」换成了 **真正带骨骼动画的 3D 模型**（`.glb`），可以转向、有体积、有动作。当前这 5 个只是**暂定占位模型**（用来跑通流程，后面会大改）：小怪来自 Quaternius《Ultimate Monsters》CC0 包（`slime` 粉史莱姆 / `bat` 小鸟 Birb / `mage` 巫师 / `brute` 兽人），大 BOSS 先用包里的飞行恶魔占位，后续再换成 AI 生成的专属模型。

| 怪物 | 占位模型 | 自动匹配的动作（glb 自带） |
|---|---|---|
| 史莱姆 SLIME | Pink Slime | Idle / Walk / Bite_Front / HitRecieve / Death |
| 蝙蝠 BAT | Birb | 同上 |
| 法师 MAGE | Wizard | 同上 |
| 蛮兽 BRUTE | Orc Enemy | 同上 |
| BOSS | Demon（占位） | Flying_Idle / Fast_Flying / Punch / HitReact / Death |

![五种怪物模型展示](docs/screenshots/model_showcase.png)

- **文件约定**：`assets/models/enemies/{slime,bat,mage,brute,boss}.glb`，与 `enemy.gd` 的 `Kind` 枚举顺序一一对应。替换时**同名覆盖**即可；删掉某个 glb 就自动回退到 `assets/sprites/` 里的原贴图。
- **尺寸自动归一化**：进战后 `enemy.gd :: _normalize_model()` 读 `assets/models/enemies/model_fit.json`（由 `tools/model_fit.gd` 正交渲染 + 像素包围盒标定得到，能正确处理蒙皮后的真实大小），把模型最长边对齐到 `sprite_height`、脚底贴地、左右居中；小 BOSS / 大 BOSS 的放大倍率照旧生效。**换了新 glb 后跑一次 `tools/model_fit.gd` 重新标定**（没标定数据时会退回引擎包围盒估算，尺寸可能不准）。
- **动作状态机**：`enemy.gd :: _build_anim_map()` 按动画名后缀自动匹配 `idle / move / attack / hurt / death`（按名字包含 Idle、Walk 或 Fast_Flying、Bite_Front／Punch／Headbutt、HitRecieve／HitReact、Death 来认，新模型按这个命名即可）；没有动画的静态模型也能用（会静止显示）。受击播放受击动作 0.22 秒，死亡播放死亡动作并压扁消失。
- **朝向**：模型会绕 Y 轴平滑转向玩家（冲撞 / 跃击时面向出招方向），不再永远正对相机。
- **统一着色（手绘化）**：`assets/shaders/enemy_model.gdshader` 替换模型原材质——保留每个部位原本的底色，再乘主题染色 `tint` 和状态色；受击闪白、红/蓝蓄力脉冲通过叠加自发光实现，和原来 `Sprite3D` 的 `modulate` 视觉语言一致（红/蓝光预警照样好认）。并加了轮廓墨边（`ink=0.78`，视线侧面压成墨色）+ 两阶赛璐璐明暗（`shade_floor=0.66`），让暂定怪物模型不那么像光滑塑料，和粗黑墨线手绘场景更统一（模型本身仍是临时占位，之后大改）。
- **调试工具**：`tools/model_showcase.gd` 把五种怪物并排摆出来截图（就是上面这张图）；`tools/model_fit.gd` 重新生成尺寸标定。

### 关卡结构（C 部分）

- **世界配置表**（`scripts/world_data.gd`）：**5 个大层 × 每个大层 3 个小层 = 15 层**；每个大层有自己的色调、敌人池、小 BOSS、大 BOSS 与对应武器提示；每个小层 5~8 间房。大层名称与顺序只是暂定，以后往 `THEMES` 追加就会自动多出新大层。

| 大层 | 层号（总第几层） | 普通房敌人池 | 小 BOSS（第 1、2 小层） | 大 BOSS（第 3 小层） | 对应武器 |
|---|---|---|---|---|---|
| 王国 | 1~3 | 史莱姆、蝙蝠、蛮兽 | 史莱姆王 | 王国 · 堕落骑士 | 祖传宝剑（开局自带） |
| 精灵之森 | 4~6 | 蝙蝠、法师、史莱姆 | 森林祭司 | 腐化古树妖 | 精灵长弓（对应层获取） |
| 矮人国 | 7~9 | 蛮兽、史莱姆、蝙蝠 | 矮人守卫长 | 熔炉巨像 | 矮人重锤（对应层获取） |
| 女巫谷 | 10~12 | 法师、蝙蝠、史莱姆 | 女巫学徒 | 女巫女王 | 女巫法杖（对应层获取） |
| 魔王城 | 13~15 | 蛮兽、法师、蝙蝠 | 魔王近卫 | 魔王 · 烬灭之主 | —— |

- **房间地图（以撒式）**（`scripts/dungeon.gd`）：每个小层用「随机游走」在网格上生成 5~8 间连通的房间，保证有 起点房 / BOSS 房（离起点最远的尽头）/ 商店房 / 宝箱房 / 若干战斗房；相邻关系双向可通行。
- **房间切换**：四面墙各有「石门 + 地面光环 + 文字」。
  - 起点、商店、宝箱房：门从一开始就是金色「可通行」。
  - 战斗房 / BOSS 房：未清空时门变暗红「已封锁」且不能通过；清空敌人后立即变金「可通行」。
  - 清空的房间里走到门边（1.25 米内）就切到相邻房间，玩家出现在新房间对面门的内侧。
- **小地图**（右上角，`scripts/minimap.gd` 自绘）：以当前房间为中心；**已去过的房间**亮色显示（已清空偏蓝、未清空偏暗红），**与已去过房间相邻的未探索房间**显示为灰色轮廓，当前房间金色粗边框；标记：`S` 起点、`B` BOSS 房（红）、`$` 商店（金）、`T` 宝箱（青）。
- **房间类型与奖励**：
  - 战斗房：随机岩石 + 本主题敌人池（数量随大层增加），每杀一只掉金币；**首次清空**额外给清房奖励（F 部分，见金币经济）。
  - 宝箱房：中央「余烬结晶」，走近拾取 +15 金币。
  - 商店房：三件商品——治疗药水（12 金，回 30 血）、锋利剑刃（18 金，攻击 +3）、强健体魄（15 金，最大生命 +25），走近且金币足够自动购买，金币不足会提示（价格表在 `economy.gd :: SHOP_OFFERS`）。
  - BOSS 房：第 1、2 小层是小 BOSS（精英：血量 ×2.6、体型更大、名字挂在头顶），第 3 小层是大 BOSS（血量 ×2.4、体型更大）；击败后弹出三选一海克斯，选完进入下一小层；第 15 层大 BOSS 被击败并选完海克斯后进入 **通关结算**。
- **BOSS 房流程**：`floor_num` 为全局层号 1~15，`WorldData.theme_of(floor_num)` 取主题，`WorldData.subfloor_of(floor_num)` 取小层；`_on_reward_chosen()` 里 `floor_num += 1 → _build_floor()`。

| 起点房（金色门 + 小地图） | 战斗房（门已封锁） |
|---|---|
| ![起点房](docs/screenshots/room_start.png) | ![战斗房](docs/screenshots/battle.png) |

| 清空后开门 + 掉金币 | 商店房 |
|---|---|
| ![清场](docs/screenshots/room_clear.png) | ![商店房](docs/screenshots/shop.png) |

| 宝箱房 | 大BOSS 房（第 3 小层） |
|---|---|
| ![宝箱房](docs/screenshots/treasure.png) | ![大BOSS](docs/screenshots/boss.png) |

| 三选一海克斯 | 通关结算 |
|---|---|
| ![海克斯](docs/screenshots/reward.png) | ![通关](docs/screenshots/victory.png) |

### 局内场景：放大房间 + 2D 手绘底图 + 手绘立牌式 3D 布景（5 大层 × 4 房型）

局内每个房间的**主画面是铺满全屏的 2D 手绘场景**（《哈迪斯》式粗黑墨线 + 平涂赛璐璐），房间放大到 **36×19m**、相机等比拉远并跟随主角产生视差；地面再摆一套**手绘道具立牌**（`scripts/room_props.gd`，不是几何体积木，也不是把底图拆成贴片：25 张透明底手绘道具素材 + 始终面向镜头的广告牌 shader，配贴地阴影、地面火光和暗角），尺寸全部按主角 2.35m 校准：

![5 大层 × 4 房型局内实机场景总览（从上到下：王国 / 精灵之森 / 矮人国 / 女巫谷 / 魔王城；从左到右：战斗 / 宝箱 / 商店 / 最终BOSS）](docs/screenshots/scene_overview.jpg)

- **放大房间与镜头（`scripts/main.gd`）**：
  - 可活动区域 `ARENA = Rect2(-18, -9.5, 36, 19)`（原 28×15，宽 +29% / 深 +27% / 面积 +63%）；相机基准从 (0, 16.5, 10.3) 拉到 `_cam_base = (0, 21.2, 13.24)`（俯角 -58°、FOV 46 不变）。**2D 底图按 `scale 1.0 / top 0` 整张 1:1 铺满 1280×720（1920×1080 源图缩小显示，不再 1.32 倍放大拉伸）**——整张原画就是一个完整房间，墨线清晰不发糊，四周天然带手绘暗角；玩家可走范围仍是 36×19m。
  - 门位 `DOOR_POS`：N (0,0,-9)、S (0,0,9)、W (-15.0,0,0)、E (15.0,0,0)（左右门从 ±17.5 收进到 ±15.0，1:1 显示后整扇石门都落在屏幕内不再被裁掉）；从门进房站位 `DOOR_ENTER_POS`：N/S (±6.8)、W/E (±12.0)。
  - **镜头视差**：`_process()` 里按主角位置平滑跟随（`CAM_FOLLOW_X=0.95` / `CAM_FOLLOW_Z=0.45`）。2D 底图挂在相机下保持全屏固定不动，3D 立牌在有真实 x/z 坐标的地面上，主角走动时立牌相对底图产生前后位移，立体感来自这里。
  - **可见梯形钳制**：`_visible_half_width(z)` 按相机俯角/FOV 算地面可见半宽，`_clamp_xz()` 与 `_random_arena_point()` 把玩家/刷怪/岩石限制在「房间矩形 ∩ 相机可见梯形」内（越靠屏幕下方越窄，不会跑出屏幕）；`_hits_room_prop()` 让岩石与刷怪避开布景。
- **2D 手绘底图（`assets/shaders/handdrawn_backdrop.gdshader`）**：`_setup_backdrop()` 在相机前 40m 挂一块无光照大平面 `SceneBackdrop`，贴 `assets/backgrounds/{id}_{battle|boss}.jpg`（1920×1080，共 20 张母版）；启用底图时隐藏 3D 地砖与墙体网格（碰撞体保留）。起点 / 战斗 / 宝箱 / 商店房用 `{id}_battle.jpg`（宝箱房偏暖染色、商店房偏冷染色），BOSS 房用 `{id}_boss.jpg`。
  - **防糊/锐化**：底图 shader 用 `filter_linear` 直接采样（不走 mipmap），在源图 texel 尺度做 4 邻域 unsharp mask（`sharpen=0.55`）+ 轻对比（`contrast=1.06`）+ 轻饱和（`saturation=1.08`），让粗黑墨线更黑更利落、平涂色块更实；`tint` 仍用于房型氛围染色。之前 1.32 倍放大 + 双线性把底图拉糊，是「劣质游戏感」的主因，已改掉。
- **手绘道具立牌素材（`assets/props/`，25 张透明底 PNG）**：5 大层 × 5 种 `{kingdom|elf|dwarf|witch|demon}_{pillar|brazier|chest|stall|gate}.png`，全部是 2D 手绘粗黑墨线平涂风格、45° 斜俯视、透明背景，各层有专属配色与纹样（王国蓝灰暗金 / 精灵苔藓藤蔓 / 矮人铸铁熔炉 / 女巫蓝紫符文 / 魔王黑曜石红金）。
- **立牌着色器 `assets/shaders/handdrawn_prop.gdshader`**：`render_mode unshaded, cull_disabled, depth_draw_never`；顶点阶段用相机广告牌矩阵让立牌像 `Sprite3D` 一样始终正对镜头（避免被 -58° 俯视压扁），片元做轻微色阶化（`levels=10`）+ 屏幕坐标纸面颗粒（`grain=0.045`）+ `tint` 染色，贴合底图的手绘质感。近景大柱用偏冷深色 `tint` 压成剪影但保留石纹。
- **布景布局（`scripts/room_props.gd`，全部世界米）**：
  - 通用**柱廊 4 根**：远景 `(±7.8, -6.8)` 高 4.6；近景剪影 `(±10.8, 5.6)` 高 5.4（1:1 整图显示后原中景侧柱会和左右石门在屏幕上叠在一起，已去掉；近景柱也向内收，不挡门）。
  - **起点 / 战斗房**：柱廊 + 火盆 `(±5.0, -5.6)` 高 2.6。
  - **宝箱房**：柱廊 + 手绘宝箱 `Chest` `(0, -4.8)` 高 2.6（含石台宽约 2.7m）+ 金火盆 `(±4.4, -4.9)` 高 2.4 + 金色地面光晕；「余烬结晶」在宝箱前方 `(0, 0, -2.6)` 悬浮，走近拾取。
  - **商店房**：柱廊 + 手绘摊位 `Stall` `z=-4.4` 高 4.0（宽约 5.4m；有北门时 `x=5.0` 右移让开，否则 `x=0`）+ 火盆 `(sx±4.8, -4.8)` 高 2.3 + 暖光；三件商品横向拉开到 `x = -4.8 / 0 / +4.8`，名称价格不再互相叠字。
  - **BOSS 房**：柱廊 + 手绘巨门 `BossGate` `(0, -3.6)` 高 5.4（约主角 2.3 倍高）+ 大号火盆 `(±5.4, -4.0)` 高 3.2 + 法阵光晕。
  - 每个立牌带贴地阴影、地面加色光晕与轻微呼吸动画（`_process()`）；石柱/火盆/宝箱/摊位/巨门有 layer 1 碰撞体；`feature` / `prop_count(kind)` / `main_building()` / `obstacle_points()` 供主流程与自检用。
- **屏幕暗角**：`assets/shaders/vignette.gdshader` + `main._setup_vignette()`，CanvasLayer `layer=0`（3D 之上、HUD 之下）；1:1 整图显示后底图本身已有手绘暗角，所以只做轻度收边（`strength=0.34`）。
- **缺图回退**：找不到底图时 `_apply_room_backdrop()` 返回 false，隐藏背景板/立牌/暗角，退回原 64×64 地砖 + 纯色墙（之后有图会重新生成布景）。
- **素材约定**：底图在 `assets/backgrounds/{id}_{battle|treasure|shop|boss}.jpg`（换图同名覆盖 `{id}_battle.jpg` / `{id}_boss.jpg` 即可）；道具立牌在 `assets/props/{id}_{kind}.png`（同名覆盖并让 Godot 重新导入即可）。旧几何建筑用的 `toon_prop.gdshader` / `toon_outline.gdshader` 已删除。
- **自检与截图**：`tools/art_test.gd`（无头 472 项：20 张母版 + 25 张透明立牌素材、房型→底图映射、5 套配色、底图 1:1 + 锐化 shader、36×19 房间与相机、可见梯形钳制、镜头跟随视差、逐大层逐房型底图与立牌切换、宝箱/摊位/巨门尺寸、商店北门避让、缺图回退）；`tools/scene_gallery.gd`（开窗口，5 大层 × 4 房型逐个进房截图到系统临时目录 `ember_scenes/`，20/20 核对通过）。

### 存档、主菜单与局外营地（E 部分）

**存档**（`scripts/save_data.gd`，`user://save.json`，JSON 文本）

| 字段 | 含义 |
|---|---|
| `gold` | 营地金币：每局结束（死亡 / 通关 / 暂停里点「返回营地」）把本局剩余金币存入，在局外商店与 NPC 成长消费 |
| `cleared_layers` | 已击败的大层大 BOSS 数（0~5）；**局外已解锁层数 = min(1 + cleared_layers, 5)** |
| `weapons` | 已解锁武器（与 `weapons.gd` 的 `Weapons.unlocked` 同步，祖传宝剑始终有） |
| `npc_levels` | 每名 NPC 的成长等级 `{npc_id: lv}` |
| `best_floor / runs / wins / total_kills / total_gold` | 生涯统计（主菜单显示金币、已打通大层、通关次数、武器） |

- 写盘时机：每次金币 / 武器 / NPC 等级 / 大层进度变化都会立刻 `save_game()`（先写内存再整文件覆盖）。
- 测试脚本（`flow_test.gd` / `meta_test.gd` / `screenshot.gd`）都会把 `SaveData.path` 指到自己的临时文件，**不会读写真实存档**。

**主菜单**（`scenes/title.tscn`，`scripts/title.gd`，现在是启动场景）：标题「余烬」+ 生涯统计 + 「进入营地」「重置存档」（两次点击确认）「退出游戏」。

**暂停菜单**（`hud.gd` 的 `_pause_layer`）：局内按 `Esc` 暂停整棵场景树（HUD 的 `process_mode = ALWAYS` 保持响应），可「继续游戏（Esc）」或「返回营地」（结束本局并把剩余金币存入营地）。死亡 / 通关结算面板也新增了「返回营地」按钮，并显示「本局金币已存入营地（营地金币 N）」。

**局外营地**（`scenes/hub.tscn`，`scripts/hub.gd` + `scripts/hub_data.gd` + `scripts/hub_hud.gd`）：沿用局内的 2.5D 斜俯视舞台（同一套相机/灯光/墙体，地面色随层主题变化）。局外层数与局内大层一一对应，**局内有多少大层，局外就有多少层**：

| 局外层 | 名称 | NPC（成长线） | 武器祭坛 | 解锁条件 |
|---|---|---|---|---|
| 第 1 层 | 王国 | 铁匠 · 霍恩「淬火」：最大生命 +10 / 级（20/35/50/65/80 金）；商人 · 巴扎：**双刀 80 金** | —— | 初始 |
| 第 2 层 | 精灵之森 | 游侠 · 艾琳「箭术心得」：所有伤害 +4% / 级（30/45/60/75/90 金） | **精灵长弓** | 击败第 1 大层大 BOSS |
| 第 3 层 | 矮人国 | 工匠 · 杜林「精钢护甲」：受到伤害 -3% / 级（30/45/60/75/90 金） | **矮人重锤** | 击败第 2 大层大 BOSS |
| 第 4 层 | 女巫谷 | 女巫 · 莫甘娜「灵泉祝福」：蓝条上限 +5、蓝条回复 +0.4/秒 / 级（25/40/55/70/85 金） | **女巫法杖** | 击败第 3 大层大 BOSS |
| 第 5 层 | 魔王城 | 守火人 · 灰烬「余烬共鸣」：能量获取 +6% / 级（40/60/80/100/120 金） | —— | 击败第 4 大层大 BOSS |

- 每层都有两个固定设施：**远征之门**（交互 →「出发！（进入地牢）」，切到 `main.tscn` 开局五选一）、**传送石碑**（只列出已打通的层；当前层置灰，其余可直接传送，实现「已打通的层之间互相传送」）。
- NPC 每条成长线最多 5 级，价格逐级递增；金币不足会提示还差多少；升级 / 购买 / 领取都会立即写盘并刷新顶部金币、武器列表与对话框。武器祭坛领过的武器会标注「（已领取）」，同一把不会重复领取。
- 局外加成在 `main.gd :: start_run()` 里 `equip_weapon()` 之后由 `SaveData.apply_meta_bonuses(player)` 写入：铁匠改 `max_hp` 并回满；游侠乘 `damage`；工匠设 `damage_taken_mult`（`player.take_damage` 里乘上）；女巫改 `max_mp / mp_regen`；守火人乘 `energy_gain_mult`。
- 击败大层最后一小层（第 3/6/9/12/15 层）的大 BOSS 并选完海克斯时，`main._on_reward_chosen()` 调 `SaveData.record_big_boss_clear(layer)`（只增不减），下一局回营地就能看到新层已解锁。
- 已知取舍：NPC 形象目前复用现有怪物/主角精灵并染色放大（铁匠=蛮兽、商人=史莱姆、游侠=主角、工匠=蛮兽、女巫=法师、守火人=BOSS 原型），以后有名画再替换。

| 局外第 1 层「王国」 | 与 NPC 对话（铁匠 · 霍恩） |
|---|---|
| ![营地](docs/screenshots/hub.png) | ![NPC 对话](docs/screenshots/hub_dialog.png) |

| 传送石碑（五层全通） | 局外第 2 层「精灵之森」（游侠 + 长弓祭坛） |
|---|---|
| ![传送](docs/screenshots/hub_teleport.png) | ![第 2 层](docs/screenshots/hub_layer2.png) |

| 暂停菜单 |
|---|
| ![暂停](docs/screenshots/pause.png) |

### 金币经济（F 部分）

金币是把「局内」和「局外」串起来的一条线：**局内赚 → 局内商店花一部分 → 剩下的本局结束时存进营地 → 营地找 NPC 成长、买武器**。所有数值集中在 `scripts/economy.gd`，调平衡只改这一个文件。

| 环节 | 规则 | 数值（第 1~5 大层 / 对应层） |
|---|---|---|
| 击杀普通敌人 | `Economy.kill_coins()` | 2 / 3 / 4 / 5 / 6 |
| 击杀小 BOSS | 同上 | 8 |
| 击杀大 BOSS | 同上 | 15 |
| 首次清空战斗房 | `Economy.room_clear_bonus()`，BOSS 房不算 | 3 / 4 / 5 / 6 / 7 |
| 宝箱房余烬结晶 | `Economy.TREASURE_COINS` | 15 |
| 大层首通奖励 | `Economy.first_clear_bonus()`，**每个大层只发一次**（靠 `SaveData.record_big_boss_clear()` 的返回值判断） | 30 / 60 / 90 / 120 / 150 |
| 通关奖励 | `Economy.VICTORY_BONUS`，打穿第 15 层时发，**不乘倍率** | 150 |
| 局内商店花费 | `Economy.SHOP_OFFERS`：治疗药水 / 锋利剑刃 / 强健体魄 | 12（回 30 血）/ 18（攻 +3）/ 15（最大生命 +25） |
| 结算存入营地 | 死亡 / 通关 / 暂停里点「返回营地」：**剩余金币全额**存进 `SaveData.gold` | —— |
| 局外花费 | NPC 成长（见 E 部分表格）+ 商人双刀 80 金 | 20~120 / 80 |

- **唯一入口**：局内所有进账都走 `main.gd :: _add_coins(amount, source, use_mult)`：按来源记到 `coin_sources`（`kill / clear / treasure / first_clear / victory`）→ 乘 `player.coin_mult`（海克斯「财富猎手」+50%，除通关奖励外都乘）→ 刷新 HUD 金币。商店购买走 `_try_buy()`，扣钱同时累加 `coins_spent`。
- **金币明细**：死亡 / 通关结算面板多了一行「金币明细」，例如 `金币明细：击杀 34 · 清房 3 · 宝箱 15 · 首通 30 · 通关奖励 150 · 商店花费 45 ｜ 结余 187`，一眼看清这局的钱从哪来、花到哪去。
- **首通与解锁**：`SaveData.record_big_boss_clear(layer)` 现在返回「是否首次通关」——首次才发首通奖励并解锁下一层营地；重复刷已通关的大层只有大 BOSS 本身的 15 金币，不会重复发奖。
- 清空战斗房时屏幕中央会飘字「清房奖励 +N 金币」，房间提示同步写明。

![通关结算（含金币明细）](docs/screenshots/victory.png)

### 海克斯（D 部分）

每层通关（击败 BOSS）后弹出**海克斯三选一**面板，三张牌横排展示，按稀有度从低到高分三档，**蓝 → 紫 → 金 稀有度和强度递增**：

| 档位 | 名称 | 颜色 | 定位 | 第 1 层出现概率 | 第 15 层出现概率 |
|---|---|---|---|---|---|
| 蓝阶 | 稀有 | 蓝 | 小幅、直接的提升 | 62% | 26% |
| 紫阶 | 史诗 | 紫 | 中等提升，开始改变打法 | 32% | 50% |
| 金阶 | 传说 | 金 | 强力，能改变一局走向 | 6% | 24% |

**抽取与刷新规则**（`scripts/hexes.gd`）

- 每次抽 3 个**互不重复**的海克斯；每个档位按当前层数的权重独立抽取，越往后的层紫/金概率越高（每个大层：蓝 -9%、金 +4.5%，余下给紫）。
- **每一格可以刷新 1 次**（卡片下方「刷新（剩 1 次）」按钮）：点完变成灰色「已刷新」并禁用，另两格不受影响。
- 刷新**不会降档**：在「原档位 ~ 金阶」范围内重新按权重抽（有概率升档），且保证不与原海克斯、也不与同组另外两张重复。
- 选中的海克斯立刻作用到玩家身上，整局有效（新开局重置）。

**海克斯一览（蓝 7 / 紫 7 / 金 7，共 21 个）**

| 档位 | 名称 | 效果 | 档位 | 名称 | 效果 |
|---|---|---|---|---|---|
| 蓝 | 锐锋 | 攻击力 +15% | 紫 | 剑气专精 | 特攻伤害 +30%，特攻蓝耗 -20% |
| 蓝 | 迅捷 | 攻击速度 +12% | 紫 | 剑心 | 攻击力 +10%，攻击速度 +20% |
| 蓝 | 强体 | 最大生命 +20，并回复 20 点生命 | 紫 | 铁壁 | 防反伤害倍率 +0.5，防反持续时间 +0.6 秒 |
| 蓝 | 疾影 | 闪避冷却 -20% | 紫 | 聚能 | 攻击命中积攒的能量 +35% |
| 蓝 | 灵泉 | 蓝条上限 +15，蓝条回复 +1.5/秒 | 紫 | 生命源泉 | 最大生命 +35，并每秒回复 1 点生命 |
| 蓝 | 嗜血 | 吸血 +6% | 紫 | 财富猎手 | 金币获取 +50%，每次击杀回复 4 点生命 |
| 蓝 | 长刃 | 攻击范围 +15% | 紫 | 狂战之血 | 生命越低伤害越高（最多 +40%） |
| 金 | 余烬之怒 | 大招伤害 +80% | 金 | 血族君主 | 吸血 +25%，最大生命 +30 |
| 金 | 剑圣真意 | 所有伤害 +25% | 金 | 不动如山 | 防反伤害倍率 ×1.5，防反时间 +0.8 秒，格挡成功额外回复 15 能量 |
| 金 | 不死鸟之羽 | 受到致命伤害时以 50% 生命复活一次 | 金 | 魔力涌泉 | 特攻蓝耗 -40%，蓝条回复 +3/秒，并立刻回满蓝条 |
| 金 | 千锤百炼 | 攻击力 +30%，攻击速度 +25% | | | |

![三档海克斯样式（蓝 / 紫 / 金）](docs/screenshots/hex_tiers.png)

> 上图是蓝 / 紫 / 金三档卡片的样式展示（中间那张是点过「刷新」后的状态）。实现上，`hexes.gd` 只改 `player.gd` 里的属性：新增的扩展字段有 `attack_mult / special_mult / ult_mult / special_cost_mult / energy_gain_mult / counter_mult / counter_time_max / hp_regen / kill_heal / coin_mult / berserk / revive_charges`，原有字段（damage、attack_speed、max_hp、lifesteal 等）继续沿用。

### 战斗系统（B 部分）

- **三条属性条**（左上角 HUD）：生命（红）、蓝条 60 点（每秒回 4 点，普攻命中回少量）、能量 0~100（普攻 / 特攻命中积攒，格挡 +15）。
- **开局五选一武器**：五把武器在数据表里，开局只有「祖传宝剑」解锁，其余 4 把显示为灰色【未解锁】；解锁途径见「存档与局外营地（E 部分）」——双刀在局外第 1 层商店花 80 金币买，长弓 / 重锤 / 法杖分别在局外第 2 / 3 / 4 层武器祭坛领取，解锁后写进存档。
- **五把武器**（数值见 `scripts/weapons.gd`）：

| 武器 | 定位 | 普攻 | 特攻（蓝耗） | 大招 | 获得方式 |
|---|---|---|---|---|---|
| 祖传宝剑 | 近战·均衡 | 三段连击，第三段伤害 ×1.4 | 剑气斩（20）：穿透 3 个敌人的远程剑气 | 剑阵：身周大范围斩击 | 开局自带 |
| 双刀 | 近战·高攻速 | 攻速极快、单次伤害低 | 突进斩（18）：向前突进 3 米并斩击 | 旋风连斩：连续三次范围斩 | 局外第 1 层商店 80 金币购买 |
| 精灵长弓 | 远程·射击 | 远程箭矢 | 蓄力穿透箭（18）：穿透 6 个敌人 | 箭雨：瞄准位置大范围落下 | 局外第 2 层武器祭坛领取 |
| 矮人重锤 | 近战·高伤害 | 伤害高、出手慢、范围大 | 砸地冲击（25）：前方圆形震击 | 大地震击：超大范围重击 | 局外第 3 层武器祭坛领取 |
| 女巫法杖 | 远程·魔法 | 魔法弹 | 追踪弹（20）：三枚自动追踪的魔法弹 | 魔法爆发：身周大范围魔法伤害 | 局外第 4 层武器祭坛领取 |

- **防御与防反**：按住防御键进入防御姿态（移速 ×0.45），蓝光攻击被挡下后 1.4 秒内进入「防反」状态，下一次攻击伤害 ×1.8（普攻 / 特攻 / 大招都吃倍率；海克斯「铁壁」「不动如山」可继续提高倍率与时长）；红光攻击防御无效，只能闪避。
- **敌人「蓄力 → 红/蓝闪光 → 出招」状态机**：`CHASE → WINDUP → STRIKE → RECOVER`。蓄力时敌人身上会脉冲闪红/蓝光、脚下出现提示圈（跃击会标出落点圈）；蓝光可防御、红光只能闪避。每种敌人都有红、蓝各一招并交替出手：

| 敌人 | 蓝光招式（可防御） | 红光招式（只能闪避） |
|---|---|---|
| 史莱姆 | 冲撞 | 跃击 |
| 蝙蝠 | 音波弹 | 俯冲 |
| 法师 | 奥术弹 | 暗影连弹（3 发） |
| 蛮兽 | 横扫 | 跳砸 |
| Boss（小/大 BOSS 原型） | 星陨弹幕（5 发） | 暗影冲锋 |

- **敌人扩充**：同一套 5 种敌人精灵通过 `enemy.gd :: setup(kind, floor_num, opts)` 的主题染色（`tint`）、精英（`elite` 小 BOSS）、大 BOSS（`big_boss`）与 `display_name` 组成每个大层的敌人阵容；BOSS 头顶会挂名字标签。
- **打击反馈**：伤害飘字（`Label3D`，防反为金色大字并带「防反」字样）、镜头震动（命中 / 大招 / 格挡）、格挡火花（蓝色光环 + 飘字）、大招范围圆环 + 剑光、受击闪白、击退、闪避残影。

### 2.5D 与底层（A 部分）

- **2.5D 场景（路线 A）**：`Node3D` 主场景、四周 3D 墙体（碰撞用）、方向光 + 环境光、`Camera3D` 斜俯视（基准 y=21.2、z=13.24，俯角 58°，FOV 46，在放大到 36×19m 的房间里由 `_process()` 轻微跟随主角做视差）。**每个房间的 2D 手绘底图 + 手绘立牌式 3D 布景见「局内场景」一节**，原来的 `PlaneMesh` 地砖和墙体网格只在缺图回退时显示。
- **三选一海克斯**：已替换掉旧版的 8 种简单强化，见上文「海克斯（D 部分）」。
- **死亡结算**：显示到达层数、击杀数与金币，并把本局金币存入营地；可重开（回到武器选择、局内属性重置，局外成长保留）或「返回营地」。

## 目录结构

```text
余烬/
├── project.godot          # 项目配置：窗口 1280×720、输入映射、GL Compatibility 渲染后端
├── icon.svg               # 项目图标
├── 启动游戏.bat            # 双击直接运行
├── scenes/                # 场景（可在编辑器里直接打开查看）
│   ├── title.tscn         # 启动场景：主菜单(Control)，内容全由 title.gd 代码创建
│   ├── hub.tscn           # 局外营地(Node3D)：内容全由 hub.gd 代码创建
│   ├── main.tscn          # 局内主场景(Node3D)：WorldEnvironment/Sun/Camera/Floor/Walls/Obstacles/Actors/FX/HUD
│   ├── player.tscn        # 玩家：CharacterBody3D + Sprite(Sprite3D) + Collision + Shadow
│   ├── enemy.tscn         # 敌人模板（种类与数值由 setup() 决定）
│   ├── slash.tscn         # 玩家近战挥砍判定（Area3D，球形范围）
│   ├── player_projectile.tscn  # 玩家投射物（箭矢 / 魔法弹 / 剑气 / 追踪弹，Area3D）
│   ├── aoe_burst.tscn     # 圆形范围伤害（大招 / 砸地 / 箭雨，Area3D）
│   └── projectile.tscn    # 敌人弹幕（Area3D，红/蓝两色）
├── scripts/               # 脚本
│   ├── main.gd            # 主流程：状态机、房间切换/门、房间内容(怪/宝箱/商店/BOSS)、普攻/大招分发、飘字/屏震
│   ├── world_data.gd      # 世界配置表：5 大层主题(敌人池/小BOSS/大BOSS/色调/对应武器)、3 小层、5~8 房、总层数
│   ├── dungeon.gd         # 小层房间地图生成（随机游走 5~8 房，起点/BOSS/商店/宝箱，相邻关系）
│   ├── minimap.gd         # 右上角小地图（Control 自绘）
│   ├── weapons.gd         # 武器数据表（5 把武器的数值、特攻、大招、解锁状态）
│   ├── player.gd          # 玩家：移动/瞄准/普攻/特攻/大招/闪避/防御/防反/受伤
│   ├── enemy.gd           # 敌人：数值配置 + 主题染色/小BOSS/大BOSS + 追击 AI + 蓄力红蓝状态机 + 3D 模型加载/动作/转向/着色（缺模型回退 Sprite3D）
│   ├── slash.gd           # 近战挥砍命中结算（回调攒能量 / 吸血 / 命中反馈）
│   ├── player_projectile.gd   # 玩家投射物飞行、追踪、穿透、命中
│   ├── aoe_burst.gd       # 圆形范围延迟结算
│   ├── projectile.gd      # 敌人弹幕飞行与命中（带红/蓝颜色）
│   ├── fx.gd              # 通用特效/反馈：伤害飘字、贴地圆环、挥砍弧光、屏震、共用中文字体
│   ├── hud.gd             # 界面：血/蓝/能量三条、武器信息、层数标题、金币、房间提示、小地图、武器选择/海克斯三选一/结算/暂停面板
│   ├── hexes.gd           # 海克斯池（蓝/紫/金三档 21 个）+ 按层数权重抽取 + 刷新规则 + 生效逻辑
│   ├── save_data.gd       # 存档（static）：金币/通关大层/武器/NPC 等级/生涯统计的读写 + 局外加成写入玩家属性
│   ├── hub_data.gd        # 局外配置表：5 层初始位置、6 名 NPC 的位置/造型/成长线/价格、各层武器祭坛
│   ├── hub_hud.gd         # 局外界面：顶部层名/金币/已打通层数/武器、底部交互提示、底部对话框
│   ├── hub.gd             # 局外场景：搭建舞台、按层生成交互点、WASD 移动与 E 就近交互、传送/祭坛/NPC/商店对话逻辑
│   ├── title.gd           # 主菜单：标题、生涯统计、进入营地 / 重置存档（二次确认）/ 退出
│   ├── economy.gd         # 金币经济配置表（F 部分）：击杀/清房/宝箱/首通/通关奖励数值、局内商店商品表、明细显示顺序
│   ├── room_props.gd      # 局内手绘立牌式 3D 布景：5 大层配色 + 柱廊/火盆/宝箱/摊位/BOSS 巨门（25 张透明手绘素材 + 广告牌 shader），按主角 2.35m 校准，含阴影/光晕/碰撞/避让点
├── assets/sprites/        # 精灵贴图（透明 PNG）：主角、场景物件、怪物回退贴图
├── assets/backgrounds/    # 局内手绘场景母版（1920×1080 JPG，20 张）：{kingdom|elf|dwarf|witch|demon}_{battle|treasure|shop|boss}.jpg（游戏内用 battle/boss 两张，其余作设定图保留）
├── assets/props/          # 手绘道具立牌（透明底 PNG，25 张 = 5 大层 × 5 种）：{kingdom|elf|dwarf|witch|demon}_{pillar|brazier|chest|stall|gate}.png
├── assets/models/enemies/ # 怪物 3D 模型（暂定占位）：slime/bat/mage/brute/boss.glb + model_fit.json（尺寸标定）+ README.txt（来源与替换说明）
├── assets/shaders/        # enemy_model.gdshader（怪物手绘化着色：墨边+两阶明暗）+ handdrawn_backdrop.gdshader（底图 1:1+锐化）+ handdrawn_prop.gdshader（手绘立牌广告牌+色阶/纸纹）+ vignette.gdshader（屏幕暗角）
├── tools/                 # 开发自检脚本与美术工具
│   ├── flow_test.gd       # 无头流程自检（局内流程 + 海克斯，137 项断言）
│   ├── meta_test.gd       # 无头 E 部分自检（存档 / 主菜单 / 局外五层 / NPC / 商店 / 暂停，102 项断言）
│   ├── economy_test.gd    # 无头 F 部分自检（金币来源与消费、首通只发一次、倍率、明细、入账、局外消费守恒，73 项断言）
│   ├── art_test.gd        # 无头美术自检（20 张母版 + 25 张透明立牌素材 / 房型映射 / 5 套配色 / 底图 1:1+锐化 shader / 36×19 大房间与相机 / 可见梯形钳制 / 镜头视差 / 左右门完整在屏幕内 / 逐大层逐房型底图与立牌 / 尺寸比例 / 北门避让 / 缺图回退，472 项断言）
│   ├── screenshot.gd      # 自动跑一段并截图到系统临时目录（17 张）
│   ├── scene_gallery.gd   # 5 大层 × 4 房型逐个进房截图到系统临时目录 ember_scenes/（需开窗口，附 20/20 核对）
│   ├── model_fit.gd       # 怪物模型尺寸标定：正交渲染 glb 扫描像素包围盒 → 写 model_fit.json（需开窗口）
│   └── model_showcase.gd  # 五种怪物并排展示截图 → docs/screenshots/model_showcase.png（需开窗口）
└── docs/screenshots/      # 本项目自带截图（含 scene_overview.jpg：5 大层 × 4 房型局内实机总览）
```

## 坐标与单位约定

- 世界单位是「米」，原 2D 的 **40 像素 = 1 米**（例如移速 230 像素/秒 → 5.75 米/秒）。
- 地面是 y = 0 的平面，可活动区域 `ARENA = Rect2(-18, -9.5, 36, 19)`（x 对应世界 X，y 对应世界 Z）；每个房间都是同样大小的竞技场，玩家实际可走范围还会按相机可见梯形在近景两侧收窄（`_clamp_xz()`）。
- 四面门位置 `DOOR_POS`（N=-Z 墙、S=+Z 墙、W=-X 墙、E=+X 墙），从某方向的门进入新房间后的站位 `DOOR_ENTER_POS`。
- 3D 里绕 Y 轴朝向换算：`yaw = atan2(-dir.z, dir.x)`，对应局部 +X 为前方。
- 碰撞层：1 = 墙/岩石（值 1），2 = 玩家（值 2），3 = 敌人（值 4），4 = 挥砍（值 8），5 = 弹幕（值 16）。

## 核心脚本速览

| 文件 | 负责什么 | 常改的地方 |
|---|---|---|
| `scripts/main.gd` | 状态机 `WEAPON_SELECT / PLAYING / REWARD / GAME_OVER`；房间进入 `_enter_room()` 与门 `_build_doors()/_update_doors()`；房间内容 `_spawn_room_enemies()/_spawn_boss()/_spawn_treasure()/_spawn_shop_items()`；海克斯三选一 `_open_reward()/_on_reward_refresh()/_on_reward_chosen()`；普攻/特攻/大招分发；结算 | `DOOR_POS/DOOR_ENTER_POS`、`SHOP_OFFERS` 商品表、`_on_ultimate_requested()`、`_physics_process()` 的门与交互判定 |
| `scripts/world_data.gd` | 5 个大层主题：色调 `tint`、敌人池 `pool`、小 BOSS `miniboss`、大 BOSS `boss`、对应武器 `weapon`；`SUBFLOORS_PER_LAYER=3`、`ROOMS_MIN/MAX=5/8` | 改层名/顺序/敌人池/加新大层都改 `THEMES` |
| `scripts/dungeon.gd` | 每个小层的房间地图：随机游走生成、最远房做 BOSS 房、随机商店/宝箱房、`neighbors()/room_at()` | `MAX_COL/MAX_ROW` 地图范围、`generate()` 的类型分配 |
| `scripts/minimap.gd` | 小地图自绘：已去过 / 相邻未探索 / 当前房间 / BOSS·商店·宝箱·起点标记 | `CELL/GAP` 格子大小、`_draw()` 里的颜色 |
| `scripts/room_props.gd` | 局内手绘立牌式 3D 布景：`apply(theme_id, room_type, has_north)` 每次进房重建；柱廊 4 柱 + 房型主建筑（Chest/Stall/BossGate）+ 火盆，带贴地阴影/地面光晕/碰撞体/避让点 | `PALETTES` 各层配色、`_add_colonnade` 柱位与高度、`_build_battle/_build_treasure/_build_shop/_build_boss` 的摆位/尺寸、`handdrawn_prop.gdshader` 的 `levels/grain` |
| `scripts/enemy.gd` | `setup(kind, floor_num, opts)`；`opts`: `tint` 主题染色、`elite` 小BOSS、`big_boss` 大BOSS、`name` 显示名；`_attack_table()` 红/蓝两招；状态机主循环；**模型外观**：`_setup_model()` 加载 glb、`_normalize_model()` 按 `model_fit.json` 归一化并换 shader 材质、`_build_anim_map()/_update_anim()` 动作状态机、`_update_facing()` 转向、`_update_visual()` 染色/闪白/红蓝脉冲 | `_attack_table()`、`setup()` 里的精英/大BOSS 倍率；换怪物模型见 `assets/models/enemies/README.txt` |
| `scripts/weapons.gd` | 5 把武器的伤害/攻速/移速/特攻/大招数值与解锁列表 | `DATA` 里改数值；`unlocked` 是已解锁武器 |
| `scripts/player.gd` | 输入移动、鼠标射线瞄准、按武器分派普攻/特攻/大招、闪避无敌、防御与防反、受伤与能量/蓝条；海克斯扩展属性（`attack_mult / special_mult / ult_mult / special_cost_mult / energy_gain_mult / counter_mult / hp_regen / kill_heal / coin_mult / berserk / revive_charges`）与复活 `_revive()` | `_do_normal()`、`_try_special()`、`_do_ultimate()`、`_on_guard_success()`、`_dmg_scale()` |
| `scripts/fx.gd` | 静态工具：`popup()` 飘字、`ring_burst()` 地面圆环、`slash_fx()` 斩光、`shake()` 屏震、`label_font()` 中文字体 | 字号、显示时长 |
| `scripts/hud.gd` | 全部 UI 用代码创建；`update_hp / update_mp / update_energy / set_weapon / set_stage / set_coins / set_prompt / set_map / show_weapon_select / show_reward / refresh_reward_card / show_game_over / show_victory`；信号 `weapon_chosen / reward_chosen / reward_refresh_requested / restart_requested` | `_build_status_bar()` 里的坐标与字号、`_make_hex_card_style()` 档位配色 |
| `scripts/hexes.gd` | 海克斯池 `POOL`（蓝/紫/金各 7 个）；`weights_for(floor)` 按层数给三档权重；`roll(floor, 3)` 三选一；`refresh(floor, current, exclude)` 刷新（不降档、不重复）；`apply(player, id)` 生效 | 往 `POOL` 加一条海克斯 + 在 `apply()` 加一个 `match` 分支；调权重改 `weights_for()` |
| `scripts/save_data.gd` | 静态类。`path`（默认 `user://save.json`，测试改它隔离）、`ensure_loaded / load_game / save_game / delete_save`、`add_gold / spend_gold / unlock_weapon / npc_level / set_npc_level / hub_unlocked / record_big_boss_clear / finish_run / apply_meta_bonuses` | 加存档字段就往 `save_game()` 与 `load_game()` 各加一行 |
| `scripts/hub_data.gd` | `MAX_LAYER=5`；`PORTAL_POS / STONE_POS / PEDESTAL_POS / AVATAR_START`；`NPCS` 表（id/layer/name/kind/sprite/tint/pos/greet/title/desc/max_level/costs 或 weapon/price）；`npcs_in_layer / pedestal_weapon / weapon_name / next_cost` | 改 NPC 价格/效果描述改 `NPCS`；加 NPC 就往 `NPCS` 追加一条并放进对应 `layer` |
| `scripts/hub.gd` | 舞台 `_setup_stage()`、`_build_layer()` 按层重建交互点（portal/stone/npc/pedestal）、`_process()` WASD 移动 + `_update_focus()` 找最近交互点、`_try_interact()` → `_refresh_dialog()/_refresh_npc_dialog()` 生成对话、`_on_dialog_option(key)` 处理 `close/go/upgrade/buy/claim/tp:N` | `AVATAR_SPEED / INTERACT_DIST`、NPC 对话文案、`_on_dialog_option()` 里的购买/升级分支 |
| `scripts/hub_hud.gd` | 局外 UI：`set_header / set_prompt / show_dialog(title, text, options) / hide_dialog / is_dialog_open`；信号 `option_chosen(key)` | 顶部/底部坐标、对话框样式 `_build_dialog()` |
| `scripts/title.gd` | 主菜单：统计 `_refresh_stats()`、`_on_start()` → `hub.tscn`、`_on_reset()`（二次确认）→ `SaveData.delete_save()`、回车进入 | 标题文案、按钮 |
| `scripts/main.gd`（E 新增部分） | `_ready()` 里 `SaveData.ensure_loaded()` 并连接 `back_to_hub_requested / pause_resume_requested / pause_hub_requested`；`start_run()` 里 `SaveData.apply_meta_bonuses(player)`；`_on_reward_chosen()` 里大 BOSS 层 `record_big_boss_clear()`、通关 / 死亡时 `_bank_run_coins()` 存金币；`_toggle_pause() / _resume_from_pause() / _pause_back_to_hub() / _back_to_hub()`；`_unhandled_input` 里 `pause` 键 | 结算金币写入、暂停行为 |
| `scripts/main.gd`（F 新增部分） | `_add_coins(amount, source, use_mult)` 本局加金币唯一入口（记账 → 乘 `coin_mult` → 刷 HUD）；`_reset_coin_tracking()`；`_coin_breakdown_text()` 生成结算「金币明细」；`coin_sources` 五个来源 / `coins_spent`；`_on_room_cleared()` 发清房奖励；`_on_reward_chosen()` 发大层首通奖励与通关奖励 | 新增金币来源就在 `coin_sources` 加一个键 + `economy.gd :: SOURCE_LABELS` 加一行，再调 `_add_coins()` |
| `scripts/economy.gd` | 静态配置表：`kill_coins / room_clear_bonus / first_clear_bonus / shop_offer`、`SHOP_OFFERS`、`VICTORY_BONUS`、`TREASURE_COINS` | 调整整条金币经济线的数值都改这里 |

### 流程（想读懂代码按这个顺序）

0. 启动 → `title.tscn`（`title.gd`）：`SaveData.ensure_loaded()` → 显示生涯统计 → 「进入营地」`change_scene_to_file("res://scenes/hub.tscn")`。
0.5. 营地 → `hub.gd :: _ready()`：`SaveData.ensure_loaded()` → 搭舞台 → `_set_layer(1)` → `_build_layer()` 生成 远征之门 / 传送石碑 / 本层 NPC / 武器祭坛（`_interactables` 数组）→ 每帧 `_process()` 移动角色并 `_update_focus()` 显示「按 E · …」→ 按 `E` → `_try_interact()` → `_refresh_dialog()` 弹对话 → 点选项 → `_on_dialog_option(key)`（`go` → `main.tscn`；`upgrade/buy/claim` 调 `SaveData`；`tp:N` → `_set_layer(N)`）。`Esc` 先关对话，否则回 `title.tscn`。
1. 局内：`main.gd :: _ready()` → `SaveData.ensure_loaded()` → `_setup_stage()`（相机/灯光）→ `_build_walls()` → 创建 `Room` 节点 → `_show_weapon_select()`（HUD 弹出五把武器，未解锁的置灰）。
2. 点击或按 `1~5` → `_on_weapon_chosen(id)` → `start_run(id)`：创建玩家 → `equip_weapon(id)` → `SaveData.apply_meta_bonuses(player)` → `_build_floor()`。
3. `_build_floor()`：`WorldData.theme_of(floor_num)` 取主题 → `Dungeon.generate(5~8)` 生成房间地图 → `_enter_room(start_cell, "")`。
4. `_enter_room(cell, from_dir)`：清场 → 摆玩家位置 → `_build_doors()`（按 `dungeon.neighbors()` 摆门）→ 按 `room["type"]` 放内容（战斗/宝箱/商店/BOSS）→ `_update_doors()` → `hud.set_map()`。
5. 每物理帧 `_physics_process()`：若当前房间已清空，检查玩家是否走到某扇门附近（`DOOR_TRIGGER_DIST`）→ `_enter_room(next_cell, dir)`；同时检查宝箱结晶（拾取）与商店商品（购买）。
6. 战斗命中走 B 部分的信号链（`player` → `main` → `slash/player_projectile/aoe_burst` → `enemy.take_damage` → `on_enemy_hit` 飘字/屏震）。
7. 敌人死亡 `_on_enemy_died()`：掉金币（`Economy.kill_coins` → `_add_coins(drop, "kill")`，×`player.coin_mult`）→ `_enemies_alive == 0` → `_on_room_cleared()`：标记 `cleared`、`_update_doors()` 开门、刷新小地图；普通战斗房再发一次清房奖励 `_add_coins(Economy.room_clear_bonus(), "clear")`；若是 BOSS 房 → `_open_reward()`：`Hexes.roll(floor, 3)` 抽 3 张 → `hud.show_reward()` → 点某张卡的「刷新」走 `_on_reward_refresh(i)`（每格限 1 次，`Hexes.refresh` 重抽并 `hud.refresh_reward_card`）→ 选择走 `_on_reward_chosen(i)` → `Hexes.apply(player, id)` → 若是大 BOSS 层且首次通关：`SaveData.record_big_boss_clear(layer)` 返回 true → `_add_coins(Economy.first_clear_bonus(layer), "first_clear")` →（若 floor_num ≥ 15）`_add_coins(Economy.VICTORY_BONUS, "victory", false)` → `_bank_run_coins(true)` 存金币并 `show_victory(..., SaveData.gold, _coin_breakdown_text())` 通关结算；否则 `floor_num += 1` → `_build_floor()`。
8. 玩家死亡 → `GAME_OVER` → `_bank_run_coins(false)` 把本局金币存入营地 → 结算面板（「重新开始（R）」或「返回营地」）。
9. 局内按 `Esc` → `_toggle_pause()`（`get_tree().paused = true` + `hud.show_pause()`）→「继续游戏」`_resume_from_pause()` / 「返回营地」`_pause_back_to_hub()`（取消暂停 → `_bank_run_coins(false)` → `hub.tscn`）；在武器选择界面按 `Esc` 直接回营地（不结算）。

## 替换人物形象 / 美术

所有贴图都在 `assets/sprites/`，**同名替换即可生效**。精灵都是「已裁掉透明边」的透明 PNG，引擎按图片高度算 `pixel_size`，脚底自动贴地（局内场景底图在 `assets/backgrounds/`、手绘立牌布景在 `assets/props/` + `scripts/room_props.gd`，见下方说明）：

| 文件 | 当前尺寸 | 世界高度(米) | 说明 |
|---|---|---|---|
| `player.png` | 345×512 | 2.35 | 主角（金色短碎发、破旧围巾围到嘴边、黑风衣、蓝护符、祖传剑；粗黑墨线 + 平涂赛璐璐手绘风，暖橙左侧光/冷蓝右侧轮廓光，适配局内手绘场景，3/4 全身） |
| `enemy_slime.png` | 263×256 | 1.45 | 史莱姆 |
| `enemy_bat.png` | 436×256 | 1.25 | 蝙蝠 |
| `enemy_mage.png` | 263×384 | 2.05 | 法师 |
| `enemy_brute.png` | 385×384 | 2.55 | 蛮兽 |
| `enemy_boss.png` | 516×512 | 3.5 | Boss（小/大 BOSS 原型，按主题染色） |
| `rock.png` | 288×256 | 1.55 | 岩石障碍 |
| `floor_tile.png` | 64×64 | — | 地板砖（只在缺场景素材、退回旧版 3D 地板时显示） |
| `projectile.png` | 24×24 | 0.53 | 弹幕 / 玩家魔法弹 |
| `slash.png` | 128×128 | 约 3.4 | 挥砍弧光（月牙朝右），也用于剑气、斩光 |
| `ring.png` | 256×256 | — | 地面光环：敌人蓄力提示圈、大招范围圈、格挡火花、门光环、宝箱结晶、商店底座 |
| `shadow.png` | 128×128 | — | 角色/岩石脚下的圆形阴影 |
| `door.png` | 407×512 | 2.25 | 石门：每个房间四面门（开门金/关门暗红） |
| `wall.png` | 652×384 | 占位 | 地牢石墙段（备用素材） |

注意：
- 精灵高度在 `player.gd :: SPRITE_HEIGHT`、`enemy.gd :: setup()` 的 `sprite_height`、`main.gd :: ROCK_SPRITE_H / DOOR_SPRITE_H` 里调整；碰撞半径 `radius` 是单独的数值，可微调手感。
- 替换贴图时建议把背景抠成透明并裁掉多余的透明边（否则角色会显得变小、浮空）。
- **局内场景美术**：2D 底图在 `assets/backgrounds/`（同名覆盖 `{id}_battle.jpg` / `{id}_boss.jpg` 即可换图，让 Godot 导入一次；底图清晰度/锐化改 `assets/shaders/handdrawn_backdrop.gdshader` 的 `sharpen / contrast / saturation`，布局改 `main.gd :: BACKDROP_LAYOUT`，当前 `scale 1.0 / top 0` 为 1:1 整图显示）；手绘道具立牌在 `assets/props/`（同名覆盖 `{id}_{pillar|brazier|chest|stall|gate}.png`）；布景尺寸/位置/配色改 `scripts/room_props.gd`（`PALETTES`、`_add_colonnade / _build_battle / _build_treasure / _build_shop / _build_boss`），立牌色阶/纸纹改 `assets/shaders/handdrawn_prop.gdshader` 的 `levels / grain`，暗角强度改 `assets/shaders/vignette.gdshader`；房间大小/相机/门位改 `main.gd` 的 `ARENA / _cam_base / DOOR_POS / DOOR_ENTER_POS`；怪物墨边/明暗改 `assets/shaders/enemy_model.gdshader` 的 `ink / shade_floor`。

## 开发自检（改完代码可以跑一下）

在项目目录执行（PowerShell）：

```powershell
$exe = 'D:\tools\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe'

# 1. 无头流程自检：海克斯池(三档 21 个 / 权重 / 三选一 / 刷新不降档 400 次抽样) → 世界配置表 →
#    房间地图生成(150 次采样) → 开局起点房 → 小地图 → 过门切房 → 战斗房封锁/清怪/开门 →
#    宝箱房 → 商店房 → 小BOSS → 海克斯三选一/刷新/生效 → 下一小层 → 大BOSS → 下一大层 →
#    主题敌人池 → 死亡结算 → 第 15 层最终大BOSS → 通关结算 → 海克斯效果逐项生效 + 不死鸟之羽复活
& $exe --headless --path . -s res://tools/flow_test.gd

# 2. 无头 E 部分自检：存档内核 / 主菜单与重置存档 / 局外 5 层 / 铁匠成长（金币不足→升级）/ 商人买双刀 /
#    传送石碑（未解锁不可去、已打通互相传送）/ 各层 NPC 与武器祭坛领取长弓·重锤·法杖 / 远征之门进局内 /
#    局外加成生效 / 大 BOSS 解锁下一层 / 死亡存金币（不重复结算）/ 暂停与返回营地 / 局外加成逐项 / 存档往返 / 主菜单统计
& $exe --headless --path . -s res://tools/meta_test.gd

# 3. 无头 F 部分自检：金币配置表 / 局内来源（击杀·小BOSS·大BOSS·清房只发一次·宝箱·首通只发一次·倍率·通关）/
#    局内商店三件商品扣钱与生效 / 金币明细与死亡·通关入账 / 局外消费（金币不足→凑够→扣款）与总账守恒 / 存档往返
& $exe --headless --path . -s res://tools/economy_test.gd

# 3.5 无头美术自检（2D 底图 + 手绘立牌式布景 + 36×19 大房间）：20 张母版 + 25 张透明立牌素材存在 →
#    房型→底图映射 → 5 套配色 → 底图 1:1 显示 + 锐化 shader → 放大房间/相机/可见梯形钳制/镜头跟随视差/暗角 →
#    逐大层逐房型切换底图与手绘立牌（pillars/chest/stall/gate），宝箱/摊位/BOSS 巨门尺寸按主角校准、商店北门避让、左右门完整在屏幕内 → 缺图回退
& $exe --headless --path . -s res://tools/art_test.gd

# 4. 自动开窗口跑一段，把 17 张截图存到系统临时目录（ember_*.png，末尾 6 张为 E 部分：pause/title/hub/hub_dialog/hub_teleport/hub_layer2）
& $exe --path . -s res://tools/screenshot.gd

# 5. 美术工具（都需要开窗口）：
#    5 大层 × 4 房型逐个进房截图（存系统临时目录 ember_scenes/layer{1..5}_{battle|treasure|shop|boss}.png，并逐间核对场景键）
& $exe --path . -s res://tools/scene_gallery.gd
#    换完怪物 glb 后重新标定尺寸 → 写 assets/models/enemies/model_fit.json
& $exe --path . -s res://tools/model_fit.gd
#    五种怪物并排展示截图 → docs/screenshots/model_showcase.png
& $exe --path . -s res://tools/model_showcase.gd
```

目前四套无头自检全部通过：`flow_test.gd` 137 项、`meta_test.gd` 102 项、`economy_test.gd` 73 项、`art_test.gd` 472 项，共 **784 项断言，0 失败**；另有开窗口的 `scene_gallery.gd` 20/20 实机场景核对通过（其截图拼成 `docs/screenshots/scene_overview.jpg`）。

## 后续路线建议

1. **30 项改造清单**：全部完成 —— A 2.5D 底层、B 战斗系统、C 关卡结构、D 海克斯（蓝/紫/金三档池 + 三选一刷新面板）、E 存档与局外（存档、主菜单/暂停菜单、局外 5 层场景与 NPC 传送、NPC 互动成长、局外商店与武器获取）、F 金币经济串联与回归自检（`economy.gd` 统一数值 + 清房/首通/通关奖励 + 金币明细 + 三套自检 312 项）。
2. **手机端（Android）适配**：加虚拟摇杆映射到 `move_*` 动作；攻击改为自动瞄准最近敌人或按钮；在编辑器「项目 → 导出」添加 Android 预设（需要 Android SDK + 调试密钥）。
3. **内容扩充**：新大层往 `world_data.gd :: THEMES` 追加；新海克斯往 `hexes.gd :: POOL` 追加并在 `apply()` 写效果；新武器加进 `weapons.gd` 的 `ORDER / DATA` + `player.gd` 的 `match` 分支 + `main.gd` 大招分支；新敌人加 `enemy.gd` 的 `Kind` 枚举 + `setup()` 分支 + `_attack_table()`。
4. **局外成长 / 存档**：已由 E 部分实现（`save_data.gd` + `hub.gd`），可继续扩展：加新 NPC 往 `hub_data.gd :: NPCS` 加一条并在 `hub.gd :: _refresh_npc_dialog / _on_dialog_option` 支持新的 kind；新局外层要让 `hub_data.gd :: layer_theme / pedestal_weapon` 与 `world_data.gd :: THEMES` 一起加。
5. **正式美术 / 音效**：怪物目前是暂定的 3D 占位模型（Quaternius CC0），后续替换成正式模型：同名覆盖 `assets/models/enemies/*.glb`（大 BOSS 计划用 AI 生成专属模型）→ 跑 `tools/model_fit.gd` 标定尺寸 → 跑 `tools/model_showcase.gd` 看效果；主角仍用 `assets/sprites/player.png`（`Sprite3D`）；**局内场景已是「36×19 大房间 + 2D 手绘底图 + 手绘立牌式 3D 布景」**（底图在 `assets/backgrounds/`，25 张立牌素材在 `assets/props/`，布景在 `scripts/room_props.gd`；纯 3D 几何建筑积木版、把原画拆成 3D 贴片版两版方案都已弃用）；局外营地场景还没换手绘场景（仍是 `hub.gd` 代码搭的 3D 舞台）；音效可放 `assets/audio/` 用 `AudioStreamPlayer` 播放。
6. **微信小游戏**：Godot 不能直接导出微信小游戏，需要届时用 Cocos Creator 重做前端或只做 H5 版本。