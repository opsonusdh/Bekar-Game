extends Area2D

@export var is_hostile := true
@export var velocity := Vector2.ZERO
@export var damage := 1
@export var disappear_time = 0.0
@export var accuracy_enabled = false
@export var max_accuracy_strength := 100
@export var accuracy_strength_increasing_rate := 10

@onready var accuracy_range: CollisionShape2D = $"accuracy/accuracy range"
@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var group_areas := ["wall", "path", "obstacle"]
var hostile_bodies := []
var non_hostile_bodies := []
var available_targets := []
var locked_target = null
var dt = 0

func _ready():
	if disappear_time != 0:
		start_disappear_countdown(disappear_time)


func start_disappear_countdown(countdown_time: float) -> void:
	await get_tree().create_timer(countdown_time).timeout
	queue_free()


func change_sprite_dir():
	if velocity != Vector2.ZERO:
		rotation = velocity.angle() + PI


func _physics_process(delta: float) -> void:
	if accuracy_enabled and available_targets:
		if !is_instance_valid(locked_target):
			locked_target = available_targets.pick_random()
		
		if locked_target not in available_targets:
			locked_target = null
		
		if locked_target:
			var direction := global_position.direction_to(
				locked_target.global_position
			)
			
			var speed := velocity.length()
			var new_direction := velocity.normalized().lerp(
				direction,
				max_accuracy_strength * dt * delta
			).normalized()
			
			velocity = new_direction * speed
			rotation = velocity.angle() + PI
	
		if dt < 1: dt += delta * accuracy_strength_increasing_rate
		else: dt = 1
	global_position += velocity * delta

func _on_body_entered(body: Node2D) -> void:
	if is_hostile:
		for group in non_hostile_bodies:
			if body.is_in_group(group):
				body.take_damage(damage)
				queue_free()
	else:
		for group in hostile_bodies:
			if body.is_in_group(group):
				body.take_damage(damage)
				queue_free()
	


func _on_area_entered(area: Area2D) -> void:
	for group in group_areas:
		if area.is_in_group(group):
			queue_free()


func _on_accuracy_body_entered(body: Node2D) -> void:
	if accuracy_enabled:
		if is_hostile and body.is_in_group("player"):
			available_targets.append(body)
		elif !is_hostile and body.is_in_group("enemy"):
			available_targets.append(body)


func _on_accuracy_body_exited(body: Node2D) -> void:
	if accuracy_enabled and available_targets.has(body):
		available_targets.erase(body)


func _on_accuracy_area_entered(area: Area2D) -> void:
	if accuracy_enabled:
		if is_hostile and area.is_in_group("player"):
			available_targets.append(area)
		elif !is_hostile and area.is_in_group("enemy"):
			available_targets.append(area)


func _on_accuracy_area_exited(area: Area2D) -> void:
	if accuracy_enabled and available_targets.has(area):
		available_targets.erase(area)
