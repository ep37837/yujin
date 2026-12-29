extends SceneTree
## 无头美术自检（局内 2D 手绘场景 + 3D 建筑）：
## 1) 5 大层 × 4 房型 = 20 张手绘底图母版存在、可加载、1920×1080
## 2) 房型 → 2D 底图映射：起点/战斗/宝箱/商店用大层战斗房底图，BOSS 房用大层 BOSS 房底图
## 3) RoomProps 5 套大层配色齐全；主角基准高度 2.35m
## 4) 进入 main.tscn：背景板启用、3D 地砖/墙体隐藏；冷启动就有王国战斗房柱廊
## 5) 逐大层进入起点/战斗/宝箱/商店/BOSS 房：底图正确切换 + 对应 3D 建筑（pillars/chest/stall/gate）生成、
##    宝箱/摊位/BOSS 巨门高度按主角比例校准（不会大得离谱）、商店有北门时摊位右移不挡门
## 6) 缺图回退：背景板/3D 建筑隐藏，恢复 3D 地砖+墙体
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/art_test.gd

const WorldData := preload("res://scripts/world_data.gd")
const Dungeon := preload("res://scripts/dungeon.gd")
const RoomProps := preload("res://scripts/room_props.gd")
const ROOM_TYPES := ["start", "battle", "treasure", "shop", "boss"]
const EXPECT_KEYS := {"start": "battle", "battle": "battle", "treasure": "battle", "shop": "battle", "boss": "boss"}
const EXPECT_FEATURE := {"start": "pillars", "battle": "pillars", "treasure": "chest", "shop": "stall", "boss": "gate"}
const PAL_KEYS := ["stone", "stone_light", "stone_dark", "wood", "wood_light", "cloth", "cloth_light", "accent", "flame", "flame_core", "glow"]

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


func _bounds_of(node: Node3D) -> AABB:
	var out := AABB()
	var has := false
	var inv: Transform3D = node.global_transform.affine_inverse()
	for c in node.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf: Transform3D = inv * mi.global_transform
		var a: AABB = xf * mi.mesh.get_aabb()
		if not has:
			out = a
			has = true
		else:
			out = out.merge(a)
	return out


func _run() -> void:
	var SaveData = load("res://scripts/save_data.gd")
	SaveData.path = "user://art_test_save.json"
	SaveData.delete_save()

	# ---------- 1) 20 张背景母版资源 ----------
	change_scene_to_file("res://scenes/main.tscn")
	for i in 12:
		await process_frame
	var main = current_scene
	_check(main != null and main._backdrop != null, "main.tscn 创建了 2D 手绘背景板 _backdrop")
	_check(main._props != null, "main.tscn 创建了 3D 建筑根节点 _props")
	for rtype in ROOM_TYPES:
		var expect_key: String = EXPECT_KEYS[rtype]
		_check(main.backdrop_key_for(rtype) == expect_key, "房型 %s → 2D 底图键 %s" % [rtype, expect_key])
		_check(main.backdrop_tint_for(rtype) is Color, "房型 %s 有氛围染色" % rtype)
	_check(main.backdrop_tint_for("treasure") != Color.WHITE and main.backdrop_tint_for("shop") != Color.WHITE, "宝箱房/商店房有区别于战斗房的氛围色调")
	for theme in WorldData.THEMES:
		for rtype in ROOM_TYPES:
			var expect_key: String = EXPECT_KEYS[rtype]
			var path: String = main.backdrop_path(String(theme["id"]), rtype)
			var want_path := "res://assets/backgrounds/%s_%s.jpg" % [String(theme["id"]), expect_key]
			_check(path == want_path, "%s/%s 2D 底图路径 = %s" % [String(theme["id"]), rtype, want_path])
			_check(ResourceLoader.exists(path), "2D 底图存在：%s" % path)
			var tex: Texture2D = main._load_backdrop_tex(path)
			_check(tex != null and tex.get_width() == 1920 and tex.get_height() == 1080, "2D 底图可加载且 1920×1080：%s" % path)
		# 每种房型自己的原画母版也都还在（作设定图保留）
		for rtype in ["battle", "treasure", "shop", "boss"]:
			var own := "res://assets/backgrounds/%s_%s.jpg" % [String(theme["id"]), rtype]
			_check(ResourceLoader.exists(own), "房型原画母版保留：%s" % own)
	_check(main._load_backdrop_tex("res://assets/backgrounds/not_exist.jpg") == null, "不存在的底图返回 null（走回退分支）")

	# ---------- 2) RoomProps 配色与比例基准 ----------
	_check(is_equal_approx(RoomProps.HERO_H, 2.35), "3D 建筑按主角 2.35m 校准高度")
	for theme in WorldData.THEMES:
		var tid: String = String(theme["id"])
		_check(RoomProps.PALETTES.has(tid), "大层配色存在：%s" % tid)
		var pal: Dictionary = RoomProps.PALETTES.get(tid, {})
		var all_ok := true
		for k in PAL_KEYS:
			if not pal.has(k) or not (pal[k] is Color):
				all_ok = false
		_check(all_ok, "大层 %s 配色字段齐全（%d 项）" % [tid, PAL_KEYS.size()])
	_check(RoomProps.PALETTES["kingdom"]["stone"] != RoomProps.PALETTES["demon"]["stone"], "不同大层的建筑主色不同")

	# ---------- 3) 冷启动（武器选择界面）：王国战斗房底图 + 柱廊 3D 建筑 ----------
	_check(main._backdrop.visible, "武器选择界面背景板可见")
	_check(main._backdrop_path_now == "res://assets/backgrounds/kingdom_battle.jpg", "武器选择界面用王国战斗房 2D 底图")
	_check(not main.floor_mesh.visible, "2D 底图启用时 3D 地砖网格隐藏")
	_check(main._wall_visuals.size() == 8 and not main._wall_visuals[0].visible, "2D 底图启用时 3D 墙体网格隐藏（碰撞体保留）")
	_check(main._props.visible and main._props.feature == "pillars", "冷启动即生成战斗房 3D 建筑（pillars）")
	_check(main._props.prop_count("pillar") >= 6, "战斗房柱廊至少 6 根石柱（实际 %d）" % main._props.prop_count("pillar"))
	_check(main._props.prop_count("brazier") >= 2, "战斗房至少 2 个 3D 火盆（实际 %d）" % main._props.prop_count("brazier"))

	# ---------- 4) 正式开局：5 个大层逐个进 起点/战斗/宝箱/商店/BOSS 房 ----------
	main._on_weapon_chosen("sword")
	for i in 8:
		await physics_frame
	_check(main.player != null, "选择武器后玩家已生成")
	var feat_count := {"pillars": 0, "chest": 0, "stall": 0, "gate": 0}
	for li in WorldData.THEMES.size():
		var theme: Dictionary = WorldData.THEMES[li]
		var tid: String = String(theme["id"])
		main.floor_num = li * WorldData.SUBFLOORS_PER_LAYER + 1
		main._build_floor()
		for i in 3:
			await physics_frame
		_check(main._backdrop_path_now == "res://assets/backgrounds/%s_battle.jpg" % tid, "第 %d 大层起点房 → %s_battle.jpg" % [li + 1, tid])
		_check(main._props.feature == "pillars" and main._props.visible, "第 %d 大层起点房 3D 建筑 = pillars" % [li + 1])
		for rtype in ["battle", "treasure", "shop", "boss"]:
			var cell: Vector2i = _find_cell(main.dungeon, rtype)
			if cell.x == 999:
				_check(false, "第 %d 大层地图里没有 %s 房" % [li + 1, rtype])
				continue
			main._enter_room(cell, "")
			for i in 3:
				await physics_frame
			var expect: String = main.backdrop_path(tid, rtype)
			_check(main._backdrop_path_now == expect and main._backdrop.visible, "第 %d 大层 %s 房 → 2D 底图 %s" % [li + 1, rtype, expect.get_file()])
			_check(main._backdrop_mat.albedo_color == main.backdrop_tint_for(rtype), "第 %d 大层 %s 房 → 底图氛围色正确" % [li + 1, rtype])
			var want_feat: String = EXPECT_FEATURE[rtype]
			_check(main._props.visible and main._props.feature == want_feat, "第 %d 大层 %s 房 → 3D 建筑 %s" % [li + 1, rtype, want_feat])
			_check(main._props.prop_count("pillar") >= 6, "第 %d 大层 %s 房有柱廊（%d 根）" % [li + 1, rtype, main._props.prop_count("pillar")])
			_check(main._props.get_child_count() > 0, "第 %d 大层 %s 房 3D 建筑节点已生成" % [li + 1, rtype])
			feat_count[want_feat] = int(feat_count.get(want_feat, 0)) + 1
			match rtype:
				"battle":
					_check(main._props.prop_count("brazier") == 2, "第 %d 大层战斗房 2 个 3D 火盆" % [li + 1])
					_check(main._props.main_building() == null, "第 %d 大层战斗房无额外主建筑（主建筑=柱廊）" % [li + 1])
				"treasure":
					var chest: Node3D = main._props.main_building()
					_check(chest != null and chest.name == "Chest", "第 %d 大层宝箱房生成 3D 宝箱 Chest" % [li + 1])
					if chest != null:
						var b: AABB = _bounds_of(chest)
						_check(b.size.y > 0.9 and b.size.y < RoomProps.HERO_H * 0.62, "第 %d 大层宝箱高度 %.2fm 与主角 2.35m 比例合适" % [li + 1, b.size.y])
					_check(main._props.prop_count("brazier") == 2, "第 %d 大层宝箱房 2 个金火盆" % [li + 1])
				"shop":
					var stall: Node3D = main._props.main_building()
					_check(stall != null and stall.name == "Stall", "第 %d 大层商店房生成 3D 木摊位 Stall" % [li + 1])
					if stall != null:
						var b2: AABB = _bounds_of(stall)
						_check(b2.size.y > RoomProps.HERO_H * 1.05 and b2.size.y < RoomProps.HERO_H * 1.55, "第 %d 大层摊位高度 %.2fm 与主角比例合适" % [li + 1, b2.size.y])
						_check(b2.size.x < 8.2, "第 %d 大层摊位宽度 %.2fm 不夸张" % [li + 1, b2.size.x])
					# 有北门时摊位向右让开，不挡住北门
					var stall_node: Node3D = main._props.find_child("Stall", true, false) as Node3D
					if stall_node != null:
						if main._doors.has("N"):
							_check(stall_node.position.x > 3.0, "第 %d 大层商店房有北门 → 摊位右移避让 (x=%.1f)" % [li + 1, stall_node.position.x])
						else:
							_check(is_zero_approx(stall_node.position.x), "第 %d 大层商店房无北门 → 摊位居中" % [li + 1])
				"boss":
					var gate: Node3D = main._props.main_building()
					_check(gate != null and gate.name == "BossGate", "第 %d 大层 BOSS 房生成 3D 环形巨门 BossGate" % [li + 1])
					if gate != null:
						var b3: AABB = _bounds_of(gate)
						_check(b3.size.y > RoomProps.HERO_H * 1.75 and b3.size.y < RoomProps.HERO_H * 2.25, "第 %d 大层 BOSS 巨门高度 %.2fm 是主角约两倍（有气势但不压过角色）" % [li + 1, b3.size.y])
					_check(main._props.prop_count("brazier") == 2, "第 %d 大层 BOSS 房 2 个大号火盆" % [li + 1])
		_check(not main.floor_mesh.visible and not main._wall_visuals[0].visible, "第 %d 大层 2D 底图启用、3D 地砖/墙体保持隐藏" % [li + 1])
	for k in feat_count.keys():
		_check(int(feat_count[k]) == 5, "%s 3D 建筑在 5 个大层都生成过（%d/5）" % [k, int(feat_count[k])])

	# ---------- 5) 商店北门避让单独验证 ----------
	main._props.apply("kingdom", "shop", false)
	_check(is_zero_approx((main._props.find_child("Stall", true, false) as Node3D).position.x), "商店无北门 → 摊位 x=0")
	main._props.apply("kingdom", "shop", true)
	_check(is_equal_approx((main._props.find_child("Stall", true, false) as Node3D).position.x, 5.4), "商店有北门 → 摊位 x=5.4 避让")

	# ---------- 6) 缺图回退 ----------
	_check(main._apply_room_backdrop({"id": "no_such_theme"}, "battle") == false, "找不到底图时 _apply_room_backdrop 返回 false")
	_check(not main._backdrop.visible and main.floor_mesh.visible and main._wall_visuals[0].visible, "缺图时退回 3D 地砖 + 墙体（可见）")
	_check(not main._props.visible and main._props.get_child_count() == 0, "缺图时 3D 建筑隐藏并清空")
	_check(main._apply_room_backdrop(WorldData.THEMES[0], "battle") == true and main._backdrop.visible and not main.floor_mesh.visible, "恢复有图房间后重新启用 2D 底图")
	_check(main._props.visible and main._props.feature == "pillars" and main._props.get_child_count() > 0, "恢复有图房间后重新生成 3D 建筑")

	SaveData.delete_save()
	print("美术自检结果（2D 场景 + 3D 建筑）：%d 项通过，%d 项失败" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)