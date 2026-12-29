extends SceneTree
## 美术自检 / 截图工具：把 5 大层 × 4 房型（战斗 / 宝箱 / 商店 / 最终BOSS）的场景背景在游戏里逐个走一遍并截图。
## 用法（项目根目录下，需要开窗口）：
##   godot --path . -s res://tools/scene_gallery.gd
## 输出：系统临时目录 ember_scenes/layer{1..5}_{battle|treasure|shop|boss}.png（1280×720）
## 自检：每间房都会核对 main._scene_key_now 是否为该大层 + 该房型（SCENE CHECK ... OK）。

const WorldDataScript = preload("res://scripts/world_data.gd")
const LAYERS := ["kingdom", "elf", "dwarf", "witch", "demon"]
const ROOMS := ["battle", "treasure", "shop", "boss"]


func _initialize() -> void:
	_run.call_deferred()


func _shot(out_dir: String, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(out_dir.path_join(file_name + ".png"))
	print("SCENE SHOT %s" % file_name)


func _find_cell(dungeon, type_name: String) -> Vector2i:
	for c in dungeon.rooms.keys():
		if dungeon.rooms[c]["type"] == type_name:
			return c
	return Vector2i(999, 999)


func _run() -> void:
	# 使用独立临时存档，不读写玩家真实存档
	var SaveData = load("res://scripts/save_data.gd")
	SaveData.path = "user://gallery_save.json"
	SaveData.delete_save()
	await process_frame
	var out_dir: String = OS.get_environment("TEMP").path_join("ember_scenes")
	DirAccess.make_dir_recursive_absolute(out_dir)

	change_scene_to_file("res://scenes/main.tscn")
	for i in 14:
		await process_frame
	var main = current_scene
	main._on_weapon_chosen("sword")
	for i in 10:
		await process_frame
	var player = main.player
	player._invuln = 999.0

	var passed := 0
	var total := 0
	for li in LAYERS.size():
		var layer: int = li + 1
		main.floor_num = layer * WorldDataScript.SUBFLOORS_PER_LAYER   # 大层最后一小层：BOSS 房是大 BOSS
		main._build_floor()
		for i in 5:
			await physics_frame
		player._invuln = 999.0
		for rtype in ROOMS:
			var cell: Vector2i = _find_cell(main.dungeon, rtype)
			if cell.x == 999:
				continue
			main._enter_room(cell, "")
			player._invuln = 999.0
			for i in 30:
				await physics_frame
			await _shot(out_dir, "layer%d_%s" % [layer, rtype])
			total += 1
			var expect: String = main.scene_key(LAYERS[li], rtype)
			var want_piece: bool = rtype != "battle"
			var ok: bool = main._scene_key_now == expect and main._mural.visible and main.floor_mesh.visible and main._piece.visible == want_piece
			if ok:
				passed += 1
			print("SCENE CHECK layer%d %s -> %s %s" % [layer, rtype, main._scene_key_now, "OK" if ok else "MISMATCH(expect %s)" % expect])

	print("SCENE GALLERY: %d/%d passed" % [passed, total])
	SaveData.delete_save()
	quit()