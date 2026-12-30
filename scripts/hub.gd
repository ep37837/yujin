extends Node3D
## 局外营地（E 部分）
## 局外层数与局内大层一一对应（5 层：王国 / 精灵之森 / 矮人国 / 女巫谷 / 魔王城）
## 每击败一个大层的大 BOSS，就打通对应的下一层局外层；已打通的层可以用「传送石碑」互相传送
## 每层都有：远征之门（进入地牢）、传送石碑、本层 NPC / 武器祭坛
## 操作：WASD 移动、E 交互、Esc 返回主菜单 / 关闭对话框

const SaveData := preload("res://scripts/save_data.gd")
const HubData := preload("res://scripts/hub_data.gd")
const WorldData := preload("res://scripts/world_data.gd")
const Weapons := preload("res://scripts/weapons.gd")
const Fx := preload("res://scripts/fx.gd")
const HubHudScript := preload("res://scripts/hub_hud.gd")

const SHADOW_TEX := preload("res://assets/sprites/shadow.png")
const RING_TEX := preload("res://assets/sprites/ring.png")
const HubArtScript := preload("res://scripts/hub_art.gd")
const HeroModelScript := preload("res://scripts/hero_model.gd")

const ARENA := Rect2(-14.0, -7.5, 28.0, 15.0)
const WALL_THICKNESS := 0.8
const WALL_HEIGHT := 2.4
const INTERACT_DIST := 1.9
const AVATAR_SPRITE_H := 2.35
const AVATAR_SPEED := 6.2

var current_layer: int = 1
var dialog_kind: String = ""        # "npc" / "portal" / "stone" / "pedestal"
var dialog_npc_id: String = ""
var _dialog_msg: String = ""        # 对话框里临时反馈（金币不足 / 升级成功 等）
var _focus: Dictionary = {}         # 当前靠近的可交互对象
var _interactables: Array = []
var _world_root: Node3D = null
var _art: Node3D = null
var _avatar: Node3D = null
var _hero: HeroModel = null
var _env: Environment = null
var _sun: DirectionalLight3D = null
var _cam: Camera3D = null
var _hud = null


func _ready() -> void:
	SaveData.ensure_loaded()
	_setup_stage()
	_world_root = Node3D.new()
	_world_root.name = "World"
	add_child(_world_root)
	_build_avatar()
	_hud = HubHudScript.new()
	_hud.name = "HUD"
	add_child(_hud)
	_hud.option_chosen.connect(_on_dialog_option)
	_set_layer(1)


# ================================================================ 场景搭建

## 斜俯视相机（与局内一致的 -58° 视角）+ 环境光 + 主光源（按层主题套色）
func _setup_stage() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.035, 0.045, 0.075)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.48, 0.55, 0.72)
	_env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	_sun.light_energy = 1.15
	_sun.shadow_enabled = true
	add_child(_sun)

	_cam = Camera3D.new()
	# 视角方向不变（-58°），机位略后移以容纳完整 3D 营地与远景建筑
	_cam.position = Vector3(0.0, 18.6, 11.6)
	_cam.rotation_degrees = Vector3(-58.0, 0.0, 0.0)
	_cam.fov = 46.0
	_cam.current = true
	add_child(_cam)


func _build_avatar() -> void:
	_avatar = Node3D.new()
	_avatar.name = "Avatar"
	_avatar.position = HubData.AVATAR_START
	add_child(_avatar)
	_hero = HeroModelScript.new()
	_hero.name = "HeroModel"
	_avatar.add_child(_hero)
	_hero.build({"height": AVATAR_SPRITE_H})
	# 主角补光：让金色短发、红围巾与风衣金边在俯视景别下仍然清晰
	var key := OmniLight3D.new()
	key.position = Vector3(0.0, 2.9, 1.3)
	key.light_color = Color(1.0, 0.94, 0.82)
	key.light_energy = 0.9
	key.omni_range = 4.2
	key.omni_attenuation = 1.6
	key.shadow_enabled = false
	_avatar.add_child(key)
	var sh := _make_shadow(1.55)
	sh.position = Vector3(0.0, 0.03, 0.0)
	_avatar.add_child(sh)


func _make_shadow(size: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = SHADOW_TEX
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	return mi


func _make_ring(pos: Vector3, color: Color, diameter: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(diameter, diameter)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = RING_TEX
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.position = Vector3(pos.x, 0.05, pos.z)
	return mi


func _make_label(text: String, pos: Vector3, y: float, color: Color, font_size: int = 44) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Fx.label_font()
	l.font_size = font_size
	l.pixel_size = 0.007
	l.outline_size = 14
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(pos.x, y, pos.z)
	return l


# ================================================================ 局外层的切换与搭建

## 切换到局外第 layer 层（只能去已打通的层）
func _set_layer(layer: int) -> void:
	var unlocked: int = SaveData.hub_unlocked()
	current_layer = clampi(layer, 1, unlocked)
	dialog_kind = ""
	dialog_npc_id = ""
	_dialog_msg = ""
	_hud.hide_dialog()
	if _avatar != null:
		_avatar.position = HubData.AVATAR_START
	if _hero != null:
		_hero.rotation.y = 0.0
		_hero.set_locomotion(false)
	_build_layer()
	_update_header()
	_hud.set_prompt("")
	_focus = {}


func _update_header() -> void:
	var theme: Dictionary = HubData.layer_theme(current_layer)
	_hud.set_header(
		"局外 · %s（第 %d / %d 层）" % [String(theme["name"]), current_layer, HubData.MAX_LAYER],
		SaveData.gold,
		SaveData.hub_unlocked(),
		_weapons_text()
	)


func _weapons_text() -> String:
	var names: Array[String] = []
	for id in Weapons.ORDER:
		if SaveData.has_weapon(id):
			names.append(String(Weapons.get_data(id)["name"]))
	return " / ".join(names)


func _build_layer() -> void:
	for c in _world_root.get_children():
		_world_root.remove_child(c)
		c.queue_free()
	if _art != null:
		remove_child(_art)
		_art.queue_free()
		_art = null
	_interactables.clear()
	_focus = {}

	# 整层 3D 主题营地场景（程序化石板 / 主题建筑 / 环境光套色）
	_art = HubArtScript.new()
	_art.name = "HubArt"
	add_child(_art)
	move_child(_art, 0)
	_art.set_theme(current_layer - 1)
	_art.build_environment()
	_art._apply_env(_env, _sun)

	_add_portal(HubData.PORTAL_POS)
	_add_stone(HubData.STONE_POS)
	for def in HubData.npcs_in_layer(current_layer):
		_add_npc(def)
	var w: String = HubData.pedestal_weapon(current_layer)
	if w != "":
		_add_pedestal(HubData.PEDESTAL_POS, w)


func _add_interactable(pos: Vector3, kind: String, data: Dictionary, prompt: String, radius: float = INTERACT_DIST) -> void:
	_interactables.append({"pos": pos, "kind": kind, "data": data, "prompt": prompt, "radius": radius})


## 远征之门：3D 拱门 + 能量涡流，进入地牢开始新的一局
func _add_portal(pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Portal"
	_world_root.add_child(root)
	root.add_child(_art.make_portal(pos))
	root.add_child(_make_ring(pos, Color(1.0, 0.8, 0.35, 0.45), 3.0))
	root.add_child(_make_label("远征之门", pos, 3.72, Color(1.0, 0.86, 0.5)))
	_add_interactable(pos, "portal", {}, "进入远征之门（出征）", 2.0)


## 传送石碑：3D 主题石碑 + 悬浮符文，在已打通的局外层之间传送
func _add_stone(pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "WayStone"
	_world_root.add_child(root)
	root.add_child(_art.make_waystone(pos))
	root.add_child(_make_ring(pos, Color(0.5, 0.78, 1.0, 0.32), 2.35))
	root.add_child(_make_label("传送石碑", pos, 3.42, Color(0.72, 0.88, 1.0)))
	_add_interactable(pos, "stone", {}, "使用传送石碑", 2.0)


func _add_npc(def: Dictionary) -> void:
	var pos: Vector3 = def["pos"]
	var root := Node3D.new()
	root.name = "NPC_" + String(def["id"])
	_world_root.add_child(root)
	var h: float = float(def.get("sprite_h", 2.0))
	var visual: Node3D = _art.make_npc(String(def["id"]), h)
	visual.position = pos
	# 略微朝广场中心转头，同时保持正面朝南侧相机
	visual.rotation.y = clampf(-pos.x * 0.045, -0.36, 0.36)
	root.add_child(visual)
	var sh := _make_shadow(1.55)
	sh.position = Vector3(pos.x, 0.03, pos.z)
	root.add_child(sh)
	root.add_child(_make_ring(pos, Color(0.85, 0.9, 1.0, 0.34), 1.95))
	root.add_child(_make_label(String(def["name"]), pos, h + 0.85, Color(1.0, 0.93, 0.72), 42))
	_add_interactable(pos, "npc", {"id": String(def["id"])}, "与 %s 交谈" % String(def["name"]), 2.0)


## 武器祭坛（第 2~4 层）：3D 祭台 + 悬浮武器
func _add_pedestal(pos: Vector3, weapon_id: String) -> void:
	var root := Node3D.new()
	root.name = "Pedestal"
	root.position = pos
	_world_root.add_child(root)
	var got: bool = SaveData.has_weapon(weapon_id)
	var color: Color = Color(0.55, 0.65, 0.75, 0.42) if got else Color(1.0, 0.82, 0.4, 0.55)
	root.add_child(_make_ring(Vector3.ZERO, color, 2.45))
	root.add_child(_art.make_pedestal(weapon_id, got))
	var text: String = "武器祭坛 · %s" % HubData.weapon_name(weapon_id)
	if got:
		text += "（已领取）"
	root.add_child(_make_label(text, Vector3.ZERO, 3.05, Color(1.0, 0.9, 0.62) if not got else Color(0.7, 0.74, 0.8), 42))
	_add_interactable(pos, "pedestal", {"weapon": weapon_id}, "查看武器祭坛", 2.2)


# ================================================================ 每帧：移动与就近交互

func _process(delta: float) -> void:
	if _avatar == null or _hud == null:
		return
	if _hud.is_dialog_open():
		_hud.set_prompt("")
		if _hero != null:
			_hero.set_locomotion(false)
		return
	var iv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(iv.x, 0.0, iv.y)
	var moving: bool = dir.length() > 0.01
	if moving:
		_avatar.position += dir * AVATAR_SPEED * delta
		_avatar.position.x = clampf(_avatar.position.x, ARENA.position.x + 1.0, ARENA.end.x - 1.0)
		_avatar.position.z = clampf(_avatar.position.z, ARENA.position.y + 1.0, ARENA.end.y - 1.0)
		if _hero != null:
			_hero.rotation.y = atan2(dir.x, dir.z)
	if _hero != null:
		_hero.set_locomotion(moving)
	_update_focus()


func _update_focus() -> void:
	var best: Dictionary = {}
	var best_d := 1e9
	for it in _interactables:
		var p: Vector3 = it["pos"]
		var d: float = Vector2(_avatar.position.x - p.x, _avatar.position.z - p.z).length()
		if d <= float(it["radius"]) and d < best_d:
			best_d = d
			best = it
	_focus = best
	if _focus.is_empty():
		_hud.set_prompt("")
	else:
		_hud.set_prompt("按 E · %s" % String(_focus["prompt"]))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if _hud.is_dialog_open():
			return
		_try_interact()
	elif event.is_action_pressed("pause"):
		if _hud.is_dialog_open():
			_close_dialog()
		else:
			get_tree().change_scene_to_file("res://scenes/title.tscn")


## 按 E：与当前靠近的对象互动
func _try_interact() -> void:
	if _hud.is_dialog_open() or _focus.is_empty():
		return
	_dialog_msg = ""
	dialog_kind = String(_focus["kind"])
	dialog_npc_id = ""
	if dialog_kind == "npc":
		dialog_npc_id = String(_focus["data"]["id"])
	_refresh_dialog()


func _close_dialog() -> void:
	dialog_kind = ""
	dialog_npc_id = ""
	_dialog_msg = ""
	_hud.hide_dialog()


## 根据 dialog_kind / dialog_npc_id 重新生成对话框内容与选项
func _refresh_dialog() -> void:
	match dialog_kind:
		"npc":
			_refresh_npc_dialog()
		"portal":
			_hud.show_dialog(
				"远征之门",
				"踏入余烬地牢，开始新的一局（开局五选一武器）。\n击败每个大层的大 BOSS，就能打通下一层局外营地。",
				[
					{"key": "go", "text": "出发！（进入地牢）", "accent": Color(1.0, 0.8, 0.36)},
					{"key": "close", "text": "再准备一下"},
				]
			)
		"stone":
			var unlocked: int = SaveData.hub_unlocked()
			var opts: Array = []
			for l in range(1, unlocked + 1):
				var here: bool = l == current_layer
				opts.append({
					"key": "tp:%d" % l,
					"text": "前往 · 第 %d 层「%s」%s" % [l, HubData.layer_name(l), "（当前所在）" if here else ""],
					"enabled": not here,
				})
			opts.append({"key": "close", "text": "离开"})
			var text: String = "已打通的局外层可以互相传送。\n已打通 %d / %d 层 —— 击败下一大层的大 BOSS 可打通新的一层。" % [unlocked, HubData.MAX_LAYER]
			_hud.show_dialog("传送石碑", text, opts)
		"pedestal":
			var wid: String = HubData.pedestal_weapon(current_layer)
			var wname: String = HubData.weapon_name(wid)
			if wid == "":
				_hud.show_dialog("武器祭坛", "这一层没有武器祭坛。", [{"key": "close", "text": "离开"}])
			elif SaveData.has_weapon(wid):
				_hud.show_dialog("武器祭坛", "「%s」已经交到你手上了，祭坛上空空如也。\n下次出征时可以在五选一里选它。" % wname, [{"key": "close", "text": "离开"}])
			else:
				var txt: String = "古老的祭坛上，「%s」在微光中静静等待它的主人。" % wname
				_hud.show_dialog("武器祭坛", txt, [
					{"key": "claim", "text": "领取「%s」" % wname, "accent": Color(1.0, 0.8, 0.36)},
					{"key": "close", "text": "离开"},
				])


func _refresh_npc_dialog() -> void:
	var def: Dictionary = HubData.npc(dialog_npc_id)
	if def.is_empty():
		_close_dialog()
		return
	var title: String = String(def["name"])
	var lines: Array[String] = []
	lines.append(String(def.get("greet", "")))
	var opts: Array = []
	if String(def["kind"]) == "upgrade":
		var level: int = SaveData.npc_level(dialog_npc_id)
		var max_level: int = int(def.get("max_level", 5))
		var cost: int = HubData.next_cost(def, level)
		lines.append("「%s」Lv %d / %d —— %s" % [String(def["title"]), level, max_level, String(def["desc"])])
		if cost >= 0:
			opts.append({
				"key": "upgrade",
				"text": "升级「%s」（%d 金币）" % [String(def["title"]), cost],
				"accent": Color(1.0, 0.8, 0.36),
			})
		else:
			lines.append("已经练到顶了，剩下的路要靠你自己走。")
	elif String(def["kind"]) == "shop":
		var wid: String = String(def.get("weapon", ""))
		var wname: String = HubData.weapon_name(wid)
		var price: int = int(def.get("price", 0))
		if SaveData.has_weapon(wid):
			lines.append("「%s」已经卖给你了，去地牢里试试手吧。" % wname)
		else:
			opts.append({
				"key": "buy",
				"text": "购买「%s」（%d 金币）" % [wname, price],
				"accent": Color(1.0, 0.8, 0.36),
			})
	if _dialog_msg != "":
		lines.append(_dialog_msg)
	opts.append({"key": "close", "text": "离开"})
	_hud.show_dialog(title, "\n".join(lines), opts)


func _on_dialog_option(key: String) -> void:
	match key:
		"close":
			_close_dialog()
		"go":
			get_tree().change_scene_to_file("res://scenes/main.tscn")
		"upgrade":
			var def: Dictionary = HubData.npc(dialog_npc_id)
			var level: int = SaveData.npc_level(dialog_npc_id)
			var cost: int = HubData.next_cost(def, level)
			if cost < 0:
				return
			if SaveData.spend_gold(cost):
				SaveData.set_npc_level(dialog_npc_id, level + 1)
				_dialog_msg = "「%s」提升到 Lv %d！" % [String(def["title"]), level + 1]
			else:
				_dialog_msg = "金币不足（还差 %d 金币）。去地牢里多带些金币回来吧。" % (cost - SaveData.gold)
			_update_header()
			_refresh_dialog()
		"buy":
			var def2: Dictionary = HubData.npc(dialog_npc_id)
			var price: int = int(def2.get("price", 0))
			var wid: String = String(def2.get("weapon", ""))
			if SaveData.has_weapon(wid):
				_refresh_dialog()
				return
			if SaveData.spend_gold(price):
				SaveData.unlock_weapon(wid)
				_dialog_msg = "成交！「%s」归你了，下次出征就能选它。" % HubData.weapon_name(wid)
			else:
				_dialog_msg = "金币不足（还差 %d 金币）。" % (price - SaveData.gold)
			_update_header()
			_refresh_dialog()
		"claim":
			var w: String = HubData.pedestal_weapon(current_layer)
			if w != "" and not SaveData.has_weapon(w):
				SaveData.unlock_weapon(w)
				_dialog_msg = "获得了武器「%s」！下次出征时就能在五选一里选到它。" % HubData.weapon_name(w)
			_update_header()
			_refresh_dialog()
		_:
			if key.begins_with("tp:"):
				var l: int = int(key.substr(3))
				if l >= 1 and l <= SaveData.hub_unlocked():
					_close_dialog()
					_set_layer(l)