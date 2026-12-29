extends Area2D
## 敌人发射的弹幕：直线飞行，撞到玩家造成伤害，撞墙/岩石消失

var direction: Vector2 = Vector2.RIGHT
var speed: float = 260.0
var damage: float = 8.0
var lifetime: float = 4.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body) -> void:
	if body.is_in_group("player"):
		body.take_damage(damage)
		queue_free()
	elif body.is_in_group("walls") or body.is_in_group("obstacles"):
		queue_free()