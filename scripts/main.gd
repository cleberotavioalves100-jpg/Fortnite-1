extends Node3D

var player: CharacterBody3D
var camera: Camera3D
var piece_label: Label
var selected_piece := 0
var pieces := ["PAREDE", "PISO", "RAMPA"]

func _ready() -> void:
    _make_world()
    _make_player()
    _make_hud()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _make_world() -> void:
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(220, 220)
    ground.mesh = plane
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.20, 0.48, 0.23)
    ground.material_override = mat
    add_child(ground)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55, -25, 0)
    sun.light_energy = 1.3
    add_child(sun)

    for i in range(24):
        var tree := MeshInstance3D.new()
        var trunk := CylinderMesh.new()
        trunk.top_radius = 0.25
        trunk.bottom_radius = 0.35
        trunk.height = 2.2
        tree.mesh = trunk
        tree.position = Vector3(randf_range(-90, 90), 1.1, randf_range(-90, 90))
        var bark := StandardMaterial3D.new()
        bark.albedo_color = Color(0.30, 0.16, 0.07)
        tree.material_override = bark
        add_child(tree)

        var crown := MeshInstance3D.new()
        var foliage := SphereMesh.new()
        foliage.radius = 1.5
        foliage.height = 2.8
        crown.mesh = foliage
        crown.position = tree.position + Vector3(0, 2.1, 0)
        var leaves := StandardMaterial3D.new()
        leaves.albedo_color = Color(0.08, 0.34, 0.12)
        crown.material_override = leaves
        add_child(crown)

    for p in [Vector3(12, 1.5, -12), Vector3(-18, 1.5, 8), Vector3(25, 1.5, 22)]:
        var building := MeshInstance3D.new()
        var box := BoxMesh.new()
        box.size = Vector3(7, 3, 7)
        building.mesh = box
        building.position = p
        var wall := StandardMaterial3D.new()
        wall.albedo_color = Color(0.55, 0.48, 0.35)
        building.material_override = wall
        add_child(building)

func _make_player() -> void:
    player = CharacterBody3D.new()
    player.position = Vector3(0, 1.2, 0)
    var shape := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.height = 1.8
    capsule.radius = 0.42
    shape.shape = capsule
    player.add_child(shape)

    var body := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.height = 1.8
    mesh.radius = 0.42
    body.mesh = mesh
    var skin := StandardMaterial3D.new()
    skin.albedo_color = Color(0.15, 0.45, 0.95)
    body.material_override = skin
    player.add_child(body)

    camera = Camera3D.new()
    camera.position = Vector3(0, 2.2, 5.5)
    camera.rotation_degrees.x = -12
    player.add_child(camera)
    camera.current = true
    add_child(player)

func _make_hud() -> void:
    var layer := CanvasLayer.new()
    layer.name = "CanvasLayer"
    add_child(layer)
    var info := Label.new()
    info.position = Vector2(18, 16)
    info.add_theme_font_size_override("font_size", 22)
    info.text = "FORTNITE 1  |  WASD: mover  •  Espaço: pular\n1/2/3: construção  •  Clique: construir  •  Esc: mouse"
    layer.add_child(info)

    piece_label = Label.new()
    piece_label.position = Vector2(18, 90)
    piece_label.add_theme_font_size_override("font_size", 24)
    _update_piece_label()
    layer.add_child(piece_label)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        player.rotate_y(-event.relative.x * 0.0025)
        camera.rotate_x(-event.relative.y * 0.002)
        camera.rotation.x = clamp(camera.rotation.x, -1.1, 0.5)
    elif event is InputEventKey and event.pressed:
        if event.keycode == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        elif event.keycode == KEY_1:
            _select_piece(0)
        elif event.keycode == KEY_2:
            _select_piece(1)
        elif event.keycode == KEY_3:
            _select_piece(2)
        elif event.keycode == KEY_SPACE and player.is_on_floor():
            player.velocity.y = 7.0
    elif event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
                Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
            else:
                _build_piece()

func _select_piece(index: int) -> void:
    selected_piece = index
    _update_piece_label()

func _update_piece_label() -> void:
    if is_instance_valid(piece_label):
        piece_label.text = "Construção: " + pieces[selected_piece]

func _build_piece() -> void:
    var block := MeshInstance3D.new()
    var box := BoxMesh.new()
    match selected_piece:
        0:
            box.size = Vector3(3.5, 2.8, 0.25)
        1:
            box.size = Vector3(3.5, 0.2, 3.5)
        2:
            box.size = Vector3(3.5, 0.25, 3.5)
    block.mesh = box
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.48, 0.27, 0.11)
    block.material_override = material
    var forward := -player.global_transform.basis.z
    block.position = player.global_position + forward * 4.0 + Vector3(0, 1.5, 0)
    if selected_piece == 2:
        block.rotation_degrees.x = -25
    add_child(block)

func _physics_process(delta: float) -> void:
    var input_dir := Vector2(
        Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
        Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    )
    var direction := (player.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    player.velocity.x = direction.x * 7.0
    player.velocity.z = direction.z * 7.0
    if not player.is_on_floor():
        player.velocity.y -= 18.0 * delta
    player.move_and_slide()
