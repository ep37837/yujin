extends SceneTree
## 稳定性回归：损坏存档备份恢复、完整删除、缺失主角模型安全回退。
var passed := 0
var failed := 0

func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("  PASS  ", label)
	else:
		failed += 1
		push_error("  FAIL  " + label)

func _check_animation_tracks(hero: Node, label: String) -> void:
	var skel: Skeleton3D = hero.get("skeleton")
	var player: AnimationPlayer = hero.get("ap")
	if skel == null or player == null:
		_check(false, label + "：角色骨架或动画播放器成功构建")
		return
	var unresolved: Array[String] = []
	for animation_name in player.get_animation_list():
		var animation := player.get_animation(animation_name)
		for track_idx in animation.get_track_count():
			var track_path := str(animation.track_get_path(track_idx))
			var colon := track_path.find(":")
			if colon < 0:
				continue
			var bone_name := track_path.substr(colon + 1).get_file()
			if not bone_name.is_empty() and skel.find_bone(bone_name) < 0:
				unresolved.append("%s:%s" % [animation_name, bone_name])
	_check(unresolved.is_empty(), label + "：动画轨道全部匹配当前骨骼" + ("" if unresolved.is_empty() else "，未匹配：" + ", ".join(unresolved)))


func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var SaveData = load("res://scripts/save_data.gd")
	var HeroScript = load("res://scripts/hero_model.gd")
	var test_path := "user://stability_regression_save.json"
	SaveData.path = test_path
	SaveData.delete_save()
	SaveData.gold = 10
	_check(SaveData.save_game(), "首次保存成功")
	SaveData.gold = 20
	_check(SaveData.save_game(), "第二次保存成功并轮换备份")
	_check(FileAccess.file_exists(test_path + ".bak"), "旧存档备份文件已生成")

	var f := FileAccess.open(test_path, FileAccess.WRITE)
	f.store_string("{ this is not valid json")
	f.close()
	SaveData.reset_memory()
	SaveData.loaded = false
	SaveData.load_game()
	_check(SaveData.gold == 10, "主存档损坏时从上一份 .bak 恢复")
	_check(FileAccess.file_exists(test_path), "恢复时保留损坏主存档供诊断")
	_check(FileAccess.file_exists(test_path + ".bak"), "恢复时保留有效备份")

	SaveData.gold = 999
	var deleted: bool = SaveData.delete_save()
	_check(deleted, "删除存档操作返回成功")
	_check(SaveData.gold == 0 and SaveData.cleared_layers == 0 and SaveData.weapons == ["sword"], "删除后内存进度和武器解锁重置")
	_check(not FileAccess.file_exists(test_path) and not FileAccess.file_exists(test_path + ".bak") and not FileAccess.file_exists(test_path + ".tmp"), "正式档、备份、临时文件全部删除")

	var missing_model = HeroScript.new()
	var missing = missing_model._instantiate_legacy_body("res://assets/models/__missing_hero_fallback_test__.glb")
	_check(missing == null, "旧模型资源缺失时返回 null，不实例化空 PackedScene")
	missing_model.free()

	var hero = HeroScript.new()
	root.add_child(hero)
	hero.build()
	_check_animation_tracks(hero, "普通主角")
	_check(HeroScript._resolve_animation_bone("ArmL", hero.skeleton) == "upperarm_l", "普通主角 ArmL 正确映射到 upperarm_l")
	_check(HeroScript._resolve_animation_bone("ArmR", hero.skeleton) == "upperarm_r", "普通主角 ArmR 正确映射到 upperarm_r")
	hero.queue_free()

	var boss = HeroScript.new()
	root.add_child(boss)
	boss.build({"armor_mode": true, "full_helm": true})
	_check_animation_tracks(boss, "黑甲 BOSS")
	_check(HeroScript._resolve_animation_bone("ArmL", boss.skeleton) == "upperarm_l", "黑甲 BOSS ArmL 正确映射到 upperarm_l")
	_check(HeroScript._resolve_animation_bone("ArmR", boss.skeleton) == "upperarm_r", "黑甲 BOSS ArmR 正确映射到 upperarm_r")
	boss.queue_free()

	var forearm_only := Skeleton3D.new()
	forearm_only.add_bone("forearm_l")
	_check(HeroScript._resolve_animation_bone("ArmL", forearm_only).is_empty(), "没有上臂时不把 ArmL 错绑到前臂")
	forearm_only.free()
	await process_frame

	print("STABILITY_REGRESSION: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
