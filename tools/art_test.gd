extends SceneTree
## 无头美术自检（局内场景背景）：
## 5 大层 × 4 房型 = 20 张手绘背景图存在、可加载、尺寸 1920×1080 → 房型→背景映射（起点房复用战斗房）→
## 进入 main.tscn 后背景板启用、3D 地砖/墙体隐藏 → 逐大层切换房间时背景自动换成对应大层的图 →
## 找不到图时自动退回 3D 地砖+墙体（不影响游玩）。
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/art_test.gd

const WorldData := preload("res://scripts/world_data.gd")
const Dungeon := preload("res://scripts/dungeon.gd")
const ROOM_TYPES := ["start", "battle", "treasure", "shop", "boss"]
const EXPECT_KEYS := {"start": "battle", "battle": "battle", "treasure": "treasure", "shop": "shop", "boss": "boss"}

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, name: String) -> void:
	if cond:
		_passed += 1
		print("  PASS  ", name)
	else:
		_failed += 1
		print("  FAIL  ", name)


func _find_cell(dungeon, type_name: String) -> Vector2i:
	for c in dungeon.rooms.keys():
		if dungeon.rooms[c]["type"] == type_name:
			return c
	return Vector2i(999, 999)


func _run() -> void:
	var SaveData = load("res://scripts/save_data.gd")
	SaveData.path = "user://art_test_save.json"
	SaveData.delete_save()

	# ---------- 1) 20 张背景图资源 ----------
	change_scene_to_file("res://scenes/main.tscn")
	for i in 8:
		await process_frame
	var main = current_scene
	_check(main != null and main._backdrop != null, "main.tscn 创建了场景背景板 _backdrop")
	for rtype in ROOM_TYPES:
		var expect_key: String = EXPECT_KEYS[rtype]
		_check(main.backdrop_key_for(rtype) == expect_key, "房型 %s → 背景键 %s" % [rtype, expect_key])
	for theme in WorldData.THEMES:
		for rtype in ROOM_TYPES:
			var expect_key: String = EXPECT_KEYS[rtype]
			var path: String = main.backdrop_path(String(theme["id"]), rtype)
			var want_path := "res://assets/backgrounds/%s_%s.jpg" % [String(theme["id"]), expect_key]
			_check(path == want_path, "%s/%s 背景路径 = %s" % [String(theme["id"]), rtype, want_path])
			_check(ResourceLoader.exists(path), "背景图存在：%s" % path)
			var tex: Texture2D = main._load_backdrop_tex(path)
			_check(tex != null and tex.get_width() == 1920 and tex.get_height() == 1080, "背景图可加载且 1920×1080：%s" % path)
	_check(main._load_backdrop_tex("res://assets/backgrounds/not_exist.jpg") == null, "不存在的背景图返回 null（走回退分支）")

	# ---------- 2) 冷启动（武器选择界面）就垫了王国战斗房背景 ----------
	_check(main._backdrop.visible, "武器选择界面背景板可见")
	_check(main._backdrop_path_now == "res://assets/backgrounds/kingdom_battle.jpg", "武器选择界面用王国战斗房背景")
	_check(not main.floor_mesh.visible, "背景板启用时 3D 地砖网格隐藏")
	_check(main._wall_visuals.size() == 8 and not main._wall_visuals[0].visible, "背景板启用时 3D 墙体网格隐藏（碰撞体保留）")

	# ---------- 3) 正式开局：5 个大层逐个进 起点/战斗/宝箱/商店/BOSS 房 ----------
	main._on_weapon_chosen("sword")
	for i in 8:
		await physics_frame
	_check(main.player != null, "选择武器后玩家已生成")
	for li in WorldData.THEMES.size():
		var theme: Dictionary = WorldData.THEMES[li]
		main.floor_num = li * WorldData.SUBFLOORS_PER_LAYER + 1
		main._build_floor()
		for i in 3:
			await physics_frame
		_check(main._backdrop_path_now == "res://assets/backgrounds/%s_battle.jpg" % theme["id"], "第 %d 大层起点房 → %s_battle.jpg" % [li + 1, theme["id"]])
		for rtype in ["battle", "treasure", "shop", "boss"]:
			var cell: Vector2i = _find_cell(main.dungeon, rtype)
			if cell.x == 999:
				_check(false, "第 %d 大层地图里没有 %s 房" % [li + 1, rtype])
				continue
			main._enter_room(cell, "")
			for i in 2:
				await physics_frame
			var expect := "res://assets/backgrounds/%s_%s.jpg" % [theme["id"], rtype]
			_check(main._backdrop_path_now == expect and main._backdrop.visible, "第 %d 大层 %s 房 → %s" % [li + 1, rtype, expect.get_file()])
		_check(not main.floor_mesh.visible and not main._wall_visuals[0].visible, "第 %d 大层背景板启用、3D 地砖/墙体保持隐藏" % [li + 1])

	# ---------- 4) 缺图回退 ----------
	_check(main._apply_room_backdrop({"id": "no_such_theme"}, "battle") == false, "找不到背景图时 _apply_room_backdrop 返回 false")
	_check(not main._backdrop.visible and main.floor_mesh.visible and main._wall_visuals[0].visible, "缺图时退回 3D 地砖 + 墙体（可见）")
	_check(main._apply_room_backdrop(WorldData.THEMES[0], "battle") == true and main._backdrop.visible and not main.floor_mesh.visible, "恢复有图房间后重新启用背景板")

	SaveData.delete_save()
	print("美术自检结果（局内场景背景）：%d 项通过，%d 项失败" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)