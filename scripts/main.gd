extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
var player: CharacterBody3D
var quest_started := false
var mushrooms_found := 0
var boss_awake := false
var portal_open := false
var status_label: Label
var quest_label: Label
var interact_label: Label
var interact_target: Node3D

func _ready() -> void:
    _build_world()
    _build_ui()
    _spawn_player()
    _update_ui()

func _build_world() -> void:
    var env := WorldEnvironment.new()
    var e := Environment.new()
    e.background_mode = Environment.BG_SKY
    e.sky = Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.10, 0.19, 0.24)
    sky_mat.sky_horizon_color = Color(0.42, 0.52, 0.40)
    sky_mat.ground_bottom_color = Color(0.06, 0.09, 0.06)
    sky_mat.ground_horizon_color = Color(0.25, 0.31, 0.20)
    e.sky.sky_material = sky_mat
    e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color = Color(0.55, 0.65, 0.48)
    e.ambient_light_energy = 0.7
    env.environment = e
    add_child(env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    add_child(sun)

    _box("Sol", Vector3(0,-0.5,0), Vector3(90,1,90), Color(0.16,0.25,0.13))
    _box("Chemin", Vector3(0,0.02,0), Vector3(5,0.08,55), Color(0.30,0.25,0.16))
    for x in range(-38, 39, 6):
        for z in range(-38, 39, 7):
            if abs(x) < 6 and abs(z) < 20: continue
            _tree(Vector3(x,0,z))
    for i in range(24):
        var x := randf_range(-35,35)
        var z := randf_range(-35,35)
        if abs(x) > 5 or abs(z) > 18:
            _rock(Vector3(x,0,z), randf_range(0.5,1.4))

    _make_npc(Vector3(-3,0,-5))
    _make_mushroom(Vector3(-2,0,7), 1)
    _make_mushroom(Vector3(2,0,11), 2)
    _make_wolf(Vector3(0,0,-27))
    _make_portal(Vector3(0,0,31))

func _box(n: String, p: Vector3, s: Vector3, c: Color) -> StaticBody3D:
    var b := StaticBody3D.new()
    b.name = n
    b.position = p
    var m := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = s
    m.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = c
    m.material_override = mat
    b.add_child(m)
    var col := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = s
    col.shape = shape
    b.add_child(col)
    add_child(b)
    return b

func _tree(p: Vector3) -> void:
    var trunk := MeshInstance3D.new()
    var tm := CylinderMesh.new()
    tm.top_radius = 0.35
    tm.bottom_radius = 0.55
    tm.height = randf_range(4.0,6.5)
    trunk.mesh = tm
    trunk.position = p + Vector3(0,tm.height/2,0)
    _mat(trunk, Color(0.22,0.13,0.075))
    add_child(trunk)
    var crown := MeshInstance3D.new()
    var cm := SphereMesh.new()
    cm.radius = randf_range(2.0,3.0)
    cm.height = cm.radius*2.0
    crown.mesh = cm
    crown.position = p + Vector3(0,tm.height+1.1,0)
    _mat(crown, [Color(0.10,0.25,0.13),Color(0.13,0.31,0.16),Color(0.18,0.34,0.17)][randi()%3])
    add_child(crown)

func _rock(p: Vector3, scale_v: float) -> void:
    var n := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = scale_v
    mesh.height = scale_v*1.3
    n.mesh = mesh
    n.position = p + Vector3(0,scale_v*0.45,0)
    n.scale = Vector3(1.3,0.65,0.9)
    _mat(n, Color(0.25,0.28,0.22))
    add_child(n)

func _mat(node: MeshInstance3D, color: Color) -> void:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 0.95
    node.material_override = m

func _make_npc(p: Vector3) -> void:
    var n := _actor("Eldrin", p, Color(0.22,0.52,0.36), 1.8)
    n.set_meta("kind","npc")
    n.set_meta("hint","Eldrin — Gardien de la forêt")
    register_interactable(n)
    _label_3d(n, "ELDRIN")

func _make_mushroom(p: Vector3, id: int) -> void:
    var root := Area3D.new()
    root.name = "Champignon lumineux " + str(id)
    root.position = p
    root.set_meta("kind","mushroom")
    root.set_meta("found",false)
    register_interactable(root)
    var stem := MeshInstance3D.new()
    var sm := CylinderMesh.new()
    sm.top_radius = 0.12
    sm.bottom_radius = 0.17
    sm.height = 0.55
    stem.mesh = sm
    stem.position.y = 0.28
    _mat(stem, Color(0.82,0.78,0.56))
    root.add_child(stem)
    var cap := MeshInstance3D.new()
    var cm := SphereMesh.new()
    cm.radius = 0.38
    cm.height = 0.32
    cap.mesh = cm
    cap.position.y = 0.62
    _mat(cap, Color(0.30,0.95,0.70))
    var glow := StandardMaterial3D.new()
    glow.albedo_color = Color(0.35,1.0,0.75)
    glow.emission_enabled = true
    glow.emission = Color(0.15,1.0,0.65)
    glow.emission_energy_multiplier = 2.2
    cap.material_override = glow
    root.add_child(cap)
    var light := OmniLight3D.new()
    light.position.y = 0.8
    light.light_color = Color(0.25,1.0,0.65)
    light.light_energy = 0.8
    light.omni_range = 5
    root.add_child(light)
    var col := CollisionShape3D.new()
    var sh := SphereShape3D.new()
    sh.radius = 1.1
    col.shape = sh
    root.add_child(col)
    add_child(root)

func _make_wolf(p: Vector3) -> void:
    var w := _actor("Loup des ténèbres", p, Color(0.12,0.13,0.18), 2.5)
    w.set_meta("kind","boss")
    w.set_meta("hint","Le Loup des ténèbres")
    register_interactable(w)
    _label_3d(w, "LOUP DES TÉNÈBRES")

func _make_portal(p: Vector3) -> void:
    var a := Area3D.new()
    a.name = "Portail du chapitre 2"
    a.position = p
    a.set_meta("kind","portal")
    var ring := MeshInstance3D.new()
    var tor := TorusMesh.new()
    tor.inner_radius = 1.25
    tor.outer_radius = 1.55
    ring.mesh = tor
    ring.position.y = 2.0
    ring.rotation.x = PI/2
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.25,0.65,1.0)
    mat.emission_enabled = true
    mat.emission = Color(0.1,0.4,1.0)
    mat.emission_energy_multiplier = 2.5
    ring.material_override = mat
    a.add_child(ring)
    var col := CollisionShape3D.new()
    var sh := CylinderShape3D.new()
    sh.radius = 2.0
    sh.height = 4.0
    col.shape = sh
    a.add_child(col)
    a.set_meta("hint","Portail — chapitre 2")
    register_interactable(a)
    add_child(a)

func _actor(n: String, p: Vector3, c: Color, h: float) -> Node3D:
    var root := StaticBody3D.new()
    root.name = n
    root.position = p
    var body := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = 0.48
    mesh.height = h
    body.mesh = mesh
    body.position.y = h/2
    _mat(body,c)
    root.add_child(body)
    var col := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.48
    shape.height = h
    col.shape = shape
    col.position.y = h/2
    root.add_child(col)
    add_child(root)
    return root

func _label_3d(parent: Node3D, text_value: String) -> void:
    var l := Label3D.new()
    l.text = text_value
    l.position.y = 2.4
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.font_size = 32
    parent.add_child(l)

func _spawn_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Joueur"
    player.set_script(PLAYER_SCRIPT)
    player.position = Vector3(0,0.2,15)
    var mesh := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.42
    capsule.height = 1.8
    mesh.mesh = capsule
    mesh.position.y = 0.9
    _mat(mesh, Color(0.25,0.48,0.82))
    player.add_child(mesh)
    var col := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.42
    shape.height = 1.8
    col.shape = shape
    col.position.y = 0.9
    player.add_child(col)
    add_child(player)
    var cam_pivot := Node3D.new()
    cam_pivot.name = "CameraPivot"
    cam_pivot.position.y = 1.5
    player.add_child(cam_pivot)
    var cam := Camera3D.new()
    cam.position = Vector3(0,2.2,5.5)
    cam.rotation_degrees.x = -17
    cam.current = true
    cam_pivot.add_child(cam)

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(18,18)
    panel.custom_minimum_size = Vector2(360,90)
    layer.add_child(panel)
    var v := VBoxContainer.new()
    panel.add_child(v)
    status_label = Label.new()
    status_label.text = "CHAPITRE 1 — LA FORÊT DES MURMURES"
    v.add_child(status_label)
    quest_label = Label.new()
    v.add_child(quest_label)
    interact_label = Label.new()
    interact_label.text = "Approche-toi d'un personnage ou d'un objet et appuie sur E."
    interact_label.position = Vector2(18,118)
    layer.add_child(interact_label)

func _process(_delta: float) -> void:
    _find_target()
    _update_ui()

func _find_target() -> void:
    interact_target = null
    if player == null: return
    var best := 3.2
    for n in get_tree().get_nodes_in_group("interactables"):
        var d: float = player.global_position.distance_to(n.global_position)
        if d < best:
            best = d
            interact_target = n

func _update_ui() -> void:
    if quest_label:
        if not quest_started:
            quest_label.text = "Quête : parler à Eldrin"
        else:
            quest_label.text = "Champignons lumineux : %d / 2" % mushrooms_found
    if interact_label and interact_target:
        interact_label.text = "E — " + str(interact_target.get_meta("hint","Interagir"))

func interact() -> void:
    if interact_target == null: return
    var kind: String = interact_target.get_meta("kind","")
    if kind == "npc":
        quest_started = true
        interact_label.text = "Eldrin : Trouve les deux champignons lumineux dans la forêt !"
    elif kind == "mushroom" and quest_started and not interact_target.get_meta("found",false):
        interact_target.set_meta("found",true)
        mushrooms_found += 1
        interact_target.queue_free()
        if mushrooms_found == 2:
            portal_open = true
            quest_label.text = "Quête terminée ! Le portail est activé."
    elif kind == "boss":
        boss_awake = true
        interact_label.text = "Le Loup des ténèbres grogne. Le combat sera ajouté dans la prochaine étape."
    elif kind == "portal":
        if portal_open:
            interact_label.text = "Chapitre 1 terminé — le chapitre 2 sera bientôt disponible."
        else:
            interact_label.text = "Le portail est scellé. Termine d'abord la quête d'Eldrin."

func register_interactable(n: Node3D) -> void:
    n.add_to_group("interactables")
