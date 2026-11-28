extends Node3D

const WORLD_SIZE := 90.0

var player: CharacterBody3D
var ui: Control
var dialogue_panel: PanelContainer
var story_label: Label
var speaker_label: Label
var dialogue_column: VBoxContainer
var button_row: HBoxContainer
var objective_label: Label
var qte_bar: ProgressBar
var qte_active := false
var qte_time := 0.0
var chapter_started := false
var cabin_triggered := false
var story_choice := 0
var friend_trust := 0
var ending_unlocked := false
var story_stage := 0
var ui_font := 18
var surface_texture: Texture2D
var clues_found: Dictionary = {}
var clue_count := 0
var health_bar: ProgressBar
var screen_flash: ColorRect
var scare_cooldown := 0.0
var monster: Node3D
var monster_attack_cooldown := 0.0
var monster_active := false
var prompt_label: Label
const SAVE_PATH := "user://last_night_save.json"
var has_saved_game := false

func _ready() -> void:
    randomize()
    surface_texture = _build_surface_texture()
    player = get_node("../Player") as CharacterBody3D
    _create_environment()
    _create_forest_road()
    _create_cabin_area()
    _create_story_items()
    _create_characters()
    monster = get_node_or_null("UnknownFigure") as Node3D
    _create_cinematic_atmosphere()
    _create_hud()
    has_saved_game = FileAccess.file_exists(SAVE_PATH)
    _show_title_screen()

func _process(delta: float) -> void:
    _animate_characters(delta)
    _update_monster(delta)
    _update_interaction_prompt()
    monster_attack_cooldown = maxf(0.0, monster_attack_cooldown - delta)
    var stamina_bar := ui.get_node_or_null("StaminaBar") as ProgressBar if ui else null
    if stamina_bar and player:
        stamina_bar.value = player.get_stamina()
    if qte_active:
        qte_time -= delta
        if qte_bar:
            qte_bar.value = maxf(0.0, qte_time / 2.6 * 100.0)
        if qte_time <= 0.0:
            _finish_qte(false)
    if health_bar and player:
        health_bar.value = player.get_health()
    if screen_flash and screen_flash.color.a > 0.0:
        var flash_color := screen_flash.color
        flash_color.a = move_toward(flash_color.a, 0.0, delta * 1.8)
        screen_flash.color = flash_color

func _unhandled_input(event: InputEvent) -> void:
    if qte_active and event is InputEventKey and event.pressed and event.keycode in [KEY_E, KEY_SPACE]:
        _finish_qte(true)

func _create_environment() -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.18, 0.21, 0.27)
    env.ambient_light_energy = 0.30
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.fog_enabled = true
    env.fog_light_color = Color(0.16, 0.19, 0.23)
    env.fog_density = 0.035
    env.fog_sky_affect = 0.7
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)

    var moon := DirectionalLight3D.new()
    moon.rotation_degrees = Vector3(-35, -28, 0)
    moon.light_color = Color(0.53, 0.62, 0.78)
    moon.light_energy = 0.32
    moon.shadow_enabled = true
    add_child(moon)

    var ground_mat := _mat(Color(0.105, 0.12, 0.105))
    _box("ForestGround", Vector3(0, -0.45, -10), Vector3(WORLD_SIZE, 0.9, WORLD_SIZE), ground_mat)

func _create_cinematic_atmosphere() -> void:
    # A cold, layered atmosphere and volumetric-feeling ground haze.
    var haze_mat := StandardMaterial3D.new()
    haze_mat.albedo_color = Color(0.19, 0.23, 0.25, 0.16)
    haze_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    haze_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    for i in range(7):
        var haze := MeshInstance3D.new()
        var haze_mesh := SphereMesh.new()
        haze_mesh.radius = 1.0
        haze_mesh.height = 2.0
        haze.mesh = haze_mesh
        haze.scale = Vector3(randf_range(5.0, 11.0), 0.32, randf_range(3.0, 7.0))
        haze.position = Vector3(randf_range(-8.0, 8.0), 0.22, randf_range(-37.0, 18.0))
        haze.material_override = haze_mat
        add_child(haze)

    var fill := OmniLight3D.new()
    fill.position = Vector3(0, 2.5, -20)
    fill.light_color = Color(0.28, 0.37, 0.48)
    fill.light_energy = 0.24
    fill.omni_range = 20.0
    add_child(fill)

    var particles := GPUParticles3D.new()
    particles.name = "ForestDust"
    particles.position = Vector3(0, 2.0, -12)
    particles.amount = 90
    particles.lifetime = 8.0
    particles.emitting = true
    var particle_mesh := SphereMesh.new()
    particle_mesh.radius = 0.018
    particle_mesh.height = 0.036
    var particle_material := StandardMaterial3D.new()
    particle_material.albedo_color = Color(0.48, 0.53, 0.56, 0.42)
    particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    particles.draw_pass_1 = particle_mesh
    var process := ParticleProcessMaterial.new()
    process.direction = Vector3(0.2, 0.15, 0.1)
    process.spread = 35.0
    process.initial_velocity_min = 0.04
    process.initial_velocity_max = 0.18
    process.gravity = Vector3(0, 0.015, 0)
    process.scale_min = 0.5
    process.scale_max = 1.8
    particles.process_material = process
    add_child(particles)


func _create_forest_road() -> void:
    var road := _mat(Color(0.20, 0.19, 0.16))
    _box("WetRoad", Vector3(0, 0.012, -9), Vector3(5.5, 0.035, 68), road)
    var gravel := _mat(Color(0.25, 0.24, 0.21))
    for i in range(34):
        var z := randf_range(-42.0, 26.0)
        var x := randf_range(-3.4, 3.4)
        var stone := _box("RoadStone", Vector3(x, 0.06, z), Vector3(randf_range(0.12, 0.38), 0.08, randf_range(0.12, 0.42)), gravel, false)
        stone.rotation.y = randf_range(0.0, TAU)

    var trunk_mat := _mat(Color(0.075, 0.055, 0.045))
    var pine_mat := _mat(Color(0.055, 0.095, 0.085))
    for i in range(70):
        var side := -1.0 if i % 2 == 0 else 1.0
        var x := side * randf_range(6.0, 28.0)
        var z := randf_range(-46.0, 30.0)
        var h := randf_range(5.0, 9.0)
        _box("PineTrunk", Vector3(x, h * 0.36, z), Vector3(0.34, h * 0.72, 0.34), trunk_mat, false)
        var crown := MeshInstance3D.new()
        var cone := CylinderMesh.new()
        cone.top_radius = 0.0
        cone.bottom_radius = randf_range(1.3, 2.0)
        cone.height = h * 0.78
        crown.mesh = cone
        crown.position = Vector3(x, h * 0.83, z)
        crown.material_override = pine_mat
        add_child(crown)

    # A few distant cold lights create depth along the road.
    for z in [-29.0, -8.0, 13.0]:
        var lamp := OmniLight3D.new()
        lamp.position = Vector3(2.7, 3.1, z)
        lamp.light_color = Color(0.82, 0.66, 0.42)
        lamp.light_energy = 0.55
        lamp.omni_range = 8.0
        add_child(lamp)
        _box("LampPost", Vector3(2.7, 1.6, z), Vector3(0.12, 3.2, 0.12), trunk_mat, false)

func _create_cabin_area() -> void:
    var wall := _mat(Color(0.22, 0.20, 0.18))
    var roof := _mat(Color(0.065, 0.07, 0.075))
    var wood := _mat(Color(0.09, 0.055, 0.035))
    var floor_mat := _mat(Color(0.12, 0.105, 0.085))
    # Separate wall sections leave a real doorway and walkable interior.
    _box("CabinFloor", Vector3(0, -0.12, -23), Vector3(10, 0.24, 8), floor_mat)
    _box("CabinBackWall", Vector3(0, 2.2, -27), Vector3(10, 4.4, 0.3), wall)
    _box("CabinLeftWall", Vector3(-4.85, 2.2, -23), Vector3(0.3, 4.4, 8), wall)
    _box("CabinRightWall", Vector3(4.85, 2.2, -23), Vector3(0.3, 4.4, 8), wall)
    _box("CabinFrontLeft", Vector3(-3.15, 2.2, -19), Vector3(3.7, 4.4, 0.3), wall)
    _box("CabinFrontRight", Vector3(3.15, 2.2, -19), Vector3(3.7, 4.4, 0.3), wall)
    _box("CabinDoorHeader", Vector3(0, 4.05, -19), Vector3(2.6, 0.7, 0.3), wall)
    _box("CabinRoof", Vector3(0, 4.55, -23), Vector3(10.8, 0.45, 8.8), roof)
    var door := _box("CabinDoor", Vector3(0, 1.15, -18.88), Vector3(1.5, 2.3, 0.18), wood, true)
    door.set_script(load("res://scripts/door.gd"))
    for x in [-3.15, 3.15]:
        _box("CabinWindow", Vector3(x, 2.35, -18.78), Vector3(1.1, 1.0, 0.08), _mat(Color(0.025, 0.045, 0.055)), false)
    _box("Porch", Vector3(0, 0.15, -17.4), Vector3(6, 0.3, 2.6), wood)
    _box("CabinTable", Vector3(-2.1, 0.85, -24.2), Vector3(1.8, 0.16, 1.0), wood, true)
    _box("CabinCabinet", Vector3(3.55, 1.2, -25.2), Vector3(1.1, 2.4, 0.8), wood, true)
    _box("BasementHatch", Vector3(0.6, 0.015, -24.8), Vector3(1.6, 0.08, 1.4), _mat(Color(0.045, 0.035, 0.028)), false)
    var cabin_light := OmniLight3D.new()
    cabin_light.position = Vector3(0, 3.2, -23)
    cabin_light.light_color = Color(0.72, 0.39, 0.2)
    cabin_light.light_energy = 0.38
    cabin_light.omni_range = 9.0
    add_child(cabin_light)
    for i in range(8):
        var x := -8.0 + float(i) * 2.0
        _box("FencePost", Vector3(x, 0.65, -14.0), Vector3(0.16, 1.3, 0.16), wood, false)


func _on_cabin_door_interact(door: Node, _actor: Node) -> void:
    if clue_count < 4:
        _show_notice("دەرگای داخراو", "هێشتا هەموو بەڵگەکانت نەدۆزیوەتەوە. پێویستە پێش چوونەژوورەوە نهێنییەکان بدۆزیتەوە.")
        return
    if door.has_method("open_door"):
        door.open_door()
    if not cabin_triggered:
        cabin_triggered = true
        _begin_cabin_sequence()


func _update_interaction_prompt() -> void:
    if not prompt_label or not player or not bool(player.get("controls_enabled")):
        if prompt_label:
            prompt_label.text = ""
        return
    var camera := player.get_node_or_null("Head/Camera3D") as Camera3D
    if camera == null:
        return
    var origin := camera.global_position
    var destination := origin + (-camera.global_transform.basis.z * 3.2)
    var query := PhysicsRayQueryParameters3D.create(origin, destination)
    query.exclude = [player.get_rid()]
    query.collide_with_areas = true
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        var target: Object = hit.get("collider")
        if target and target.has_method("interact"):
            prompt_label.text = "[ E ]  پشکنین: " + str(target.get("display_name"))
            return
    prompt_label.text = ""


func _update_monster(delta: float) -> void:
    if monster == null or player == null or clue_count < 2:
        return
    monster_active = true
    var target := player.global_position
    target.y = monster.global_position.y
    var distance := monster.global_position.distance_to(target)
    if distance > 1.35:
        monster.global_position = monster.global_position.move_toward(target, delta * 1.15)
        if distance > 0.2:
            monster.look_at(target, Vector3.UP)
    elif monster_attack_cooldown <= 0.0:
        monster_attack_cooldown = 2.2
        player.take_damage(12.0)
        if screen_flash:
            screen_flash.color = Color(0.58, 0.015, 0.01, 0.55)
        var hit_camera := player.get_node_or_null("Head/Camera3D") as Camera3D
        if hit_camera:
            hit_camera.fov = 86.0
            var hit_tween := create_tween()
            hit_tween.tween_property(hit_camera, "fov", 78.0, 0.35)
        if objective_label:
            objective_label.text = "ئاگاداربە! ئەو شتە گەیشتە پێت!"
        if player.get_health() <= 0.0:
            _show_game_over()


func _show_game_over() -> void:
    player.set_controls_enabled(false)
    _clear_dialogue()
    _make_dialogue_panel()
    speaker_label.text = "THE LAST NIGHT  •  کۆتایی"
    story_label.text = "تاریکی هەموو شتێکی لەناوبرد. ئەم شەوە بەسەرچوو، بەڵام چیرۆکەکە هێشتا کۆتایی نەهاتووە."
    _add_choice_button("دووبارە هەوڵ بدە", func(): get_tree().reload_current_scene())


func _create_story_items() -> void:
    _make_pickup("cassette", "تۆماری دەنگی", Vector3(1.3, 0.28, 3.0), Color(0.18, 0.12, 0.08), "کاسێتێکی کۆنە؛ دەنگی میرا تێیدایە، بەڵام ئەو دەنگە پێش لەدایکبوونی ئەو تۆمار کراوە!")
    _make_pickup("photo", "وێنەی خێزان", Vector3(-2.2, 0.22, -5.0), Color(0.42, 0.34, 0.22), "وێنەکە میرا و دیلان پیشان دەدات... لەگەڵ کەسێکی سێیەم کە هیچ کامیان نایناسن.")
    _make_pickup("key", "کلیلە زەنگاوەکە", Vector3(2.0, 0.18, -13.5), Color(0.52, 0.36, 0.12), "لەسەر کلیلیەکە نووسراوە: ژێرزەمین — ٠٣:١٧")
    _make_pickup("note", "نامەی خوێناوی", Vector3(-3.2, 0.2, -16.0), Color(0.34, 0.045, 0.035), "ئەگەر دەنگی خۆت بانگی کردیت، وەڵامی مەدەوە.")

func _make_pickup(item_id: String, title: String, pos: Vector3, tint: Color, description: String) -> void:
    var body := _box("Pickup_" + item_id, pos, Vector3(0.42, 0.16, 0.32), _mat(tint), true)
    body.set_script(load("res://scripts/interactable.gd"))
    body.set("item_id", item_id)
    body.set("display_name", title)
    body.set("description", description)
    var glow := OmniLight3D.new()
    glow.position = Vector3(0, 0.35, 0)
    glow.light_color = tint.lightened(0.25)
    glow.light_energy = 0.22
    glow.omni_range = 1.8
    body.add_child(glow)
    var label := Label3D.new()
    label.text = title
    label.position = Vector3(0, 0.55, 0)
    label.font_size = 28
    label.pixel_size = 0.004
    label.modulate = Color(0.9, 0.83, 0.69, 0.85)
    body.add_child(label)

func _on_world_interactable(item: Node, _actor: Node) -> void:
    var item_id := str(item.get("item_id"))
    if clues_found.has(item_id):
        _show_notice("بەڵگە", "ئەم شتە پێشتر پشکنینت کردووە.")
        return
    clues_found[item_id] = true
    clue_count += 1
    var title := str(item.get("display_name"))
    var description := str(item.get("description"))
    item.queue_free()
    if item_id == "key":
        friend_trust += 1
    if objective_label:
        objective_label.text = "THE LAST NIGHT  •  بەڵگەکان %d / 4" % clue_count
    _show_notice(title, description + "\n\nبەڵگە: %d / 4" % clue_count)
    _save_game()
    if clue_count >= 4:
        _show_notice("هەموو بەڵگەکان کۆکرانەوە", "ئێستا دەزانیت ئەو ماڵە بە تەنها نییە. دەنگەکە لە ژێرزەمینەکەوە بانگت دەکات.")

func _trigger_forest_scare() -> void:
    scare_cooldown = 16.0
    if screen_flash:
        screen_flash.color = Color(0.55, 0.015, 0.01, 0.48)
    if player:
        var scare_camera := player.get_node_or_null("Head/Camera3D") as Camera3D
        if scare_camera:
            scare_camera.fov = 84.0
            var tween := create_tween()
            tween.tween_property(scare_camera, "fov", 78.0, 0.65)
    if objective_label:
        objective_label.text = "هەست دەکەیت شتێک لە پشتتەوەیە..."

func _create_characters() -> void:
    _make_character("Mira", Vector3(-2.3, 0, -11), Color(0.25, 0.12, 0.14), Color(0.47, 0.34, 0.27))
    _make_character("Dilan", Vector3(2.2, 0, -7), Color(0.12, 0.17, 0.20), Color(0.38, 0.29, 0.23))
    _make_character("UnknownFigure", Vector3(-1.0, 0, -36), Color(0.025, 0.03, 0.035), Color(0.02, 0.025, 0.03))

func _make_character(label: String, pos: Vector3, clothes: Color, skin_color: Color) -> void:
    # Layered, articulated character model built from detailed meshes.
    var root := Node3D.new()
    root.name = label
    root.position = pos
    add_child(root)

    var skin := _mat(skin_color)
    var fabric := _fabric_mat(clothes, 0.72)
    var dark_fabric := _fabric_mat(clothes.darkened(0.38), 0.88)
    var boot_mat := _mat(Color(0.035, 0.032, 0.03))
    var hair_mat := _mat(Color(0.035, 0.026, 0.022) if label != "UnknownFigure" else Color(0.008, 0.01, 0.012))

    _character_mesh(root, "Torso", CapsuleMesh.new(), Vector3(0, 0.94, 0), Vector3(0.78, 1.42, 0.48), fabric)
    _character_mesh(root, "ChestLayer", SphereMesh.new(), Vector3(0, 1.15, -0.015), Vector3(0.78, 0.72, 0.5), dark_fabric)
    _character_mesh(root, "Neck", CylinderMesh.new(), Vector3(0, 1.72, 0), Vector3(0.19, 0.22, 0.19), skin)
    _character_mesh(root, "Head", SphereMesh.new(), Vector3(0, 1.96, 0), Vector3(0.43, 0.52, 0.39), skin)
    _character_mesh(root, "HairCap", SphereMesh.new(), Vector3(0, 2.16, -0.025), Vector3(0.46, 0.31, 0.42), hair_mat)
    _character_mesh(root, "HairBack", SphereMesh.new(), Vector3(0, 1.98, 0.19), Vector3(0.39, 0.45, 0.22), hair_mat)

    # Face: brows, eyes, nose and mouth are separate meshes for readable close-ups.
    var eye_mat := _mat(Color(0.012, 0.014, 0.016))
    var eye_glint := _mat(Color(0.72, 0.76, 0.72))
    for side in [-1.0, 1.0]:
        _character_mesh(root, "Eye", SphereMesh.new(), Vector3(side * 0.105, 2.005, -0.345), Vector3(0.075, 0.045, 0.035), eye_mat)
        _character_mesh(root, "EyeGlint", SphereMesh.new(), Vector3(side * 0.105 - 0.018, 2.02, -0.375), Vector3(0.018, 0.014, 0.01), eye_glint)
        _character_mesh(root, "Brow", BoxMesh.new(), Vector3(side * 0.11, 2.105, -0.345), Vector3(0.14, 0.035, 0.045), hair_mat)
    _character_mesh(root, "Nose", SphereMesh.new(), Vector3(0, 1.94, -0.39), Vector3(0.075, 0.11, 0.07), skin)
    _character_mesh(root, "Mouth", BoxMesh.new(), Vector3(0, 1.82, -0.365), Vector3(0.12, 0.018, 0.025), _mat(Color(0.12, 0.045, 0.04)))

    # Shoulder pads, articulated arms, hands and legs.
    for side in [-1.0, 1.0]:
        _character_mesh(root, "Shoulder", SphereMesh.new(), Vector3(side * 0.43, 1.39, 0), Vector3(0.27, 0.27, 0.27), fabric)
        var arm_pivot := Node3D.new()
        arm_pivot.name = "ArmPivot"
        arm_pivot.position = Vector3(side * 0.48, 1.36, 0)
        root.add_child(arm_pivot)
        _character_mesh(arm_pivot, "UpperArm", CapsuleMesh.new(), Vector3(0, -0.27, 0), Vector3(0.22, 0.66, 0.22), fabric)
        _character_mesh(arm_pivot, "Forearm", CapsuleMesh.new(), Vector3(0, -0.69, -0.015), Vector3(0.18, 0.53, 0.18), dark_fabric)
        _character_mesh(arm_pivot, "Hand", SphereMesh.new(), Vector3(0, -0.98, -0.025), Vector3(0.16, 0.19, 0.14), skin)
        if label != "UnknownFigure":
            var leg_pivot := Node3D.new()
            leg_pivot.name = "LegPivot"
            leg_pivot.position = Vector3(side * 0.2, 0.52, 0)
            root.add_child(leg_pivot)
            _character_mesh(leg_pivot, "Thigh", CapsuleMesh.new(), Vector3(0, -0.25, 0), Vector3(0.25, 0.72, 0.27), dark_fabric)
            _character_mesh(leg_pivot, "Shin", CapsuleMesh.new(), Vector3(0, -0.67, 0), Vector3(0.19, 0.57, 0.2), fabric)
            _character_mesh(leg_pivot, "Boot", BoxMesh.new(), Vector3(0, -1.0, -0.09), Vector3(0.28, 0.19, 0.43), boot_mat)

    if label == "Mira":
        _character_mesh(root, "HairStrand", CapsuleMesh.new(), Vector3(-0.28, 1.92, 0.02), Vector3(0.12, 0.55, 0.13), hair_mat)
        _character_mesh(root, "Scarf", TorusMesh.new(), Vector3(0, 1.69, 0), Vector3(0.24, 0.12, 0.24), _mat(Color(0.32, 0.075, 0.065)))
    elif label == "Dilan":
        _character_mesh(root, "JacketZip", BoxMesh.new(), Vector3(0, 1.1, -0.26), Vector3(0.018, 0.85, 0.018), _mat(Color(0.48, 0.43, 0.34)))
    else:
        # The silhouette is deliberately obscured; only its eyes catch the flashlight.
        _character_mesh(root, "Cloak", SphereMesh.new(), Vector3(0, 1.0, 0.02), Vector3(0.78, 1.35, 0.58), _mat(Color(0.008, 0.012, 0.014)))
        for side in [-1.0, 1.0]:
            _character_mesh(root, "DistantEye", SphereMesh.new(), Vector3(side * 0.105, 2.0, -0.36), Vector3(0.055, 0.025, 0.02), _mat(Color(0.58, 0.025, 0.012)))

    root.set_meta("animated_character", true)
    root.set_meta("character_seed", float(pos.x + pos.z))


func _character_mesh(parent: Node3D, label: String, mesh_resource: Resource, pos: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = label
    instance.mesh = mesh_resource
    instance.position = pos
    instance.scale = dimensions
    instance.material_override = material
    parent.add_child(instance)
    return instance


func _build_surface_texture() -> Texture2D:
    # Small seamless-looking procedural grain used across wood, fabric and ground.
    var noise := FastNoiseLite.new()
    noise.seed = 90210
    noise.frequency = 0.075
    noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
    var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
    for y in range(128):
        for x in range(128):
            var n := noise.get_noise_2d(float(x), float(y))
            var grain := clampf(0.48 + n * 0.24, 0.12, 0.88)
            var fine := float((x * 17 + y * 31) % 11) / 180.0
            image.set_pixel(x, y, Color(grain + fine, grain + fine, grain + fine))
    var texture := ImageTexture.create_from_image(image)
    return texture


func _fabric_mat(base: Color, roughness_value: float) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = base
    material.roughness = roughness_value
    material.albedo_texture = surface_texture
    material.metallic = 0.0
    material.normal_enabled = true
    material.normal_scale = 0.22
    return material


func _animate_characters(delta: float) -> void:
    for character in get_children():
        if not character is Node3D or not character.has_meta("animated_character"):
            continue
        var seed_value: float = character.get_meta("character_seed")
        var phase := Time.get_ticks_msec() * 0.001 + seed_value
        var is_monster := character.name == "UnknownFigure"
        character.rotation.y = sin(phase * (0.32 if is_monster else 0.7)) * (0.035 if is_monster else 0.07)
        for child in character.get_children():
            if child.name == "ArmPivot":
                child.rotation.x = sin(phase * 1.1 + child.position.x) * (0.035 if is_monster else 0.09)
                child.rotation.z = child.position.x * 0.08
            elif child.name == "LegPivot":
                child.rotation.x = sin(phase * 0.8 + child.position.x) * 0.025

func _create_hud() -> void:
    var layer := get_node_or_null("CanvasLayer") as CanvasLayer
    if layer == null:
        layer = CanvasLayer.new()
        layer.name = "CanvasLayer"
        add_child(layer)
    ui = Control.new()
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(ui)

    objective_label = Label.new()
    objective_label.position = Vector2(28, 24)
    objective_label.text = "THE LAST NIGHT  •  بەشی ١"
    objective_label.add_theme_font_size_override("font_size", 17)
    objective_label.add_theme_color_override("font_color", Color(0.83, 0.82, 0.77))
    ui.add_child(objective_label)

    var hint := Label.new()
    hint.text = "WASD / جووڵەی چەپ: ڕۆیشتن     SHIFT: خێرا     F: چرا"
    hint.position = Vector2(28, 58)
    hint.add_theme_font_size_override("font_size", 13)
    hint.add_theme_color_override("font_color", Color(0.65, 0.68, 0.70))
    ui.add_child(hint)

    var top_bar := ColorRect.new()
    top_bar.color = Color(0, 0, 0, 0.72)
    top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    top_bar.custom_minimum_size.y = 24
    ui.add_child(top_bar)
    var bottom_bar := ColorRect.new()
    bottom_bar.color = Color(0, 0, 0, 0.72)
    bottom_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    bottom_bar.custom_minimum_size.y = 24
    ui.add_child(bottom_bar)

    var sprint_button := Button.new()
    sprint_button.text = "ڕاکردن"
    sprint_button.anchor_left = 1.0
    sprint_button.anchor_top = 1.0
    sprint_button.anchor_right = 1.0
    sprint_button.anchor_bottom = 1.0
    sprint_button.offset_left = -188
    sprint_button.offset_top = -104
    sprint_button.offset_right = -104
    sprint_button.offset_bottom = -48
    sprint_button.add_theme_font_size_override("font_size", 17)
    ui.add_child(sprint_button)
    sprint_button.button_down.connect(func(): player.set_mobile_sprint(true))
    sprint_button.button_up.connect(func(): player.set_mobile_sprint(false))

    var light_button := Button.new()
    light_button.text = "چراغ"
    light_button.anchor_left = 1.0
    light_button.anchor_top = 1.0
    light_button.anchor_right = 1.0
    light_button.anchor_bottom = 1.0
    light_button.offset_left = -96
    light_button.offset_top = -104
    light_button.offset_right = -16
    light_button.offset_bottom = -48
    light_button.add_theme_font_size_override("font_size", 17)
    ui.add_child(light_button)
    light_button.pressed.connect(func(): player.toggle_flashlight())

    var crouch_button := Button.new()
    crouch_button.text = "خۆشاردنەوە"
    crouch_button.anchor_left = 1.0
    crouch_button.anchor_top = 1.0
    crouch_button.anchor_right = 1.0
    crouch_button.anchor_bottom = 1.0
    crouch_button.offset_left = -190
    crouch_button.offset_top = -174
    crouch_button.offset_right = -106
    crouch_button.offset_bottom = -116
    crouch_button.add_theme_font_size_override("font_size", 14)
    ui.add_child(crouch_button)
    crouch_button.button_down.connect(func(): player.set_mobile_crouch(true))
    crouch_button.button_up.connect(func(): player.set_mobile_crouch(false))

    var interact_button := Button.new()
    interact_button.text = "کارلێک"
    interact_button.anchor_left = 1.0
    interact_button.anchor_top = 1.0
    interact_button.anchor_right = 1.0
    interact_button.anchor_bottom = 1.0
    interact_button.offset_left = -96
    interact_button.offset_top = -174
    interact_button.offset_right = -16
    interact_button.offset_bottom = -116
    interact_button.add_theme_font_size_override("font_size", 15)
    ui.add_child(interact_button)
    interact_button.pressed.connect(func(): player.interact())

    var save_button := Button.new()
    save_button.text = "پاشەکەوت"
    save_button.anchor_left = 1.0
    save_button.anchor_right = 1.0
    save_button.offset_left = -150
    save_button.offset_right = -24
    save_button.offset_top = 22
    save_button.offset_bottom = 64
    save_button.add_theme_font_size_override("font_size", 15)
    ui.add_child(save_button)
    save_button.pressed.connect(func():
        if _save_game():
            _show_notice("پاشەکەوت کرا", "پێشکەوتنەکەت لەسەر ئامێرەکەت پارێزرا. دەتوانیت دواتر بەبێ ئینتەرنێت بەردەوام بیت.")
    )

    prompt_label = Label.new()
    prompt_label.anchor_left = 0.5
    prompt_label.anchor_right = 0.5
    prompt_label.anchor_top = 0.72
    prompt_label.anchor_bottom = 0.72
    prompt_label.offset_left = -210
    prompt_label.offset_right = 210
    prompt_label.offset_top = 0
    prompt_label.offset_bottom = 34
    prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    prompt_label.add_theme_font_size_override("font_size", 18)
    prompt_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.66))
    ui.add_child(prompt_label)

    var joystick_ring := Panel.new()
    joystick_ring.position = Vector2(30, -154)
    joystick_ring.anchor_top = 1.0
    joystick_ring.anchor_bottom = 1.0
    joystick_ring.size = Vector2(112, 112)
    var joystick_style := StyleBoxFlat.new()
    joystick_style.bg_color = Color(0.12, 0.15, 0.17, 0.28)
    joystick_style.border_color = Color(0.78, 0.78, 0.75, 0.3)
    joystick_style.set_border_width_all(2)
    joystick_style.set_corner_radius_all(56)
    joystick_ring.add_theme_stylebox_override("panel", joystick_style)
    joystick_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui.add_child(joystick_ring)

    var stamina_bar := ProgressBar.new()
    stamina_bar.name = "StaminaBar"
    stamina_bar.anchor_left = 1.0
    stamina_bar.anchor_top = 1.0
    stamina_bar.anchor_right = 1.0
    stamina_bar.anchor_bottom = 1.0
    stamina_bar.offset_left = -188
    stamina_bar.offset_top = -34
    stamina_bar.offset_right = -16
    stamina_bar.offset_bottom = -22
    stamina_bar.max_value = 100
    stamina_bar.value = 100
    ui.add_child(stamina_bar)

    health_bar = ProgressBar.new()
    health_bar.name = "HealthBar"
    health_bar.position = Vector2(28, 88)
    health_bar.size = Vector2(160, 10)
    health_bar.max_value = 100
    health_bar.value = 100
    ui.add_child(health_bar)

    screen_flash = ColorRect.new()
    screen_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    screen_flash.color = Color(0.6, 0.02, 0.015, 0.0)
    screen_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui.add_child(screen_flash)



func _save_game() -> bool:
    if not chapter_started or player == null:
        return false
    var position := player.global_position
    var data := {
        "version": 1,
        "player_position": [position.x, position.y, position.z],
        "player_yaw": player.rotation.y,
        "camera_pitch": player.pitch,
        "health": player.health,
        "stamina": player.stamina,
        "flashlight": player.flashlight_enabled,
        "clues": clues_found.keys(),
        "clue_count": clue_count,
        "friend_trust": friend_trust,
        "story_choice": story_choice,
        "cabin_triggered": cabin_triggered
    }
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Unable to write local save file.")
        return false
    file.store_string(JSON.stringify(data))
    file.close()
    has_saved_game = true
    return true


func _continue_story() -> void:
    if not FileAccess.file_exists(SAVE_PATH):
        _show_title_screen()
        return
    var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
    if file == null:
        _show_notice("هەڵە", "فایلی پاشەکەوت نەکرایەوە.")
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) != 1:
        _show_notice("فایلی پاشەکەوت", "ئەم پاشەکەوتە ناسراو نییە. تکایە یارییەکی نوێ دەست پێ بکە.")
        return
    var data: Dictionary = parsed
    var saved_position: Array = data.get("player_position", [0.0, 0.0, 9.0])
    if saved_position.size() >= 3:
        player.global_position = Vector3(float(saved_position[0]), float(saved_position[1]), float(saved_position[2]))
    player.rotation.y = float(data.get("player_yaw", 0.0))
    player.pitch = float(data.get("camera_pitch", 0.0))
    player.health = clampf(float(data.get("health", 100.0)), 0.0, 100.0)
    player.stamina = clampf(float(data.get("stamina", 100.0)), 0.0, 100.0)
    player.flashlight_enabled = bool(data.get("flashlight", true))
    player.flashlight.visible = player.flashlight_enabled
    clues_found.clear()
    for item_id in data.get("clues", []):
        var clue_key := str(item_id)
        clues_found[clue_key] = true
        var pickup := get_node_or_null("Pickup_" + clue_key)
        if pickup:
            pickup.queue_free()
    clue_count = int(data.get("clue_count", clues_found.size()))
    friend_trust = int(data.get("friend_trust", 0))
    story_choice = int(data.get("story_choice", 0))
    cabin_triggered = bool(data.get("cabin_triggered", false))
    if cabin_triggered:
        var saved_door := get_node_or_null("CabinDoor")
        if saved_door and saved_door.has_method("open_door"):
            saved_door.open_door()
    chapter_started = true
    if objective_label:
        objective_label.text = "THE LAST NIGHT  •  بەڵگەکان %d / 4" % clue_count
    player.set_controls_enabled(true)
    _clear_dialogue()
    _show_notice("بەخێربێیتەوە", "لەو شوێنەوە بەردەوام دەبیت کە پێشتر یاریت وەستاندبوو. هەموو ئەمانە بەبێ ئینتەرنێت کار دەکەن.")
    player.set_controls_enabled(true)


func _notification(what: int) -> void:
    if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and chapter_started:
        _save_game()


func _show_title_screen() -> void:
    player.set_controls_enabled(false)
    _make_dialogue_panel()
    speaker_label.text = "A CINEMATIC HORROR STORY"
    story_label.text = "THE LAST NIGHT\nشەوی دوایین\n\nساڵی ٢٠٠٩. سێ هاوڕێ بۆ ماڵەوە دەگەڕێنەوە، بەڵام ئۆتۆمبێلەکەیان لە ڕێگای دارستانێکی داخراودا دەوەستێت. مۆبایلەکان بێ سیگناڵن و لە ناو دارستانەکەوە دەنگی کەسێک دێت کە ناویان دەزانێت...\n\nهەر بڕیارێک دەتوانێت ژیانی کەسێک بگۆڕێت."
    if has_saved_game:
        _add_choice_button("بەردەوامبوون لە شوێنی پێشووتر", func(): _continue_story())
    _add_choice_button("دەستپێکردنی چیرۆک", func(): _start_story())
    _add_choice_button("ڕێنمایی یاری", func(): _show_help())

func _show_help() -> void:
    _clear_dialogue()
    _make_dialogue_panel()
    speaker_label.text = "ڕێنمایی"
    story_label.text = "لە دیمەنەکاندا بڕیارەکانت هەڵبژێرە. لە کاتی QTE ـدا E یان Space دابگرە (لە مۆبایل دوگمەکە بکە).\nلە دەرەوەی دیالۆگدا بە WASD یان لای چەپی شاشە بجوڵێ؛ لای ڕاست بۆ گۆڕینی کامێرا."
    _add_choice_button("گەڕانەوە", func(): _show_title_screen())

func _start_story() -> void:
    clues_found.clear()
    clue_count = 0
    friend_trust = 0
    story_choice = 0
    cabin_triggered = false
    player.health = 100.0
    player.stamina = 100.0
    chapter_started = true
    _save_game()
    player.global_position = Vector3(0, 0, 9)
    player.set_controls_enabled(true)
    _clear_dialogue()
    _show_notice("بەشی ١ — ڕێگای بێدەنگ", "میرا: «ئەوە دەنگی کێ بوو؟»\nدیلان: «هیچ کەسێک نابێت لەم کاتەدا لێرە بێت. پێویستە پەناگەیەک بدۆزینەوە.»\nلە دوورەوە چرایەک سێ جار دەکوژێتەوە...")
    await get_tree().create_timer(4.0).timeout
    if is_inside_tree():
        _show_notice("ئامانج", "چوار بەڵگە لەسەر ڕێگاکە کۆبکەرەوە، پاشان بڕۆ بەرەو کۆشکی کۆن.")
        player.set_controls_enabled(true)
        _save_game()

func _begin_cabin_sequence() -> void:
    player.set_controls_enabled(false)
    _clear_dialogue()
    _make_dialogue_panel()
    speaker_label.text = "MIRA  •  لە دەرەوەی کۆشک"
    story_label.text = "«گوێت لێ بوو؟ کەسێک لە ناوەوەیە... بەڵام ئەم ماڵە دە ساڵە کەس تێیدا نیشتەجێ نییە.»\n\nدیلان دەستی بەرەو دەستگێڕەکە دەبات."
    _add_choice_button("بچۆ ژوورەوە و پشکنین بکە", func(): _choose_cabin(1))
    _add_choice_button("ڕێگری لە دیلان بکە", func(): _choose_cabin(2))

func _choose_cabin(choice: int) -> void:
    story_choice = choice
    friend_trust += 1 if choice == 2 else 0
    _save_game()
    _clear_dialogue()
    _make_dialogue_panel()
    speaker_label.text = "DILAN  •  QTE"
    story_label.text = "لە ناو تاریکیدا دەستێک لە ژێر دەرگاکەوە دەردەکەوێت!\nخێرا جووڵە بکە..."
    qte_active = true
    qte_time = 2.6
    qte_bar = ProgressBar.new()
    qte_bar.custom_minimum_size = Vector2(1000, 16)
    qte_bar.max_value = 100
    qte_bar.value = 100
    dialogue_column.add_child(qte_bar)
    _add_choice_button("E  /  Space  —  ئێستا!", func(): _finish_qte(true))

func _finish_qte(success: bool) -> void:
    if not qte_active:
        return
    qte_active = false
    _clear_dialogue()
    _make_dialogue_panel()
    if success:
        friend_trust += 1
        speaker_label.text = "بڕیاری سەرکەوتوو"
        story_label.text = "بە خێرایی دیلان ڕزگار دەکەیت. میرا دەرگاکە دادەخات، بەڵام دەنگێک لە ژێرزەمینەکەوە دێت..."
    else:
        speaker_label.text = "دواکەوتیت..."
        story_label.text = "دەستەکە دیلان دەکێشێتە ناو تاریکییەکەوە. میرا بە ترسەوە هاوارت بۆ دەکات. هێشتا هیوایەک ماوە."
    _add_choice_button("بەردەوام بە", func(): _next_story_scene(success))

func _next_story_scene(success: bool) -> void:
    _save_game()
    _clear_dialogue()
    _make_dialogue_panel()
    speaker_label.text = "CHAPTER 01  •  بڕیاری کۆتایی"
    if success and friend_trust >= 2:
        story_label.text = "دیلان لەگەڵتان دەمێنێتەوە. لە پەنجەرەکەوە سێبەرێک دەبینن کە وەک یەکێکتان دەچێت...\n\nئایا دەتەوێت بەدوای سێبەرەکەدا بچیت؟"
    else:
        story_label.text = "میرا دەڵێت: «ئەگەر لێرە بمێنین، هەموومان ون دەبین.» لە دوورەوە چرای ئۆتۆمبێلێک دەدرەوشێتەوە..."
    _add_choice_button("بەدوای دەنگەکەدا بچۆ", func(): _show_ending(true))
    _add_choice_button("هاوڕێکانت بپارێزە و هەڵبێن", func(): _show_ending(false))

func _show_ending(chase: bool) -> void:
    _save_game()
    _clear_dialogue()
    _make_dialogue_panel()
    speaker_label.text = "THE LAST NIGHT  •  کۆتایی بەشی یەکەم"
    if chase:
        story_label.text = "بە تەنها دەچیتە ناو دارستانەکە. سێبەرەکە وەستاوە... و بە دەنگی خۆت دەڵێت: «تۆ نابێت بگەڕێیتەوە.»\n\nکۆتایی: بانگی تاریکی"
    else:
        story_label.text = "هاوڕێکانت دەبەیتە دەرەوەی گوند. کاتێک دەگەڕێنەوە، کۆشکەکە لە پشتتانەوە ون بووە.\n\nکۆتایی: ڕزگاربوونی کاتی"
    _add_choice_button("دووبارە یاری بکە", func(): get_tree().reload_current_scene())

func _show_notice(title: String, message: String) -> void:
    _clear_dialogue()
    _make_dialogue_panel()
    speaker_label.text = title
    story_label.text = message
    _add_choice_button("باشە", func(): _clear_dialogue())

func _make_dialogue_panel() -> void:
    _clear_dialogue()
    dialogue_panel = PanelContainer.new()
    dialogue_panel.anchor_left = 0.035
    dialogue_panel.anchor_top = 0.57
    dialogue_panel.anchor_right = 0.965
    dialogue_panel.anchor_bottom = 0.96
    dialogue_panel.offset_left = 0
    dialogue_panel.offset_top = 0
    dialogue_panel.offset_right = 0
    dialogue_panel.offset_bottom = 0
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.025, 0.03, 0.04, 0.94)
    style.border_color = Color(0.38, 0.34, 0.29, 0.85)
    style.set_border_width_all(1)
    style.set_corner_radius_all(5)
    style.content_margin_left = 28
    style.content_margin_right = 28
    style.content_margin_top = 18
    style.content_margin_bottom = 18
    dialogue_panel.add_theme_stylebox_override("panel", style)
    ui.add_child(dialogue_panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    dialogue_panel.add_child(column)
    dialogue_column = column
    speaker_label = Label.new()
    speaker_label.add_theme_font_size_override("font_size", 15)
    speaker_label.add_theme_color_override("font_color", Color(0.78, 0.62, 0.43))
    column.add_child(speaker_label)
    story_label = Label.new()
    story_label.custom_minimum_size = Vector2(1000, 100)
    story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    story_label.add_theme_font_size_override("font_size", 19)
    story_label.add_theme_color_override("font_color", Color(0.91, 0.90, 0.86))
    column.add_child(story_label)
    button_row = HBoxContainer.new()
    button_row.add_theme_constant_override("separation", 12)
    column.add_child(button_row)

func _add_choice_button(caption: String, action: Callable) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(0, 42)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 16)
    button.add_theme_color_override("font_color", Color(0.94, 0.91, 0.84))
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.13, 0.15, 0.17, 0.96)
    normal.border_color = Color(0.42, 0.35, 0.26)
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(3)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", normal)
    button.pressed.connect(action)
    button_row.add_child(button)

func _clear_dialogue() -> void:
    qte_bar = null
    if dialogue_panel and is_instance_valid(dialogue_panel):
        dialogue_panel.queue_free()
    dialogue_panel = null
    dialogue_column = null
    button_row = null

func _box(label: String, pos: Vector3, size: Vector3, material: Material, collision := true) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = label
    body.position = pos
    var mesh := MeshInstance3D.new()
    var shape_mesh := BoxMesh.new()
    shape_mesh.size = size
    mesh.mesh = shape_mesh
    mesh.material_override = material
    body.add_child(mesh)
    if collision:
        var col := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        col.shape = shape
        body.add_child(col)
    add_child(body)
    return body

func _mat(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.95
    if surface_texture:
        material.albedo_texture = surface_texture
    return material
