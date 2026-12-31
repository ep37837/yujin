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

	var hero = HeroScript.new()
	var missing = hero._instantiate_legacy_body("res://assets/models/__missing_hero_fallback_test__.glb")
	_check(missing == null, "旧模型资源缺失时返回 null，不实例化空 PackedScene")
	hero.free()

	print("STABILITY_REGRESSION: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
