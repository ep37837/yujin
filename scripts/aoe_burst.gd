extends Area3D
## 圆形范围伤害（大招、砸地、箭雨等）：出现后先显示扩散的圆环提示，等 delay 秒后对范围内所有敌人结算一次伤害

const Fx := preload("res://scripts/fx.gd")

var radius: float = 2.0
var damage: float = 20.0
var delay: float = 0.0
var color: Color = Color.WHITE
var knockback: float = 6.5
var energy_gain: float = 0.0
var is_counter: bool = false
var owner_player = null
var game = null

@onready var collision: CollisionShape3D = $Collision


func _ready() -> void:
	var shape := SphereShape3D.new()
	shape.radius = radius
	collision.shape = shape
	collision.position = Vector3(0.0, 0.7, 0.0)
	# 视觉：贴地圆环扩散到技能半径
	Fx.ring_burst(self, global_position, radius, color, maxf(delay, 0.1) + 0.25, 0.25)
	_detonate.call_deferred()


func _detonate() -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	await get_tree().physics_frame

	var targets: Array = []
	for body in get_overlapping_bodies():
		if body.is_in_group("enemies") and not targets.has(body):
			targets.append(body)
	for body in targets:
		if not is_instance_valid(body):
			continue
		var dir: Vector3 = body.global_position - global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3.RIGHT
		var dealt: float = body.take_damage(damage, dir, knockback)
		if dealt > 0.0:
			if is_instance_valid(owner_player) and owner_player.has_method("on_damage_dealt"):
				owner_player.on_damage_dealt(dealt, energy_gain, 2.0)
			if game != null and game.has_method("on_enemy_hit"):
				game.on_enemy_hit(body, dealt, body.global_position, is_counter)
	queue_free()