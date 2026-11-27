extends CharacterBody3D

@export var walk_speed: float = 3.8
@export var sprint_speed: float = 5.8
@export var mouse_sensitivity: float = 0.002
@export var gravity: float = 18.0
@export var touch_look_sensitivity: float = 0.004

@onready var head: Node3D = $Head
@onready var flashlight: SpotLight3D = $Head/Flashlight

var pitch: float = 0.0
var move_axis := Vector2.ZERO
var left_touch_id: int = -1
var right_touch_id: int = -1
var left_origin := Vector2.ZERO
var flashlight_enabled := true
var sprinting := false

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _bind_key("move_forward", KEY_W)
    _bind_key("move_back", KEY_S)
    _bind_key("move_left", KEY_A)
    _bind_key("move_right", KEY_D)
    _bind_key("sprint", KEY_SHIFT)
    _bind_key("flashlight", KEY_F)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _look(event.relative * mouse_sensitivity)
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif event is InputEventMouseButton and event.pressed:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    elif event.is_action_pressed("flashlight"):
        toggle_flashlight()
    elif event is InputEventScreenTouch:
        _screen_touch(event)
    elif event is InputEventScreenDrag:
        _screen_drag(event)

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    var keyboard := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )
    var axis := move_axis if move_axis.length() > 0.05 else keyboard
    axis = axis.limit_length(1.0)
    var direction := (global_transform.basis * Vector3(axis.x, 0.0, axis.y)).normalized()
    var fast := sprinting or Input.is_action_pressed("sprint")
    var speed := sprint_speed if fast else walk_speed
    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    move_and_slide()

func _look(delta_look: Vector2) -> void:
    rotate_y(-delta_look.x)
    pitch = clampf(pitch - delta_look.y, -1.25, 1.25)
    head.rotation.x = pitch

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
        move_axis = ((event.position - left_origin) / 75.0).limit_length(1.0)
    elif event.index == right_touch_id:
        _look(event.relative * touch_look_sensitivity)

func toggle_flashlight() -> void:
    flashlight_enabled = not flashlight_enabled
    flashlight.visible = flashlight_enabled

func _bind_key(action: String, key: Key) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    var input_key := InputEventKey.new()
    input_key.physical_keycode = key
    InputMap.action_add_event(action, input_key)
