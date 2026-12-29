extends CanvasLayer
## 局外界面（E 部分）：顶部层名 / 营地金币 / 已打通层数 / 已拥有武器、底部交互提示、底部对话框
## 对话框 options 每项：{"key": String, "text": String, "enabled": bool(可省略，默认 true)}

signal option_chosen(key: String)

var _root: Control
var _font: SystemFont
var _title_label: Label
var _gold_label: Label
var _unlocked_label: Label
var _weapons_label: Label
var _prompt_label: Label
var _dialog_layer: ColorRect
var _dialog_panel: PanelContainer
var _dialog_title: Label
var _dialog_text: Label
var _dialog_box: VBoxContainer


func _ready() -> void:
	layer = 10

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

	_build_header()
	_build_dialog()


func _build_header() -> void:
	_title_label = Label.new()
	_title_label.position = Vector2(340, 14)
	_title_label.size = Vector2(600, 42)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 30)
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.7))
	_title_label.text = "局外 · 王国"
	_root.add_child(_title_label)

	_weapons_label = Label.new()
	_weapons_label.position = Vector2(24, 18)
	_weapons_label.size = Vector2(740, 28)
	_weapons_label.add_theme_font_size_override("font_size", 18)
	_weapons_label.add_theme_color_override("font_color", Color(0.92, 0.9, 0.82))
	_weapons_label.text = "已拥有武器：祖传宝剑"
	_root.add_child(_weapons_label)

	_gold_label = Label.new()
	_gold_label.position = Vector2(940, 16)
	_gold_label.size = Vector2(316, 30)
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gold_label.add_theme_font_size_override("font_size", 22)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_gold_label.text = "营地金币：0"
	_root.add_child(_gold_label)

	_unlocked_label = Label.new()
	_unlocked_label.position = Vector2(940, 46)
	_unlocked_label.size = Vector2(316, 26)
	_unlocked_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_unlocked_label.add_theme_font_size_override("font_size", 18)
	_unlocked_label.add_theme_color_override("font_color", Color(0.62, 0.82, 1.0))
	_unlocked_label.text = "已打通：1 / 5 层"
	_root.add_child(_unlocked_label)

	_prompt_label = Label.new()
	_prompt_label.position = Vector2(290, 628)
	_prompt_label.size = Vector2(700, 34)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 22)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	_prompt_label.text = ""
	_root.add_child(_prompt_label)

	var hint := Label.new()
	hint.position = Vector2(24, 678)
	hint.size = Vector2(1232, 28)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.62, 0.68, 0.8))
	hint.text = "移动 WASD ｜ 交互 E ｜ 返回主菜单 Esc"
	_root.add_child(hint)


func _build_dialog() -> void:
	_dialog_layer = ColorRect.new()
	_dialog_layer.color = Color(0.01, 0.015, 0.03, 0.45)
	_dialog_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dialog_layer)
	_dialog_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 150)
	margin.add_theme_constant_override("margin_right", 150)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 30)
	_dialog_layer.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bottom := VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.alignment = BoxContainer.ALIGNMENT_END
	margin.add_child(bottom)

	_dialog_panel = PanelContainer.new()
	_dialog_panel.custom_minimum_size = Vector2(940, 0)
	_dialog_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.13, 0.97)
	sb.border_color = Color(0.85, 0.7, 0.42)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	_dialog_panel.add_theme_stylebox_override("panel", sb)
	bottom.add_child(_dialog_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_dialog_panel.add_child(vbox)

	_dialog_title = Label.new()
	_dialog_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_title.add_theme_font_size_override("font_size", 27)
	_dialog_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58))
	_dialog_title.text = ""
	vbox.add_child(_dialog_title)

	_dialog_text = Label.new()
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_text.add_theme_font_size_override("font_size", 20)
	_dialog_text.add_theme_color_override("font_color", Color(0.92, 0.93, 0.97))
	_dialog_text.text = ""
	vbox.add_child(_dialog_text)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	vbox.add_child(gap)

	_dialog_box = VBoxContainer.new()
	_dialog_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_dialog_box)

	_dialog_layer.visible = false


func _style_button(btn: Button, accent: Color = Color(0.85, 0.7, 0.42)) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.13, 0.17, 0.28, 0.96)
	normal.border_color = accent
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 20
	normal.content_margin_right = 20
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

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
	btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.53))


# ---------------------------------------------------------------- 对外接口

func set_header(layer_title: String, gold: int, unlocked: int, weapons_text: String) -> void:
	_title_label.text = layer_title
	_gold_label.text = "营地金币：%d" % gold
	_unlocked_label.text = "已打通：%d / 5 层" % unlocked
	_weapons_label.text = "已拥有武器：%s" % weapons_text


func set_prompt(text: String) -> void:
	_prompt_label.text = text


func is_dialog_open() -> bool:
	return _dialog_layer.visible


func show_dialog(title: String, text: String, options: Array) -> void:
	_dialog_title.text = title
	_dialog_text.text = text
	for c in _dialog_box.get_children():
		_dialog_box.remove_child(c)
		c.queue_free()
	for opt in options:
		var btn := Button.new()
		btn.text = String(opt.get("text", ""))
		btn.custom_minimum_size = Vector2(0, 48)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 21)
		var enabled: bool = bool(opt.get("enabled", true))
		var accent: Color = Color(0.85, 0.7, 0.42)
		if opt.has("accent"):
			accent = opt["accent"]
		_style_button(btn, accent)
		btn.disabled = not enabled
		if enabled:
			var key: String = String(opt.get("key", ""))
			btn.pressed.connect(func() -> void: option_chosen.emit(key))
		_dialog_box.add_child(btn)
	_dialog_layer.visible = true


func hide_dialog() -> void:
	_dialog_layer.visible = false