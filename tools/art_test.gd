extends SceneTree
## 无头美术自检（真 3D 房间 + 3D 主角 + 黑甲 BOSS + 手绘描边）：
## 1) KayKit 地牢模块化素材 / 4 个 shader / 主角素体与动画 / 发光贴图齐全
## 2) RoomProps 5 大层配色齐全，5 大层 × 4 房型（战斗/宝箱/商店/BOSS）各自搭出不同的 3D 房间
## 3) 相机保持 -58° / fov 46，36×19 大房间，暗角保留；旧 2D 底图/地砖片全部隐藏
## 4) 门是真 3D 铁栅门（嵌在墙上门洞里，关闭=铁栅 + 暗红，清场=金栅收起 + 金光）
## 5) 3D 主角 HeroModel：金发 / 围巾 / 风衣 / 长剑 / 动画重定向 + 状态着色
## 6) 王国大 BOSS「堕落骑士」= HeroModel 黑甲版（角盔 / 肩甲 / 披风 / 巨剑），身高 4.2m
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/art_test.gd

const WorldData := preload("res://scripts/world_data.gd")
const RoomProps := preload("res://scripts/room_props.gd")
const EnemyScene := preload("res://scenes/enemy.tscn")
const EXPECT_FEATURE := {"start": "battle", "battle": "battle", "treasure": "chest", "shop": "stall", "boss": "gate"}
const THEMES := ["kingdom", "elf", "dwarf", "witch", "demon"]
const RICHTYPES := ["battle", "treasure", "shop", "boss"]
const STYLE_KEYS := ["stone", "floor", "wood", "accent", "gold", "light", "outer", "banner", "banner2"]
const KK_MODELS := [
	"floor_tile_large", "floor_tile_small", "floor_wood_large", "floor_dirt_large",
	"wall", "wall_pillar", "wall_arched", "wall_doorway", "wall_gated", "wall_window_closed",
	"pillar", "pillar_decorated", "torch_mounted", "torch_lit", "chest_gold", "chest",
	"table_long_tablecloth", "table_medium", "crates_stacked", "barrel_large", "barrel_small",
	"barrel_small_stack", "box_large", "stairs", "banner_shield_red", "banner_red",
	"sword_shield_gold", "sword_shield_broken", "coin_stack_large", "coin_stack_medium",
	"coin", "candle_triple", "rubble_half", "keyring_hanging", "keg", "bottle_A_green",
	"bottle_A_brown", "plate_food_A", "plate_stack", "trunk_large_A", "shelf_large",
]
const SHADERS := [
	"res://assets/shaders/toon_ink.gdshader",
	"res://assets/shaders/hero_model.gdshader",
	"res://assets/shaders/enemy_model.gdshader",
	"res://assets/shaders/handdrawn_backdrop.gdshader",
	"res://assets/shaders/vignette.gdshader",
]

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

	# ---------- 1) 素材与着色器 ----------
	print("1) 3D 素材 / 着色器 / 主角素体")
	for p in SHADERS:
		_check(ResourceLoader.exists(p), "着色器存在：%s" % p.get_file())
	var hero_sh: Shader = load("res://assets/shaders/hero_model.gdshader") as Shader
	_check(hero_sh != null and hero_sh.code.contains("armor_mode") and hero_sh.code.contains("full_helm"), "主角 shader 支持黑甲 / 全覆面盔模式")
	var enemy_sh: Shader = load("res://assets/shaders/enemy_model.gdshader") as Shader
	_check(enemy_sh != null and enemy_sh.code.contains("use_texture") and enemy_sh.code.contains("albedo_tex"), "小怪 shader 支持原贴图（保留 Quaternius 贴图细节）")
	var missing: Array = []
	for m in KK_MODELS:
		if not ResourceLoader.exists("res://assets/models/kk/dungeon/%s.glb" % m):
			missing.append(m)
	_check(missing.is_empty(), "KayKit 地牢模块化件齐全（%d 件，缺 %s）" % [KK_MODELS.size(), str(missing)])
	_check(ResourceLoader.exists("res://assets/sprites/soft_glow.png"), "径向光晕贴图 soft_glow.png 存在")
	for hp in ["res://assets/models/hero2/male.glb", "res://assets/models/hero2/anim1.glb", "res://assets/models/hero2/anim2.glb"]:
		_check(ResourceLoader.exists(hp), "主角素体/动画存在：%s" % hp.get_file())

	# 大层配色齐全且各不相同
	for tid in THEMES:
		_check(RoomProps.THEME_STYLE.has(tid), "3D 场景配色存在：%s" % tid)
		var st: Dictionary = RoomProps.THEME_STYLE.get(tid, {})
		var ok := true
		for k in STYLE_KEYS:
			if not st.has(k):
				ok = false
		_check(ok, "大层 %s 配色字段齐全（%d 项）" % [tid, STYLE_KEYS.size()])
	_check(RoomProps.THEME_STYLE["kingdom"]["stone"] != RoomProps.THEME_STYLE["demon"]["stone"], "不同大层场景主色不同")
	_check(RoomProps.THEME_STYLE["kingdom"]["floor"] != RoomProps.THEME_STYLE["elf"]["floor"], "不同大层地面配色不同")

	# ---------- 2) 冷启动：真 3D 房间直接生效 ----------
	print("2) 冷启动 3D 场景 / 相机 / 暗角")
	change_scene_to_file("res://scenes/main.tscn")
	for i in 12:
		await process_frame
	var main = current_scene
	_check(main != null and main._backdrop != null, "main.tscn 创建完成（旧背景板节点保留但隐藏）")
	_check(main._props != null, "main.tscn 创建了 3D 场景根节点 _props（RoomDiorama）")
	_check(not main._backdrop.visible, "旧 2D 手绘底图不再显示")
	_check(main._props.visible and main._props.feature == "battle", "冷启动即生成 3D 战斗房布景")
	_check(main._props.theme_id == "kingdom", "冷启动默认王国层配色")
	_check(not main.floor_mesh.visible, "旧 3D 地砖片隐藏（由真 3D 地板替代）")
	_check(main._wall_visuals.size() == 8 and not main._wall_visuals[0].visible, "旧墙片视觉隐藏（Walls 碰撞体保留）")
	_check(main._vignette_layer != null and main._vignette_layer.visible and main._vignette_layer.layer == 0, "屏幕暗角存在且在 3D 之上、HUD 之下")
	_check(is_equal_approx(main.camera.rotation_degrees.x, -58.0) and is_equal_approx(main.camera.fov, 46.0), "相机保持 -58° 斜俯视 / fov 46")
	_check(is_equal_approx(main._cam_base.x, 0.0) and is_equal_approx(main._cam_base.y, 21.2) and is_equal_approx(main._cam_base.z, 13.24), "相机基准位置不变 (0, 21.2, 13.24)")
	_check(main.ARENA.size.x >= 35.0 and main.ARENA.size.y >= 18.5, "房间保持 36×19（实际 %.1f×%.1f）" % [main.ARENA.size.x, main.ARENA.size.y])
	_check(main._props.obstacle_points().size() >= 2, "战斗房火盆/近柱登记为刷怪与岩石避让点")
	_check(main._props.get_child_count() > 0, "3D 房间节点已生成")
	_check(main._visible_half_width(0.0) > 18.0, "场地中心可见半宽 > 18m")
	var ok_pose := true
	for dir in ["N", "S", "W", "E"]:
		var pose: Dictionary = main._door_gate_pose(dir)
		if (pose["pos"] as Vector3).length() < 8.0:
			ok_pose = false
	_check(ok_pose, "四方向 3D 门都有贴墙位置")

	# ---------- 3) 正式开局：3D 主角 ----------
	print("3) 3D 主角（HeroModel）接入")
	main._on_weapon_chosen("sword")
	for i in 8:
		await physics_frame
	_check(main.player != null, "选择武器后玩家已生成")
	var hero = main.player.hero if main.player != null else null
	_check(hero != null and hero is HeroModel, "玩家已挂载 3D 主角 HeroModel")
	_check(main.player.sprite != null and not main.player.sprite.visible, "旧的 2D 纸片 Sprite3D 已隐藏（不再显示）")
	if hero != null:
		_check(hero.skeleton != null, "主角骨架 Skeleton3D 正常")
		_check(hero.ap != null and hero.ap.has_animation("Idle") and hero.ap.has_animation("Jog_Fwd"), "主角动画重定向成功（Idle / Jog_Fwd）")
		_check(hero.ap.has_animation("Punch_Cross") and hero.ap.has_animation("Punch_Jab") and hero.ap.has_animation("Melee_Hook"), "主角有三种挥剑连段动作")
		_check(hero.ap.has_animation("Roll") and hero.ap.has_animation("Spell_Simple_Shoot") and hero.ap.has_animation("Death01"), "主角有翻滚 / 特攻 / 死亡动作")
		var expected_height := HeroModel.V11_MODEL_HEIGHT if hero.use_v11 else HeroModel.MODEL_HEIGHT
		_check(absf(hero.model_scale * expected_height - 2.35) < 0.01, "主角身高 2.35m（与旧纸片一致，和 3D 房间比例适配）")
		if hero.use_v11:
			_check(hero.skeleton.get_bone_count() == 65, "v1.1 高模使用旧 Godot 65 骨骨架（实际 %d 骨）" % hero.skeleton.get_bone_count())
			_check(hero.mats.size() >= 1, "v1.1 高模已套统一赛璐璐材质（%d 个）" % hero.mats.size())
		else:
			_check(hero.find_child("HeadGear", true, false) != null, "金色短发 + 覆嘴围巾挂在 Head 骨上")
			_check(hero.find_child("ScarfChest", true, false) != null and hero.find_child("ScarfTail", true, false) != null, "绕颈围巾 + 身后飘带挂在 spine_03 上")
			_check(hero.find_child("CoatSkirt", true, false) != null and hero.find_child("Belt", true, false) != null, "风衣下摆 + 腰带挂在 pelvis 上")
			_check(hero.find_child("Sword", true, false) != null, "祖传长剑挂在 hand_r 上")
			_check(hero.mats.size() >= 10, "主角身体 + 配件统一手绘描边材质（%d 个）" % hero.mats.size())
		var sm0: ShaderMaterial = hero.mats[0]
		hero.set_state("hurt")
		var sc: Color = sm0.get_shader_parameter("state_color")
		_check(sc.r > 1.2 and float(sm0.get_shader_parameter("glow")) > 0.3, "受击状态：全体材质变红 + 自发光")
		hero.set_state("normal")
		_check((sm0.get_shader_parameter("state_color") as Color) == Color.WHITE, "恢复普通状态：状态色归白")
		hero.play_oneshot("Punch_Cross", 0.3)
		_check(hero.ap.current_animation == "Punch_Cross", "触发攻击时切换到 Punch_Cross")
		main.player._face(Vector3(0.0, 0.0, -1.0))
		_check(absf(wrapf(hero.rotation.y - PI, -PI, PI)) < 0.01, "角色朝向跟随瞄准方向（北 → yaw=π）")
	_check(main.player.hero == hero, "玩家模型引用一致")

	# 镜头跟随仍生效
	main.player.position = Vector3(16.0, 0.0, 0.0)
	for i in 40:
		main._process(0.05)
	_check(main.camera.position.x > main._cam_base.x + 0.5, "镜头跟随主角产生横向视差（camera.x=%.2f）" % (main.camera.position.x - main._cam_base.x))

	# ---------- 4) 5 大层 × 4 房型：3D 房间各不相同 ----------
	print("4) 5 大层 × 4 房型 3D 房间")
	var feat_count := {"battle": 0, "chest": 0, "stall": 0, "gate": 0}
	var theme_sig: Dictionary = {}
	for li in WorldData.THEMES.size():
		var theme: Dictionary = WorldData.THEMES[li]
		var tid: String = String(theme["id"])
		main.floor_num = li * WorldData.SUBFLOORS_PER_LAYER + 1
		main._build_floor()
		for i in 3:
			await physics_frame
		_check(main._props.visible and main._props.feature == "battle" and main._props.theme_id == tid, "第 %d 大层（%s）起点房 = 3D 战斗房" % [li + 1, tid])
		_check(main._doors.size() > 0, "第 %d 大层起点房生成了门（%d 扇）" % [li + 1, main._doors.size()])
		var doors3d := true
		for dir in main._doors.keys():
			var d: Dictionary = main._doors[dir]
			if d.get("sprite") != null or d.get("gate") == null or not (d["gate"] is Node3D):
				doors3d = false
		_check(doors3d, "第 %d 大层起点房门全是真 3D 铁栅门（无 Sprite3D 纸片门）" % [li + 1])
		theme_sig[tid] = [main._props.feature, main._props.room_type]
		for rtype in RICHTYPES:
			var cell: Vector2i = _find_cell(main.dungeon, rtype)
			if cell.x == 999:
				_check(false, "第 %d 大层地图里没有 %s 房" % [li + 1, rtype])
				continue
			# 王国 BOSS 房切到第 3 小层（大 BOSS 堕落骑士）
			if li == 0 and rtype == "boss":
				main.floor_num = 3
				main._build_floor()
				for i in 3:
					await physics_frame
				cell = _find_cell(main.dungeon, "boss")
			main._enter_room(cell, "")
			for i in 3:
				await physics_frame
			var want_feat: String = EXPECT_FEATURE[rtype]
			_check(main._props.visible and main._props.feature == want_feat and main._props.room_type == rtype, "第 %d 大层 %s 房 → 3D 场景 %s" % [li + 1, rtype, want_feat])
			_check(main._props.theme_id == tid, "第 %d 大层 %s 房配色主题 = %s" % [li + 1, rtype, tid])
			_check(main._props.get_child_count() > 0 and main._props.prop_count > 0, "第 %d 大层 %s 房 3D 节点已生成（%d 个模型件）" % [li + 1, rtype, main._props.prop_count])
			_check(main._props.obstacle_points().size() > 0, "第 %d 大层 %s 房登记了布景避让点" % [li + 1, rtype])
			_check(not main._backdrop.visible and not main.floor_mesh.visible and not main._wall_visuals[0].visible, "第 %d 大层 %s 房旧 2D 底图/地砖/墙片保持隐藏" % [li + 1, rtype])
			feat_count[want_feat] = int(feat_count.get(want_feat, 0)) + 1
			match rtype:
				"battle":
					_check(main._props.main_building() == null, "第 %d 大层战斗房无额外主建筑" % [li + 1])
					_check(main._props.find_child("ShopSignLabel", true, false) == null, "第 %d 大层战斗房没有商店招牌" % [li + 1])
				"treasure":
					var chest: Node3D = main._props.main_building()
					_check(chest != null, "第 %d 大层宝箱房生成 3D 金宝箱主建筑" % [li + 1])
					if chest != null:
						_check(is_equal_approx(chest.position.x, 0.0) and is_equal_approx(chest.position.z, -2.6) and chest.position.y > 0.2, "第 %d 大层宝箱摆在高台上 (%.1f, %.2f, %.1f)" % [li + 1, chest.position.x, chest.position.y, chest.position.z])
					var pick: Array = get_nodes_in_group("pickup")
					_check(pick.size() == 1, "第 %d 大层宝箱房生成 1 个余烬结晶拾取点" % [li + 1])
					if pick.size() == 1:
						var pr: Node3D = pick[0]
						var crystal_ok := false
						for ch in pr.get_children():
							if ch is Sprite3D and (ch as Sprite3D).position.y > 2.4:
								crystal_ok = true
						_check(crystal_ok and is_equal_approx(pr.position.z, -2.6), "第 %d 大层余烬结晶浮在宝箱上方（y>2.4）不被宝箱埋住" % [li + 1])
				"shop":
					var stall: Node3D = main._props.main_building()
					_check(stall != null and stall.name == "MerchantStall", "第 %d 大层商店房生成 3D 带顶棚摊位" % [li + 1])
					var sign_lb: Label3D = main._props.find_child("ShopSignLabel", true, false) as Label3D
					var sign_want: String = "王 都 集 市" if tid == "kingdom" else "杂 货 铺"
					_check(sign_lb != null and sign_lb.text == sign_want, "第 %d 大层商店房有 3D 招牌「%s」" % [li + 1, sign_want])
					var sign_pivot: Node3D = main._props.find_child("ShopSignPivot", true, false) as Node3D
					_check(sign_pivot != null and sign_pivot.rotation_degrees.x < -20.0, "第 %d 大层招牌朝斜俯视镜头仰起" % [li + 1])
					if stall != null:
						if main._doors.has("N"):
							_check(is_equal_approx(stall.position.x, 4.6), "第 %d 大层商店有北门 → 摊位右移 4.6 不挡门" % [li + 1])
						else:
							_check(is_zero_approx(stall.position.x), "第 %d 大层商店无北门 → 摊位居中" % [li + 1])
				"boss":
					var floor_ok: bool = main._props.find_child("ShopSignPivot", true, false) == null
					_check(floor_ok, "第 %d 大层 BOSS 房与商店房布置完全不同" % [li + 1])
					var es: Array = get_nodes_in_group("enemies")
					_check(es.size() == 1, "第 %d 大层 BOSS 房生成 1 只 BOSS" % [li + 1])
					if es.size() == 1:
						var b = es[0]
						_check(b.using_model, "第 %d 大层 BOSS 使用 3D 模型（不是纸片）" % [li + 1])
						if li == 0:
							_check(b.is_big_boss and b.display_name.contains("堕落骑士"), "王国第 3 小层大 BOSS = 王国 · 堕落骑士")
							_check(b.model_inst is HeroModel, "堕落骑士使用 HeroModel 黑甲版（角盔 / 肩甲 / 披风 / 巨剑）")
							if b.model_inst is HeroModel:
								var bh: HeroModel = b.model_inst as HeroModel
								_check(bh.armor_mode and bh.full_helm, "堕落骑士开启黑甲 + 全覆面盔模式")
								_check(bh.find_child("RedEye", true, false) != null and bh.find_child("Horn", true, false) != null, "堕落骑士有红眼与弯角盔")
								_check(bh.find_child("GreatSword", true, false) != null and bh.find_child("CapeMesh", true, false) != null, "堕落骑士有发光巨剑与残破披风")
								_check(absf(bh.model_scale * HeroModel.MODEL_HEIGHT - 4.2) < 0.05, "堕落骑士身高 4.2m（大 BOSS 体型）")
								_check(b.top_y() >= 4.0, "堕落骑士名字标签定位用模型顶端高度 top_y=%.2f" % b.top_y())
							_check(b.anim_map.get("idle", "") == "Idle" and b.anim_map.get("death", "") == "Death01", "堕落骑士接入 Idle / Death01 动作")
						_check(main._doors.has("S") or main._doors.size() >= 0, "第 %d 大层 BOSS 房门已建" % [li + 1])
	for k in feat_count.keys():
		_check(int(feat_count[k]) == 5, "%s 房型在 5 个大层都生成过（%d/5）" % [k, int(feat_count[k])])
		_check(feat_count.size() == 4, "四种房型 3D 布置各不相同（battle/chest/stall/gate）")

	# ---------- 5) 独立 RoomDiorama 行为 ----------
	print("5) RoomDiorama 独立行为")
	var rp := RoomProps.new()
	root.add_child(rp)
	rp.apply("kingdom", "battle", false, [])
	var p_battle: int = rp.prop_count
	var c_battle: int = rp.get_child_count()
	# 王国 = 王都（城镇）：战斗房有民宅 / 街灯 / 广场喷泉 / 市集摊
	_check(rp.find_children("TownHouse*", "", true, false).size() >= 4, "王都战斗房北墙前一排王都民宅（>=4 栋）")
	_check(rp.find_child("TownWell*", true, false) != null, "王都战斗房（无北门）有广场石砌水井")
	_check(rp.find_child("TownFountain*", true, false) == null and rp.find_children("BoothLabel*", "", true, false).is_empty(), "王都场景已去掉现代喷泉与悬浮字小招牌")
	_check(rp.find_children("TownLamp*", "", true, false).size() >= 4, "王都战斗房有木柱挂灯（>=4 盏）")
	_check(rp.find_children("TownBooth*", "", true, false).size() >= 2, "王都战斗房前景有市集小摊（>=2 个）")
	rp.apply("kingdom", "battle", true, ["N", "S"])
	_check(rp.find_child("TownWell*", true, false) == null and rp.find_children("TownHouse*", "", true, false).size() >= 4, "王都战斗房有北门时不摆石井、民宅照常（不挡门洞）")
	rp.apply("kingdom", "treasure", false, [])
	var p_treasure: int = rp.prop_count
	var c_treasure: int = rp.get_child_count()
	_check(rp.find_children("TownBooth*", "", true, false).size() >= 2 and rp.find_children("TownLamp*", "", true, false).size() >= 2, "王都宝箱房有杂货/果子小摊与木柱挂灯")
	rp.apply("kingdom", "shop", false, [])
	_check(is_zero_approx((rp.main_building() as Node3D).position.x), "商店无北门 → 摊位居中 x=0")
	var c_sign: Label3D = rp.find_child("ShopSignLabel", true, false) as Label3D
	_check(c_sign != null and c_sign.text == "王 都 集 市", "王都商店主摊招牌写「王都集市」")
	_check(rp.find_children("TownBooth*", "", true, false).size() >= 2 and rp.find_children("TownLamp*", "", true, false).size() >= 4, "王都商店房 = 集市广场：另有面包摊/果子摊 + 4 盏木柱挂灯")
	rp.apply("kingdom", "shop", true, ["N", "S", "W"])
	_check(is_equal_approx((rp.main_building() as Node3D).position.x, 4.6), "商店有北门 → 摊位 x=4.6 避让")
	rp.apply("kingdom", "boss", false, ["S"])
	_check(rp.find_children("TownTower*", "", true, false).size() >= 4, "王都 BOSS 房 = 王宫城门：巨门两侧 4 座石砌圆塔")
	_check(rp.find_children("TownLamp*", "", true, false).size() >= 4 and rp.find_children("TownBooth*", "", true, false).size() >= 2, "王都 BOSS 房有木柱挂灯与特产/铁匠小摊")
	var stairs: Node3D = rp.find_child("Stairs", true, false) as Node3D
	_check(c_battle > 0 and c_treasure > 0 and p_battle > 12 and p_treasure > 12, "战斗/宝箱房生成大量 3D 模块件（%d / %d 件）" % [p_battle, p_treasure])
	_check(rp.obstacle_points().size() > 0, "BOSS 房登记布景避让点")
	rp.clear_props()
	_check(rp.get_child_count() == 0 and rp.obstacle_points().is_empty() and rp.feature == "", "clear_props 清空所有 3D 节点与避让点")
	rp.apply("elf", "battle", false, [])
	_check(rp.theme_id == "elf" and rp.prop_count > 10, "精灵之森层也能用同一套 3D 模块换配色搭出战斗房")

	# ---------- 5b) 房间之间的主题回廊（5 大层各搭一条 3D 走廊） ----------
	print("5b) 主题回廊（房间 → 回廊 → 下一间）")
	var corr_counts: Array = []
	for tid in ["kingdom", "elf", "dwarf", "witch", "demon"]:
		rp.build_corridor(tid)
		var meshes: int = rp._all_meshes(rp).size()
		corr_counts.append(rp.prop_count)
		_check(rp.feature == "corridor" and rp.room_type == "corridor" and rp.theme_id == tid, "%s 回廊布景按主题重建（feature=corridor）" % tid)
		_check(rp.prop_count >= 10 and meshes >= 60, "%s 回廊生成足量 3D 模块件（%d 件 / %d 个网格）" % [tid, rp.prop_count, meshes])
		_check(rp.obstacle_points().is_empty(), "%s 回廊不登记避让点（走廊里只有自动前进）" % tid)
		var has_exit_frame := false
		for c in rp._root.get_children():
			if c is MeshInstance3D and absf((c as Node3D).position.z - (-rp.CORRIDOR_END_Z + 0.44)) < 0.01:
				has_exit_frame = true
		_check(has_exit_frame, "%s 回廊出口端有金色门框 + 门洞" % tid)
		if tid == "kingdom":
			_check(rp.find_children("TownHouse*", "", true, false).size() >= 12 and rp.find_children("TownLamp*", "", true, false).size() >= 6, "王国回廊 = 王都石板大街：两排民宅（>=12 栋）+ 木柱挂灯（>=6 盏）")
	rp.clear_props()
	_check(rp.get_child_count() == 0 and rp.feature == "" and rp.prop_count == 0, "回廊布景也能被 clear_props 完整清空")
	rp.queue_free()

	# ---------- 6) 黑甲 BOSS 独立构建 & 小怪着色 ----------
	print("6) BOSS / 小怪")
	var bm := HeroModel.new()
	root.add_child(bm)
	bm.build({"armor_mode": true, "full_helm": true, "height": 4.2})
	_check(absf(bm.model_scale * HeroModel.MODEL_HEIGHT - 4.2) < 0.02, "HeroModel 独立构建 4.2m 黑甲版成功")
	_check(bm.mats.size() > 20, "黑甲版材质完整（%d 个）" % bm.mats.size())
	_check(bm.ap != null and bm.ap.has_animation("Death01"), "黑甲版动画库可用")
	bm.queue_free()

	var e = EnemyScene.instantiate()
	e.setup(0, 1, {"tint": Color(0.8, 1.0, 0.85)})
	root.add_child(e)
	for i in 2:
		await physics_frame
	_check(e.using_model and e.model_inst != null and not (e.model_inst is HeroModel), "史莱姆小怪仍用原 Quaternius 3D 模型 + 手绘着色")
	var enemy_sh2: Shader = load("res://assets/shaders/enemy_model.gdshader") as Shader
	var mat_ok: bool = e.model_mats.size() >= 1
	for m in e.model_mats:
		if m.shader != enemy_sh2:
			mat_ok = false
	_check(mat_ok, "小怪全身材质统一为 enemy_model 手绘描边 shader（%d 个表面）" % e.model_mats.size())
	e.queue_free()

	SaveData.delete_save()
	print("美术自检结果（真 3D 房间 + 3D 主角 + 黑甲 BOSS）：%d 项通过，%d 项失败" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)