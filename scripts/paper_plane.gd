extends Area2D

@export var speed := 250.0
@export var turn_speed := 3.0
@export var initial_direction: Vector2 = Vector2.LEFT

@onready var player = get_tree().get_first_node_in_group("player")

var direction: Vector2


func _ready():
	direction = initial_direction.normalized()
	rotation = direction.angle()


func _physics_process(delta):
	if not player:
		return

	var target_direction = global_position.direction_to(player.global_position)

	# Gradually turn toward the player
	direction = direction.lerp(
		target_direction,
		turn_speed * delta
	).normalized()

	# Move forward
	global_position += direction * speed * delta

	# Rotate the plane to face its movement direction
	rotation = direction.angle()
