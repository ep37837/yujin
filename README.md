# 余烬

一个用 **Godot 4.8** 做的 **2.5D 动作肉鸽原型**：3D 场景 + 倾斜向下的斜俯视相机（类似《哈迪斯》的视角），角色与怪物用朝向相机的 `Sprite3D` 精灵，移动与战斗判定都在 XZ 水平面上进行。
玩法循环：开局五选一武器 → 清空一个房间 → 三选一强化 → 进入更难的下一层，每 5 层是 Boss 层，死亡后本局结束、回到武器选择重新开始。

![战斗画面](docs/screenshots/battle.png)

## 怎么运行

- **直接玩**：双击项目根目录的 `启动游戏.bat`（会调用 `D:\tools\Godot_v4.8-stable\Godot_v4.8-stable_win64.exe`）。
- **用编辑器打开**：运行 Godot 编辑器 → 导入 → 选择本目录的 `project.godot` → 按 `F5` 运行。
- Godot 便携版位置：`D:\tools\Godot_v4.8-stable\`（官网 4.8 稳定版，无需安装）。

## 操作方式

| 操作 | 按键 | 说明 |
|---|---|---|
| 移动 | `W A S D` 或 方向键 | |
| 普攻 | 鼠标左键 或 `J`（按住连击） | 朝鼠标所指的地面方向攻击；命中积攒**能量** |
| 特攻 | 鼠标右键 或 `K` | 消耗**蓝条**，每把武器不同 |
| 防御 | 按住 `L` | 移速降低，**只能挡蓝光攻击**，挡下后进入「防反」 |
| 大招 | `U`（能量满 100 时可用） | 清空能量，释放武器专属大招 |
| 闪避 | `空格` | 带无敌帧，可躲红光 / 蓝光，但没有收益 |
| 选择武器 / 强化 | 鼠标点击卡片，或按 `1 ~ 5` / `1 ~ 3` | |
| 死亡后重新开始 | 点击按钮，或按 `R` | 回到开局五选一武器 |

已预留输入映射（后续系统接入）：交互 `E`、暂停 `Esc`。

## 已实现的肉鸽要素

### 战斗系统（B 部分）

- **三条属性条**（左上角 HUD）：生命（红）、蓝条 60 点（每秒回 4 点，普攻命中回少量）、能量 0~100（普攻 / 特攻命中积攒，格挡 +15）。
- **开局五选一武器**：五把武器在数据表里，当前只解锁「祖传宝剑」，其余 4 把显示为灰色【未解锁】（后续由局外商店 / 对应层数解锁）。
- **五把武器**（数值见 `scripts/weapons.gd`）：

| 武器 | 定位 | 普攻 | 特攻（蓝耗） | 大招 | 获得方式（计划） |
|---|---|---|---|---|---|
| 祖传宝剑 | 近战·均衡 | 三段连击，第三段伤害 ×1.4 | 剑气斩（20）：穿透 3 个敌人的远程剑气 | 剑阵：身周大范围斩击 | 开局自带 |
| 双刀 | 近战·高攻速 | 攻速极快、单次伤害低 | 突进斩（18）：向前突进 3 米并斩击 | 旋风连斩：连续三次范围斩 | 局外商店金币购买 |
| 精灵长弓 | 远程·射击 | 远程箭矢 | 蓄力穿透箭（18）：穿透 6 个敌人 | 箭雨：瞄准位置大范围落下 | 精灵之森 |
| 矮人重锤 | 近战·高伤害 | 伤害高、出手慢、范围大 | 砸地冲击（25）：前方圆形震击 | 大地震击：超大范围重击 | 矮人国 |
| 女巫法杖 | 远程·魔法 | 魔法弹 | 追踪弹（20）：三枚自动追踪的魔法弹 | 魔法爆发：身周大范围魔法伤害 | 女巫谷 |

- **防御与防反**：按住防御键进入防御姿态（移速 ×0.45），蓝光攻击被挡下后 1.4 秒内进入「防反」状态，下一次攻击伤害 ×1.8（普攻 / 特攻 / 大招都吃倍率）；红光攻击防御无效，只能闪避。
- **敌人「蓄力 → 红/蓝闪光 → 出招」状态机**：`CHASE → WINDUP → STRIKE → RECOVER`。蓄力时敌人身上会脉冲闪红/蓝光、脚下出现提示圈（跃击会标出落点圈）；蓝光可防御、红光只能闪避。每种敌人都有红、蓝各一招并交替出手：

| 敌人 | 蓝光招式（可防御） | 红光招式（只能闪避） |
|---|---|---|
| 史莱姆 | 冲撞 | 跃击 |
| 蝙蝠 | 音波弹 | 俯冲 |
| 法师 | 奥术弹 | 暗影连弹（3 发） |
| 蛮兽 | 横扫 | 跳砸 |
| Boss | 星陨弹幕（5 发） | 暗影冲锋 |

- **打击反馈**：伤害飘字（`Label3D`，防反为金色大字并带「防反」字样）、镜头震动（命中 / 大招 / 格挡）、格挡火花（蓝色光环 + 飘字）、大招范围圆环 + 剑光、受击闪白、击退、闪避残影。

### 2.5D 与流程（A 部分）

- **2.5D 场景（路线 A）**：`Node3D` 主场景、`PlaneMesh` 地板（地砖贴图平铺）、四周 3D 墙体、方向光 + 环境光、`Camera3D` 斜俯视（y=16.5、z=10.3，俯角 58°，FOV 46）。
- **随机房间**：每层随机摆放岩石障碍（2~9 个），随机刷怪位置，楼层底色微调。
- **随机敌人组合**：按层数解锁并加权抽取敌人；每 5 层刷 Boss 层（Boss + 若干史莱姆）。
- **层数成长**：敌方血量 ×(1+0.22/层)、伤害 ×(1+0.10/层)，敌人数量随层数增加。
- **三选一强化**（8 种，见 `scripts/upgrades.gd`）：攻击力、攻速、最大生命、移速、攻击范围、吸血、闪避冷却、回血。
- **死亡结算 + 重开**：显示到达层数与击杀数，重开后回到武器选择、属性全部重置（单局制，局外成长在后续改造里做）。

| 开局五选一武器 | 大招「剑阵」 |
|---|---|
| ![武器选择](docs/screenshots/weapon_select.png) | ![大招](docs/screenshots/ult.png) |

| 三选一强化 | Boss 层 |
|---|---|
| ![强化](docs/screenshots/reward.png) | ![Boss](docs/screenshots/boss.png) |

## 目录结构

```text
余烬/
├── project.godot          # 项目配置：窗口 1280×720、输入映射、GL Compatibility 渲染后端
├── icon.svg               # 项目图标
├── 启动游戏.bat            # 双击直接运行
├── scenes/                # 场景（可在编辑器里直接打开查看）
│   ├── main.tscn          # 主场景(Node3D)：WorldEnvironment/Sun/Camera/Floor/Walls/Obstacles/Actors/FX/HUD
│   ├── player.tscn        # 玩家：CharacterBody3D + Sprite(Sprite3D) + Collision + Shadow
│   ├── enemy.tscn         # 敌人模板（种类与数值由 setup() 决定）
│   ├── slash.tscn         # 玩家近战挥砍判定（Area3D，球形范围）
│   ├── player_projectile.tscn  # 玩家投射物（箭矢 / 魔法弹 / 剑气 / 追踪弹，Area3D）
│   ├── aoe_burst.tscn     # 圆形范围伤害（大招 / 砸地 / 箭雨，Area3D）
│   └── projectile.tscn    # 敌人弹幕（Area3D，红/蓝两色）
├── scripts/               # 脚本
│   ├── main.gd            # 主流程 + 相机/灯光/屏震 + 墙体/岩石生成 + 武器选择/大招/范围伤害分发 + 命中反馈
│   ├── weapons.gd         # 武器数据表（5 把武器的数值、特攻、大招、解锁状态）
│   ├── player.gd          # 玩家：移动/瞄准/普攻/特攻/大招/闪避/防御/防反/受伤
│   ├── enemy.gd           # 敌人：数值配置 + 追击 AI + 蓄力→红蓝闪光→出招 状态机
│   ├── slash.gd           # 近战挥砍命中结算（回调攒能量 / 吸血 / 命中反馈）
│   ├── player_projectile.gd   # 玩家投射物飞行、追踪、穿透、命中
│   ├── aoe_burst.gd       # 圆形范围延迟结算
│   ├── projectile.gd      # 敌人弹幕飞行与命中（带红/蓝颜色）
│   ├── fx.gd              # 通用特效/反馈：伤害飘字、贴地圆环、挥砍弧光、屏震
│   ├── hud.gd             # 界面：血/蓝/能量三条、武器信息、防御状态、武器选择/强化/结算面板
│   └── upgrades.gd        # 强化池数据 + 抽取 + 应用效果
├── assets/sprites/        # 精灵贴图（透明 PNG）
├── tools/                 # 开发自检脚本
│   ├── flow_test.gd       # 无头流程自检（70 项断言）
│   └── screenshot.gd      # 自动跑一段并截图到系统临时目录
└── docs/screenshots/      # 本项目自带截图
```

## 坐标与单位约定

- 世界单位是「米」，原 2D 的 **40 像素 = 1 米**（例如移速 230 像素/秒 → 5.75 米/秒）。
- 地面是 y = 0 的平面，可活动区域 `ARENA = Rect2(-14, -7.5, 28, 15)`（x 对应世界 X，y 对应世界 Z）。
- 3D 里绕 Y 轴朝向换算：`yaw = atan2(-dir.z, dir.x)`，对应局部 +X 为前方。
- 碰撞层：1 = 墙/岩石（值 1），2 = 玩家（值 2），3 = 敌人（值 4），4 = 挥砍（值 8），5 = 弹幕（值 16）。

## 核心脚本速览

| 文件 | 负责什么 | 常改的地方 |
|---|---|---|
| `scripts/main.gd` | 状态机 `WEAPON_SELECT / PLAYING / REWARD / GAME_OVER`；相机与灯光、镜头震动；墙体/岩石/敌人生成；把玩家的普攻、特攻、大招翻译成判定节点并做飘字/屏震 | `ARENA`、`_enemy_list_for_floor()` 刷怪表、`_on_ultimate_requested()` 五把武器的大招演出 |
| `scripts/weapons.gd` | 5 把武器的伤害/攻速/移速/特攻/大招数值与解锁列表 | `DATA` 里改数值；`unlocked` 是已解锁武器 |
| `scripts/player.gd` | 输入移动、鼠标射线瞄准、按武器分派普攻/特攻/大招、闪避无敌、防御与防反、受伤与能量/蓝条 | `_do_normal()`、`_try_special()`、`_do_ultimate()`、`_on_guard_success()`、顶部属性 |
| `scripts/enemy.gd` | `setup(kind, floor)` 配置数值；`_attack_table()` 每种敌人的红/蓝两招；状态机主循环 | `_attack_table()` 改招式（windup 蓄力时长、type、范围、伤害倍率） |
| `scripts/fx.gd` | 静态工具：`popup()` 飘字、`ring_burst()` 地面圆环、`slash_fx()` 斩光、`shake()` 屏震 | 字号、显示时长 |
| `scripts/hud.gd` | 全部 UI 用代码创建；`update_hp / update_mp / update_energy / set_weapon / show_weapon_select / show_reward / show_game_over` | `_build_status_bar()` 里的坐标与字号 |
| `scripts/upgrades.gd` | `POOL` 强化列表；`roll(3)` 抽取；`apply()` 生效 | 往 `POOL` 加一条 + 在 `apply()` 加一个 `match` 分支即可新增强化 |

### 战斗流程（想读懂代码按这个顺序）

1. `main.gd :: _ready()` → `_setup_stage()`（相机/灯光）→ `_build_walls()` → `_show_weapon_select()`（HUD 弹出五把武器，锁定项灰色）。
2. 点击或按 `1~5` → `hud.weapon_chosen(id)` → `main._on_weapon_chosen(id)` → `start_run(id)`：创建玩家 → `player.equip_weapon(id)`（把武器数值写进玩家属性）→ `_build_floor()` 生成岩石和敌人。
3. 每帧：`player.gd :: _physics_process()` 读输入 → 普攻 `_do_normal()` / 特攻 `_try_special()` / 大招 `_do_ultimate()`，分别发出 `attack_requested` / `projectile_requested` / `aoe_requested` / `ultimate_requested` 信号。
4. `main.gd` 收到信号后在 `FX` 节点下创建 `slash.tscn` / `player_projectile.tscn` / `aoe_burst.tscn`；命中敌人时调 `enemy.take_damage()` → 再回调 `player.on_damage_dealt()`（攒能量 / 吸血）与 `main.on_enemy_hit()`（飘字 / 屏震）。
5. 敌人每帧跑状态机：`CHASE`（追击，冷却到 0 且玩家在射程内就起手）→ `WINDUP`（蓄力，闪红/蓝光 + 提示圈）→ `STRIKE`（出招，命中调 `player.take_damage(dmg, 颜色)`）→ `RECOVER` → 回到 `CHASE`，红蓝交替。
6. 玩家 `take_damage(dmg, kind)`：若正在防御且 `kind == "blue"` → 格挡成功，进入防反（下一次攻击 ×1.8）；否则扣血。
7. 敌人死亡 → `main._on_enemy_died()` → 剩余为 0 时 `_open_reward()` → 三选一 → `Upgrades.apply()` → 层数 +1 → `_build_floor()`。
8. 玩家死亡 → `GAME_OVER` → 结算面板 → `_show_weapon_select()` 重新选武器。

## 替换人物形象 / 美术

所有贴图都在 `assets/sprites/`，**同名替换即可生效**。精灵都是「已裁掉透明边」的透明 PNG，引擎按图片高度算 `pixel_size`，脚底自动贴地：

| 文件 | 当前尺寸 | 世界高度(米) | 说明 |
|---|---|---|---|
| `player.png` | 345×512 | 2.35 | 主角（金色短碎发、破旧围巾、黑风衣、蓝护符、祖传剑，日式动漫赛璐璐，3/4 全身） |
| `enemy_slime.png` | 263×256 | 1.45 | 史莱姆 |
| `enemy_bat.png` | 436×256 | 1.25 | 蝙蝠 |
| `enemy_mage.png` | 263×384 | 2.05 | 法师 |
| `enemy_brute.png` | 385×384 | 2.55 | 蛮兽 |
| `enemy_boss.png` | 516×512 | 3.5 | Boss（魔王城恶魔重甲骑士） |
| `rock.png` | 288×256 | 1.55 | 岩石障碍 |
| `floor_tile.png` | 64×64 | — | 地板砖（平铺在 3D 地板上） |
| `projectile.png` | 24×24 | 0.53 | 弹幕 / 玩家魔法弹 |
| `slash.png` | 128×128 | 约 3.4 | 挥砍弧光（月牙朝右），也用于剑气、斩光 |
| `ring.png` | 256×256 | — | 地面光环：敌人蓄力提示圈、大招范围圈、格挡火花 |
| `shadow.png` | 128×128 | — | 角色/岩石脚下的圆形阴影 |
| `door.png` | 407×512 | 占位 | 地牢石门（符文拱门，后续做房间门用） |
| `wall.png` | 652×384 | 占位 | 地牢石墙段（后续做房间墙用） |

注意：
- 精灵高度在 `player.gd :: SPRITE_HEIGHT`、`enemy.gd :: setup()` 的 `sprite_height`、`main.gd :: ROCK_SPRITE_H` 里调整；碰撞半径 `radius` 是单独的数值，可微调手感。
- 替换贴图时建议把背景抠成透明并裁掉多余的透明边（否则角色会显得变小、浮空）。
- 若以后换成像素画，在 `project.godot` 的 `[rendering]` 里加 `textures/canvas_texture_filter` 相关设置关闭纹理平滑。

## 开发自检（改完代码可以跑一下）

在项目目录执行（PowerShell）：

```powershell
$exe = 'D:\tools\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe'

# 1. 无头流程自检：武器选择（含锁定）→ 蓝条/能量条 → 普攻反馈 → 特攻 → 防御与防反 →
#    五把武器的普攻/特攻/大招 → 敌人红蓝状态机 → 三选一 → 下一层 → Boss 层 → 死亡 → 重新选武器
& $exe --headless --path . -s res://tools/flow_test.gd

# 2. 自动开窗口跑一段，把武器选择/战斗/大招/强化/Boss 截图存到系统临时目录（ember_*.png）
& $exe --path . -s res://tools/screenshot.gd
```

目前 `flow_test.gd` 的 70 项断言全部通过。

## 后续路线建议

1. **30 项改造清单**：A 2.5D 底层、B 战斗系统已完成，后续依次为 C 关卡（每层多小房间 + 小地图）、D 海克斯（蓝紫金三选一 + 刷新）、E 存档与局外（NPC、局外分层、武器装备）。
2. **手机端（Android）适配**：加虚拟摇杆映射到 `move_*` 动作；攻击改为自动瞄准最近敌人或按钮；在编辑器「项目 → 导出」添加 Android 预设（需要 Android SDK + 调试密钥）。
3. **内容扩充**：新武器加进 `weapons.gd` 的 `ORDER / DATA` + `player.gd` 的 `match` 分支 + `main.gd` 大招分支；新敌人加 `enemy.gd` 的 `Kind` 枚举 + `setup()` 分支 + `_attack_table()` + `main.gd` 刷怪表。
4. **局外成长 / 存档**：用 `ConfigFile` 或 JSON 存到 `user://`，死亡结算时写入解锁（例如 `Weapons.unlock("dual")`）。
5. **换正式美术 / 音效**：替换 `assets/sprites/`，音效放 `assets/audio/` 用 `AudioStreamPlayer` 播放。
6. **微信小游戏**：Godot 不能直接导出微信小游戏，需要届时用 Cocos Creator 重做前端或只做 H5 版本。