extends CanvasLayer
## 界面层：血条、层数/击杀信息、闪避状态、三选一强化面板、游戏结束面板
## 全部用代码创建控件，方便后续直接改样式

signal reward_chosen(index: int)
signal restart_requested

var _root: Control
var _hp_bar: ProgressBar
var _hp_label: Label
var _floor_label: Label
var _enemies_label: Label
var _kills_label: Label
var _dash_label: Label

var _reward_layer: ColorRect
var _reward_box: VBoxContainer

var _over_layer: ColorRect
var _over_stats: Label

var _dash_ready: bool = true


func _ready() -> void:
	layer = 10

	# 中文字体：优先用系统自带字体，避免中文显示成方块
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei",
		"Noto Sans CJK SC", "Droid Sans Fallback", "sans-serif",
	])
	var ui_theme := Theme.new()
	ui_theme.default_font = font
	ui_theme.default_font_size = 20

	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = ui_theme
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_status_bar()
	_build_reward_panel()
	_build_gameover_panel()


# ---------------------------------------------------------------- 构建界面

func _build_status_bar() -> void:
	# 血条
	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(24, 18)
	_hp_bar.size = Vector2(320, 26)
	_hp_bar.max_value = 100.0
	_hp_bar.value = 100.0
	_hp_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.08, 0.13, 0.9)
	bg.set_corner_radius_all(9)
	bg.set_border_width_all(2)
	bg.border_color = Color(0.28, 0.34, 0.48)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.9, 0.26, 0.32)
	fill.set_corner_radius_all(9)
	_hp_bar.add_theme_stylebox_override("background", bg)
	_hp_bar.add_theme_stylebox_override("fill", fill)
	_root.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 16)
	_hp_bar.add_child(_hp_label)
	_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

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

	# 右上角：击杀数
	_kills_label = Label.new()
	_kills_label.position = Vector2(1010, 20)
	_kills_label.size = Vector2(230, 30)
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_kills_label.add_theme_font_size_override("font_size", 21)
	_kills_label.text = "击杀：0"
	_root.add_child(_kills_label)

	# 左下角：闪避冷却
	_dash_label = Label.new()
	_dash_label.position = Vector2(26, 664)
	_dash_label.size = Vector2(360, 30)
	_dash_label.add_theme_font_size_override("font_size", 19)
	_dash_label.text = "闪避 [空格]：就绪"
	_dash_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.7))
	_root.add_child(_dash_label)

	# 右下角：操作提示
	var hint := Label.new()
	hint.position = Vector2(860, 664)
	hint.size = Vector2(396, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 17)
	hint.add_theme_color_override("font_color", Color(0.62, 0.68, 0.8))
	hint.text = "移动 WASD / 方向键    攻击 鼠标左键 / J"
	_root.add_child(hint)


func _build_reward_panel() -> void:
	_reward_layer = ColorRect.new()
	_reward_layer.color = Color(0.02, 0.03, 0.06, 0.74)
	_reward_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_reward_layer)
	_reward_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_reward_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var title := Label.new()
	title.text = "本层已清空 · 选择一项强化"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.98, 0.92, 0.7))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "点击卡片，或按键盘 1 / 2 / 3"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.65, 0.72, 0.86))
	vbox.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer)

	_reward_box = VBoxContainer.new()
	_reward_box.add_theme_constant_override("separation", 14)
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
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
	vbox.add_child(title)

	_over_stats = Label.new()
	_over_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_stats.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_over_stats)

	var btn := Button.new()
	btn.text = "重新开始（R）"
	btn.custom_minimum_size = Vector2(300, 58)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 24)
	_style_button(btn)
	btn.pressed.connect(func() -> void: restart_requested.emit())
	vbox.add_child(btn)

	_over_layer.visible = false


func _style_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.13, 0.17, 0.28, 0.96)
	normal.border_color = Color(0.35, 0.55, 0.8)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 20
	normal.content_margin_right = 20
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(0.2, 0.3, 0.48, 0.98)
	hover.border_color = Color(0.6, 0.82, 1.0)

	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color(0.09, 0.12, 0.2, 0.98)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0))


# ---------------------------------------------------------------- 对外接口

func update_hp(hp: float, max_hp: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_label.text = "%d / %d" % [int(ceil(hp)), int(max_hp)]


func set_floor(n: int) -> void:
	_floor_label.text = "第 %d 层" % n


func set_enemies(n: int) -> void:
	_enemies_label.text = "剩余敌人：%d" % n


func set_kills(n: int) -> void:
	_kills_label.text = "击杀：%d" % n


func show_reward(items: Array) -> void:
	for c in _reward_box.get_children():
		_reward_box.remove_child(c)
		c.queue_free()
	for i in items.size():
		var item: Dictionary = items[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(640, 66)
		btn.text = "%d.  %s   ——   %s" % [i + 1, item["name"], item["desc"]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 23)
		_style_button(btn)
		btn.pressed.connect(_on_reward_button.bind(i))
		_reward_box.add_child(btn)
	_reward_layer.visible = true


func hide_reward() -> void:
	_reward_layer.visible = false


func show_game_over(floor_num: int, kills: int) -> void:
	_over_stats.text = "到达第 %d 层   ·   击杀 %d 个敌人" % [floor_num, kills]
	_over_layer.visible = true


func hide_game_over() -> void:
	_over_layer.visible = false


# ---------------------------------------------------------------- 内部逻辑

func _on_reward_button(index: int) -> void:
	reward_chosen.emit(index)


func _process(_delta: float) -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p == null:
		return
	var ready_now: bool = p.dash_ratio() <= 0.0
	if ready_now == _dash_ready:
		return
	_dash_ready = ready_now
	if ready_now:
		_dash_label.text = "闪避 [空格]：就绪"
		_dash_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.7))
	else:
		_dash_label.text = "闪避 [空格]：冷却中…"
		_dash_label.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75))