extends Control
## 主菜单（E 部分）：标题「余烬」+ 存档生涯统计 + 进入营地 / 重置存档 / 退出游戏
## 操作：点击按钮，或按回车 / 空格进入营地

const SaveData := preload("res://scripts/save_data.gd")
const Weapons := preload("res://scripts/weapons.gd")

var _stats_label: Label = null
var _reset_btn: Button = null
var _confirm_reset: bool = false


func _ready() -> void:
	SaveData.ensure_loaded()

	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei",
		"Noto Sans CJK SC", "Droid Sans Fallback", "sans-serif",
	])
	var ui_theme := Theme.new()
	ui_theme.default_font = font
	ui_theme.default_font_size = 20
	theme = ui_theme

	# 背景
	var bg := ColorRect.new()
	bg.color = Color(0.028, 0.034, 0.06, 1.0)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "余 烬"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.38))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "E M B E R S  ·  2.5D 动作肉鸽"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.68, 0.74, 0.88))
	vbox.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	vbox.add_child(spacer)

	_stats_label = Label.new()
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.add_theme_font_size_override("font_size", 19)
	_stats_label.add_theme_color_override("font_color", Color(0.86, 0.86, 0.8))
	vbox.add_child(_stats_label)

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 18)
	vbox.add_child(spacer2)

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	btns.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(btns)

	var start_btn := _make_button("进入营地", 30, Color(1.0, 0.8, 0.38))
	start_btn.pressed.connect(_on_start)
	btns.add_child(start_btn)

	_reset_btn = _make_button("重置存档", 22, Color(0.55, 0.62, 0.8))
	_reset_btn.pressed.connect(_on_reset)
	btns.add_child(_reset_btn)

	var quit_btn := _make_button("退出游戏", 22, Color(0.55, 0.62, 0.8))
	quit_btn.pressed.connect(_on_quit)
	btns.add_child(quit_btn)

	var hint := Label.new()
	hint.text = "回车 / 空格：进入营地"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.5, 0.55, 0.66))
	vbox.add_child(hint)

	_refresh_stats()


func _make_button(text: String, font_size: int, accent: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(360, 62)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.11, 0.15, 0.26, 0.96)
	normal.border_color = accent
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(14)
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(accent.r * 0.28 + 0.1, accent.g * 0.28 + 0.1, accent.b * 0.28 + 0.1, 0.98)
	hover.border_color = accent.lerp(Color.WHITE, 0.35)

	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color(0.08, 0.11, 0.19, 0.98)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color(0.96, 0.96, 0.92))
	return btn


func _refresh_stats() -> void:
	var names: Array[String] = []
	for id in Weapons.ORDER:
		if SaveData.has_weapon(id):
			names.append(String(Weapons.get_data(id)["name"]))
	_stats_label.text = "营地金币 %d   ·   已打通大层 %d / 5   ·   已通关 %d 次   ·   武器：%s" % [
		SaveData.gold, SaveData.cleared_layers, SaveData.wins, " / ".join(names)
	]


func _on_start() -> void:
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


func _on_reset() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		_reset_btn.text = "再点一次：确认清空存档"
		return
	_confirm_reset = false
	_reset_btn.text = "重置存档"
	SaveData.delete_save()
	_refresh_stats()


func _on_quit() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			_on_start()