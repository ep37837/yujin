extends Area2D
## 挥砍弧光：出现瞬间对范围内的敌人造成一次伤害，然后淡出消失

var damage: float = 10.0
var knockback: float = 260.0
var owner_player = null

var _hit: Array = []


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# 等一个物理帧，让 Area2D 完成重叠检测，再统一结算一次
	await get_tree().physics_frame
	for body in get_overlapping_bodies():
		_on_body_entered(body)
	# 淡出动画
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)


func _on_body_entered(body) -> void:
	if _hit.has(body) or not body.is_in_group("enemies"):
		return
	_hit.append(body)
	var dir: Vector2 = body.global_position - global_position
	dir = dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT.rotated(rotation)
	var dealt: float = body.take_damage(damage, dir, knockback)
	if dealt > 0.0 and is_instance_valid(owner_player) and owner_player.has_method("on_damage_dealt"):
		owner_player.on_damage_dealt(dealt)