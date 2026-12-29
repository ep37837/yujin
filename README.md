# 余烬

一个用 **Godot 4.8** 做的 **2.5D 动作肉鸽原型**：3D 场景 + 倾斜向下的斜俯视相机（类似《哈迪斯》的视角），角色与怪物用朝向相机的 `Sprite3D` 精灵，移动与战斗判定都在 XZ 水平面上进行。
玩法循环：清空一个房间 → 三选一强化 → 进入更难的下一层，每 5 层是 Boss 层，死亡后本局结束、重新开始。

![战斗画面](docs/screenshots/battle.png)

## 怎么运行

- **直接玩**：双击项目根目录的 `启动游戏.bat`（会调用 `D:\tools\Godot_v4.8-stable\Godot_v4.8-stable_win64.exe`）。
- **用编辑器打开**：运行 Godot 编辑器 → 导入 → 选择本目录的 `project.godot` → 按 `F5` 运行。
- Godot 便携版位置：`D:\tools\Godot_v4.8-stable\`（官网 4.8 稳定版，无需安装）。

## 操作方式

| 操作 | 按键 |
|---|---|
| 移动 | `W A S D` 或 方向键 |
| 攻击（朝鼠标所指的地面方向挥砍，按住连砍） | 鼠标左键 或 `J` |
| 闪避（带无敌帧） | `空格` |
| 选择强化 | 鼠标点击卡片，或按 `1 / 2 / 3` |
| 死亡后重新开始 | 点击按钮，或按 `R` |

已预留输入映射（功能在后续改造里接入）：特攻 `鼠标右键 / K`、防御 `L`、大招 `U`、交互 `E`、暂停 `Esc`。

## 已实现的肉鸽要素

- **2.5D 场景（路线 A）**：`Node3D` 主场景、`PlaneMesh` 地板（地砖贴图平铺）、四周 3D 墙体、方向光 + 环境光、`Camera3D` 斜俯视（y=16.5、z=10.3，俯角 58°，FOV 46）。
- **玩家（3D）**：`CharacterBody3D` + 胶囊碰撞 + 朝向相机的 `Sprite3D` + 贴地阴影；鼠标射线与地面求交得到瞄准方向。
- **敌人与判定（3D）**：敌人是 `CharacterBody3D` + 圆柱碰撞；挥砍 / 弹幕是 `Area3D` + 球形判定。
- **随机房间**：每层随机摆放岩石障碍（2~9 个），随机刷怪位置，楼层底色微调。
- **随机敌人组合**：按层数解锁并加权抽取敌人；每 5 层刷 Boss。
- **4 种敌人 + Boss**：
  - 史莱姆：直线追击（第 1 层只有它）
  - 蝙蝠：高速、蛇皮走位
  - 法师：保持中距离并发射弹幕
  - 蛮兽：血厚、伤害高、移动慢
  - Boss：大血量 + 五连扇形弹幕
- **层数成长**：敌方血量 ×(1+0.22/层)、伤害 ×(1+0.10/层)，敌人数量随层数增加。
- **三选一强化**（8 种，见 `scripts/upgrades.gd`）：攻击力、攻速、最大生命、移速、攻击范围、吸血、闪避冷却、回血。
- **死亡结算 + 重开**：显示到达层数与击杀数，重开后属性全部重置（单局制）。
- **打击反馈**：挥砍弧光、击退、受击闪白、闪避残影、无敌帧闪烁、子弹与撞墙消失。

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
│   ├── slash.tscn         # 挥砍弧光（Area3D，球形攻击判定）
│   └── projectile.tscn    # 敌人弹幕（Area3D）
├── scripts/               # 脚本
│   ├── main.gd            # 主流程 + 相机/灯光设置 + 墙体/岩石生成 + 战斗事件分发
│   ├── player.gd          # 玩家：XZ 平面移动/瞄准挥砍/闪避/受伤/死亡
│   ├── enemy.gd           # 敌人：数值配置 + AI + 受伤死亡
│   ├── slash.gd           # 挥砍命中结算（含吸血回调）
│   ├── projectile.gd      # 弹幕飞行与命中
│   ├── hud.gd             # 界面：血条/层数/击杀/强化面板/结算面板
│   └── upgrades.gd        # 强化池数据 + 抽取 + 应用效果
├── assets/sprites/        # 精灵贴图（透明 PNG）
├── tools/                 # 开发自检脚本
│   ├── flow_test.gd       # 无头流程自检（30 项断言）
│   └── screenshot.gd      # 自动跑一段并截图到系统临时目录
└── docs/screenshots/      # 本项目自带截图
```

## 坐标与单位约定

- 世界单位是「米」，原 2D 的 **40 像素 = 1 米**（例如移速 230 像素/秒 → 5.75 米/秒）。
- 地面是 y = 0 的平面，可活动区域 `ARENA = Rect2(-14, -7.5, 28, 15)`（x 对应世界 X，y 对应世界 Z）。
- 3D 里绕 Y 轴朝向换算：`yaw = atan2(-dir.z, dir.x)`，对应局部 +X 为前方。
- 碰撞层：1 = 墙/岩石，2 = 玩家，3 = 敌人（值 4），4 = 挥砍（值 8），5 = 弹幕（值 16）。

## 核心脚本速览

| 文件 | 负责什么 | 常改的地方 |
|---|---|---|
| `scripts/main.gd` | 状态机 `PLAYING / REWARD / GAME_OVER`；相机与灯光；生成墙体、岩石、敌人 | `ARENA`、`_setup_stage()` 相机角度、`_enemy_list_for_floor()` 刷怪表、`_build_walls()` |
| `scripts/player.gd` | 输入移动、鼠标射线瞄准挥砍、闪避无敌、受伤无敌帧、吸血回调 | 顶部 `@export`：`max_hp / damage / attack_speed / move_speed / dash_cooldown_max`，`SPRITE_HEIGHT` |
| `scripts/enemy.gd` | `setup(kind, floor)` 配置每种敌人的血量/速度/伤害/半径/精灵高度；按种类分派 AI | `setup()` 的 `match` 分支、`_shoot_spread()` 弹幕数量 |
| `scripts/slash.gd` | 挥砍出现后等一个物理帧统一结算范围内敌人，命中一次后淡出 | `knockback`（击退力度）、缩放来自强化 |
| `scripts/hud.gd` | 全部 UI 用代码创建；`update_hp / set_floor / show_reward / show_game_over` | `_build_status_bar()` 里的坐标与字号 |
| `scripts/upgrades.gd` | `POOL` 强化列表；`roll(3)` 抽取；`apply()` 生效 | 往 `POOL` 加一条 + 在 `apply()` 加一个 `match` 分支即可新增强化 |

### 战斗流程（想读懂代码按这个顺序）

1. `main.gd :: _ready()` → `_setup_stage()`（相机/灯光）→ `_build_walls()` → `start_run()` → 创建玩家 → `_build_floor()` 生成岩石和敌人。
2. 每帧：`player.gd :: _physics_process()` 读输入决定移动/闪避/攻击；攻击时发 `attack_requested` 信号。
3. `main.gd :: _on_player_attack()` 在 `FX` 节点下创建 `slash.tscn` 并按 yaw 旋转。
4. `slash.gd` 等一帧物理检测 → 对重叠的 `enemies` 组敌人调用 `take_damage()`。
5. 敌人死亡发 `died` 信号 → `main.gd :: _on_enemy_died()` 计数；剩余为 0 时 `_open_reward()`。
6. `hud.show_reward()` 弹出三张卡；`_on_reward_chosen(i)` → `Upgrades.apply()` → 层数 +1 → 再 `_build_floor()`。
7. 玩家死亡 → `_on_player_died()` → `GAME_OVER` → 结算面板 → `start_run()` 重开。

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
| `projectile.png` | 24×24 | 0.53 | 弹幕 |
| `slash.png` | 128×128 | 约 3.4 | 挥砍弧光（月牙朝右） |
| `shadow.png` | 128×128 | — | 角色/岩石脚下的圆形阴影 |
| `door.png` | 407×512 | 占位 | 地牢石门（符文拱门，后续做房间门用） |
| `wall.png` | 652×384 | 占位 | 地牢石墙段（后续做房间墙用） |

注意：
- 精灵高度在 `player.gd :: SPRITE_HEIGHT`、`enemy.gd :: setup()` 的 `sprite_height`、`main.gd :: ROCK_SPRITE_H` 里调整；碰撞半径 `radius` 是单独的数值，可微调手感。
- 替换贴图时建议把背景抠成透明并裁掉多余的透明边（否则角色会显得变小、浮空）。
- 若以后换成像素画，在 `project.godot` 的 `[rendering]` 里加 `textures/canvas_textures/default_texture_filter=0` 关闭纹理平滑。

## 开发自检（改完代码可以跑一下）

在项目目录执行（PowerShell）：

```powershell
$exe = 'D:\tools\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe'

# 1. 无头流程自检：2.5D 场景结构 → 移动/闪避/撞墙 → 挥砍命中 → 清怪 → 三选一 → 下一层 → 弹幕 → Boss 层 → 死亡 → 重开
& $exe --headless --path . -s res://tools/flow_test.gd

# 2. 自动开窗口跑一段，把战斗/强化/Boss 三张截图存到系统临时目录（ember_*.png）
& $exe --path . -s res://tools/screenshot.gd
```

目前 `flow_test.gd` 的 30 项断言全部通过。

## 后续路线建议

1. **30 项改造清单**：（A 2.5D 底层已完成），后续依次为 B 战斗、C 关卡、D 海克斯、E 存档与局外。
2. **手机端（Android）适配**：加虚拟摇杆映射到 `move_*` 动作；攻击改为自动瞄准最近敌人或按钮；在编辑器「项目 → 导出」添加 Android 预设（需要 Android SDK + 调试密钥）。
3. **内容扩充**：新强化加进 `upgrades.gd`；新敌人加 `enemy.gd` 的 `Kind` 枚举 + `setup()` 分支 + `main.gd` 刷怪表。
4. **局外成长 / 存档**：用 `ConfigFile` 或 JSON 存到 `user://`，死亡结算时写入解锁。
5. **换正式美术 / 音效**：替换 `assets/sprites/`，音效放 `assets/audio/` 用 `AudioStreamPlayer` 播放。
6. **微信小游戏**：Godot 不能直接导出微信小游戏，需要届时用 Cocos Creator 重做前端或只做 H5 版本。