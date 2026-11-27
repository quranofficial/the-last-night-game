extends Node3D

func _ready() -> void:
    _create_environment()
    _create_village()
    _create_hud()

func _create_environment() -> void:
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.22, 0.25, 0.31)
    environment.ambient_light_energy = 0.38
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    var world_environment := WorldEnvironment.new()
    world_environment.environment = environment
    add_child(world_environment)

    var moonlight := DirectionalLight3D.new()
    moonlight.rotation_degrees = Vector3(-38, -32, 0)
    moonlight.light_color = Color(0.58, 0.66, 0.82)
    moonlight.light_energy = 0.42
    moonlight.shadow_enabled = true
    add_child(moonlight)

    var ground_material := _material(Color(0.19, 0.20, 0.17))
    _static_box("VillageGround", Vector3(0, -0.35, 0), Vector3(72, 0.7, 72), ground_material)

func _create_village() -> void:
    var stone := _material(Color(0.36, 0.33, 0.28))
    var roof := _material(Color(0.13, 0.12, 0.11))
    var door := _material(Color(0.055, 0.035, 0.025))

    _house(Vector3(-11, 0, -10), Vector3(8, 4.5, 7), stone, roof, door)
    _house(Vector3(10, 0, -15), Vector3(9, 4.8, 8), stone, roof, door)
    _house(Vector3(-16, 0, 9), Vector3(8, 4.5, 8), stone, roof, door)
    _house(Vector3(15, 0, 10), Vector3(10, 5, 8), stone, roof, door)
    _house(Vector3(0, 0, -27), Vector3(11, 5, 8), stone, roof, door)

    # A pale dirt lane through the settlement.
    _static_box("VillageLane", Vector3(0, 0.015, -8), Vector3(5, 0.05, 47), _material(Color(0.30, 0.28, 0.23)))

    # Distant rocky ridge silhouettes around the village.
    for i in range(22):
        var angle := TAU * float(i) / 22.0
        var radius := 31.0
        var position := Vector3(cos(angle) * radius, randf_range(1.8, 4.0), sin(angle) * radius)
        var dimensions := Vector3(randf_range(4.0, 8.0), randf_range(4.0, 9.0), randf_range(4.0, 8.0))
        var ridge := _static_box("MountainRidge", position, dimensions, _material(Color(0.20, 0.22, 0.23)))
        ridge.rotation.y = randf_range(0.0, TAU)

    # Sparse dead trees on the village edge.
    for i in range(16):
        var x := randf_range(-26.0, 26.0)
        var z := randf_range(-26.0, 26.0)
        if absf(x) > 7.0 and absf(z) > 7.0:
            _static_box("TreeTrunk", Vector3(x, 1.3, z), Vector3(0.28, 2.6, 0.28), _material(Color(0.12, 0.085, 0.06)))

func _house(origin: Vector3, dimensions: Vector3, wall: Material, roof: Material, door: Material) -> void:
    var center := origin + Vector3(0, dimensions.y * 0.5, 0)
    _static_box("StoneHouse", center, dimensions, wall)
    _static_box("FlatRoof", origin + Vector3(0, dimensions.y + 0.18, 0), Vector3(dimensions.x + 0.5, 0.36, dimensions.z + 0.5), roof)
    _static_box("FrontDoor", origin + Vector3(0, 1.05, dimensions.z * 0.5 + 0.03), Vector3(1.35, 2.1, 0.14), door)

func _static_box(label: String, position: Vector3, dimensions: Vector3, material: Material) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = label
    body.position = position
    var mesh_instance := MeshInstance3D.new()
    var box_mesh := BoxMesh.new()
    box_mesh.size = dimensions
    mesh_instance.mesh = box_mesh
    mesh_instance.material_override = material
    body.add_child(mesh_instance)
    var collision := CollisionShape3D.new()
    var box_shape := BoxShape3D.new()
    box_shape.size = dimensions
    collision.shape = box_shape
    body.add_child(collision)
    add_child(body)
    return body

func _material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.96
    return material

func _create_hud() -> void:
    var layer := get_node_or_null("CanvasLayer") as CanvasLayer
    if layer == null:
        layer = CanvasLayer.new()
        layer.name = "CanvasLayer"
        add_child(layer)
    var ui := Control.new()
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(ui)

    var title := Label.new()
    title.text = "THE LAST NIGHT  |  شەوی دوایین"
    title.position = Vector2(22, 18)
    title.add_theme_font_size_override("font_size", 22)
    title.add_theme_color_override("font_color", Color(0.91, 0.88, 0.79))
    ui.add_child(title)

    var objective := Label.new()
    objective.text = "ئامانج: بگەڕێ بۆ ماڵی کۆن و نهێنییەکەی گوند بدۆزەرەوە"
    objective.position = Vector2(22, 52)
    objective.add_theme_font_size_override("font_size", 16)
    objective.add_theme_color_override("font_color", Color(0.78, 0.80, 0.82))
    ui.add_child(objective)

    var crosshair := Label.new()
    crosshair.text = "+"
    crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    crosshair.add_theme_font_size_override("font_size", 24)
    crosshair.add_theme_color_override("font_color", Color(0.95, 0.91, 0.82))
    ui.add_child(crosshair)

    var controls := Label.new()
    controls.text = "WASD: Move   SHIFT: Run   F: Flashlight   |   Mobile: left side move, right side look"
    controls.position = Vector2(22, -34)
    controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    controls.add_theme_font_size_override("font_size", 13)
    controls.add_theme_color_override("font_color", Color(0.67, 0.69, 0.70))
    ui.add_child(controls)
