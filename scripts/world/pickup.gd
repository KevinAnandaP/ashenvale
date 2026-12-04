extends Area3D
class_name WorldPickup
## Floating spinning coin or potion pickup dropped by enemies.

@export var pickup_type: String = "gold" # "gold" or "potion"
@export var amount: int = 15

var _time: float = 0.0
var _visual: Node3D = null


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.1
	col.shape = sphere
	add_child(col)

	var model_path := "res://assets/models/props/Coin_Pile.gltf" if pickup_type == "gold" else "res://assets/models/props/Potion_1.gltf"
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		_visual = packed.instantiate() as Node3D
		_visual.scale = Vector3(1.4, 1.4, 1.4)
		add_child(_visual)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	if _visual != null:
		_visual.rotation.y += 2.2 * delta
		_visual.position.y = sin(_time * 3.5) * 0.15


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if pickup_type == "gold":
		GameState.add_gold(amount)
		AudioManager.play_sfx("coin")
		DamageNumber.spawn(get_tree().current_scene, global_position + Vector3(0, 1.0, 0), "+%d Gold" % amount, Color(1.0, 0.85, 0.2))
	else:
		GameState.add_potion(amount)
		AudioManager.play_ui("select")
		DamageNumber.spawn(get_tree().current_scene, global_position + Vector3(0, 1.0, 0), "+1 Potion", Color(0.4, 1.0, 0.55))
	queue_free()
