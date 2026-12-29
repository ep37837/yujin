extends CanvasLayer
## 界面层：血条 / 蓝条 / 能量条、武器与招式提示、防御与防反状态、武器选择面板、海克斯三选一面板、结算面板
## 全部用代码创建控件，方便后续直接改样式

signal reward_chosen(index: int)
signal reward_refresh_requested(index: int)
signal restart_requested
signal weapon_chosen(id: String)
signal back_to_hub_requested      # 结算面板「返回营地」
signal pause_resume_requested     # 暂停面板「继续游戏」
signal pause_hub_requested        # 暂停面板「返回营地」

const MinimapScript := preload("res://scripts/minimap.gd")
const HexesScript := preload("res://scripts/hexes.gd")

var _root: Control
var _font: SystemFont
var _hp_bar: ProgressBar
var _hp_label: Label
var _mp_bar: ProgressBar
var _mp_label: Label
var _energy_bar: ProgressBar
var _energy_label: Label
var _floor_label: Label
var _enemies_label: Label
var _kills_label: Label
var _coins_label: Label
var _prompt_label: Label
var _minimap: Control
var _dash_label: Label
var _guard_label: Label
var _weapon_label: Label

var _weapon_layer: ColorRect
var _weapon_box: VBoxContainer

var _reward_layer: ColorRect
var _reward_box: HBoxContainer
var _reward_cards: Array = []     # 每张海克斯卡片的控件引用（见 show_reward）

var _over_layer: ColorRect
var _over_title: Label
var _over_stats: Label

var _pause_layer: ColorRect
var _pause_box: VBoxContainer

var _dash_ready: bool = true
var _guard_text: String = ""


func _ready() -> void:
	layer = 10
	# 暂停时整棵场景树会停下，HUD 必须继续响应（暂停面板按钮、Esc 继续）
	process_mode = Node.PROCESS_MODE_ALWAYS

	# 中文字体：优先用系统自带字体，避免中文显示成方块
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei",
		"Noto Sans CJK SC", "Droid Sans Fallback", "sans-serif",
	])
	var ui_theme := Theme.new()
	ui_theme.default_font = font
	ui_theme.default_font_size = 20
	_font = font

	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = ui_theme
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_status_bar()
	_build_weapon_select_panel()
	_build_reward_panel()
	_build_gameover_panel()
	_build_pause_panel()


# ---------------------------------------------------------------- 构建界面

func _make_bar(pos: Vector2, size: Vector2, fill_color: Color, border_color: Color, font_size: int) -> Array:
	var bar := ProgressBar.new()
	bar.position = pos
	bar.size = size
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.08, 0.13, 0.9)
	bg.set_corner_radius_all(8)
	bg.set_border_width_all(2)
	bg.border_color = border_color
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	_root.add_child(bar)

	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	bar.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return [bar, label]


func _build_status_bar() -> void:
	# 左上角三条：生命（红）/ 蓝条（蓝）/ 能量（橙）
	var hp_pair := _make_bar(Vector2(24, 16), Vector2(320, 26), Color(0.9, 0.26, 0.32), Color(0.28, 0.34, 0.48), 16)
	_hp_bar = hp_pair[0]
	_hp_label = hp_pair[1]

	var mp_pair := _make_bar(Vector2(24, 48), Vector2(320, 19), Color(0.25, 0.55, 0.95), Color(0.22, 0.32, 0.55), 13)
	_mp_bar = mp_pair[0]
	_mp_label = mp_pair[1]

	var en_pair := _make_bar(Vector2(24, 72), Vector2(320, 17), Color(1.0, 0.72, 0.25), Color(0.42, 0.34, 0.2), 12)
	_energy_bar = en_pair[0]
	_energy_label = en_pair[1]

	# 顶部中间：层数 + 剩余敌人
	_floor_label = Label.new()
	_floor_label.position = Vector2(540, 12)
	_floor_label.size = Vector2(200, 34)
	_floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_floor_label.add_theme_font_size_override("font_size", 28)
	_floor_label.text = "第 1 层"
	_root.add_child(_floor_label)

	_enemies_label = Label.new()
	_enemies_label.position = Vector2(540, 48)
	_enemies_label.size = Vector2(200, 26)
	_enemies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemies_label.add_theme_font_size_override("font_size", 18)
	_enemies_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.45))
	_root.add_child(_enemies_label)

	# 右上角：击杀数 / 金币 / 小地图
	_kills_label = Label.new()
	_kills_label.position = Vector2(1010, 14)
	_kills_label.size = Vector2(230, 30)
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_kills_label.add_theme_font_size_override("font_size", 21)
	_kills_label.text = "击杀：0"
	_root.add_child(_kills_label)

	_coins_label = Label.new()
	_coins_label.position = Vector2(1010, 44)
	_coins_label.size = Vector2(230, 28)
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_coins_label.add_theme_font_size_override("font_size", 20)
	_coins_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_coins_label.text = "金币：0"
	_root.add_child(_coins_label)

	_minimap = MinimapScript.new()
	_minimap.position = Vector2(1020, 78)
	_minimap.size = Vector2(236, 168)
	_minimap.font = _font
	_root.add_child(_minimap)

	# 顶部中间偏下：当前房间提示（房门是否封锁 / 商店提示等）
	_prompt_label = Label.new()
	_prompt_label.position = Vector2(330, 80)
	_prompt_label.size = Vector2(620, 28)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 18)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	_prompt_label.text = ""
	_root.add_child(_prompt_label)

	# 左下：武器 / 招式信息
	_weapon_label = Label.new()
	_weapon_label.position = Vector2(24, 588)
	_weapon_label.size = Vector2(760, 28)
	_weapon_label.add_theme_font_size_override("font_size", 18)
	_weapon_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	_weapon_label.text = "武器：祖传宝剑 ｜ 特攻【剑气斩】20蓝 ｜ 大招【剑阵】"
	_root.add_child(_weapon_label)

	# 左下：防御 / 防反状态
	_guard_label = Label.new()
	_guard_label.position = Vector2(24, 620)
	_guard_label.size = Vector2(760, 28)
	_guard_label.add_theme_font_size_override("font_size", 18)
	_guard_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	_guard_label.text = ""
	_root.add_child(_guard_label)

	# 左下：闪避冷却
	_dash_label = Label.new()
	_dash_label.position = Vector2(24, 660)
	_dash_label.size = Vector2(360, 30)
	_dash_label.add_theme_font_size_override("font_size", 19)
	_dash_label.text = "闪避 [空格]：就绪"
	_dash_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.7))
	_root.add_child(_dash_label)

	# 右下角：操作提示
	var hint := Label.new()
	hint.position = Vector2(560, 660)
	hint.size = Vector2(696, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.62, 0.68, 0.8))
	hint.text = "移动 WASD ｜ 普攻 左键/J ｜ 特攻 右键/K ｜ 防御 L ｜ 大招 U ｜ 闪避 空格"
	_root.add_child(hint)


func _build_weapon_select_panel() -> void:
	_weapon_layer = ColorRect.new()
	_weapon_layer.color = Color(0.02, 0.03, 0.06, 0.95)
	_weapon_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_weapon_layer)
	_weapon_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_weapon_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var title := Label.new()
	title.text = "余烬 · 选择武器"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.98, 0.92, 0.7))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "点击卡片，或按键盘 1 ~ 5 选择（灰色为尚未解锁）"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 17)
	sub.add_theme_color_override("font_color", Color(0.65, 0.72, 0.86))
	vbox.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(spacer)

	_weapon_box = VBoxContainer.new()
	_weapon_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_weapon_box)

	_weapon_layer.visible = false


func _build_reward_panel() -> void:
	_reward_layer = ColorRect.new()
	_reward_layer.color = Color(0.02, 0.03, 0.06, 0.8)
	_reward_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_reward_layer)
	_reward_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_reward_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var title := Label.new()
	title.text = "BOSS 已击败 · 选择一张海克斯"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.98, 0.92, 0.7))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "蓝阶 → 紫阶 → 金阶 稀有度与强度递增 ｜ 每张牌可刷新 1 次（刷新不降档，可能升档） ｜ 点击选择，或按 1 / 2 / 3"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 17)
	sub.add_theme_color_override("font_color", Color(0.65, 0.72, 0.86))
	vbox.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer)

	_reward_box = HBoxContainer.new()
	_reward_box.add_theme_constant_override("separation", 20)
	_reward_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(_reward_box)

	_reward_layer.visible = false


func _build_gameover_panel() -> void:
	_over_layer = ColorRect.new()
	_over_layer.color = Color(0.1, 0.01, 0.02, 0.8)
	_over_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_over_layer)
	_over_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_over_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var title := Label.new()
	title.text = "你倒下了"
	_over_title = title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
	vbox.add_child(title)

	_over_stats = Label.new()
	_over_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_stats.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_over_stats)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 18)
	vbox.add_child(btns)

	var btn := Button.new()
	btn.text = "重新开始（R）"
	btn.custom_minimum_size = Vector2(300, 58)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 24)
	_style_button(btn)
	btn.pressed.connect(func() -> void: restart_requested.emit())
	btns.add_child(btn)

	var hub_btn := Button.new()
	hub_btn.text = "返回营地"
	hub_btn.custom_minimum_size = Vector2(300, 58)
	hub_btn.focus_mode = Control.FOCUS_NONE
	hub_btn.add_theme_font_size_override("font_size", 24)
	_style_button(hub_btn, Color(1.0, 0.8, 0.38))
	hub_btn.pressed.connect(func() -> void: back_to_hub_requested.emit())
	btns.add_child(hub_btn)

	_over_layer.visible = false


## 暂停面板（局内按 Esc 打开）：继续游戏 / 返回营地（带出本局金币）
func _build_pause_panel() -> void:
	_pause_layer = ColorRect.new()
	_pause_layer.color = Color(0.02, 0.03, 0.06, 0.84)
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_pause_layer)
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_pause_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_pause_box = VBoxContainer.new()
	_pause_box.add_theme_constant_override("separation", 16)
	_pause_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(_pause_box)

	var title := Label.new()
	title.text = "已暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(0.98, 0.92, 0.7))
	_pause_box.add_child(title)

	var sub := Label.new()
	sub.text = "返回营地会结束本局，并把这局剩余的金币存入营地"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 19)
	sub.add_theme_color_override("font_color", Color(0.65, 0.72, 0.86))
	_pause_box.add_child(sub)

	var resume_btn := Button.new()
	resume_btn.text = "继续游戏（Esc）"
	resume_btn.custom_minimum_size = Vector2(420, 58)
	resume_btn.focus_mode = Control.FOCUS_NONE
	resume_btn.add_theme_font_size_override("font_size", 24)
	_style_button(resume_btn)
	resume_btn.pressed.connect(func() -> void: pause_resume_requested.emit())
	_pause_box.add_child(resume_btn)

	var hub_btn := Button.new()
	hub_btn.text = "返回营地"
	hub_btn.custom_minimum_size = Vector2(420, 58)
	hub_btn.focus_mode = Control.FOCUS_NONE
	hub_btn.add_theme_font_size_override("font_size", 24)
	_style_button(hub_btn, Color(1.0, 0.8, 0.38))
	hub_btn.pressed.connect(func() -> void: pause_hub_requested.emit())
	_pause_box.add_child(hub_btn)

	_pause_layer.visible = false


func show_pause() -> void:
	_pause_layer.visible = true


func hide_pause() -> void:
	_pause_layer.visible = false


func _style_button(btn: Button, accent: Color = Color(0.35, 0.55, 0.8)) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.13, 0.17, 0.28, 0.96)
	normal.border_color = accent
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 20
	normal.content_margin_right = 20
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(accent.r * 0.28 + 0.1, accent.g * 0.28 + 0.1, accent.b * 0.28 + 0.1, 0.98)
	hover.border_color = accent.lerp(Color.WHITE, 0.35)

	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color(0.09, 0.12, 0.2, 0.98)

	var disabled: StyleBoxFlat = normal.duplicate()
	disabled.bg_color = Color(0.08, 0.09, 0.12, 0.92)
	disabled.border_color = Color(0.22, 0.24, 0.3)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.53))


# ---------------------------------------------------------------- 对外接口

func update_hp(hp: float, max_hp: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_label.text = "生命 %d / %d" % [int(ceil(hp)), int(max_hp)]


func update_mp(mp: float, max_mp: float) -> void:
	_mp_bar.max_value = max_mp
	_mp_bar.value = mp
	_mp_label.text = "蓝条 %d / %d" % [int(mp), int(max_mp)]


func update_energy(energy: float, max_energy: float) -> void:
	_energy_bar.max_value = max_energy
	_energy_bar.value = energy
	if energy >= max_energy:
		_energy_label.text = "能量已满！按 U 释放大招"
		_energy_label.add_theme_color_override("font_color", Color(0.1, 0.08, 0.02))
	else:
		_energy_label.text = "能量 %d / %d" % [int(energy), int(max_energy)]
		_energy_label.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))


func set_floor(n: int) -> void:
	_floor_label.text = "第 %d 层" % n


## 顶部层数标题，例如「王国 · 小层 1/3（总第 1 层）」
func set_stage(text: String) -> void:
	_floor_label.text = text


func set_enemies(n: int) -> void:
	_enemies_label.text = "剩余敌人：%d" % n


## 直接设置敌人名（BOSS 房显示「小BOSS：xxx / 大BOSS：xxx」）
func set_enemies_text(text: String) -> void:
	_enemies_label.text = text


func set_kills(n: int) -> void:
	_kills_label.text = "击杀：%d" % n


func set_coins(n: int) -> void:
	_coins_label.text = "金币：%d" % n


## 顶部中间的房间提示（清空敌人 / 门已开 / 商店提示）
func set_prompt(text: String) -> void:
	if _prompt_label != null:
		_prompt_label.text = text


## 刷新右上角小地图
func set_map(dungeon, current_cell: Vector2i) -> void:
	if _minimap != null:
		_minimap.setup(dungeon, current_cell)


## 把当前武器的招式信息显示在左下角
func set_weapon(data: Dictionary) -> void:
	if data.is_empty():
		return
	var sp: Dictionary = data["special"]
	var ult: Dictionary = data["ult"]
	_weapon_label.text = "武器：%s ｜ 特攻【%s】%d 蓝 ｜ 大招【%s】（能量满后按 U）" % [
		data["name"], sp["name"], int(float(sp["mp"])), ult["name"]
	]


## 开局五选一武器面板
func show_weapon_select(items: Array) -> void:
	for c in _weapon_box.get_children():
		_weapon_box.remove_child(c)
		c.queue_free()
	for item in items:
		var unlocked: bool = item["unlocked"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(880, 86)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 19)
		_style_button(btn)
		var text: String = "%d. %s 【%s】%s\n%s\n特攻：%s（%d 蓝）    大招：%s" % [
			item["index"], item["name"], item["tag"], "" if unlocked else "    【未解锁 · 在局外获得】",
			item["desc"], item["special_name"], int(item["special_mp"]), item["ult_name"],
		]
		if unlocked:
			btn.text = text
			var id: String = item["id"]
			btn.pressed.connect(func() -> void: weapon_chosen.emit(id))
		else:
			btn.text = text
			btn.disabled = true
		_weapon_box.add_child(btn)
	_weapon_layer.visible = true


func hide_weapon_select() -> void:
	_weapon_layer.visible = false


## 海克斯卡片底框：按档位着色（蓝 / 紫 / 金）
func _make_hex_card_style(tier: int) -> StyleBoxFlat:
	var col: Color = HexesScript.tier_color(tier)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.17 + 0.025, col.g * 0.17 + 0.025, col.b * 0.17 + 0.04, 0.97)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


## 海克斯三选一面板：items 为 3 个海克斯字典（id/name/desc/tier），refreshed 标记哪些格已经刷新过
func show_reward(items: Array, refreshed: Array = []) -> void:
	_reward_cards.clear()
	for c in _reward_box.get_children():
		_reward_box.remove_child(c)
		c.queue_free()
	for i in items.size():
		var item: Dictionary = items[i]
		var tier: int = int(item.get("tier", 0))
		var col: Color = HexesScript.tier_color(tier)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(300, 348)
		panel.add_theme_stylebox_override("panel", _make_hex_card_style(tier))
		_reward_box.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)

		var tier_label := Label.new()
		tier_label.text = "【%s】" % HexesScript.tier_name(tier)
		tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier_label.add_theme_font_size_override("font_size", 18)
		tier_label.add_theme_color_override("font_color", col)
		vb.add_child(tier_label)

		var name_label := Label.new()
		name_label.text = String(item.get("name", ""))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", 32)
		name_label.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.5))
		vb.add_child(name_label)

		var line := ColorRect.new()
		line.color = Color(col.r, col.g, col.b, 0.45)
		line.custom_minimum_size = Vector2(0, 2)
		vb.add_child(line)

		var desc := Label.new()
		desc.text = String(item.get("desc", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc.add_theme_font_size_override("font_size", 20)
		desc.add_theme_color_override("font_color", Color(0.93, 0.94, 0.97))
		vb.add_child(desc)

		var pick := Button.new()
		pick.text = "选择这张牌（%d）" % (i + 1)
		pick.custom_minimum_size = Vector2(0, 52)
		pick.focus_mode = Control.FOCUS_NONE
		pick.add_theme_font_size_override("font_size", 22)
		_style_button(pick, col)
		pick.pressed.connect(_on_reward_button.bind(i))
		vb.add_child(pick)

		var rb := Button.new()
		rb.text = "刷新（剩 1 次）"
		rb.custom_minimum_size = Vector2(0, 42)
		rb.focus_mode = Control.FOCUS_NONE
		rb.add_theme_font_size_override("font_size", 17)
		_style_button(rb)
		rb.pressed.connect(_on_refresh_button.bind(i))
		vb.add_child(rb)

		var already: bool = i < refreshed.size() and bool(refreshed[i])
		if already:
			rb.disabled = true
			rb.text = "已刷新"
		_reward_cards.append({
			"panel": panel,
			"tier_label": tier_label,
			"name_label": name_label,
			"desc_label": desc,
			"pick_btn": pick,
			"refresh_btn": rb,
		})
	_reward_layer.visible = true


## 刷新某一格海克斯卡片：换成新的档位颜色 / 名称 / 描述，并把刷新按钮置灰成「已刷新」
func refresh_reward_card(index: int, item: Dictionary) -> void:
	if index < 0 or index >= _reward_cards.size():
		return
	var card: Dictionary = _reward_cards[index]
	var tier: int = int(item.get("tier", 0))
	var col: Color = HexesScript.tier_color(tier)
	var panel: PanelContainer = card["panel"]
	panel.add_theme_stylebox_override("panel", _make_hex_card_style(tier))
	var tl: Label = card["tier_label"]
	tl.text = "【%s】" % HexesScript.tier_name(tier)
	tl.add_theme_color_override("font_color", col)
	var nl: Label = card["name_label"]
	nl.text = String(item.get("name", ""))
	nl.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.5))
	(card["desc_label"] as Label).text = String(item.get("desc", ""))
	var rb: Button = card["refresh_btn"]
	rb.disabled = true
	rb.text = "已刷新"
	# 换牌小动画：缩一下弹回来
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.9, 0.9)
	var tw := panel.create_tween()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_reward() -> void:
	_reward_layer.visible = false


## 死亡结算；camp_gold >= 0 时在下方显示「本局金币已存入营地（营地金币 N）」，breakdown 为金币明细（F 部分）
func show_game_over(floor_num: int, kills: int, coins: int = 0, camp_gold: int = -1, breakdown: String = "") -> void:
	_over_title.text = "你倒下了"
	_over_title.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
	_over_stats.text = "到达第 %d 层   ·   击杀 %d 个敌人   ·   金币 %d" % [floor_num, kills, coins]
	if breakdown != "":
		_over_stats.text += "\n" + breakdown
	if camp_gold >= 0:
		_over_stats.text += "\n本局金币已存入营地（营地金币 %d）" % camp_gold
	_over_layer.visible = true


## 通关结算（打败第 5 大层大 BOSS 并选完奖励后）
func show_victory(floor_num: int, kills: int, coins: int = 0, camp_gold: int = -1, breakdown: String = "") -> void:
	_over_title.text = "通关！余烬不灭"
	_over_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	_over_stats.text = "击破全部 %d 层   ·   总击杀 %d 个敌人   ·   金币 %d" % [floor_num, kills, coins]
	if breakdown != "":
		_over_stats.text += "\n" + breakdown
	if camp_gold >= 0:
		_over_stats.text += "\n本局金币已存入营地（营地金币 %d）" % camp_gold
	_over_layer.visible = true


func hide_game_over() -> void:
	_over_layer.visible = false


## 暂停中按 Esc：通知 main 继续游戏（HUD 的 process_mode 是 ALWAYS，暂停时也能收到输入）
func _unhandled_input(event: InputEvent) -> void:
	if _pause_layer != null and _pause_layer.visible and event.is_action_pressed("pause"):
		pause_resume_requested.emit()


# ---------------------------------------------------------------- 内部逻辑

func _on_reward_button(index: int) -> void:
	reward_chosen.emit(index)


func _on_refresh_button(index: int) -> void:
	reward_refresh_requested.emit(index)


func _process(_delta: float) -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p == null:
		return
	# 闪避冷却
	var ready_now: bool = p.dash_ratio() <= 0.0
	if ready_now != _dash_ready:
		_dash_ready = ready_now
		if ready_now:
			_dash_label.text = "闪避 [空格]：就绪"
			_dash_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.7))
		else:
			_dash_label.text = "闪避 [空格]：冷却中…"
			_dash_label.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75))

	# 防御 / 防反状态
	var gtext := ""
	if p.counter_ready():
		gtext = "防反就绪！下一次攻击伤害 ×%.1f" % p.counter_mult
	elif p.is_guarding:
		gtext = "防御中：可挡蓝光攻击（红光只能闪避）"
	if gtext != _guard_text:
		_guard_text = gtext
		_guard_label.text = gtext
		if gtext.begins_with("防反"):
			_guard_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
		else:
			_guard_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))