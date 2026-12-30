extends Node2D

var data: Dictionary = {}

var player_in_door1 := false
var player_in_door2 := false
var player_in_scene2_door1 := false

var _level_dialog_open := false
var _dialog_closing := false

var _modal_overlay: ColorRect

var _saved_button_states: Dictionary = {}
var _saved_touch_button_states: Dictionary = {}
var _saved_on_screen_process_mode: int = Node.PROCESS_MODE_INHERIT

@export var player_initial_pos := Vector2(0, 0)

@onready var player: CharacterBody2D = $CharacterBody1D
@onready var touch_screen_button: TouchScreenButton = $TouchScreenButton
@onready var curtain: Area2D = $curtain
@onready var on_screen_btns: CanvasLayer = $on_screen_btns
@onready var interractable_area_2d: Area2D = $areas/Interractable_Area2D
@onready var scene_1_2_turn_pt: Area2D = $"scene 1-2 turn_pt"
@onready var touch_screen_button_2: TouchScreenButton = $TouchScreenButton2
@onready var camera_2d: Camera2D = $CharacterBody1D/Camera2D
@onready var touch_screen_button_3: TouchScreenButton = $TouchScreenButton3
@onready var interractable_area_2d_2: Area2D = $"scene 2/Interractable_Area2D2"

@onready var ui_root: Control = $CanvasLayer/Control
@onready var dialogue: LevelDetailsDialog = \
	$CanvasLayer/Control/Node2D/NinePatchRect


func _ready() -> void:
	dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
	dialogue.mouse_filter = Control.MOUSE_FILTER_STOP
	dialogue.z_as_relative = false
	dialogue.start_pressed.connect(_on_dialogue_start_pressed)

	_create_modal_overlay()

	curtain.show()
	data = Global.load_data()

	var cs = data["current_scene"]
	data["current_scene"] = get_tree().current_scene.scene_file_path

	var p = data.get("current_pos")

	if p != null and cs == get_tree().current_scene.scene_file_path:
		if p == Vector2(2540, 0):
			await _on_touch_screen_button_3_pressed(true)
			player_initial_pos = p
		elif p == Vector2(-400, 1000):
			await _on_touch_screen_button_2_pressed(true)
			player_initial_pos = p

	data["current_pos"] = player_initial_pos

	var saved_player = data.get("player", {})

	if not saved_player.get("completed_tutorial", false):
		on_screen_btns.dpad_top_visible = false
		on_screen_btns.dpad_pos_lock_visible = false
		on_screen_btns.dpad_jump_visible = false
		on_screen_btns.dpad_crouch_visible = false
		on_screen_btns.dpad_fire_visible = false
		on_screen_btns.dpad_interract_visible = false
		on_screen_btns.apply_configuration()

	Global.save_data(data)
	player.global_position = player_initial_pos

	await curtain.play_animation(curtain.FADEOUT)


# ==================================================
# MODAL SETUP
# ==================================================

func _create_modal_overlay() -> void:
	var main_ui_canvas: CanvasLayer = $CanvasLayer
	main_ui_canvas.layer = 100

	# Both the overlay and dialog use the same CanvasLayer.
	# The overlay draws above the game but below the dialog.
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_modal_overlay = ColorRect.new()
	_modal_overlay.name = "RuntimeModalOverlay"
	_modal_overlay.color = Color(0.0, 0.0, 0.0, 0.45)
	_modal_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_modal_overlay.z_as_relative = false
	_modal_overlay.z_index = 100
	_modal_overlay.hide()

	ui_root.add_child(_modal_overlay)
	_modal_overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	# The dialog must render above the overlay.
	dialogue.z_as_relative = false
	dialogue.z_index = 101

	_modal_overlay.gui_input.connect(
		_on_modal_overlay_gui_input
	)


# ==================================================
# OPEN AND CLOSE DIALOG
# ==================================================

func _open_level_dialog(label: String, star_count: int) -> void:
	if _level_dialog_open or _dialog_closing:
		return

	_level_dialog_open = true
	_dialog_closing = false

	dialogue.card_label = label
	dialogue.stars = clampi(star_count, 0, 3)
	dialogue.make_ready()

	# Lock other controls before pausing.
	_lock_other_buttons(true)

	# The opaque alpha darkens everything beneath the dialog.
	_modal_overlay.show()

	get_tree().paused = true

	await dialogue.play_animation(LevelDetailsDialog.POPIN)



func _on_modal_overlay_gui_input(event: InputEvent) -> void:
	if not _level_dialog_open or _dialog_closing:
		return

	var pressed := false

	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		pressed = (
			mouse_event.pressed
			and mouse_event.button_index == MOUSE_BUTTON_LEFT
		)

	elif event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		pressed = touch_event.pressed

	if not pressed:
		return

	# event.position is relative to the overlay.
	# Convert it to canvas coordinates.
	var canvas_position: Vector2 = (
		_modal_overlay.get_global_transform_with_canvas()
		* event.position
	)

	# Convert the canvas point into the dialog's local coordinates.
	# This accounts for the dialog's 4x scale and pivot.
	var dialog_position: Vector2 = (
		dialogue.get_global_transform_with_canvas()
		.affine_inverse()
		* canvas_position
	)

	var dialog_rect := Rect2(Vector2.ZERO, dialogue.size)

	# Clicks inside the panel must never close it.
	if dialog_rect.has_point(dialog_position):
		return

	_modal_overlay.accept_event()
	_close_level_dialog()



func _close_level_dialog() -> void:
	if not _level_dialog_open or _dialog_closing:
		return

	_dialog_closing = true

	# Keep the game paused and the background dark during the animation.
	await dialogue.play_animation(LevelDetailsDialog.POPOUT)

	_modal_overlay.hide()
	_lock_other_buttons(false)

	_level_dialog_open = false
	_dialog_closing = false

	get_tree().paused = false
	


# ==================================================
# DISABLE AND RESTORE OTHER BUTTONS
# ==================================================

func _lock_other_buttons(locked: bool) -> void:
	if locked:
		_saved_button_states.clear()
		_saved_touch_button_states.clear()

		_saved_on_screen_process_mode = on_screen_btns.process_mode
		on_screen_btns.process_mode = Node.PROCESS_MODE_DISABLED

		_lock_buttons_recursive(get_tree().current_scene)
		return

	for node in _saved_button_states.keys():
		if is_instance_valid(node) and node is BaseButton:
			node.disabled = _saved_button_states[node]

	for node in _saved_touch_button_states.keys():
		if is_instance_valid(node) and node is TouchScreenButton:
			node.visible = _saved_touch_button_states[node]

	_saved_button_states.clear()
	_saved_touch_button_states.clear()

	on_screen_btns.process_mode = _saved_on_screen_process_mode


func _lock_buttons_recursive(node: Node) -> void:
	# Leave the dialog and its own interactive children enabled.
	if node == dialogue or dialogue.is_ancestor_of(node):
		return

	if node is TouchScreenButton:
		var touch_button := node as TouchScreenButton
		_saved_touch_button_states[touch_button] = touch_button.visible
		touch_button.hide()

	elif node is BaseButton:
		var button := node as BaseButton
		_saved_button_states[button] = button.disabled
		button.disabled = true

	for child in node.get_children():
		_lock_buttons_recursive(child)


# ==================================================
# GAMEPLAY
# ==================================================

func _process(_delta: float) -> void:
	if _level_dialog_open or get_tree().paused:
		return

	# All interactions, including opening the dialog, require
	# the interaction action to be pressed.
	if not Input.is_action_just_pressed("interract"):
		return

	if player_in_door1:
		await curtain.play_animation(curtain.FADEIN)
		get_tree().change_scene_to_file(
			"res://scenes/scene 1_1.tscn"
		)

	elif player_in_door2:
		get_tree().change_scene_to_file(
			"res://scenes/scene 1_2.tscn"
		)

	elif player_in_scene2_door1:
		var completed_score: int = int(
			data.get("levels_completed", {})
				.get(Global.LEVEL_DATA["3"], {})
				.get("score", 0)
		)

		_open_level_dialog(
			"level 3",
			clampi(3 - completed_score, 0, 3)
		)


func _on_area_2d_body_entered(body: Node2D) -> void:
	if body == player:
		touch_screen_button.show()
		player_in_door1 = true


func _on_area_2d_body_exited(body: Node2D) -> void:
	if body == player:
		touch_screen_button.hide()
		player_in_door1 = false


func _on_on_screen_btns_button_pressed(button_type: String) -> void:
	if _level_dialog_open:
		return

	if button_type in ["treasure", "pause"]:
		await on_screen_btns.show_box(button_type)
		get_tree().paused = true

	elif button_type == "treasure_close":
		on_screen_btns.hide_box("treasure")
		get_tree().paused = false

	elif button_type == "continue":
		get_tree().paused = false
		on_screen_btns.hide_box("pause")

	elif button_type == "restart":
		get_tree().paused = false
		get_tree().reload_current_scene()

	elif button_type == "quit":
		get_tree().paused = false
		get_tree().change_scene_to_file(
			"res://scenes/loading.tscn"
		)


func _on_interractable_area_2d_body_entered(body: Node2D) -> void:
	if body == player:
		interractable_area_2d.highlight(true)
		player_in_door2 = true


func _on_interractable_area_2d_body_exited(body: Node2D) -> void:
	if body == player:
		interractable_area_2d.highlight(false)
		player_in_door2 = false


func _on_scene_1_2_turn_pt_body_entered(body: Node2D) -> void:
	if body == player:
		touch_screen_button_2.show()


func _on_scene_1_2_turn_pt_body_exited(body: Node2D) -> void:
	if body == player:
		touch_screen_button_2.hide()


func _on_touch_screen_button_2_pressed(manual = false) -> void:
	if _level_dialog_open or get_tree().paused:
		return

	await curtain.play_animation(curtain.FADEIN)
	curtain.show()

	player.position = Vector2(-400, 1000)
	data["current_pos"] = player.position
	camera_2d.limit_bottom = 1210

	if not manual:
		await curtain.play_animation(curtain.FADEOUT)
		curtain.hide()
		Global.save_data(data)


func _on_touch_screen_button_3_pressed(manual = false) -> void:
	if _level_dialog_open or get_tree().paused:
		return

	await curtain.play_animation(curtain.FADEIN)
	curtain.show()

	player.position = Vector2(2540, 0)
	camera_2d.limit_bottom = 210
	data["current_pos"] = player.position

	if not manual:
		await curtain.play_animation(curtain.FADEOUT)
		curtain.hide()
		Global.save_data(data)


func _on_scene_21_turn_pt_body_entered(body: Node2D) -> void:
	if body == player:
		touch_screen_button_3.show()


func _on_scene_21_turn_pt_body_exited(body: Node2D) -> void:
	if body == player:
		touch_screen_button_3.hide()


func _on_interractable_area_2d_2_body_entered(body: Node2D) -> void:
	if body == player:
		interractable_area_2d_2.highlight(true)
		player_in_scene2_door1 = true


func _on_interractable_area_2d_2_body_exited(body: Node2D) -> void:
	if body == player:
		interractable_area_2d_2.highlight(false)
		player_in_scene2_door1 = false

func _on_dialogue_start_pressed() -> void:
	_close_level_dialog()
	print("CHANGING SCENE")
	get_tree().change_scene_to_file("res://scenes/test_scene.tscn")
