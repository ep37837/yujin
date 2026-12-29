extends SceneTree
## 无头美术自检（局内 3D 场景）：
## 5 大层 × 4 房型的 3D 场景素材（俯视地贴 / 手绘墙幕 / 宝箱·商店·BOSS 中央布景）存在、可加载、尺寸正确 →
## 房型映射（起点房复用战斗房；战斗房没有中央布景）→ 进入 main.tscn 后真 3D 地砖/墙体始终可见、
## 远墙幕与中央布景按大层+房型自动切换、布景高度按主角 2.35m 校准 → 缺图时退回最初 3D 地砖+纯色墙。
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/art_test.gd

const WorldData := preload("res://scripts/world_data.gd")
const Dungeon := preload("res://scripts/dungeon.gd")
const ROOM_TYPES := ["start", "battle", "treasure", "shop", "boss"]
const EXPECT_KEYS := {"start": "battle", "battle": "battle", "treasure": "treasure", "shop": "shop", "boss": "boss"}
const PIECE_ROOMS := ["treasure", "shop", "boss"]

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

	# ---------- 1) 场景素材资源（5 大层 × 地面/墙幕/三种布景） ----------
	change_scene_to_file("res://scenes/main.tscn")
	for i in 8:
		await process_frame
	var main = current_scene
	_check(main != null and main._mural != null and main._piece != null, "main.tscn 创建了 3D 场景节点 _mural 与 _piece")
	_check(main._wall_meshes.size() == 8, "四面墙体网格 + 墙顶压边共 8 个（真 3D 墙体保留）")
	for rtype in ROOM_TYPES:
		var expect_key: String = EXPECT_KEYS[rtype]
		_check(main.backdrop_key_for(rtype) == expect_key, "房型 %s → 场景键 %s" % [rtype, expect_key])
		var want_piece: String = expect_key if expect_key in PIECE_ROOMS else ""
		_check(main.piece_key_for(rtype) == want_piece, "房型 %s → 中央布景键 %s" % [rtype, want_piece if want_piece != "" else "无"])
	for theme in WorldData.THEMES:
		var tid := String(theme["id"])
		var fp: String = main.floor_path(tid)
		_check(fp == "res://assets/scenes3d/floor_%s.jpg" % tid, "%s 地贴路径 = floor_%s.jpg" % [tid, tid])
		_check(ResourceLoader.exists(fp), "地贴存在：%s" % fp)
		var ftex: Texture2D = main._load_scene_tex(fp)
		_check(ftex != null and ftex.get_width() == 1600 and ftex.get_height() == 860, "地贴可加载且 1600×860（28:15）：%s" % fp)
		var mp: String = main.mural_path(tid)
		_check(mp == "res://assets/scenes3d/wall_%s.png" % tid, "%s 墙幕路径 = wall_%s.png" % [tid, tid])
		_check(ResourceLoader.exists(mp), "墙幕存在：%s" % mp)
		var mtex: Texture2D = main._load_scene_tex(mp)
		_check(mtex != null and mtex.get_width() == 1100 and mtex.get_height() == 258, "墙幕可加载且 1100×258：%s" % mp)
		for rtype in ROOM_TYPES:
			var pp: String = main.piece_path(tid, rtype)
			var want_key: String = EXPECT_KEYS[rtype]
			if want_key in PIECE_ROOMS:
				_check(pp == "res://assets/scenes3d/%s_%s.png" % [tid, want_key], "%s/%s 布景路径 = %s_%s.png" % [tid, rtype, tid, want_key])
				_check(ResourceLoader.exists(pp), "布景存在：%s" % pp)
				var ptex: Texture2D = main._load_scene_tex(pp)
				_check(ptex != null and ptex.get_height() <= 640 and ptex.get_width() > 0, "布景可加载且已压缩（高 ≤640）：%s" % pp)
			else:
				_check(pp == "", "%s/%s 无中央布景（空路径）" % [tid, rtype])
	_check(main._load_scene_tex("res://assets/scenes3d/not_exist.png") == null, "不存在的场景素材返回 null（走回退分支）")

	# ---------- 2) 冷启动（武器选择界面）就是王国战斗房 3D 场景，3D 地板/墙体全部可见 ----------
	_check(main._scene_key_now == "kingdom:battle", "武器选择界面场景键 = kingdom:battle")
	_check(main._mural.visible, "武器选择界面远墙墙幕可见")
	_check(main.floor_mesh.visible, "真 3D 地砖始终可见（不再隐藏）")
	_check(main._wall_meshes.size() == 8 and main._wall_meshes[0].visible, "真 3D 墙体始终可见")
	_check(not main._piece.visible, "战斗房不显示中央布景")
	_check(main._floor_mat.albedo_texture == main._load_scene_tex(main.floor_path("kingdom")), "地砖贴图 = 王国俯视地贴")
	_check(main._wall_mat.albedo_color == Color(String(main.THEME_SCENE["kingdom"]["wall"])), "墙体配色 = 王国墙色")
	_check(main._mural_mat.albedo_texture == main._load_scene_tex(main.mural_path("kingdom")), "远墙墙幕贴图 = 王国墙幕")

	# ---------- 3) 正式开局：5 个大层逐个进 起点/战斗/宝箱/商店/BOSS 房 ----------
	main._on_weapon_chosen("sword")
	for i in 8:
		await physics_frame
	_check(main.player != null, "选择武器后玩家已生成")
	for li in WorldData.THEMES.size():
		var theme: Dictionary = WorldData.THEMES[li]
		var tid := String(theme["id"])
		main.floor_num = li * WorldData.SUBFLOORS_PER_LAYER + 1
		main._build_floor()
		for i in 3:
			await physics_frame
		_check(main._scene_key_now == main.scene_key(tid, "start"), "第 %d 大层起点房场景键 = %s:battle" % [li + 1, tid])
		_check(main._floor_mat.albedo_texture == main._load_scene_tex(main.floor_path(tid)), "第 %d 大层起点房地贴 = 本层地贴" % [li + 1])
		for rtype in ["battle", "treasure", "shop", "boss"]:
			var cell: Vector2i = _find_cell(main.dungeon, rtype)
			if cell.x == 999:
				_check(false, "第 %d 大层地图里没有 %s 房" % [li + 1, rtype])
				continue
			main._enter_room(cell, "")
			for i in 2:
				await physics_frame
			_check(main._scene_key_now == main.scene_key(tid, rtype), "第 %d 大层 %s 房场景键 = %s:%s" % [li + 1, rtype, tid, rtype])
			_check(main._mural.visible and main._mural_mat.albedo_texture == main._load_scene_tex(main.mural_path(tid)), "第 %d 大层 %s 房远墙墙幕 = 本层墙幕" % [li + 1, rtype])
			_check(main._floor_mat.albedo_texture == main._load_scene_tex(main.floor_path(tid)), "第 %d 大层 %s 房地贴 = 本层俯视地贴" % [li + 1, rtype])
			_check(main.floor_mesh.visible and main._wall_meshes[0].visible, "第 %d 大层 %s 房 3D 地板/墙体保持可见" % [li + 1, rtype])
			var has_piece: bool = rtype in PIECE_ROOMS
			_check(main._piece.visible == has_piece, "第 %d 大层 %s 房中央布景显示 = %s" % [li + 1, rtype, str(has_piece)])
			if has_piece:
				var ptex: Texture2D = main._load_scene_tex(main.piece_path(tid, rtype))
				_check(main._piece_mat.albedo_texture == ptex, "第 %d 大层 %s 房布景贴图正确" % [li + 1, rtype])
				var pq: QuadMesh = main._piece.mesh
				var want_h: float = float(main.PIECE_HEIGHT[rtype])
				_check(absf(pq.size.y - want_h) < 0.001 and absf(pq.size.x / pq.size.y - float(ptex.get_width()) / float(ptex.get_height())) < 0.01, "第 %d 大层 %s 房布景高度 %.2fm 且保持原画比例" % [li + 1, rtype, want_h])
				_check(absf(main._piece.position.y - want_h * 0.5) < 0.001, "第 %d 大层 %s 房布景底部贴地" % [li + 1, rtype])

	# ---------- 4) 缺图回退 ----------
	_check(main._apply_room_backdrop({"id": "no_such_theme"}, "battle") == false, "找不到场景素材时 _apply_room_backdrop 返回 false")
	_check(not main._mural.visible and not main._piece.visible, "缺图时隐藏墙幕和中央布景")
	_check(main.floor_mesh.visible and main._floor_mat.albedo_texture == main._floor_tile and main._floor_mat.uv1_scale == main.FLOOR_UV_REPEAT, "缺图时地砖退回原 64×64 深蓝地砖平铺")
	_check(main._wall_meshes[0].visible and main._wall_mat.albedo_color == Color("#1b2438"), "缺图时墙体退回原纯色墙（仍可见）")
	_check(main._apply_room_backdrop(WorldData.THEMES[0], "battle") == true and main._mural.visible and not main._piece.visible, "恢复有素材房间后重新启用墙幕")
	_check(main._floor_mat.albedo_texture == main._load_scene_tex(main.floor_path("kingdom")), "恢复后地贴回到王国俯视地贴")

	SaveData.delete_save()
	print("美术自检结果（局内 3D 场景）：%d 项通过，%d 项失败" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)