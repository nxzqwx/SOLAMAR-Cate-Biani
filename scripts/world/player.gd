extends CharacterBody3D
class_name PlayerController

## Grounded 1999 Neo-PSX first-person controller with full KB/Mouse + Gamepad parity,
## hitch-free concentric-cookie flashlight with sway lag, footstep cadence, and diegetic raycast interaction.

@warning_ignore("unused_signal")
signal hover_changed(active: bool, prompt_text: String)

@export var walk_speed: float = 2.45
@export var sprint_speed: float = 3.80
@export var acceleration: float = 11.0
@export var deceleration: float = 13.0
@export var jump_velocity: float = 4.1
@export var mouse_sensitivity: float = 0.0022
@export var gamepad_look_speed: float = 2.15
@export var head_height: float = 1.56
@export var interact_reach: float = 2.65
@export var capture_mouse_on_ready: bool = true

var _head: Node3D = null
var _camera: Camera3D = null
var _interact_ray: RayCast3D = null
var _flashlight_mount: Node3D = null
var _flashlight: SpotLight3D = null

var _pitch: float = 0.0
var _bob_phase: float = 0.0
var _step_dist_acc: float = 0.0
var _current_target: Interactable = null
var _flash_sway_pitch: float = 0.0
var _flash_sway_yaw: float = 0.0
var _gravity: float = 9.8

func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.28
	floor_stop_on_slope = true
	max_slides = 6

	_ensure_rig()
	_sync_flashlight(GameState.flashlight_on)
	if not GameState.flashlight_toggled.is_connected(_sync_flashlight):
		GameState.flashlight_toggled.connect(_sync_flashlight)

	if capture_mouse_on_ready and not DisplayServer.get_name().to_lower().contains("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _ensure_rig() -> void:
	var col: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		cap.radius = 0.34
		cap.height = 1.72
		col.shape = cap
		col.position = Vector3(0.0, 0.86, 0.0)
		add_child(col)

	_head = get_node_or_null("Head") as Node3D
	if _head == null:
		_head = Node3D.new()
		_head.name = "Head"
		_head.position = Vector3(0.0, head_height, 0.0)
		add_child(_head)

	_camera = _head.get_node_or_null("Camera3D") as Camera3D
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_camera.fov = 64.5
		_camera.near = 0.05
		_camera.far = 85.0
		_head.add_child(_camera)
	_camera.current = true

	_interact_ray = _camera.get_node_or_null("InteractRay") as RayCast3D
	if _interact_ray == null:
		_interact_ray = RayCast3D.new()
		_interact_ray.name = "InteractRay"
		_interact_ray.target_position = Vector3(0.0, 0.0, -interact_reach)
		_interact_ray.collide_with_areas = true
		_interact_ray.collide_with_bodies = false
		_interact_ray.collision_mask = 2
		_camera.add_child(_interact_ray)

	_flashlight_mount = _head.get_node_or_null("FlashlightMount") as Node3D
	if _flashlight_mount == null:
		_flashlight_mount = Node3D.new()
		_flashlight_mount.name = "FlashlightMount"
		_flashlight_mount.position = Vector3(0.22, -0.18, -0.20)
		_head.add_child(_flashlight_mount)

	_flashlight = _flashlight_mount.get_node_or_null("FlashlightSpot") as SpotLight3D
	if _flashlight == null:
		_flashlight = SpotLight3D.new()
		_flashlight.name = "FlashlightSpot"
		# Always visible = true (toggle light_energy only so toggling never hitches!)
		_flashlight.visible = true
		_flashlight.light_color = Color(1.0, 0.94, 0.82)
		_flashlight.light_energy = 0.0
		_flashlight.light_indirect_energy = 1.4
		_flashlight.light_volumetric_fog_energy = 1.8
		_flashlight.spot_range = 18.0
		_flashlight.spot_attenuation = 1.25
		_flashlight.spot_angle = 32.0
		_flashlight.spot_angle_attenuation = 0.65
		_flashlight.shadow_enabled = true
		_flashlight.shadow_bias = 0.03
		_flashlight.shadow_blur = 1.3
		_flashlight.light_projector = _generate_flashlight_cookie()
		_flashlight_mount.add_child(_flashlight)

func get_camera() -> Camera3D:
	return _camera

func set_look_angles(yaw_rad: float, pitch_rad: float) -> void:
	rotation.y = yaw_rad
	_pitch = clampf(pitch_rad, deg_to_rad(-82.0), deg_to_rad(82.0))
	if _head != null:
		_head.rotation.x = _pitch

func _generate_flashlight_cookie() -> Texture2D:
	var res: int = 128
	var img: Image = Image.create(res, res, false, Image.FORMAT_RGBA8)
	var half: float = float(res) * 0.5
	for y: int in range(res):
		for x: int in range(res):
			var dx: float = (float(x) - half + 0.5) / half
			var dy: float = (float(y) - half + 0.5) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var core: float = clampf(1.0 - smoothstep(0.18, 0.58, r), 0.0, 1.0)
			var spill: float = clampf(1.0 - smoothstep(0.45, 0.96, r), 0.0, 1.0) * 0.34
			# Subtle classic 1999 incandescent parabolic reflector ring
			var ring: float = exp(-pow((r - 0.66) * 14.0, 2.0)) * 0.14
			var val: float = clampf(core * 0.86 + spill + ring, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	return ImageTexture.create_from_image(img)

func _sync_flashlight(enabled: bool) -> void:
	if _flashlight == null:
		return
	_flashlight.light_energy = 4.2 if enabled else 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not GameState.is_reading_note:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		rotation.y -= mm.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - mm.relative.y * mouse_sensitivity, deg_to_rad(-82.0), deg_to_rad(82.0))
		_head.rotation.x = _pitch
		_flash_sway_yaw = clampf(_flash_sway_yaw - mm.relative.x * 0.0005, -0.09, 0.09)
		_flash_sway_pitch = clampf(_flash_sway_pitch - mm.relative.y * 0.0005, -0.09, 0.09)

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not GameState.is_reading_note:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("cancel_ui"):
		if GameState.is_reading_note:
			GameState.close_note()
			AudioManager.play_sfx("res://assets/audio/sfx_paper_rustle.wav", -9.0, 0.88, 0.96)
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event.is_action_pressed("flashlight") and not GameState.is_reading_note:
		GameState.toggle_flashlight()
		AudioManager.play_sfx("res://assets/audio/sfx_flashlight_click.wav", -5.0, 0.96, 1.04)

	if event.is_action_pressed("interact"):
		if GameState.is_reading_note:
			GameState.close_note()
			AudioManager.play_sfx("res://assets/audio/sfx_paper_rustle.wav", -9.0, 0.88, 0.96)
		elif _current_target != null:
			_current_target.interact()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	if GameState.is_reading_note or GameState.is_transitioning:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
		move_and_slide()
		_update_hover(null)
		return

	# Gamepad right-stick smooth look
	var look_vec: Vector2 = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look_vec.length_squared() > 0.0001:
		rotation.y -= look_vec.x * gamepad_look_speed * delta
		_pitch = clampf(_pitch - look_vec.y * gamepad_look_speed * delta, deg_to_rad(-82.0), deg_to_rad(82.0))
		_head.rotation.x = _pitch

	# Movement input (supports analog left-stick gradual walking)
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var wish_dir: Vector3 = (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y))
	var input_mag: float = clampf(input_vec.length(), 0.0, 1.0)
	if wish_dir.length_squared() > 0.0001:
		wish_dir = wish_dir.normalized()

	var target_speed: float = (sprint_speed if Input.is_action_pressed("sprint") else walk_speed) * input_mag
	var rate: float = acceleration if input_mag > 0.05 else deceleration
	velocity.x = move_toward(velocity.x, wish_dir.x * target_speed, rate * delta)
	velocity.z = move_toward(velocity.z, wish_dir.z * target_speed, rate * delta)

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	move_and_slide()

	# Subtle grounded head-bob & footstep foley
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.25:
		_bob_phase += delta * horiz_speed * 3.1
		_step_dist_acc += horiz_speed * delta
		if _step_dist_acc >= 1.48:
			_step_dist_acc = 0.0
			var step_sfx: String = "res://assets/audio/sfx_step_stair.wav" if global_position.z < -14.2 else "res://assets/audio/sfx_step_wetcobble.wav"
			AudioManager.play_sfx(step_sfx, -11.0, 0.90, 1.12)
		var bob_y: float = sin(_bob_phase) * 0.022
		var bob_x: float = cos(_bob_phase * 0.5) * 0.012
		_head.position.y = lerpf(_head.position.y, head_height + bob_y, minf(1.0, delta * 12.0))
		_head.position.x = lerpf(_head.position.x, bob_x, minf(1.0, delta * 12.0))
	else:
		_head.position.y = lerpf(_head.position.y, head_height, minf(1.0, delta * 10.0))
		_head.position.x = lerpf(_head.position.x, 0.0, minf(1.0, delta * 10.0))

	# Smooth handheld flashlight sway lag
	_flash_sway_yaw = lerpf(_flash_sway_yaw, 0.0, minf(1.0, delta * 7.5))
	_flash_sway_pitch = lerpf(_flash_sway_pitch, 0.0, minf(1.0, delta * 7.5))
	if _flashlight_mount != null:
		_flashlight_mount.rotation.y = _flash_sway_yaw
		_flashlight_mount.rotation.x = _flash_sway_pitch

	# Diegetic raycast hover check
	_interact_ray.force_raycast_update()
	var hit: Object = _interact_ray.get_collider()
	if hit is Interactable:
		_update_hover(hit as Interactable)
	else:
		_update_hover(null)

func _update_hover(target: Interactable) -> void:
	if target == _current_target:
		return
	_current_target = target
	if _current_target != null:
		hover_changed.emit(true, _current_target.prompt_label)
	else:
		hover_changed.emit(false, "")
