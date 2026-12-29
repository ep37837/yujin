extends Area3D
## 敌人发射的弹幕（2.5D）：在 XZ 平面上直线飞行，撞到玩家造成伤害，撞墙/岩石消失
## color_type 表示这发弹幕的闪光颜色："red" 只能闪避；"blue" 可以被防御挡下并触发防反。

var direction: Vector3 = Vector3.RIGHT
var speed: float = 6.5                       # 米/秒
var damage: float = 8.0
var lifetime: float = 4.0
var color_type: String = "red"

@onready var sprite: Sprite3D = $Sprite


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if color_type == "blue":
		sprite.modulate = Color(0.45, 0.78, 1.15)
		sprite.scale = Vector3.ONE * 1.1
	else:
		sprite.modulate = Color(1.25, 0.4, 0.4)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body) -> void:
	if body.is_in_group("player"):
		body.take_damage(damage, color_type)
		queue_free()
	elif body.is_in_group("walls") or body.is_in_group("obstacles"):
		queue_free()