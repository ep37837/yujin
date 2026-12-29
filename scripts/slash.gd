extends Area3D
## 挥砍弧光（2.5D）：出现瞬间对范围内（球形判定，中心在角色前方）的敌人造成一次伤害，然后淡出消失
## 普通近战武器（剑 / 双刀 / 重锤）共用；范围大小由 main 传入的 scale 控制（0.85 米半径 → 1.0 倍）
## 伤害判定约在「前方 0.9 米、半径 0.85 米」处，scale 1.0 时最远可打到约 1.75 米。

var damage: float = 10.0
var knockback: float = 6.5                   # 击退初速度（米/秒）
var energy_gain: float = 8.0
var is_counter: bool = false
var owner_player = null
var game = null

var _hit: Array = []


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# 等一个物理帧，让 Area3D 完成重叠检测，再统一结算一次
	await get_tree().physics_frame
	for body in get_overlapping_bodies():
		_on_body_entered(body)
	# 淡出动画（3D 的 Area3D 没有 modulate，淡出放在 Sprite 子节点上）
	var vis = get_node_or_null("Sprite")
	var tw := create_tween()
	if vis != null:
		tw.tween_property(vis, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)


func _on_body_entered(body) -> void:
	if _hit.has(body) or not body.is_in_group("enemies"):
		return
	_hit.append(body)
	var dir: Vector3 = body.global_position - global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.RIGHT.rotated(Vector3.UP, rotation.y)
	dir = dir.normalized()
	var dealt: float = body.take_damage(damage, dir, knockback)
	if dealt > 0.0:
		if is_instance_valid(owner_player) and owner_player.has_method("on_damage_dealt"):
			owner_player.on_damage_dealt(dealt, energy_gain, 2.0)
		if game != null and game.has_method("on_enemy_hit"):
			game.on_enemy_hit(body, dealt, body.global_position, is_counter)