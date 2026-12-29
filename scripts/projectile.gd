extends Area3D
## 敌人发射的弹幕（2.5D）：在 XZ 平面上直线飞行，撞到玩家造成伤害，撞墙/岩石消失

var direction: Vector3 = Vector3.RIGHT
var speed: float = 6.5                       # 米/秒（原 260 像素/秒）
var damage: float = 8.0
var lifetime: float = 4.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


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