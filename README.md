# 地牢回响（Dungeon Echo）

一个用 **Godot 4.8** 做的 **2D 动作肉鸽最小可玩原型**：俯视角单房间战斗，清空房间 → 三选一强化 → 进入更难的下一层，每 5 层是 Boss 层，角色死亡后本局结束、重新开始。

当前所有角色/怪物/场景都是**代码生成的占位美术**，目的是先把玩法骨架跑通，后续直接替换 `assets/sprites/` 里的 PNG 即可。

![战斗画面](docs/screenshots/battle.png)

## 怎么运行

- **直接玩**：双击项目根目录的 `启动游戏.bat`（会调用 `D:\tools\Godot_v4.8-stable\Godot_v4.8-stable_win64.exe`）。
- **用编辑器打开**：运行 Godot 编辑器 → 导入 → 选择本目录的 `project.godot` → 按 `F5` 运行。
- Godot 便携版位置：`D:\tools\Godot_v4.8-stable\`（官网 4.8 稳定版，无需安装）。

## 操作方式

| 操作 | 按键 |
|---|---|
| 移动 | `W A S D` 或 方向键 |
| 攻击（朝鼠标方向挥砍，按住连砍） | 鼠标左键 或 `J` |
| 闪避（带无敌帧） | `空格` |
| 选择强化 | 鼠标点击卡片，或按 `1 / 2 / 3` |
| 死亡后重新开始 | 点击按钮，或按 `R` |

## 已实现的肉鸽要素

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
新建文件夹/
├── project.godot          # 项目配置：窗口 1280×720、输入映射(WASD/攻击/闪避)、渲染后端
├── icon.svg               # 项目图标
├── 启动游戏.bat            # 双击直接运行
├── scenes/                # 场景（可在编辑器里直接打开查看）
│   ├── main.tscn          # 主场景：Floor/Walls/Obstacles/Actors/FX/HUD
│   ├── player.tscn        # 玩家：CharacterBody2D + Sprite + Collision
│   ├── enemy.tscn         # 敌人模板（种类与数值由 setup() 决定）
│   ├── slash.tscn         # 挥砍弧光（Area2D，攻击判定）
│   └── projectile.tscn    # 敌人弹幕（Area2D）
├── scripts/               # 脚本
│   ├── main.gd            # 主流程 + 房间生成 + 战斗事件分发
│   ├── player.gd          # 玩家：移动/攻击/闪避/受伤/死亡
│   ├── enemy.gd           # 敌人：数值配置 + AI + 受伤死亡
│   ├── slash.gd           # 挥砍命中结算（含吸血回调）
│   ├── projectile.gd      # 弹幕飞行与命中
│   ├── hud.gd             # 界面：血条/层数/击杀/强化面板/结算面板
│   └── upgrades.gd        # 强化池数据 + 抽取 + 应用效果
├── assets/sprites/        # 占位贴图（10 张 PNG，由脚本程序化绘制）
├── tools/                 # 开发自检脚本
│   ├── flow_test.gd       # 无头流程自检（21 项断言）
│   └── screenshot.gd      # 自动跑一段并截图到系统临时目录
└── docs/screenshots/      # 本项目自带截图
```

## 核心脚本速览

| 文件 | 负责什么 | 常改的地方 |
|---|---|---|
| `scripts/main.gd` | 状态机 `PLAYING / REWARD / GAME_OVER`；生成岩石、敌人；处理死亡、强化选择、重开 | `ARENA` 场地范围、`BOSS_INTERVAL`、`_enemy_list_for_floor()` 刷怪表 |
| `scripts/player.gd` | 输入移动、朝鼠标挥砍、闪避无敌、受伤无敌帧、吸血回调 | 顶部 `@export`：`max_hp / damage / attack_speed / move_speed / dash_cooldown_max` |
| `scripts/enemy.gd` | `setup(kind, floor)` 配置每种敌人的血量/速度/伤害/半径；`_physics_process` 里按种类分派 AI | `setup()` 的 `match` 分支、`_shoot_spread()` 弹幕数量 |
| `scripts/slash.gd` | 挥砍出现后等一个物理帧统一结算范围内敌人，命中一次后淡出 | `knockback`（击退力度）、缩放来自强化 |
| `scripts/hud.gd` | 全部 UI 用代码创建；`update_hp / set_floor / show_reward / show_game_over` | `_build_status_bar()` 里的坐标与字号 |
| `scripts/upgrades.gd` | `POOL` 强化列表；`roll(3)` 抽取；`apply()` 生效 | 往 `POOL` 加一条 + 在 `apply()` 加一个 `match` 分支即可新增强化 |

### 战斗流程（想读懂代码按这个顺序）

1. `main.gd :: _ready()` → `start_run()` → 创建玩家 → `_build_floor()` 生成岩石和敌人。
2. 每帧：`player.gd :: _physics_process()` 读输入决定移动/闪避/攻击；攻击时发 `attack_requested` 信号。
3. `main.gd :: _on_player_attack()` 在 `FX` 层创建 `slash.tscn`。
4. `slash.gd` 等一帧物理检测 → 对重叠的 `enemies` 组敌人调用 `take_damage()`。
5. 敌人死亡发 `died` 信号 → `main.gd :: _on_enemy_died()` 计数；剩余为 0 时 `_open_reward()`。
6. `hud.show_reward()` 弹出三张卡；`_on_reward_chosen(i)` → `Upgrades.apply()` → 层数 +1 → 再 `_build_floor()`。
7. 玩家死亡 → `_on_player_died()` → `GAME_OVER` → 结算面板 → `start_run()` 重开。

## 替换人物形象 / 美术

所有贴图都在 `assets/sprites/`，尺寸与用途如下，**同名替换即可生效**：

| 文件 | 建议尺寸 | 说明 |
|---|---|---|
| `player.png` | 64×64 | 玩家，默认面朝右（脚本用 `flip_h` 左右翻面） |
| `enemy_slime.png` | 48×48 | 史莱姆 |
| `enemy_bat.png` | 48×48 | 蝙蝠 |
| `enemy_mage.png` | 48×48 | 法师 |
| `enemy_brute.png` | 72×72 | 蛮兽 |
| `enemy_boss.png` | 112×112 | Boss |
| `rock.png` | 64×64 | 岩石障碍 |
| `floor_tile.png` | 64×64 | 地板砖（平铺） |
| `projectile.png` | 24×24 | 弹幕 |
| `slash.png` | 128×128 | 挥砍弧光（月牙朝右） |

注意：

- 敌人贴图会被自动缩放到碰撞直径 `radius*2`，所以新图比例尽量接近正方形。
- 碰撞半径在 `enemy.gd :: setup()` 里，改外观后可按手感微调 `radius`。
- 若以后换成像素画，在 `project.godot` 的 `[rendering]` 里加 `textures/canvas_textures/default_texture_filter=0` 关闭纹理平滑。

## 开发自检（改完代码可以跑一下）

在项目目录执行（PowerShell）：

```powershell
$exe = 'D:\tools\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe'

# 1. 无头流程自检：开局 → 移动/闪避 → 挥砍 → 清怪 → 三选一 → 下一层 → 弹幕 → Boss 层 → 死亡 → 重开
& $exe --headless --path . -s res://tools/flow_test.gd

# 2. 自动开窗口跑一段，把战斗/强化/Boss 三张截图存到系统临时目录
& $exe --path . -s res://tools/screenshot.gd
```

目前 `flow_test.gd` 的 21 项断言全部通过。

## 后续路线建议

1. **手机端（Android）适配**：加虚拟摇杆（`TouchScreenButton` 或 `Control` 拖动块）映射到 `move_*` 动作；攻击改为自动瞄准最近敌人或右侧按钮；在 编辑器「项目 → 导出」添加 Android 预设（需要 Android SDK + 调试密钥）。
2. **内容扩充**：新强化加进 `upgrades.gd`；新敌人加 `enemy.gd` 的 `Kind` 枚举 + `setup()` 分支 + `main.gd` 刷怪表。
3. **局外成长 / 存档**：用 `ConfigFile` 或 JSON 存到 `user://`，死亡结算时写入解锁。
4. **换正式美术 / 音效**：替换 `assets/sprites/`，音效放 `assets/audio/` 用 `AudioStreamPlayer` 播放。
5. **微信小游戏**：Godot 不能直接导出微信小游戏，需要届时用 Cocos Creator 重做前端或只做 H5 版本。