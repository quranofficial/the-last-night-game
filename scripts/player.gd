extends CharacterBody3D

@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.4
@export var crouch_speed: float = 1.65
@export var gravity: float = 18.0
@export var touch_look_sensitivity: float = 0.0035
@export var acceleration: float = 12.0
@export var interaction_distance: float = 3.2

@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight: SpotLight3D = $Head/Flashlight
@onready var head: Node3D = $Head
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var move_axis := Vector2.ZERO
var left_touch_id := -1
var right_touch_id := -1
var left_origin := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var flashlight_enabled := true
var controls_enabled := true
var mobile_sprint := false
var mobile_crouch := false
var stamina := 100.0
var bob_time := 0.0
var base_camera_height := 0.0
var crouching := false
var health := 100.0
var interaction_cooldown := 0.0

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _bind_key("move_forward", KEY_W)
    _bind_key("move_back", KEY_S)
    _bind_key("move_left", KEY_A)
    _bind_key("move_right", KEY_D)
    _bind_key("sprint", KEY_SHIFT)
    _bind_key("flashlight", KEY_F)
    _bind_key("interact", KEY_E)
    _bind_key("crouch", KEY_C)
    _create_player_visual()
    _setup_camera()
    base_camera_height = head.position.y

func _create_player_visual() -> void:
    var body_mesh := MeshInstance3D.new()
    body_mesh.name = "CharacterBodyVisual"
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.34
    capsule.height = 1.65
    body_mesh.mesh = capsule
    body_mesh.position.y = 0.88
    var coat := StandardMaterial3D.new()
    coat.albedo_color = Color(0.12, 0.15, 0.17)
    coat.roughness = 0.92
    body_mesh.material_override = coat
    body_mesh.visible = false
    add_child(body_mesh)

func _setup_camera() -> void:
    camera.position = Vector3.ZERO
    camera.rotation = Vector3.ZERO
    camera.fov = 78.0
    camera.current = true
    flashlight.position = Vector3(0.22, -0.16, -0.12)
    flashlight.rotation = Vector3(-0.04, 0, 0)
    flashlight.spot_range = 23.0
    flashlight.spot_angle = 39.0
    flashlight.light_energy = 2.1
    flashlight.shadow_enabled = true

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _look(event.relative * 0.002)
    elif event is InputEventMouseButton and event.pressed:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif event is InputEventKey and event.pressed and event.keycode == KEY_F:
        toggle_flashlight()
    elif event is InputEventKey and event.pressed and event.keycode == KEY_E:
        interact()
    elif event is InputEventKey and event.pressed and event.keycode == KEY_C:
        set_crouching(not crouching)
    elif event is InputEventScreenTouch:
        _screen_touch(event)
    elif event is InputEventScreenDrag:
        _screen_drag(event)

func _physics_process(delta: float) -> void:
    interaction_cooldown = maxf(0.0, interaction_cooldown - delta)
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = minf(velocity.y, 0.0)

    if not controls_enabled:
        velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
        velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
        move_and_slide()
        return

    var keyboard := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )
    var axis := move_axis if move_axis.length() > 0.05 else keyboard
    axis = axis.limit_length(1.0)
    var direction := (global_transform.basis.x * axis.x + global_transform.basis.z * axis.y).normalized()

    var wants_run := mobile_sprint or Input.is_action_pressed("sprint")
    var running := wants_run and stamina > 1.0 and axis.length() > 0.1 and not crouching
    if running:
        stamina = maxf(0.0, stamina - 22.0 * delta)
    else:
        stamina = minf(100.0, stamina + 13.0 * delta)

    var speed := crouch_speed if crouching else (sprint_speed if running else walk_speed)
    var target_x := direction.x * speed
    var target_z := direction.z * speed
    velocity.x = move_toward(velocity.x, target_x, acceleration * delta)
    velocity.z = move_toward(velocity.z, target_z, acceleration * delta)

    if axis.length() > 0.1:
        bob_time += delta * (12.0 if running else (4.0 if crouching else 7.0))
    else:
        bob_time = 0.0
    move_and_slide()

func _process(delta: float) -> void:
    camera.rotation.x = pitch
    var moving := Vector2(velocity.x, velocity.z).length() > 0.25
    var bob := sin(bob_time) * (0.035 if moving and not crouching else 0.012 if moving else 0.0)
    camera.position.y = lerpf(camera.position.y, bob, minf(1.0, delta * 9.0))
    if Input.is_action_just_pressed("interact"):
        interact()
    if Input.is_action_just_pressed("crouch"):
        set_crouching(not crouching)

func _look(amount: Vector2) -> void:
    yaw -= amount.x
    pitch = clampf(pitch - amount.y, -1.18, 0.92)
    rotation.y = yaw

func _screen_touch(event: InputEventScreenTouch) -> void:
    var half := get_viewport().get_visible_rect().size.x * 0.5
    if event.pressed:
        if event.position.x < half and left_touch_id == -1:
            left_touch_id = event.index
            left_origin = event.position
            move_axis = Vector2.ZERO
        elif event.position.x >= half and right_touch_id == -1:
            right_touch_id = event.index
    else:
        if event.index == left_touch_id:
            left_touch_id = -1
            move_axis = Vector2.ZERO
        if event.index == right_touch_id:
            right_touch_id = -1

func _screen_drag(event: InputEventScreenDrag) -> void:
    if event.index == left_touch_id:
        move_axis = ((event.position - left_origin) / 76.0).limit_length(1.0)
    elif event.index == right_touch_id:
        _look(event.relative * touch_look_sensitivity)

func toggle_flashlight() -> void:
    flashlight_enabled = not flashlight_enabled
    flashlight.visible = flashlight_enabled

func set_mobile_sprint(value: bool) -> void:
    mobile_sprint = value

func set_mobile_crouch(value: bool) -> void:
    mobile_crouch = value
    set_crouching(value)

func set_crouching(value: bool) -> void:
    if crouching == value:
        return
    crouching = value
    var capsule := collision_shape.shape as CapsuleShape3D
    if capsule:
        capsule.height = 1.12 if crouching else 1.8
        collision_shape.position.y = 0.56 if crouching else 0.9
    var target_height := base_camera_height - 0.48 if crouching else base_camera_height
    var tween := create_tween()
    tween.tween_property(head, "position:y", target_height, 0.18)

func interact() -> void:
    if interaction_cooldown > 0.0 or not controls_enabled:
        return
    interaction_cooldown = 0.28
    var from := camera.global_position
    var to := from + (-camera.global_transform.basis.z * interaction_distance)
    var query := PhysicsRayQueryParameters3D.create(from, to)
    query.exclude = [self]
    query.collide_with_areas = true
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return
    var target: Object = hit.get("collider")
    if target and target.has_method("interact"):
        target.interact(self)

func take_damage(amount: float) -> void:
    health = clampf(health - amount, 0.0, 100.0)

func get_health() -> float:
    return health

func get_stamina() -> float:
    return stamina

func set_controls_enabled(value: bool) -> void:
    controls_enabled = value
    if not value:
        move_axis = Vector2.ZERO
        mobile_sprint = false
        mobile_crouch = false

func _bind_key(action: String, key: Key) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    var input_key := InputEventKey.new()
    input_key.physical_keycode = key
    InputMap.action_add_event(action, input_key)
