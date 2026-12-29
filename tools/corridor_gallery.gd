extends SceneTree
## 走廊实机截图与核对：5 大层各进一次回廊，途中截图到 %TEMP%/ember_corridors/corridor_<theme>.png
## 用法（需要显示/虚拟显示）：godot --path . -s res://tools/corridor_gallery.gd

const WorldDataScript = preload("res://scripts/world_data.gd")
const LAYERS := ["kingdom", "elf", "dwarf", "witch", "demon"]


func _initialize() -> void:
	_run.call_deferred()


func _shot(out_dir: String, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file_name + ".png"))
	print("CORRIDOR SHOT %s" % file_name)


func _run() -> void:
	var SaveData = load("res://scripts/save_data.gd")
	SaveData.path = "user://corridor_save.json"
	SaveData.delete_save()
	await process_frame
	var tmp_env: String = OS.get_environment("TEMP")
	var out_dir: String = tmp_env.path_join("ember_corridors") if tmp_env != "" else ProjectSettings.globalize_path("user://ember_corridors")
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
	for li in LAYERS.size():
		var layer: int = li + 1
		main.floor_num = layer * WorldDataScript.SUBFLOORS_PER_LAYER
		main._build_floor()
		for i in 5:
			await physics_frame
		player._invuln = 999.0
		var dir: String = main.dungeon.neighbors(main.current_cell)[0]
		var nxt: Vector2i = main.current_cell + main.dungeon.DIRS[dir]
		main._start_corridor(dir, nxt)
		for i in 55:
			await physics_frame
		await _shot(out_dir, "corridor_" + LAYERS[li])
		var feat: String = String(main._props.feature)
		var ok: bool = main._corridor_active and feat == "corridor" and String(main._props.theme_id) == LAYERS[li] and main._props.prop_count >= 10 and player.auto_walk and player.position.z < 1.5
		if ok:
			passed += 1
		print("CORRIDOR CHECK layer%d %s dir=%s z=%.2f props=%d %s" % [layer, LAYERS[li], dir, player.position.z, main._props.prop_count, "OK" if ok else "MISMATCH"])
	print("CORRIDOR GALLERY: %d/%d passed" % [passed, LAYERS.size()])
	SaveData.delete_save()
	quit()
