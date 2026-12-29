extends Area3D
## 玩家武器发射的投射物：箭矢、魔法弹、剑气、追踪弹等
## 由 spec 字典配置：damage / speed / pierce / homing / lifetime / radius / color / knockback / energy_gain / is_counter / texture / pixel_size

const Fx := preload("res://scripts/fx.gd")

var direction: Vector3 = Vector3.RIGHT
var speed: float = 14.0
var damage: float = 10.0
var pierce: int = 0
var homing: float = 0.0
var lifetime: float = 1.0
var radius: float = 0.3
var color: Color = Color.WHITE
var knockback: float = 4.0
var energy_gain: float = 8.0
var is_counter: bool = false
var sprite_scale: float = 1.0
var texture_path: String = ""
var pixel_size_override: float = 0.0
var owner_player = null
var game = null

var _hit: Array = []

@onready var sprite: Sprite3D = $Sprite
@onready var collision: CollisionShape3D = $Collision


func _ready() -> void:
	direction = direction.normalized()
	body_entered.connect(_on_body_entered)

	var shape := SphereShape3D.new()
	shape.radius = radius
	collision.shape = shape
	collision.position = Vector3(0.0, 0.85, 0.0)

	if texture_path != "":
		var tex = load(texture_path)
		if tex != null:
			sprite.texture = tex
	sprite.pixel_size = pixel_size_override if pixel_size_override > 0.0 else 0.022 * sprite_scale
	sprite.modulate = color


func _physics_process(delta: float) -> void:
	# 追踪弹：缓慢把飞行方向转向最近的敌人
	if homing > 0.0:
		var target = _nearest_enemy()
		if target != null:
			var want: Vector3 = target.global_position - global_position
			want.y = 0.0
			if want.length() > 0.05:
				want = want.normalized()
				var ang := direction.signed_angle_to(want, Vector3.UP)
				var step := clampf(ang, -homing * delta, homing * delta)
				direction = direction.rotated(Vector3.UP, step).normalized()
	position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _nearest_enemy():
	var best = null
	var best_d := 7.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: float = e.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _on_body_entered(body) -> void:
	if _hit.has(body):
		return
	if body.is_in_group("walls") or body.is_in_group("obstacles"):
		Fx.slash_fx(self, global_position, color, 0.45, 0.15)
		queue_free()
		return
	if body.is_in_group("enemies"):
		_hit.append(body)
		var dir: Vector3 = direction
		dir.y = 0.0
		dir = dir.normalized()
		var dealt: float = body.take_damage(damage, dir, knockback)
		if dealt > 0.0:
			if is_instance_valid(owner_player) and owner_player.has_method("on_damage_dealt"):
				owner_player.on_damage_dealt(dealt, energy_gain, 2.0)
			if game != null and game.has_method("on_enemy_hit"):
				game.on_enemy_hit(body, dealt, body.global_position, is_counter)
			Fx.slash_fx(self, body.global_position, color, 0.55, 0.18)
		pierce -= 1
		if pierce < 0:
			queue_free()