extends Node3D

const JoystickScript = preload("res://scripts/virtual_joystick.gd")

# Fortnite 1 — protótipo original em Godot 4
# Controles: WASD, mouse, Espaço, Shift, Z/X/G construções, C câmera e clique esquerdo.

const WALK_SPEED := 7.0
const SPRINT_SPEED := 10.5
const JUMP_VELOCITY := 7.0
const GRAVITY := 20.0
const BUILD_DISTANCE := 5.0
const GRID_SIZE := 0.5

var player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var hud: CanvasLayer
var info_label: Label
var build_label: Label
var status_label: Label
var preview: MeshInstance3D

var selected_piece := 0
var piece_names := ["PAREDE", "PISO", "ESCADA"]
var health := 100
var shield := 100
var wood := 500
var mouse_sensitivity := 0.0024
var look_pitch := -0.18
var match_time := 0.0
var weapon_index := 0
var weapon_names := ["Pulso", "Rajada de Luz", "Lança-Tinta", "Arco de Energia", "Plasma", "Raio Gelado", "Eco Sônico", "Bolhas", "Estrela Veloz", "Canhão de Brinquedo", "Disco Prisma", "Martelo de Ondas"]
var weapon_model: MeshInstance3D
var weapon_variants: Array[Node3D] = []
var weapon_label: Label
var leg_left: Node3D
var leg_right: Node3D
var arm_left: Node3D
var arm_right: Node3D
var walk_phase := 0.0
var camera_zoomed_out := true
var network_send_timer := 0.0
var remote_players: Dictionary = {}
var network_label: Label
var ip_input: LineEdit
var joystick_control: Control
var input_mode := "PC"
var input_mode_check_timer := 0.0
var mobile_controls_layer: Control
var controls_settings_popup: PopupPanel
var hud_update_timer := 0.0
var mobile_input := {"forward": false, "back": false, "left": false, "right": false, "sprint": false}
var touch_look_sensitivity := 0.0035
var joystick_input := Vector2.ZERO
var ammo_count := 120
var ammo_reserve := 240
var aim_enabled := false
var medkit_count := 0
var weapon_pickups := 0
var show_fps := false
var fps_label: Label
var graphics_quality := 1
var shadows_enabled := true
var sun_light: DirectionalLight3D
var pause_menu_panel: PanelContainer
var menu_open := false
var exit_confirmation: ConfirmationDialog

func _ready() -> void:
    randomize()
    _create_environment()
    _create_map()
    _create_player()
    _create_loot_spawns()
    _create_hud()
    _create_mobile_controls()
    _create_multiplayer_controls()
    _create_controls_settings()
    _update_input_mode(true)
    _create_build_preview()
    _set_graphics_quality(graphics_quality)
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _create_environment() -> void:
    var world_environment := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.12, 0.32, 0.62)
    sky_material.sky_horizon_color = Color(0.62, 0.78, 0.92)
    sky_material.ground_bottom_color = Color(0.16, 0.20, 0.15)
    sky_material.ground_horizon_color = Color(0.48, 0.55, 0.42)
    sky.sky_material = sky_material
    environment.sky = sky
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.68, 0.74, 0.86)
    environment.ambient_light_energy = 0.65
    world_environment.environment = environment
    add_child(world_environment)

    var sun := DirectionalLight3D.new()
    sun_light = sun
    sun.name = "Sun"
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

func _create_map() -> void:
    # Chão com colisão para o personagem não atravessar o mapa.
    var ground_body := StaticBody3D.new()
    ground_body.name = "Ground"
    var ground_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(440, 440)
    ground_mesh.mesh = plane
    var ground_material := StandardMaterial3D.new()
    ground_material.albedo_color = Color(0.20, 0.43, 0.20)
    ground_material.albedo_texture = load("res://assets/textures/ground_grass.svg")
    ground_material.uv1_scale = Vector3(82, 82, 1)
    ground_material.roughness = 1.0
    ground_mesh.material_override = ground_material
    ground_body.add_child(ground_mesh)

    var ground_collision := CollisionShape3D.new()
    var ground_shape := BoxShape3D.new()
    ground_shape.size = Vector3(440, 1, 440)
    ground_collision.shape = ground_shape
    ground_collision.position.y = -0.5
    ground_body.add_child(ground_collision)
    add_child(ground_body)

    # Caminho central e pequenos pontos de interesse.
    _add_box_prop(Vector3(0, 0.04, 0), Vector3(12, 0.08, 440), Color(0.43, 0.39, 0.30), false)
    _add_building(Vector3(15, 0, -14), Vector3(9, 5, 8), Color(0.63, 0.49, 0.31))
    _add_building(Vector3(-18, 0, -9), Vector3(8, 4, 8), Color(0.55, 0.58, 0.62))
    _add_building(Vector3(22, 0, 24), Vector3(10, 6, 9), Color(0.67, 0.58, 0.40))
    _add_building(Vector3(-25, 0, 27), Vector3(8, 4, 10), Color(0.48, 0.58, 0.48))
    # Novos pontos de interesse da ilha Battle Royale.
    _add_building(Vector3(48, 0, -42), Vector3(13, 8, 12), Color(0.30, 0.48, 0.62))
    _add_building(Vector3(-52, 0, -48), Vector3(12, 7, 11), Color(0.62, 0.39, 0.25))
    _add_building(Vector3(55, 0, 54), Vector3(14, 9, 12), Color(0.42, 0.52, 0.39))
    _add_battle_royale_road(Vector3(15, 0.06, -14), Vector3(48, 0.06, -42))
    _add_battle_royale_road(Vector3(-18, 0.06, -9), Vector3(-52, 0.06, -48))
    _add_battle_royale_road(Vector3(22, 0.06, 24), Vector3(55, 0.06, 54))
    _add_battle_royale_road(Vector3(-25, 0.06, 27), Vector3(22, 0.06, 24))
    _create_battle_royale_mountains()
    _add_building(Vector3(145, 0, -128), Vector3(16, 9, 14), Color(0.34, 0.52, 0.68))
    _add_building(Vector3(-150, 0, 132), Vector3(15, 8, 13), Color(0.58, 0.43, 0.31))
    _add_building(Vector3(152, 0, 145), Vector3(18, 10, 15), Color(0.40, 0.57, 0.43))
    _add_battle_royale_road(Vector3(55, 0.06, 54), Vector3(145, 0.06, -128))
    _add_battle_royale_road(Vector3(-52, 0.06, -48), Vector3(-150, 0.06, 132))

    for i in range(92):
        var x := randf_range(-210.0, 210.0)
        var z := randf_range(-210.0, 210.0)
        if Vector2(x, z).length() < 13.0:
            continue
        if absf(x) < 8.0:
            continue
        _add_tree(Vector3(x, 0, z))

    for i in range(38):
        var rock_position := Vector3(randf_range(-200.0, 200.0), 0.0, randf_range(-200.0, 200.0))
        _add_rock(rock_position)
    _create_grass_multimesh(420)
    for i in range(30):
        _add_critter(Vector3(randf_range(-185.0, 185.0), 0.0, randf_range(-185.0, 185.0)), i % 2 == 0)
    for i in range(7):
        _add_npc(Vector3(randf_range(-34.0, 34.0), 0.0, randf_range(-35.0, 35.0)))

func _add_box_prop(pos: Vector3, size: Vector3, color: Color, solid: bool) -> void:
    var root: Node3D
    if solid:
        root = StaticBody3D.new()
    else:
        root = Node3D.new()
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    mesh_instance.material_override = material
    root.add_child(mesh_instance)
    if solid:
        var collision := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        collision.shape = shape
        root.add_child(collision)
    root.position = pos
    add_child(root)

func _add_building(pos: Vector3, size: Vector3, color: Color) -> void:
    var building := StaticBody3D.new()
    building.position = pos + Vector3(0, size.y * 0.5, 0)
    var mesh_instance := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh_instance.mesh = box
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.9
    mesh_instance.material_override = material
    building.add_child(mesh_instance)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    building.add_child(collision)

    # Janelas, molduras e porta dão escala e leitura visual às casas.
    var glass := StandardMaterial3D.new()
    glass.albedo_color = Color(0.20, 0.58, 0.78)
    glass.metallic = 0.18
    glass.roughness = 0.22
    var frame := StandardMaterial3D.new()
    frame.albedo_color = Color(0.18, 0.20, 0.22)
    frame.roughness = 0.8
    var front_z := -size.z * 0.5 - 0.045
    for side in [-1.0, 1.0]:
        var frame_mesh := MeshInstance3D.new()
        var frame_box := BoxMesh.new()
        frame_box.size = Vector3(1.12, 1.0, 0.10)
        frame_mesh.mesh = frame_box
        frame_mesh.position = Vector3(side * size.x * 0.25, size.y * 0.58, front_z)
        frame_mesh.material_override = frame
        building.add_child(frame_mesh)
        var glass_mesh := MeshInstance3D.new()
        var glass_box := BoxMesh.new()
        glass_box.size = Vector3(0.88, 0.76, 0.035)
        glass_mesh.mesh = glass_box
        glass_mesh.position = frame_mesh.position + Vector3(0, 0, -0.06)
        glass_mesh.material_override = glass
        building.add_child(glass_mesh)
    var door := MeshInstance3D.new()
    var door_box := BoxMesh.new()
    door_box.size = Vector3(0.92, 1.9, 0.09)
    door.mesh = door_box
    door.position = Vector3(0, 0.96, front_z)
    var door_mat := StandardMaterial3D.new()
    door_mat.albedo_color = Color(0.24, 0.13, 0.07)
    door_mat.roughness = 0.9
    door.material_override = door_mat
    building.add_child(door)
    add_child(building)

    # Telhado simples para dar silhueta às construções.
    var roof := MeshInstance3D.new()
    var roof_mesh := PrismMesh.new()
    roof_mesh.size = Vector3(size.x + 0.8, 1.2, size.z + 0.8)
    roof.mesh = roof_mesh
    roof.position = pos + Vector3(0, size.y + 0.5, 0)
    var roof_material := StandardMaterial3D.new()
    roof_material.albedo_color = color.darkened(0.22)
    roof.material_override = roof_material
    add_child(roof)

func _add_tree(pos: Vector3) -> void:
    var tree := Node3D.new()
    tree.position = pos
    tree.add_to_group("performance_decoration")
    var trunk := MeshInstance3D.new()
    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.top_radius = 0.22
    trunk_mesh.bottom_radius = 0.34
    trunk_mesh.height = 2.4
    trunk.mesh = trunk_mesh
    trunk.position.y = 1.2
    var bark := StandardMaterial3D.new()
    bark.albedo_color = Color(0.30, 0.17, 0.08)
    trunk.material_override = bark
    tree.add_child(trunk)

    var crown := MeshInstance3D.new()
    var crown_mesh := SphereMesh.new()
    crown_mesh.radius = randf_range(1.25, 1.8)
    crown_mesh.height = 2.8
    crown.mesh = crown_mesh
    crown.position.y = 3.0
    var leaves := StandardMaterial3D.new()
    leaves.albedo_color = Color(0.07, randf_range(0.25, 0.38), 0.11)
    crown.material_override = leaves
    tree.add_child(crown)
    add_child(tree)

func _create_grass_multimesh(tuft_count: int) -> void:
    # Centenas de lâminas em poucas chamadas de desenho.
    var blade_mesh := BoxMesh.new()
    blade_mesh.size = Vector3(0.065, 0.36, 0.035)
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.roughness = 1.0
    blade_mesh.material = material
    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.use_colors = true
    multimesh.mesh = blade_mesh
    multimesh.instance_count = tuft_count * 3
    var instance_index := 0
    for i in range(tuft_count):
        var tuft_pos := Vector3(randf_range(-112.0, 112.0), 0.0, randf_range(-112.0, 112.0))
        if absf(tuft_pos.x) <= 7.0:
            tuft_pos.x += 10.0 if tuft_pos.x >= 0.0 else -10.0
        for blade_index in range(3):
            var blade_height := randf_range(0.24, 0.48)
            var blade_pos := tuft_pos + Vector3(randf_range(-0.13, 0.13), blade_height * 0.5, randf_range(-0.13, 0.13))
            var rotation := Vector3(randf_range(-0.18, 0.18), randf_range(0.0, TAU), randf_range(-0.38, 0.38))
            var basis := Basis.from_euler(rotation).scaled(Vector3(1.0, blade_height / 0.36, 1.0))
            multimesh.set_instance_transform(instance_index, Transform3D(basis, blade_pos))
            var green := randf_range(0.78, 1.18)
            multimesh.set_instance_color(instance_index, Color(0.15 * green, randf_range(0.42, 0.68), 0.12 * green, 1.0))
            instance_index += 1
    var grass_instance := MultiMeshInstance3D.new()
    grass_instance.name = "GrassMultiMesh"
    grass_instance.multimesh = multimesh
    grass_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(grass_instance)

func _add_critter(pos: Vector3, rabbit: bool) -> void:
    var animal := Node3D.new()
    animal.position = pos
    animal.add_to_group("performance_decoration")
    var fur := StandardMaterial3D.new()
    fur.albedo_color = Color(0.72, 0.62, 0.43) if rabbit else Color(0.45, 0.34, 0.22)
    var body := MeshInstance3D.new()
    var body_mesh := SphereMesh.new()
    body_mesh.radius = 0.42 if rabbit else 0.55
    body_mesh.height = 0.75 if rabbit else 0.85
    body.mesh = body_mesh
    body.position.y = 0.48
    body.scale = Vector3(1.35, 0.8, 0.85)
    body.material_override = fur
    animal.add_child(body)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.25
    head_mesh.height = 0.42
    head.mesh = head_mesh
    head.position = Vector3(0, 0.58, -0.42)
    head.material_override = fur
    animal.add_child(head)
    if rabbit:
        for side in [-1.0, 1.0]:
            var ear := MeshInstance3D.new()
            var ear_mesh := CapsuleMesh.new()
            ear_mesh.radius = 0.07
            ear_mesh.height = 0.62
            ear.mesh = ear_mesh
            ear.position = Vector3(side * 0.12, 1.0, -0.46)
            ear.material_override = fur
            animal.add_child(ear)
    for side in [-1.0, 1.0]:
        for depth in [-1.0, 1.0]:
            var leg := MeshInstance3D.new()
            var leg_mesh := CapsuleMesh.new()
            leg_mesh.radius = 0.075
            leg_mesh.height = 0.38
            leg.mesh = leg_mesh
            leg.position = Vector3(side * 0.22, 0.2, depth * 0.22)
            leg.material_override = fur
            animal.add_child(leg)
    add_child(animal)

func _add_npc(pos: Vector3) -> void:
    var npc := StaticBody3D.new()
    npc.name = "Bot"
    npc.position = pos + Vector3(0, 0.9, 0)
    npc.set_meta("hp", 3)
    var outfit := StandardMaterial3D.new()
    outfit.albedo_color = Color(0.92, 0.48, 0.12)
    var body := MeshInstance3D.new()
    var body_mesh := CapsuleMesh.new()
    body_mesh.radius = 0.36
    body_mesh.height = 1.15
    body.mesh = body_mesh
    body.material_override = outfit
    npc.add_child(body)
    var skin := StandardMaterial3D.new()
    skin.albedo_color = Color(0.82, 0.65, 0.49)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.25
    head.mesh = head_mesh
    head.position.y = 0.82
    head.material_override = skin
    npc.add_child(head)
    for side in [-1.0, 1.0]:
        var arm := MeshInstance3D.new()
        var arm_mesh := CapsuleMesh.new()
        arm_mesh.radius = 0.10
        arm_mesh.height = 0.72
        arm.mesh = arm_mesh
        arm.position = Vector3(side * 0.43, 0.02, 0)
        arm.rotation.z = side * -0.2
        arm.material_override = outfit
        npc.add_child(arm)
        var leg := MeshInstance3D.new()
        var leg_mesh := CapsuleMesh.new()
        leg_mesh.radius = 0.13
        leg_mesh.height = 0.72
        leg.mesh = leg_mesh
        leg.position = Vector3(side * 0.18, -0.65, 0)
        var pants := StandardMaterial3D.new()
        pants.albedo_color = Color(0.12, 0.2, 0.34)
        leg.material_override = pants
        npc.add_child(leg)
    var collision := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.38
    shape.height = 1.8
    collision.shape = shape
    npc.add_child(collision)
    add_child(npc)

func _make_limb(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> Node3D:
    var pivot := Node3D.new()
    pivot.position = pos
    var mesh_instance := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = radius
    capsule.height = height
    mesh_instance.mesh = capsule
    mesh_instance.position.y = -height * 0.05
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mesh_instance.material_override = mat
    pivot.add_child(mesh_instance)
    parent.add_child(pivot)
    return pivot

func _create_weapon_model() -> void:
    # Blaster 3D estilizado feito com peças geométricas leves.
    weapon_model = MeshInstance3D.new()
    weapon_model.name = "Blaster3D"
    weapon_model.position = Vector3(0.38, -0.28, -0.68)
    camera.add_child(weapon_model)
    var body_mesh := BoxMesh.new()
    body_mesh.size = Vector3(0.20, 0.17, 0.62)
    weapon_model.mesh = body_mesh
    var body_mat := StandardMaterial3D.new()
    body_mat.albedo_color = Color(0.12, 0.17, 0.24)
    body_mat.metallic = 0.72
    body_mat.roughness = 0.28
    weapon_model.material_override = body_mat
    var barrel := MeshInstance3D.new()
    var barrel_mesh := CylinderMesh.new()
    barrel_mesh.top_radius = 0.045
    barrel_mesh.bottom_radius = 0.065
    barrel_mesh.height = 0.34
    barrel.mesh = barrel_mesh
    barrel.rotation.x = PI / 2.0
    barrel.position = Vector3(0, 0.015, -0.43)
    barrel.material_override = body_mat
    weapon_model.add_child(barrel)
    var grip := MeshInstance3D.new()
    var grip_mesh := BoxMesh.new()
    grip_mesh.size = Vector3(0.12, 0.28, 0.16)
    grip.mesh = grip_mesh
    grip.position = Vector3(0, -0.19, 0.12)
    grip.rotation.x = -0.18
    grip.material_override = body_mat
    weapon_model.add_child(grip)
    var top_rail := MeshInstance3D.new()
    var rail_mesh := BoxMesh.new()
    rail_mesh.size = Vector3(0.10, 0.045, 0.30)
    top_rail.mesh = rail_mesh
    top_rail.position = Vector3(0, 0.105, -0.08)
    top_rail.material_override = body_mat
    weapon_model.add_child(top_rail)
    var energy_strip := MeshInstance3D.new()
    var strip_mesh := BoxMesh.new()
    strip_mesh.size = Vector3(0.035, 0.055, 0.38)
    energy_strip.mesh = strip_mesh
    energy_strip.position = Vector3(0.112, 0.015, -0.06)
    var glow_mat := StandardMaterial3D.new()
    glow_mat.albedo_color = Color(0.18, 0.82, 1.0)
    glow_mat.emission_enabled = true
    glow_mat.emission = Color(0.08, 0.55, 1.0)
    energy_strip.material_override = glow_mat
    weapon_model.add_child(energy_strip)
    var muzzle := MeshInstance3D.new()
    var muzzle_mesh := CylinderMesh.new()
    muzzle_mesh.top_radius = 0.075
    muzzle_mesh.bottom_radius = 0.075
    muzzle_mesh.height = 0.08
    muzzle.mesh = muzzle_mesh
    muzzle.rotation.x = PI / 2.0
    muzzle.position = Vector3(0, 0.015, -0.62)
    muzzle.material_override = glow_mat
    weapon_model.add_child(muzzle)
    var prism := Node3D.new()
    prism.name = "PrismDiscVariant"
    var disc := MeshInstance3D.new()
    var disc_mesh := CylinderMesh.new()
    disc_mesh.top_radius = 0.24
    disc_mesh.bottom_radius = 0.24
    disc_mesh.height = 0.12
    disc.mesh = disc_mesh
    disc.rotation.x = deg_to_rad(90)
    var disc_mat := StandardMaterial3D.new()
    disc_mat.albedo_color = Color(0.65, 0.28, 1.0)
    disc_mat.emission_enabled = true
    disc_mat.emission = Color(0.35, 0.08, 0.8)
    disc.material_override = disc_mat
    prism.add_child(disc)
    var ring := MeshInstance3D.new()
    var ring_mesh := TorusMesh.new()
    ring_mesh.inner_radius = 0.18
    ring_mesh.outer_radius = 0.29
    ring.mesh = ring_mesh
    ring.rotation.x = deg_to_rad(90)
    ring.material_override = disc_mat
    prism.add_child(ring)
    weapon_model.add_child(prism)
    var wave_hammer := Node3D.new()
    wave_hammer.name = "WaveHammerVariant"
    var hammer_head := MeshInstance3D.new()
    var hammer_mesh := BoxMesh.new()
    hammer_mesh.size = Vector3(0.42, 0.22, 0.18)
    hammer_head.mesh = hammer_mesh
    var hammer_mat := StandardMaterial3D.new()
    hammer_mat.albedo_color = Color(0.12, 0.85, 0.68)
    hammer_mat.metallic = 0.35
    hammer_head.material_override = hammer_mat
    wave_hammer.add_child(hammer_head)
    var handle := MeshInstance3D.new()
    var handle_mesh := CylinderMesh.new()
    handle_mesh.top_radius = 0.035
    handle_mesh.bottom_radius = 0.035
    handle_mesh.height = 0.48
    handle.mesh = handle_mesh
    handle.position.y = -0.28
    handle.material_override = body_mat
    wave_hammer.add_child(handle)
    weapon_model.add_child(wave_hammer)
    prism.visible = false
    wave_hammer.visible = false
    # Silhuetas próprias para cada equipamento, usando peças geométricas leves.
    for variant_index in range(12):
        var variant := Node3D.new()
        variant.name = "WeaponVariant_%d" % variant_index
        var variant_mat := StandardMaterial3D.new()
        variant_mat.albedo_color = [Color("#55dfff"), Color("#ff985c"), Color("#67d9a2"), Color("#bd8cff"), Color("#ffc45b"), Color("#8be7ff"), Color("#ef8bd4"), Color("#79dfe8"), Color("#ffe27a"), Color("#b8c2d0"), Color("#9a65ef"), Color("#45e5bd")][variant_index]
        variant_mat.metallic = 0.42
        variant_mat.roughness = 0.3
        if variant_index == 1:
            for side in [-1.0, 1.0]:
                var barrel_part := MeshInstance3D.new()
                var barrel_shape := CylinderMesh.new()
                barrel_shape.top_radius = 0.035
                barrel_shape.bottom_radius = 0.045
                barrel_shape.height = 0.42
                barrel_part.mesh = barrel_shape
                barrel_part.rotation.x = PI / 2.0
                barrel_part.position = Vector3(side * 0.09, 0.0, -0.48)
                barrel_part.material_override = variant_mat
                variant.add_child(barrel_part)
        elif variant_index == 2 or variant_index == 7 or variant_index == 9:
            var tank := MeshInstance3D.new()
            var tank_shape := BoxMesh.new()
            tank_shape.size = Vector3(0.25, 0.28, 0.26)
            tank.mesh = tank_shape
            tank.position = Vector3(0, 0.0, 0.18)
            tank.material_override = variant_mat
            variant.add_child(tank)
            var nozzle := MeshInstance3D.new()
            var nozzle_shape := CylinderMesh.new()
            nozzle_shape.top_radius = 0.08
            nozzle_shape.bottom_radius = 0.08
            nozzle_shape.height = 0.24
            nozzle.mesh = nozzle_shape
            nozzle.rotation.x = PI / 2.0
            nozzle.position = Vector3(0, 0.0, -0.42)
            nozzle.material_override = variant_mat
            variant.add_child(nozzle)
        elif variant_index == 3:
            var bow := MeshInstance3D.new()
            var bow_shape := TorusMesh.new()
            bow_shape.inner_radius = 0.18
            bow_shape.outer_radius = 0.24
            bow.mesh = bow_shape
            bow.position = Vector3(0, 0.02, -0.22)
            bow.material_override = variant_mat
            variant.add_child(bow)
        elif variant_index == 4 or variant_index == 6:
            var energy_orb := MeshInstance3D.new()
            var orb_shape := SphereMesh.new()
            orb_shape.radius = 0.18
            orb_shape.height = 0.36
            energy_orb.mesh = orb_shape
            energy_orb.position = Vector3(0, 0.02, -0.36)
            variant_mat.emission_enabled = true
            variant_mat.emission = variant_mat.albedo_color * 0.45
            energy_orb.material_override = variant_mat
            variant.add_child(energy_orb)
            if variant_index == 6:
                var sonic_ring := MeshInstance3D.new()
                var ring_shape := TorusMesh.new()
                ring_shape.inner_radius = 0.12
                ring_shape.outer_radius = 0.2
                sonic_ring.mesh = ring_shape
                sonic_ring.position = Vector3(0, 0.02, -0.36)
                sonic_ring.material_override = variant_mat
                variant.add_child(sonic_ring)
        elif variant_index == 5:
            for side in [-1.0, 1.0]:
                var fin := MeshInstance3D.new()
                var fin_shape := PrismMesh.new()
                fin_shape.size = Vector3(0.12, 0.28, 0.20)
                fin.mesh = fin_shape
                fin.position = Vector3(side * 0.14, 0.08, -0.12)
                fin.material_override = variant_mat
                variant.add_child(fin)
        elif variant_index == 8 or variant_index == 11:
            var head_part := MeshInstance3D.new()
            var head_shape := BoxMesh.new()
            head_shape.size = Vector3(0.40, 0.22, 0.18)
            head_part.mesh = head_shape
            head_part.position = Vector3(0, 0.08, -0.18)
            head_part.material_override = variant_mat
            variant.add_child(head_part)
            var handle_part := MeshInstance3D.new()
            var handle_shape := CylinderMesh.new()
            handle_shape.top_radius = 0.035
            handle_shape.bottom_radius = 0.035
            handle_shape.height = 0.38
            handle_part.mesh = handle_shape
            handle_part.position = Vector3(0, -0.2, -0.18)
            handle_part.material_override = body_mat
            variant.add_child(handle_part)
        elif variant_index == 10:
            var star_disc := MeshInstance3D.new()
            var star_shape := PrismMesh.new()
            star_shape.size = Vector3(0.42, 0.12, 0.42)
            star_disc.mesh = star_shape
            star_disc.rotation.z = deg_to_rad(45)
            star_disc.position.z = -0.34
            star_disc.material_override = variant_mat
            variant.add_child(star_disc)
        else:
            var pulse_core := MeshInstance3D.new()
            var core_shape := SphereMesh.new()
            core_shape.radius = 0.11
            core_shape.height = 0.22
            pulse_core.mesh = core_shape
            pulse_core.position = Vector3(0, 0.02, -0.4)
            pulse_core.material_override = variant_mat
            variant.add_child(pulse_core)
        weapon_model.add_child(variant)
        weapon_variants.append(variant)
        variant.visible = false
    _select_weapon(0)
    _update_weapon_camera_visibility()

func _select_weapon(index: int) -> void:
    weapon_index = wrapi(index, 0, weapon_names.size())
    var colors := [Color(0.2,0.8,1.0), Color(0.9,0.4,0.2), Color(0.3,0.9,0.4), Color(0.7,0.4,1.0), Color(1.0,0.7,0.2), Color(0.4,0.9,1.0), Color(0.9,0.3,0.7), Color(0.3,0.8,0.9), Color(1.0,0.9,0.3), Color(0.8,0.8,0.8), Color(0.55,0.3,1.0), Color(0.25,0.95,0.72)]
    var mat := StandardMaterial3D.new()
    mat.albedo_color = colors[weapon_index]
    mat.metallic = 0.3
    weapon_model.material_override = mat
    for i in range(weapon_variants.size()):
        weapon_variants[i].visible = i == weapon_index
    var prism_variant := weapon_model.get_node_or_null("PrismDiscVariant")
    var hammer_variant := weapon_model.get_node_or_null("WaveHammerVariant")
    if is_instance_valid(prism_variant):
        prism_variant.visible = weapon_index == 10
    if is_instance_valid(hammer_variant):
        hammer_variant.visible = weapon_index == 11
    _update_hud()

func _fire_gadget() -> void:
    if ammo_count <= 0:
        info_label.text = "SEM MUNIÇÃO! Procure caixas de loot."
        return
    ammo_count -= 1
    var origin := camera.global_position
    var direction := -camera.global_transform.basis.z
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 65.0)
    query.exclude = [player.get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        var target: Object = hit.get("collider")
        if target is Node and target.has_meta("hp"):
            var hp := int(target.get_meta("hp")) - 1
            target.set_meta("hp", hp)
            if hp <= 0:
                target.queue_free()
    var flash := MeshInstance3D.new()
    var orb := SphereMesh.new()
    orb.radius = 0.1
    orb.height = 0.2
    flash.mesh = orb
    var glow := StandardMaterial3D.new()
    glow.albedo_color = Color(0.25, 0.85, 1.0)
    glow.emission_enabled = true
    glow.emission = Color(0.15, 0.65, 1.0)
    flash.material_override = glow
    flash.global_position = origin + direction * 1.2
    add_child(flash)
    get_tree().create_timer(0.09).timeout.connect(flash.queue_free)

func _add_rock(pos: Vector3) -> void:
    var rock := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = randf_range(0.45, 1.0)
    mesh.height = randf_range(0.7, 1.5)
    rock.mesh = mesh
    rock.position = pos + Vector3(0, mesh.height * 0.35, 0)
    rock.add_to_group("performance_decoration")
    rock.scale = Vector3(randf_range(0.8, 1.5), 0.8, randf_range(0.8, 1.5))
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.38, 0.40, 0.38)
    rock.material_override = material
    add_child(rock)

func _create_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0, 1.1, 8)

    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.height = 1.8
    capsule.radius = 0.42
    collision.shape = capsule
    player.add_child(collision)

    var body := MeshInstance3D.new()
    var body_mesh := CapsuleMesh.new()
    body_mesh.height = 1.0
    body_mesh.radius = 0.38
    body.mesh = body_mesh
    body.position.y = 0.05
    var body_material := StandardMaterial3D.new()
    body_material.albedo_color = Color(0.12, 0.39, 0.92)
    body.material_override = body_material
    player.add_child(body)
    leg_left = _make_limb(player, Vector3(-0.19, -0.42, 0), 0.16, 0.78, Color(0.08, 0.16, 0.30))
    leg_right = _make_limb(player, Vector3(0.19, -0.42, 0), 0.16, 0.78, Color(0.08, 0.16, 0.30))
    arm_left = _make_limb(player, Vector3(-0.48, 0.10, 0), 0.13, 0.78, Color(0.12, 0.39, 0.92))
    arm_right = _make_limb(player, Vector3(0.48, 0.10, 0), 0.13, 0.78, Color(0.12, 0.39, 0.92))

    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.28
    head_mesh.height = 0.56
    head.mesh = head_mesh
    head.position.y = 1.05
    var head_material := StandardMaterial3D.new()
    head_material.albedo_color = Color(0.88, 0.68, 0.52)
    head.material_override = head_material
    player.add_child(head)

    camera_pivot = Node3D.new()
    camera_pivot.position = Vector3(0, 1.35, 0)
    player.add_child(camera_pivot)
    camera = Camera3D.new()
    # Câmera sobre o ombro direito: desloca personagem à esquerda
    # sem mover a mira do centro da tela.
    camera.position = Vector3(1.15, 1.0, 5.6)
    camera.fov = 75
    camera.far = 220.0
    camera_pivot.add_child(camera)
    camera.current = true
    add_child(player)
    _create_weapon_model()

func _hud_panel(parent: Node, anchors: Vector4, offsets: Vector4, tint: Color = Color(0.035, 0.055, 0.09, 0.88)) -> PanelContainer:
    var panel := PanelContainer.new()
    panel.anchor_left = anchors.x
    panel.anchor_top = anchors.y
    panel.anchor_right = anchors.z
    panel.anchor_bottom = anchors.w
    panel.offset_left = offsets.x
    panel.offset_top = offsets.y
    panel.offset_right = offsets.z
    panel.offset_bottom = offsets.w
    var style := StyleBoxFlat.new()
    style.bg_color = tint
    style.border_color = Color(0.30, 0.72, 0.96, 0.95)
    style.set_border_width_all(2)
    style.set_corner_radius_all(8)
    style.content_margin_left = 10
    style.content_margin_right = 10
    style.content_margin_top = 7
    style.content_margin_bottom = 7
    panel.add_theme_stylebox_override("panel", style)
    parent.add_child(panel)
    return panel

func _hud_text(value: String, font_size: int, color: Color = Color.WHITE) -> Label:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    return label

func _create_hud() -> void:
    hud = CanvasLayer.new()
    hud.name = "HUD"
    add_child(hud)

    # Placar superior esquerdo.
    var match_panel := _hud_panel(hud, Vector4(0, 0, 0, 0), Vector4(14, 14, 286, 112))
    var match_box := VBoxContainer.new()
    match_panel.add_child(match_box)
    match_box.add_child(_hud_text("FORTLINE ISLAND", 19, Color(0.48, 0.86, 1.0)))
    status_label = _hud_text("", 14)
    match_box.add_child(status_label)
    
    # Minimapa estilizado no canto superior direito.
    var map_panel := _hud_panel(hud, Vector4(1, 0, 1, 0), Vector4(-190, 14, -14, 164), Color(0.08, 0.14, 0.17, 0.94))
    map_panel.custom_minimum_size = Vector2(176, 150)
    var map_box := VBoxContainer.new()
    map_panel.add_child(map_box)
    var map_title := _hud_text("MAPA  •  ILHA", 14, Color(0.65, 0.92, 1.0))
    map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_box.add_child(map_title)
    var map_view := ColorRect.new()
    map_view.custom_minimum_size = Vector2(150, 104)
    map_view.color = Color(0.18, 0.34, 0.28, 1.0)
    map_box.add_child(map_view)
    var map_hint := _hud_text("N  ▲     •     VOCÊ", 11, Color(0.85, 0.95, 0.82))
    map_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_box.add_child(map_hint)

    # Vida e escudo no canto inferior esquerdo.
    var vitals_panel := _hud_panel(hud, Vector4(0, 1, 0, 1), Vector4(14, -112, 250, -14))
    var vitals_box := VBoxContainer.new()
    vitals_panel.add_child(vitals_box)
    vitals_box.add_child(_hud_text("STATUS DO JOGADOR", 13, Color(0.75, 0.88, 1.0)))
    vitals_box.add_child(_hud_text("❤  VIDA     100 / 100", 16, Color(0.45, 1.0, 0.55)))
    vitals_box.add_child(_hud_text("◆  ESCUDO  100 / 100", 16, Color(0.35, 0.72, 1.0)))

    # Inventário na parte inferior direita.
    var inventory_panel := _hud_panel(hud, Vector4(1, 1, 1, 1), Vector4(-390, -106, -14, -14))
    var inventory_box := VBoxContainer.new()
    inventory_panel.add_child(inventory_box)
    var inventory_title := _hud_text("EQUIPAMENTOS  •  Q / E", 12, Color(0.72, 0.88, 1.0))
    inventory_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    inventory_box.add_child(inventory_title)
    var slots := HBoxContainer.new()
    slots.add_theme_constant_override("separation", 5)
    inventory_box.add_child(slots)
    var slot_names := ["1", "2", "3", "4", "5"]
    for slot_name in slot_names:
        var slot := PanelContainer.new()
        slot.custom_minimum_size = Vector2(48, 48)
        var slot_style := StyleBoxFlat.new()
        slot_style.bg_color = Color(0.12, 0.19, 0.27, 0.96)
        slot_style.border_color = Color(0.42, 0.68, 0.86, 0.95)
        slot_style.set_border_width_all(2)
        slot_style.set_corner_radius_all(5)
        slot.add_theme_stylebox_override("panel", slot_style)
        var slot_label := _hud_text(slot_name, 20, Color(0.9, 0.96, 1.0))
        slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        slot.add_child(slot_label)
        slots.add_child(slot)

    # Mira central discreta.
    var crosshair := _hud_text("＋", 25, Color(1.0, 1.0, 1.0, 0.92))
    crosshair.anchor_left = 0.5
    crosshair.anchor_right = 0.5
    crosshair.anchor_top = 0.5
    crosshair.anchor_bottom = 0.5
    crosshair.offset_left = -12
    crosshair.offset_right = 12
    crosshair.offset_top = -18
    crosshair.offset_bottom = 18
    crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hud.add_child(crosshair)

    # Peça de construção selecionada no centro inferior.
    build_label = _hud_text("", 15, Color(1.0, 0.88, 0.48))
    build_label.anchor_left = 0.5
    build_label.anchor_right = 0.5
    build_label.anchor_top = 1.0
    build_label.anchor_bottom = 1.0
    build_label.offset_left = -160
    build_label.offset_right = 160
    build_label.offset_top = -148
    build_label.offset_bottom = -116
    build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hud.add_child(build_label)

    info_label = _hud_text("WASD mover  •  SHIFT correr  •  ESPAÇO pular  •  Z/X/G construir  •  C câmera", 12, Color(0.88, 0.93, 1.0))
    fps_label = _hud_text("FPS: --", 13, Color(0.7, 0.95, 1.0))
    fps_label.position = Vector2(300, 42)
    fps_label.visible = false
    hud.add_child(fps_label)
    info_label.anchor_left = 0.5
    info_label.anchor_right = 0.5
    info_label.anchor_top = 0.0
    info_label.anchor_bottom = 0.0
    info_label.offset_left = -230
    info_label.offset_right = 230
    info_label.offset_top = 12
    info_label.offset_bottom = 32
    info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hud.add_child(info_label)

    weapon_label = _hud_text("", 13, Color(0.88, 0.94, 1.0))
    weapon_label.anchor_left = 0.5
    weapon_label.anchor_right = 0.5
    weapon_label.anchor_top = 1.0
    weapon_label.anchor_bottom = 1.0
    weapon_label.offset_left = -180
    weapon_label.offset_right = 180
    weapon_label.offset_top = -42
    weapon_label.offset_bottom = -16
    weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hud.add_child(weapon_label)
    _update_hud()
    _create_exit_button()

func _create_exit_button() -> void:
    var exit_button := Button.new()
    exit_button.text = "SAIR"
    exit_button.tooltip_text = "Sair do Fortnite 1"
    exit_button.anchor_left = 1.0
    exit_button.anchor_right = 1.0
    exit_button.anchor_top = 0.0
    exit_button.anchor_bottom = 0.0
    exit_button.offset_left = -110
    exit_button.offset_right = -14
    exit_button.offset_top = 174
    exit_button.offset_bottom = 216
    exit_button.focus_mode = Control.FOCUS_NONE
    exit_button.add_theme_font_size_override("font_size", 15)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.35, 0.06, 0.07, 0.92)
    style.border_color = Color(1.0, 0.42, 0.38, 0.95)
    style.set_border_width_all(2)
    style.set_corner_radius_all(8)
    exit_button.add_theme_stylebox_override("normal", style)
    var hover := style.duplicate()
    hover.bg_color = Color(0.58, 0.10, 0.10, 0.98)
    exit_button.add_theme_stylebox_override("hover", hover)
    exit_button.pressed.connect(_show_exit_confirmation)
    hud.add_child(exit_button)


func _show_exit_confirmation() -> void:
    if not is_instance_valid(exit_confirmation):
        exit_confirmation = ConfirmationDialog.new()
        exit_confirmation.title = "Sair do Fortnite 1"
        exit_confirmation.dialog_text = "Tem certeza de que deseja fechar o jogo?"
        exit_confirmation.confirmed.connect(func(): get_tree().quit())
        get_tree().root.add_child(exit_confirmation)
    exit_confirmation.popup_centered()


func _mobile_button(parent: Control, label_text: String, pos: Vector2, size: Vector2, callback: Callable = Callable()) -> Button:
    var button := Button.new()
    button.text = label_text
    button.position = pos
    button.size = size
    button.add_theme_font_size_override("font_size", 17)
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.035, 0.09, 0.16, 0.78)
    normal.border_color = Color(0.28, 0.76, 1.0, 0.95)
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(int(min(size.x, size.y) * 0.5))
    button.add_theme_stylebox_override("normal", normal)
    var pressed := normal.duplicate()
    pressed.bg_color = Color(0.10, 0.38, 0.58, 0.95)
    button.add_theme_stylebox_override("pressed", pressed)
    parent.add_child(button)
    if callback.is_valid():
        button.pressed.connect(callback)
    return button

func _create_mobile_controls() -> void:
    if OS.get_name() != "Android" and OS.get_name() != "iOS":
        return
    var layer := Control.new()
    layer.name = "MobileControls"
    mobile_controls_layer = layer
    layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.mouse_filter = Control.MOUSE_FILTER_PASS
    hud.add_child(layer)

    var left_pad := Control.new()
    left_pad.position = Vector2(24, -226)
    left_pad.anchor_top = 1.0
    left_pad.anchor_bottom = 1.0
    left_pad.size = Vector2(190, 226)
    layer.add_child(left_pad)

    joystick_control = JoystickScript.new()
    joystick_control.position = Vector2(0, 0)
    joystick_control.size = Vector2(180, 180)
    joystick_control.value_changed.connect(func(value: Vector2): joystick_input = value)
    left_pad.add_child(joystick_control)

    var sprint := _mobile_button(left_pad, "CORRER", Vector2(35, 184), Vector2(110, 38))
    sprint.button_down.connect(func(): mobile_input["sprint"] = true)
    sprint.button_up.connect(func(): mobile_input["sprint"] = false)

    var right_pad := Control.new()
    right_pad.anchor_left = 1.0
    right_pad.anchor_right = 1.0
    right_pad.anchor_top = 1.0
    right_pad.anchor_bottom = 1.0
    right_pad.offset_left = -230
    right_pad.offset_top = -410
    right_pad.offset_right = -18
    right_pad.offset_bottom = -18
    layer.add_child(right_pad)
    _mobile_button(right_pad, "CÂMERA", Vector2(112, 92), Vector2(92, 42), _toggle_camera)
    _mobile_button(right_pad, "ATIRAR", Vector2(112, 140), Vector2(92, 52), _fire_gadget)
    _mobile_button(right_pad, "MIRAR", Vector2(8, 158), Vector2(92, 42), _toggle_aim)
    _mobile_button(right_pad, "ZOOM", Vector2(8, 204), Vector2(92, 42), _toggle_aim)
    _mobile_button(right_pad, "RECARREGAR", Vector2(112, 204), Vector2(92, 42), _reload_ammo)
    var jump := _mobile_button(right_pad, "PULAR", Vector2(112, 12), Vector2(92, 64))
    jump.pressed.connect(func():
        if player.is_on_floor():
            player.velocity.y = JUMP_VELOCITY
    )
    _mobile_button(right_pad, "CONSTRUIR", Vector2(8, 92), Vector2(96, 72), _place_build_piece)
    _mobile_build_button(right_pad, "PAREDE", Vector2(8, 12), 0)
    _mobile_build_button(right_pad, "PISO", Vector2(8, 58), 1)
    _mobile_build_button(right_pad, "RAMPA", Vector2(8, 104), 2)
    _mobile_button(right_pad, "ARMA −", Vector2(8, 252), Vector2(92, 34), func(): _select_weapon(weapon_index - 1))
    _mobile_button(right_pad, "ARMA +", Vector2(112, 252), Vector2(92, 34), func(): _select_weapon(weapon_index + 1))
    _mobile_button(right_pad, "MENU", Vector2(8, 300), Vector2(92, 38), func(): _set_menu_open(not menu_open))
    _mobile_button(right_pad, "CONFIG", Vector2(8, 344), Vector2(92, 38), func(): controls_settings_popup.popup_centered())
    _create_mobile_crosshair(layer)



func _create_mobile_crosshair(parent: Control) -> void:
    var ring := Panel.new()
    ring.name = "MobileAimRing"
    ring.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    ring.position = Vector2(-13, -13)
    ring.size = Vector2(26, 26)
    ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var ring_style := StyleBoxFlat.new()
    ring_style.bg_color = Color(0.02, 0.03, 0.04, 0.12)
    ring_style.border_color = Color(1.0, 1.0, 1.0, 0.95)
    ring_style.set_border_width_all(2)
    ring_style.set_corner_radius_all(20)
    ring.add_theme_stylebox_override("panel", ring_style)
    parent.add_child(ring)
    var dot := ColorRect.new()
    dot.color = Color(1.0, 0.12, 0.12, 1.0)
    dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    dot.position = Vector2(-3, -3)
    dot.size = Vector2(6, 6)
    dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ring.add_child(dot)

func _toggle_aim() -> void:
    aim_enabled = not aim_enabled
    if is_instance_valid(camera):
        camera.fov = 42.0 if aim_enabled else 75.0

func _reload_ammo() -> void:
    if ammo_count >= 120 or ammo_reserve <= 0:
        return
    var needed := 120 - ammo_count
    var loaded := mini(needed, ammo_reserve)
    ammo_count += loaded
    ammo_reserve -= loaded
    _update_hud()

func _mobile_build_button(parent: Control, label_text: String, pos: Vector2, piece_index: int) -> void:
    var button := Button.new()
    button.position = pos
    button.size = Vector2(96, 42)
    button.text = label_text
    button.add_theme_font_size_override("font_size", 12)
    button.pressed.connect(func(): _select_piece(piece_index))
    parent.add_child(button)
    var preview_container := SubViewportContainer.new()
    preview_container.position = Vector2(2, 2)
    preview_container.size = Vector2(35, 35)
    preview_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(preview_container)
    var viewport := SubViewport.new()
    viewport.size = Vector2i(96, 96)
    viewport.transparent_bg = true
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    preview_container.add_child(viewport)
    var model_root := Node3D.new()
    viewport.add_child(model_root)
    var piece_mesh := MeshInstance3D.new()
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.62, 0.39, 0.18)
    piece_mesh.material_override = material
    match piece_index:
        0:
            var wall := BoxMesh.new()
            wall.size = Vector3(2.0, 2.0, 0.18)
            piece_mesh.mesh = wall
        1:
            var floor_mesh := BoxMesh.new()
            floor_mesh.size = Vector3(2.0, 0.18, 2.0)
            piece_mesh.mesh = floor_mesh
        2:
            var ramp := PrismMesh.new()
            ramp.size = Vector3(2.0, 1.2, 2.0)
            piece_mesh.mesh = ramp
            piece_mesh.rotation.x = deg_to_rad(-25.0)
    model_root.add_child(piece_mesh)
    var camera_3d := Camera3D.new()
    camera_3d.position = Vector3(3.0, 2.4, 4.0)
    camera_3d.look_at(Vector3.ZERO)
    camera_3d.current = true
    model_root.add_child(camera_3d)
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-35, -35, 0)
    light.light_energy = 1.4
    model_root.add_child(light)

func _update_input_mode(force: bool = false) -> void:
    var next_mode := "PC"
    var connected_pads := Input.get_connected_joypads()
    if not connected_pads.is_empty():
        next_mode = "CONTROLE"
    elif OS.get_name() == "Android" or OS.get_name() == "iOS":
        next_mode = "CELULAR"
    if not force and next_mode == input_mode:
        return
    input_mode = next_mode
    if is_instance_valid(mobile_controls_layer):
        mobile_controls_layer.visible = input_mode == "CELULAR"
    if is_instance_valid(joystick_control):
        joystick_control.visible = input_mode == "CELULAR"
    if input_mode != "CELULAR":
        joystick_input = Vector2.ZERO
        mobile_input["sprint"] = false
    if is_instance_valid(info_label):
        match input_mode:
            "PC":
                info_label.text = "WASD mover • SHIFT correr • ESPAÇO pular • Z/X/C construir"
            "CONTROLE":
                info_label.text = "CONTROLE • analógico mover • direito olhar • A pular • X usar"
            _:
                info_label.text = "TOQUE • joystick mover • arraste para olhar • botões para ações"

func _create_controls_settings() -> void:
    controls_settings_popup = PopupPanel.new()
    controls_settings_popup.size = Vector2i(390, 470)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 10)
    content.add_theme_constant_override("margin_left", 14)
    content.add_theme_constant_override("margin_right", 14)
    content.add_theme_constant_override("margin_top", 12)
    content.add_theme_constant_override("margin_bottom", 12)
    controls_settings_popup.add_child(content)
    var title := _hud_text("CONFIGURAÇÃO DOS CONTROLES", 14, Color(0.48, 0.86, 1.0))
    content.add_child(title)
    var mode_label := _hud_text("Modo detectado: " + input_mode, 13, Color(0.7, 0.9, 1.0))
    content.add_child(mode_label)
    var commands := _hud_text("PC: WASD mover | Shift correr | Espaço pular\nM menu | CONFIG configurações | Z parede | X piso | G rampa | C câmera\n\nControle: analógico esquerdo mover | direito olhar\nA pular | X usar | B construir | LB/RB equipamento\n\nCelular: joystick mover | arraste olhar\nBotões na tela: pular, usar e construções", 12)
    content.add_child(commands)

    var fps_toggle := CheckButton.new()
    fps_toggle.text = "Mostrar FPS"
    fps_toggle.button_pressed = show_fps
    fps_toggle.toggled.connect(func(enabled: bool): show_fps = enabled)
    content.add_child(fps_toggle)

    var quality_label := _hud_text("QUALIDADE GRÁFICA", 12, Color(0.7, 0.9, 1.0))
    content.add_child(quality_label)
    var quality_option := OptionButton.new()
    quality_option.add_item("Desempenho (mais FPS)", 0)
    quality_option.add_item("Econômica", 1)
    quality_option.add_item("Equilibrada", 2)
    quality_option.add_item("Alta", 3)
    quality_option.select(graphics_quality)
    quality_option.item_selected.connect(_set_graphics_quality)
    content.add_child(quality_option)

    var shadow_toggle := CheckButton.new()
    shadow_toggle.text = "Sombras dinâmicas"
    shadow_toggle.button_pressed = shadows_enabled
    shadow_toggle.toggled.connect(_set_shadows_enabled)
    content.add_child(shadow_toggle)

    var joystick_toggle := CheckButton.new()
    joystick_toggle.text = "Mostrar joystick virtual"
    joystick_toggle.button_pressed = true
    joystick_toggle.visible = input_mode == "CELULAR"
    joystick_toggle.toggled.connect(func(enabled: bool):
        if is_instance_valid(joystick_control):
            joystick_control.visible = enabled
        if not enabled:
            joystick_input = Vector2.ZERO
    )
    content.add_child(joystick_toggle)

    var wasd_toggle := CheckButton.new()
    wasd_toggle.text = "Mostrar dica WASD na tela"
    wasd_toggle.button_pressed = true
    wasd_toggle.visible = input_mode == "PC"
    wasd_toggle.toggled.connect(func(enabled: bool):
        if is_instance_valid(info_label):
            info_label.visible = enabled
    )
    content.add_child(wasd_toggle)

    var close_button := Button.new()
    close_button.text = "FECHAR"
    close_button.pressed.connect(func():
        controls_settings_popup.hide()
        if input_mode == "PC":
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    )
    content.add_child(close_button)
    add_child(controls_settings_popup)
    _create_pause_menu()


func _create_pause_menu() -> void:
    pause_menu_panel = _hud_panel(hud, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-165, -145, 165, 145), Color(0.025, 0.045, 0.075, 0.96))
    pause_menu_panel.visible = false
    var menu_box := VBoxContainer.new()
    menu_box.add_theme_constant_override("separation", 12)
    pause_menu_panel.add_child(menu_box)
    menu_box.add_child(_hud_text("FORTNITE-1 • MENU", 19, Color(0.48, 0.86, 1.0)))
    var resume_button := Button.new()
    resume_button.text = "CONTINUAR"
    resume_button.pressed.connect(func(): _set_menu_open(false))
    menu_box.add_child(resume_button)
    var config_button := Button.new()
    config_button.text = "CONFIGURAÇÕES"
    config_button.pressed.connect(func():
        _set_menu_open(false)
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        controls_settings_popup.popup_centered()
    )
    menu_box.add_child(config_button)
    menu_box.add_child(_hud_text("M abre/fecha o menu\nC alterna primeira e terceira pessoa", 12))



func _show_exit_confirmation() -> void:
    if not is_instance_valid(exit_confirmation):
        exit_confirmation = ConfirmationDialog.new()
        exit_confirmation.title = "Sair do Fortnite 1"
        exit_confirmation.dialog_text = "Tem certeza de que deseja fechar o jogo?"
        exit_confirmation.confirmed.connect(func(): get_tree().quit())
        get_tree().root.add_child(exit_confirmation)
    exit_confirmation.popup_centered()

func _set_menu_open(open: bool) -> void:
    menu_open = open
    if is_instance_valid(pause_menu_panel):
        pause_menu_panel.visible = open
    if open:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif input_mode == "PC":
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _create_loot_spawns() -> void:
    var drops := [
        [Vector3(10, 0.55, -12), "ammo"], [Vector3(-14, 0.55, -8), "medkit"],
        [Vector3(20, 0.55, 22), "shield"], [Vector3(-24, 0.55, 25), "weapon"],
        [Vector3(48, 0.55, -42), "ammo"], [Vector3(-52, 0.55, -48), "medkit"],
        [Vector3(55, 0.55, 54), "weapon"], [Vector3(4, 0.55, 28), "shield"],
        [Vector3(-38, 0.55, 40), "ammo"], [Vector3(38, 0.55, -30), "medkit"]
    ]
    for drop in drops:
        _spawn_loot_pickup(drop[0], drop[1])

func _spawn_loot_pickup(pos: Vector3, kind: String) -> void:
    var pickup := Area3D.new()
    pickup.position = pos
    pickup.name = "Loot_" + kind
    var mesh_instance := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = Vector3(0.72, 0.72, 0.72)
    mesh_instance.mesh = box
    var material := StandardMaterial3D.new()
    match kind:
        "ammo": material.albedo_color = Color(1.0, 0.72, 0.12)
        "medkit": material.albedo_color = Color(0.18, 0.95, 0.38)
        "shield": material.albedo_color = Color(0.15, 0.62, 1.0)
        _: material.albedo_color = Color(0.78, 0.34, 1.0)
    material.emission_enabled = true
    material.emission = material.albedo_color * 0.5
    mesh_instance.material_override = material
    pickup.add_child(mesh_instance)
    var collision := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 1.25
    collision.shape = sphere
    pickup.add_child(collision)
    pickup.body_entered.connect(func(body):
        if body == player:
            _collect_loot_pickup(kind, pickup)
    )
    add_child(pickup)

func _collect_loot_pickup(kind: String, pickup: Area3D) -> void:
    match kind:
        "ammo":
            ammo_count += 30
        "medkit":
            medkit_count += 1
            health = mini(100, health + 35)
        "shield":
            shield = mini(100, shield + 35)
        "weapon":
            weapon_pickups += 1
            ammo_count += 20
            _select_weapon(weapon_index + 1)
    pickup.queue_free()
    _update_hud()

func _create_build_preview() -> void:
    preview = MeshInstance3D.new()
    preview.name = "BuildPreview"
    var box := BoxMesh.new()
    box.size = Vector3(3.5, 2.8, 0.22)
    preview.mesh = box
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.3, 0.85, 1.0, 0.35)
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    preview.material_override = material
    add_child(preview)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventScreenDrag:
        # Arrastar o lado direito da tela controla a câmera; a área esquerda fica para o direcional.
        var screen_width := get_viewport().get_visible_rect().size.x
        if event.position.x > screen_width * 0.35:
            player.rotate_y(-event.relative.x * touch_look_sensitivity)
            look_pitch = clampf(look_pitch - event.relative.y * touch_look_sensitivity, -0.75, 0.42)
            camera_pivot.rotation.x = look_pitch
    elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        player.rotate_y(-event.relative.x * mouse_sensitivity)
        look_pitch = clampf(look_pitch - event.relative.y * mouse_sensitivity, -0.75, 0.42)
        camera_pivot.rotation.x = look_pitch
    elif event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_M:
                _set_menu_open(not menu_open)
            KEY_ESCAPE:
                if menu_open:
                    _set_menu_open(false)
                elif is_instance_valid(controls_settings_popup) and controls_settings_popup.visible:
                    controls_settings_popup.hide()
            KEY_Q:
                _select_weapon(weapon_index - 1)
            KEY_E:
                _select_weapon(weapon_index + 1)
            KEY_Z:
                _select_piece(0)
            KEY_X:
                _select_piece(1)
            KEY_G:
                _select_piece(2)
            KEY_C:
                _toggle_camera()
            KEY_SPACE:
                if player.is_on_floor():
                    player.velocity.y = JUMP_VELOCITY
    elif event is InputEventJoypadButton and event.pressed:
        match event.button_index:
            JOY_BUTTON_A:
                if player.is_on_floor():
                    player.velocity.y = JUMP_VELOCITY
            JOY_BUTTON_X:
                _fire_gadget()
            JOY_BUTTON_B:
                _place_build_piece()
            JOY_BUTTON_LEFT_SHOULDER:
                _select_weapon(weapon_index - 1)
            JOY_BUTTON_RIGHT_SHOULDER:
                _select_weapon(weapon_index + 1)
            JOY_BUTTON_DPAD_LEFT:
                _select_piece(0)
            JOY_BUTTON_DPAD_UP:
                _select_piece(1)
            JOY_BUTTON_DPAD_RIGHT:
                _select_piece(2)
    elif event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
                Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
            else:
                _fire_gadget()
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            _place_build_piece()

func _select_piece(index: int) -> void:
    selected_piece = clampi(index, 0, piece_names.size() - 1)
    _update_hud()
    _update_preview_mesh()

func _update_preview_mesh() -> void:
    var box := BoxMesh.new()
    match selected_piece:
        0:
            box.size = Vector3(3.5, 2.8, 0.22)
        1:
            box.size = Vector3(3.5, 0.22, 3.5)
        2:
            box.size = Vector3(3.5, 0.25, 3.5)
    preview.mesh = box

func _get_build_transform() -> Transform3D:
    var forward := -player.global_transform.basis.z
    var target := player.global_position + forward * BUILD_DISTANCE
    var snapped_x := snappedf(target.x, GRID_SIZE)
    var snapped_z := snappedf(target.z, GRID_SIZE)
    var yaw := player.rotation.y
    var height := 1.5
    if selected_piece == 1:
        height = 0.15
    elif selected_piece == 2:
        height = 0.55
    var basis := Basis(Vector3.UP, yaw)
    return Transform3D(basis, Vector3(snapped_x, height, snapped_z))

func _place_build_piece() -> void:
    if wood < 10:
        info_label.text = "Sem madeira suficiente! Explore o mapa."
        return
    var piece := StaticBody3D.new()
    piece.name = "Build_" + piece_names[selected_piece]
    var mesh_instance := MeshInstance3D.new()
    var box := BoxMesh.new()
    match selected_piece:
        0:
            box.size = Vector3(3.5, 2.8, 0.22)
        1:
            box.size = Vector3(3.5, 0.22, 3.5)
        2:
            box.size = Vector3(3.5, 0.25, 3.5)
    mesh_instance.mesh = box
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.48, 0.27, 0.11)
    material.roughness = 0.85
    mesh_instance.material_override = material
    piece.add_child(mesh_instance)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = box.size
    collision.shape = shape
    piece.add_child(collision)
    piece.global_transform = _get_build_transform()
    if selected_piece == 2:
        piece.rotate_object_local(Vector3.RIGHT, deg_to_rad(-22))
    add_child(piece)
    wood -= 10
    _update_hud()

func _update_hud() -> void:
    if is_instance_valid(status_label):
        status_label.text = "VIDA  %d/100     ESCUDO  %d/100\nMADEIRA  %d     MUNIÇÃO  %d\nKITS  %d     TEMPO  %02d:%02d" % [health, shield, wood, ammo_count, medkit_count, int(match_time) / 60, int(match_time) % 60]
    if is_instance_valid(build_label):
        build_label.text = "CONSTRUÇÃO: %s   |   10 MADEIRA" % piece_names[selected_piece]
    if is_instance_valid(weapon_label):
        weapon_label.text = "EQUIPAMENTO %d/12: %s" % [weapon_index + 1, weapon_names[weapon_index]]

func _process(delta: float) -> void:
    if is_instance_valid(fps_label):
        fps_label.visible = show_fps
        if show_fps:
            fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
    input_mode_check_timer -= delta
    if input_mode_check_timer <= 0.0:
        _update_input_mode()
        input_mode_check_timer = 0.5
    match_time += delta
    if is_instance_valid(preview) and is_instance_valid(player):
        preview.global_transform = _get_build_transform()
    hud_update_timer -= delta
    if hud_update_timer <= 0.0:
        _update_hud()
        hud_update_timer = 0.25

func _physics_process(delta: float) -> void:
    if not is_instance_valid(player) or menu_open:
        return

    var input_vector := joystick_input
    var pads := Input.get_connected_joypads()
    if not pads.is_empty() and input_mode == "CONTROLE":
        var pad_id: int = pads[0]
        input_vector.x = Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X)
        input_vector.y = Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_Y)
    if Input.is_key_pressed(KEY_A):
        input_vector.x -= 1.0
    if Input.is_key_pressed(KEY_D):
        input_vector.x += 1.0
    if Input.is_key_pressed(KEY_W):
        input_vector.y -= 1.0
    if Input.is_key_pressed(KEY_S):
        input_vector.y += 1.0
    input_vector = input_vector.limit_length()

    if not pads.is_empty() and input_mode == "CONTROLE":
        var pad_id: int = pads[0]
        var look_x := Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X)
        var look_y := Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y)
        if absf(look_x) > 0.12 or absf(look_y) > 0.12:
            player.rotate_y(-look_x * delta * 2.8)
            look_pitch = clampf(look_pitch - look_y * delta * 2.2, -0.75, 0.42)
            camera_pivot.rotation.x = look_pitch

    var forward := -player.global_transform.basis.z
    var right := player.global_transform.basis.x
    var move_direction := (right * input_vector.x + forward * -input_vector.y).normalized()
    var speed := SPRINT_SPEED if Input.is_key_pressed(KEY_SHIFT) or mobile_input["sprint"] or (not pads.is_empty() and Input.is_joy_button_pressed(pads[0], JOY_BUTTON_LEFT_STICK)) else WALK_SPEED
    player.velocity.x = move_direction.x * speed
    player.velocity.z = move_direction.z * speed

    if not player.is_on_floor():
        player.velocity.y -= GRAVITY * delta
    elif player.velocity.y < 0.0:
        player.velocity.y = 0.0

    player.move_and_slide()

    # Animação procedural simples: braços e pernas alternam durante a caminhada.
    var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
    if horizontal_speed > 0.15:
        walk_phase += delta * (10.0 if speed == SPRINT_SPEED else 7.0)
        var swing := sin(walk_phase) * clampf(horizontal_speed / SPRINT_SPEED, 0.0, 1.0)
        leg_left.rotation.x = swing * 0.72
        leg_right.rotation.x = -swing * 0.72
        arm_left.rotation.x = -swing * 0.48
        arm_right.rotation.x = swing * 0.48
    else:
        leg_left.rotation.x = move_toward(leg_left.rotation.x, 0.0, delta * 4.0)
        leg_right.rotation.x = move_toward(leg_right.rotation.x, 0.0, delta * 4.0)
        arm_left.rotation.x = move_toward(arm_left.rotation.x, 0.0, delta * 4.0)
        arm_right.rotation.x = move_toward(arm_right.rotation.x, 0.0, delta * 4.0)

    network_send_timer -= delta
    if multiplayer.multiplayer_peer is ENetMultiplayerPeer and network_send_timer <= 0.0:
        rpc("_receive_remote_state", multiplayer.get_unique_id(), player.global_position, player.rotation.y)
        network_send_timer = 0.05


func _set_graphics_quality(index: int) -> void:
    graphics_quality = clampi(index, 0, 3)
    var viewport := get_viewport()
    if graphics_quality == 0:
        viewport.msaa_3d = Viewport.MSAA_DISABLED
        camera.far = 65.0
    elif graphics_quality == 1:
        viewport.msaa_3d = Viewport.MSAA_DISABLED
        camera.far = 115.0
    elif graphics_quality == 2:
        viewport.msaa_3d = Viewport.MSAA_2X
        camera.far = 190.0
    else:
        viewport.msaa_3d = Viewport.MSAA_4X
        camera.far = 260.0
    var performance_mode := graphics_quality == 0
    var grass := get_node_or_null("GrassMultiMesh")
    if is_instance_valid(grass):
        grass.visible = not performance_mode
    for decoration in get_tree().get_nodes_in_group("performance_decoration"):
        if is_instance_valid(decoration):
            decoration.visible = not performance_mode
    _set_shadows_enabled(shadows_enabled and not performance_mode)

func _set_shadows_enabled(enabled: bool) -> void:
    shadows_enabled = enabled
    if is_instance_valid(sun_light):
        sun_light.shadow_enabled = enabled

func _toggle_camera() -> void:
    camera_zoomed_out = not camera_zoomed_out
    if camera_zoomed_out:
        camera.position = Vector3(1.15, 1.0, 5.6)
    else:
        camera.position = Vector3(0.0, 0.10, 0.12)
    _update_weapon_camera_visibility()


func _update_weapon_camera_visibility() -> void:
    if is_instance_valid(weapon_model):
        weapon_model.visible = not camera_zoomed_out


func _create_multiplayer_controls() -> void:
    var panel := _hud_panel(hud, Vector4(0.5, 0.0, 0.5, 0.0), Vector4(-205, 12, 205, 78))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 5)
    panel.add_child(row)
    ip_input = LineEdit.new()
    ip_input.placeholder_text = "IP do anfitrião"
    ip_input.text = "127.0.0.1"
    ip_input.custom_minimum_size = Vector2(112, 34)
    row.add_child(ip_input)
    var host_button := Button.new()
    host_button.text = "CRIAR"
    host_button.pressed.connect(_start_host)
    row.add_child(host_button)
    var join_button := Button.new()
    join_button.text = "ENTRAR"
    join_button.pressed.connect(_join_host)
    row.add_child(join_button)
    network_label = _hud_text("MULTIPLAYER: desconectado", 11, Color(0.72, 0.9, 1.0))
    network_label.anchor_left = 0.5
    network_label.anchor_right = 0.5
    network_label.offset_left = -180
    network_label.offset_right = 180
    network_label.offset_top = 82
    network_label.offset_bottom = 102
    network_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hud.add_child(network_label)


func _start_host() -> void:
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_server(2456, 8)
    if error != OK:
        network_label.text = "Falha ao criar sala: %s" % error
        return
    multiplayer.multiplayer_peer = peer
    multiplayer.peer_disconnected.connect(_remove_remote_player)
    network_label.text = "SALA criada • porta 2456 • informe seu IP"


func _join_host() -> void:
    var address := ip_input.text.strip_edges()
    if address.is_empty():
        network_label.text = "Digite o IP de quem criou a sala."
        return
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_client(address, 2456)
    if error != OK:
        network_label.text = "Não foi possível conectar: %s" % error
        return
    multiplayer.multiplayer_peer = peer
    multiplayer.peer_disconnected.connect(_remove_remote_player)
    network_label.text = "Conectando a %s..." % address


@rpc("any_peer", "unreliable")
func _receive_remote_state(peer_id: int, remote_position: Vector3, remote_yaw: float) -> void:
    if peer_id == multiplayer.get_unique_id():
        return
    var avatar: Node3D = remote_players.get(peer_id)
    if not is_instance_valid(avatar):
        avatar = _create_remote_avatar(peer_id)
        remote_players[peer_id] = avatar
    avatar.position = remote_position
    avatar.rotation.y = remote_yaw
    if is_instance_valid(network_label):
        network_label.text = "MULTIPLAYER: %d jogador(es) conectado(s)" % (remote_players.size() + 1)


func _create_remote_avatar(peer_id: int) -> Node3D:
    var avatar := Node3D.new()
    avatar.name = "RemotePlayer_%d" % peer_id
    var torso := MeshInstance3D.new()
    var torso_mesh := CapsuleMesh.new()
    torso_mesh.radius = 0.38
    torso_mesh.height = 1.0
    torso.mesh = torso_mesh
    var torso_mat := StandardMaterial3D.new()
    torso_mat.albedo_color = Color(0.95, 0.48, 0.12)
    torso.material_override = torso_mat
    torso.position.y = 0.05
    avatar.add_child(torso)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.27
    head.mesh = head_mesh
    head.position.y = 0.88
    var head_mat := StandardMaterial3D.new()
    head_mat.albedo_color = Color(0.88, 0.68, 0.52)
    head.material_override = head_mat
    avatar.add_child(head)
    add_child(avatar)
    return avatar


func _remove_remote_player(peer_id: int) -> void:
    if remote_players.has(peer_id):
        var avatar: Node3D = remote_players[peer_id]
        if is_instance_valid(avatar):
            avatar.queue_free()
        remote_players.erase(peer_id)


func _add_battle_royale_road(start: Vector3, finish: Vector3) -> void:
    var delta := finish - start
    var road := MeshInstance3D.new()
    var road_mesh := PlaneMesh.new()
    road_mesh.size = Vector2(5.5, delta.length())
    road.mesh = road_mesh
    road.position = (start + finish) * 0.5
    road.rotation.y = atan2(delta.x, delta.z)
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.35, 0.36, 0.34)
    material.roughness = 1.0
    road.material_override = material
    add_child(road)


func _create_battle_royale_mountains() -> void:
    var mountain_spots := [
        Vector3(-108, 0, -78), Vector3(-112, 0, 25),
        Vector3(-75, 0, 108), Vector3(8, 0, 112),
        Vector3(92, 0, 98), Vector3(110, 0, 35),
        Vector3(108, 0, -70), Vector3(35, 0, -110)
    ]
    for i in range(mountain_spots.size()):
        var mountain := StaticBody3D.new()
        mountain.position = mountain_spots[i] + Vector3(0, 5.0, 0)
        var mesh_instance := MeshInstance3D.new()
        var mountain_mesh := SphereMesh.new()
        mountain_mesh.radius = 1.0
        mountain_mesh.height = 2.0
        mesh_instance.mesh = mountain_mesh
        var size := Vector3(13.0 + float(i % 3) * 3.0, 9.0 + float(i % 2) * 3.0, 12.0 + float(i % 4) * 2.0)
        mesh_instance.scale = size
        var material := StandardMaterial3D.new()
        material.albedo_color = Color(0.30, 0.39, 0.31)
        material.roughness = 1.0
        mesh_instance.material_override = material
        mountain.add_child(mesh_instance)
        var collision := CollisionShape3D.new()
        var shape := SphereShape3D.new()
        shape.radius = 8.0
        collision.shape = shape
        collision.scale = size / 16.0
        mountain.add_child(collision)
        add_child(mountain)
