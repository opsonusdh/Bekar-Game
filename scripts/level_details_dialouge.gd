
class_name LevelDetailsDialog
extends NinePatchRect

@export var card_label: String = "level"
@export_range(0, 3, 1) var stars: int = 3
@export var design_size: Vector2 = Vector2(100, 50)
@export_range(1.0, 8.0, 0.25) var visual_scale: float = 4.0

signal start_pressed

enum AnimationType {
	POP_IN,
	POP_OUT
}

const POPIN = AnimationType.POP_IN
const POPOUT = AnimationType.POP_OUT

@onready var _label: Label = $Label
@onready var sprite_2d: Sprite2D = $stars/Sprite2D
@onready var sprite_2d_2: Sprite2D = $stars/Sprite2D2
@onready var sprite_2d_3: Sprite2D = $stars/Sprite2D3

var _dialog_tween: Tween
var _animation_id: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP

	_setup_layout()

	scale = Vector2.ONE * visual_scale

	get_viewport().size_changed.connect(_center_dialog)
	_center_dialog()

	make_ready()
	hide()


func _setup_layout() -> void:
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0

	position = Vector2.ZERO
	size = design_size
	pivot_offset = size / 2.0


func _center_dialog() -> void:
	var viewport_center := get_viewport_rect().size / 2.0
	var parent_transform: Transform2D = get_parent().get_global_transform_with_canvas()
	var local_center := parent_transform.affine_inverse() * viewport_center

	position = local_center - pivot_offset

func make_ready() -> void:
	_label.text = card_label

	var count := clampi(stars, 0, 3)

	sprite_2d.visible = count >= 1
	sprite_2d_2.visible = count >= 2
	sprite_2d_3.visible = count >= 3


func play_animation(animation: AnimationType) -> void:
	_animation_id += 1
	var request_id := _animation_id

	if _dialog_tween != null and _dialog_tween.is_running():
		_dialog_tween.kill()

	var full_scale := Vector2.ONE * visual_scale

	match animation:
		AnimationType.POP_IN:
			make_ready()
			_center_dialog()

			scale = Vector2.ZERO
			show()

			_dialog_tween = create_tween()
			_dialog_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_dialog_tween.tween_property(
				self, "scale", full_scale, 0.3
			).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

			await _dialog_tween.finished

			if request_id != _animation_id:
				return

			scale = full_scale

		AnimationType.POP_OUT:
			if not visible:
				return

			_dialog_tween = create_tween()
			_dialog_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_dialog_tween.tween_property(
				self, "scale", Vector2.ZERO, 0.2
			).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

			await _dialog_tween.finished

			if request_id != _animation_id:
				return

			hide()
			scale = full_scale


func _on_text_button_button_clicked(_id: Variant) -> void:
	start_pressed.emit()
