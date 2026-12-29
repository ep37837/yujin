extends SceneTree
## 无头美术自检（局内 2D 手绘底图 + 手绘立牌式 3D 布景 + 大房间）：
## 1) 5 大层 × 4 房型 = 20 张手绘底图母版存在、可加载、1920×1080；房型 → 底图映射正确
## 2) 5 大层 × 5 种手绘道具立牌 = 25 张透明底 PNG 存在、可加载、四角透明、中心有像素
## 3) RoomProps 5 套大层配色齐全；主角基准高度 2.35m
## 4) 房间放大到 36×19、相机拉远、可见梯形钳制、镜头跟随视差、屏幕暗角
## 5) 逐大层进入起点/战斗/宝箱/商店/BOSS 房：底图正确 + 立牌生成（pillars/chest/stall/gate）
##    宝箱 2.6m、摊位 4.0m/宽约 5.4m、BOSS 巨门 5.4m；有北门时摊位右移 5.0 不挡门
## 6) 缺图回退：背景板/立牌/暗角隐藏，恢复 3D 地砖+墙体；恢复后重建
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/art_test.gd

const WorldData := preload("res://scripts/world_data.gd")
const Dungeon := preload("res://scripts/dungeon.gd")
const RoomProps := preload("res://scripts/room_props.gd")
const ROOM_TYPES := ["start", "battle", "treasure", "shop", "boss"]
const EXPECT_KEYS := {"start": "battle", "battle": "battle", "treasure": "battle", "shop": "battle", "boss": "boss"}
const EXPECT_FEATURE := {"start": "pillars", "battle": "pillars", "treasure": "chest", "shop": "stall", "boss": "gate"}
const PAL_KEYS := ["stone", "stone_light", "stone_dark", "wood", "wood_light", "cloth", "cloth_light", "accent", "flame", "flame_core", "glow", "mote"]
const THEMES := ["kingdom", "elf", "dwarf", "witch", "demon"]
const KINDS := ["pillar", "brazier", "chest", "stall", "gate"]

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


func _art_of(node: Node3D) -> MeshInstance3D:
	if node == null:
		return null
	return node.find_child("Art", true, false) as MeshInstance3D


func _quad_size(node: Node3D) -> Vector2:
	var art: MeshInstance3D = _art_of(node)
	if art == null or art.mesh == null:
		return Vector2.ZERO
	if art.mesh is QuadMesh:
		return (art.mesh as QuadMesh).size
	var aabb: AABB = art.mesh.get_aabb()
	return Vector2(aabb.size.x, aabb.size.y)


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
	_check(main._props != null, "main.tscn 创建了布景根节点 _props")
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
		for rtype in ["battle", "treasure", "shop", "boss"]:
			var own := "res://assets/backgrounds/%s_%s.jpg" % [String(theme["id"]), rtype]
			_check(ResourceLoader.exists(own), "房型原画母版保留：%s" % own)
	_check(main._load_backdrop_tex("res://assets/backgrounds/not_exist.jpg") == null, "不存在的底图返回 null（走回退分支）")

	# ---------- 2) 25 张手绘道具立牌（透明底 PNG） ----------
	_check(RoomProps.THEMES.size() == 5 and RoomProps.KINDS.size() == 5, "RoomProps 5 大层 × 5 种手绘立牌")
	for tid in THEMES:
		for kind in KINDS:
			var p: String = "res://assets/props/%s_%s.png" % [tid, kind]
			_check(ResourceLoader.exists(p), "手绘立牌素材存在：%s" % p)
			var tex2 = load(p)
			_check(tex2 is Texture2D, "手绘立牌可加载：%s" % p)
			if tex2 is Texture2D:
				var img: Image = (tex2 as Texture2D).get_image()
				var ok_alpha: bool = img != null and img.get_pixel(0, 0).a < 0.05 and img.get_pixel(img.get_width() - 1, 0).a < 0.05
				_check(ok_alpha, "手绘立牌四角透明：%s (%dx%d)" % [p, (tex2 as Texture2D).get_width(), (tex2 as Texture2D).get_height()])
				# 画面里确实有内容（抽样检查不透明像素）
				var solid := false
				if img != null:
					for yy in range(8, img.get_height(), maxi(1, img.get_height() / 12)):
						for xx in range(8, img.get_width(), maxi(1, img.get_width() / 12)):
							if img.get_pixel(xx, yy).a > 0.6:
								solid = true
								break
						if solid:
							break
				_check(solid, "手绘立牌有主体内容：%s" % p)
	# 缺失素材回退：清空主题里不存在的素材应返回 null，不会崩
	var rp = RoomProps.new()
	_check(rp._prop_tex("no_such_theme", "pillar") == null, "不存在的立牌素材返回 null")
	rp.free()

	# ---------- 3) RoomProps 配色与比例基准 ----------
	_check(is_equal_approx(RoomProps.HERO_H, 2.35), "立牌布景按主角 2.35m 校准高度")
	for theme in WorldData.THEMES:
		var tid: String = String(theme["id"])
		_check(RoomProps.PALETTES.has(tid), "大层配色存在：%s" % tid)
		var pal: Dictionary = RoomProps.PALETTES.get(tid, {})
		var all_ok := true
		for k in PAL_KEYS:
			if not pal.has(k) or not (pal[k] is Color):
				all_ok = false
		_check(all_ok, "大层 %s 配色字段齐全（%d 项）" % [tid, PAL_KEYS.size()])
	_check(RoomProps.PALETTES["kingdom"]["stone"] != RoomProps.PALETTES["demon"]["stone"], "不同大层的氛围主色不同")

	# ---------- 4) 冷启动（武器选择界面）：王国战斗房底图 + 手绘柱廊 ----------
	_check(main._backdrop.visible, "武器选择界面背景板可见")
	_check(main._backdrop_path_now == "res://assets/backgrounds/kingdom_battle.jpg", "武器选择界面用王国战斗房 2D 底图")
	_check(not main.floor_mesh.visible, "2D 底图启用时 3D 地砖网格隐藏")
	_check(main._wall_visuals.size() == 8 and not main._wall_visuals[0].visible, "2D 底图启用时 3D 墙体网格隐藏（碰撞体保留）")
	_check(main._props.visible and main._props.feature == "pillars", "冷启动即生成战斗房柱廊（pillars）")
	_check(main._props.prop_count("pillar") == 4, "战斗房柱廊 4 根石柱（实际 %d）" % main._props.prop_count("pillar"))
	_check(main._props.prop_count("brazier") == 2, "战斗房 2 个火盆（实际 %d）" % main._props.prop_count("brazier"))
	_check(main._props.obstacle_points().size() == 6, "柱廊 4 柱 + 2 火盆登记为刷怪/岩石避让点")
	_check(main._backdrop_mat is ShaderMaterial and main._backdrop_mat.shader != null and main._backdrop_mat.shader.resource_path.ends_with("handdrawn_backdrop.gdshader"), "2D 底图用手绘底图 shader（1:1 采样 + 轻度锐化）")
	var lay: Dictionary = main.BACKDROP_LAYOUT.get("battle", {})
	_check(is_equal_approx(float(lay.get("scale", 0.0)), 1.0) and is_equal_approx(float(lay.get("top", -1.0)), 0.0), "2D 底图 1:1 铺满全屏（不放大拉伸，避免发糊）")
	_check(main._vignette_layer != null and main._vignette_layer.visible and main._vignette_layer.layer == 0, "屏幕暗角存在且位于 3D 之上、HUD 之下")
	var p1: Node3D = main._props.find_child("Pillar1", true, false) as Node3D
	if p1 != null:
		var p1_art: MeshInstance3D = _art_of(p1)
		_check(p1_art != null and p1_art.material_override == null and p1_art.mesh is QuadMesh, "石柱是手绘立牌 QuadMesh")
		if p1_art != null and p1_art.mesh is QuadMesh:
			var p1_mat: ShaderMaterial = (p1_art.mesh as QuadMesh).material as ShaderMaterial
			_check(p1_mat != null and p1_mat.shader != null and p1_mat.shader.resource_path.ends_with("handdrawn_prop.gdshader"), "石柱立牌使用手绘广告牌 shader")
			var p1_tex = p1_mat.get_shader_parameter("albedo_tex") if p1_mat != null else null
			_check(p1_tex is Texture2D and String((p1_tex as Texture2D).resource_path).ends_with("kingdom_pillar.png"), "石柱用的是王国大层专属手绘立牌素材")

	# ---------- 5) 大房间 / 相机 / 可见区域 ----------
	_check(main.ARENA.size.x >= 35.0 and main.ARENA.size.y >= 18.5, "房间放大到 36×19（实际 %.1f×%.1f）" % [main.ARENA.size.x, main.ARENA.size.y])
	_check(is_equal_approx(main.camera.rotation_degrees.x, -58.0) and is_equal_approx(main.camera.fov, 46.0), "相机保持 -58° 斜俯视 / fov 46")
	_check(main._cam_base.y > 20.0 and main._cam_base.z > 12.5, "相机随房间等比拉远（H=%.1f, Z=%.1f）" % [main._cam_base.y, main._cam_base.z])
	_check(main._visible_half_width(0.0) > 18.0, "场地中心可见半宽 > 18m（36m 宽房间放得下）")
	var door_ok := true
	for dir in main.DOOR_POS.keys():
		var dp: Vector3 = main.DOOR_POS[dir]
		if absf(dp.x) > main.ARENA.end.x or absf(dp.z) > main.ARENA.end.y:
			door_ok = false
		var ep: Vector3 = main.DOOR_ENTER_POS[dir]
		if absf(ep.x) > main.ARENA.end.x or absf(ep.z) > main.ARENA.end.y:
			door_ok = false
	_check(door_ok, "四扇门与进房站位都在放大后的房间内")
	var dw: Vector2 = main.camera.unproject_position(main.DOOR_POS["W"])
	var de: Vector2 = main.camera.unproject_position(main.DOOR_POS["E"])
	_check(dw.x > 40.0 and de.x < 1240.0, "左右两侧石门完整落在屏幕内（W.x=%.0f / E.x=%.0f）" % [dw.x, de.x])
	var near_clamp: Vector3 = main._clamp_xz(Vector3(100.0, 0.0, 9.0))
	_check(absf(near_clamp.x) < 17.3 and absf(near_clamp.x) <= main._visible_half_width(near_clamp.z), "靠近屏幕下方的角落按可见梯形收窄（x=%.1f）" % near_clamp.x)
	var far_clamp: Vector3 = main._clamp_xz(Vector3(-100.0, 0.0, -8.0))
	_check(absf(far_clamp.x) > 17.0 and absf(far_clamp.x) <= 17.3, "远处可见更宽、钳制在场地边界（x=%.1f）" % far_clamp.x)
	var rand_ok := true
	for i in 60:
		var q: Vector2 = main._random_arena_point(1.5)
		if q.x < main.ARENA.position.x or q.x > main.ARENA.end.x or q.y < main.ARENA.position.y or q.y > main.ARENA.end.y:
			rand_ok = false
		if absf(q.x) > main._visible_half_width(q.y) - 0.5:
			rand_ok = false
	_check(rand_ok, "随机刷怪/岩石点都在场地矩形与相机可见梯形内（60 次抽样）")

	# ---------- 6) 正式开局：镜头跟随视差 + 5 个大层逐个进 起点/战斗/宝箱/商店/BOSS 房 ----------
	main._on_weapon_chosen("sword")
	for i in 8:
		await physics_frame
	_check(main.player != null, "选择武器后玩家已生成")
	main.player.position = Vector3(16.0, 0.0, 0.0)
	for i in 40:
		main._process(0.05)
	_check(main.camera.position.x > main._cam_base.x + 0.5, "镜头跟随主角产生横向视差（camera.x=%.2f）" % (main.camera.position.x - main._cam_base.x))
	_check(main._backdrop.get_parent() == main.camera, "2D 底图挂在相机下保持全屏固定（与 3D 立牌形成视差）")
	var feat_count := {"pillars": 0, "chest": 0, "stall": 0, "gate": 0}
	for li in WorldData.THEMES.size():
		var theme: Dictionary = WorldData.THEMES[li]
		var tid: String = String(theme["id"])
		main.floor_num = li * WorldData.SUBFLOORS_PER_LAYER + 1
		main._build_floor()
		for i in 3:
			await physics_frame
		_check(main._backdrop_path_now == "res://assets/backgrounds/%s_battle.jpg" % tid, "第 %d 大层起点房 → %s_battle.jpg" % [li + 1, tid])
		_check(main._props.feature == "pillars" and main._props.visible, "第 %d 大层起点房布景 = pillars" % [li + 1])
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
			_check(main._backdrop_mat.get_shader_parameter("tint") == main.backdrop_tint_for(rtype), "第 %d 大层 %s 房 → 底图氛围色正确" % [li + 1, rtype])
			var want_feat: String = EXPECT_FEATURE[rtype]
			_check(main._props.visible and main._props.feature == want_feat, "第 %d 大层 %s 房 → 布景 %s" % [li + 1, rtype, want_feat])
			_check(main._props.theme_id == tid, "第 %d 大层 %s 房布景主题 = %s" % [li + 1, rtype, tid])
			_check(main._props.prop_count("pillar") == 4, "第 %d 大层 %s 房有 4 根手绘石柱" % [li + 1, rtype])
			_check(main._props.get_child_count() > 0, "第 %d 大层 %s 房布景节点已生成" % [li + 1, rtype])
			feat_count[want_feat] = int(feat_count.get(want_feat, 0)) + 1
			match rtype:
				"battle":
					_check(main._props.prop_count("brazier") == 2, "第 %d 大层战斗房 2 个火盆" % [li + 1])
					_check(main._props.main_building() == null, "第 %d 大层战斗房无额外主建筑（主建筑=柱廊）" % [li + 1])
				"treasure":
					var chest: Node3D = main._props.main_building()
					_check(chest != null and chest.name == "Chest", "第 %d 大层宝箱房生成手绘宝箱 Chest" % [li + 1])
					if chest != null:
						var cs: Vector2 = _quad_size(chest)
						_check(is_equal_approx(cs.y, 2.6) and cs.x > 2.5 and cs.x < 3.2, "第 %d 大层宝箱立牌 %.2f×%.2fm（含石台，和主角 2.35m 比例合适）" % [li + 1, cs.x, cs.y])
						var cq: QuadMesh = _art_of(chest).mesh as QuadMesh
						var cm: ShaderMaterial = cq.material as ShaderMaterial if cq != null else null
						var ctex = cm.get_shader_parameter("albedo_tex") if cm != null else null
						_check(ctex is Texture2D and String((ctex as Texture2D).resource_path).ends_with("%s_chest.png" % tid), "第 %d 大层宝箱用 %s_chest.png 手绘立牌" % [li + 1, tid])
					_check(main._props.prop_count("brazier") == 2, "第 %d 大层宝箱房 2 个金火盆" % [li + 1])
				"shop":
					var stall: Node3D = main._props.main_building()
					_check(stall != null and stall.name == "Stall", "第 %d 大层商店房生成手绘摊位 Stall" % [li + 1])
					if stall != null:
						var ss: Vector2 = _quad_size(stall)
						_check(is_equal_approx(ss.y, 4.0) and ss.x > 5.0 and ss.x < 6.0, "第 %d 大层摊位立牌 %.2f×%.2fm 与主角比例合适" % [li + 1, ss.x, ss.y])
					# 有北门时摊位向右让开，不挡住北门
					if stall != null:
						if main._doors.has("N"):
							_check(is_equal_approx(stall.position.x, 5.0), "第 %d 大层商店房有北门 → 摊位右移 5.0 避让 (x=%.1f)" % [li + 1, stall.position.x])
						else:
							_check(is_zero_approx(stall.position.x), "第 %d 大层商店房无北门 → 摊位居中" % [li + 1])
				"boss":
					var gate: Node3D = main._props.main_building()
					_check(gate != null and gate.name == "BossGate", "第 %d 大层 BOSS 房生成手绘巨门 BossGate" % [li + 1])
					if gate != null:
						var gs: Vector2 = _quad_size(gate)
						_check(is_equal_approx(gs.y, 5.4) and gs.x > 3.2 and gs.x < 4.0, "第 %d 大层 BOSS 巨门立牌 %.2f×%.2fm 是主角约 2.3 倍高" % [li + 1, gs.x, gs.y])
					_check(main._props.prop_count("brazier") == 2, "第 %d 大层 BOSS 房 2 个大号火盆" % [li + 1])
			_check(not main.floor_mesh.visible and not main._wall_visuals[0].visible, "第 %d 大层 2D 底图启用、3D 地砖/墙体保持隐藏" % [li + 1])
	for k in feat_count.keys():
		_check(int(feat_count[k]) == 5, "%s 布景在 5 个大层都生成过（%d/5）" % [k, int(feat_count[k])])

	# ---------- 7) 商店北门避让单独验证 ----------
	main._props.apply("kingdom", "shop", false)
	_check(is_zero_approx((main._props.find_child("Stall", true, false) as Node3D).position.x), "商店无北门 → 摊位 x=0")
	main._props.apply("kingdom", "shop", true)
	_check(is_equal_approx((main._props.find_child("Stall", true, false) as Node3D).position.x, 5.0), "商店有北门 → 摊位 x=5.0 避让")

	# ---------- 8) 缺图回退 ----------
	_check(main._apply_room_backdrop({"id": "no_such_theme"}, "battle") == false, "找不到底图时 _apply_room_backdrop 返回 false")
	_check(not main._backdrop.visible and main.floor_mesh.visible and main._wall_visuals[0].visible, "缺图时退回 3D 地砖 + 墙体（可见）")
	_check(not main._props.visible and main._props.get_child_count() == 0, "缺图时布景隐藏并清空")
	_check(not main._vignette_layer.visible, "缺图回退时暗角隐藏")
	_check(main._apply_room_backdrop(WorldData.THEMES[0], "battle") == true and main._backdrop.visible and not main.floor_mesh.visible, "恢复有图房间后重新启用 2D 底图")
	_check(main._props.visible and main._props.feature == "pillars" and main._props.get_child_count() > 0, "恢复有图房间后重新生成布景")
	_check(main._vignette_layer.visible, "恢复有图房间后暗角重新显示")

	SaveData.delete_save()
	print("美术自检结果（2D 底图 + 手绘立牌 + 36×19 大房间）：%d 项通过，%d 项失败" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)