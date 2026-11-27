extends CharacterBody3D

@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.4
@export var gravity: float = 18.0
@export var touch_look_sensitivity: float = 0.004

@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight: SpotLight3D = $Head/Flashlight

var move_axis := Vector2.ZERO
var left_touch_id := -1
var right_touch_id := -1
var left_origin := Vector2.ZERO
var yaw := 0.0
var pitch := -0.12
var flashlight_enabled := true
var controls_enabled := true
var mobile_sprint := false

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _bind_key("move_forward", KEY_W)
    _bind_key("move_back", KEY_S)
    _bind_key("move_left", KEY_A)
    _bind_key("move_right", KEY_D)
    _bind_key("sprint", KEY_SHIFT)
    _bind_key("flashlight", KEY_F)
    _bind_key("interact", KEY_E)
    _create_player_visual()
    _setup_camera()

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
    add_child(body_mesh)
    var head_mesh := MeshInstance3D.new()
    var head_shape := SphereMesh.new()
    head_shape.radius = 0.22
    head_shape.height = 0.44
    head_mesh.mesh = head_shape
    head_mesh.position = Vector3(0, 1.82, 0)
    var skin := StandardMaterial3D.new()
    skin.albedo_color = Color(0.42, 0.34, 0.27)
    head_mesh.material_override = skin
    add_child(head_mesh)

func _setup_camera() -> void:
    camera.position = Vector3(0, 2.25, 5.2)
    camera.rotation = Vector3(pitch, 0, 0)
    camera.fov = 62.0
    flashlight.position = Vector3(0.25, 1.75, 0.0)
    flashlight.rotation = Vector3(-0.12, 0, 0)
    flashlight.spot_range = 19.0
    flashlight.spot_angle = 42.0
    flashlight.light_energy = 2.0

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _look(event.relative * 0.002)
    elif event is InputEventMouseButton and event.pressed:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif event is InputEventKey and event.pressed and event.keycode == KEY_F:
        toggle_flashlight()
    elif event is InputEventScreenTouch:
        _screen_touch(event)
    elif event is InputEventScreenDrag:
        _screen_drag(event)

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    if not controls_enabled:
        velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
        move_and_slide()
        return
    var keyboard := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )
    var axis := move_axis if move_axis.length() > 0.05 else keyboard
    axis = axis.limit_length(1.0)
    var camera_forward := -global_transform.basis.z
    var camera_right := global_transform.basis.x
    var direction := (camera_right * axis.x + camera_forward * -axis.y).normalized()
    var running := mobile_sprint or Input.is_action_pressed("sprint")
    var speed := sprint_speed if running else walk_speed
    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    if direction.length() > 0.1:
        var target_yaw := atan2(-direction.x, -direction.z)
        rotation.y = lerp_angle(rotation.y, target_yaw, 7.0 * delta)
    move_and_slide()

func _process(delta: float) -> void:
    if camera:
        camera.rotation.x = pitch
        camera.position = camera.position.lerp(Vector3(0, 2.25, 5.2), minf(1.0, delta * 5.0))

func _look(amount: Vector2) -> void:
    yaw -= amount.x
    pitch = clampf(pitch - amount.y, -0.38, 0.20)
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
        move_axis = ((event.position - left_origin) / 72.0).limit_length(1.0)
    elif event.index == right_touch_id:
        _look(event.relative * touch_look_sensitivity)

func toggle_flashlight() -> void:
    flashlight_enabled = not flashlight_enabled
    flashlight.visible = flashlight_enabled

func set_controls_enabled(value: bool) -> void:
    controls_enabled = value
    if not value:
        move_axis = Vector2.ZERO

func _bind_key(action: String, key: Key) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    var input_key := InputEventKey.new()
    input_key.physical_keycode = key
    InputMap.action_add_event(action, input_key)
