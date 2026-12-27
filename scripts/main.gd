extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const Models = preload("res://scripts/model_assets.gd")
const SAVE_PATH := "user://chapter1.cfg"
var collected: Array[int] = []
var golden_cat: Node3D
var save_timer := 0.0
var player: CharacterBody3D
var quest_started := false
var mushrooms_found := 0
var boss_awake := false
var portal_open := false
var status_label: Label
var quest_label: Label
var interact_label: Label
var interact_target: Node3D
var wolf: Node3D
var npc: Node3D
var portal: Node3D
var mushrooms: Array[Node3D] = []
var boss_hp := 4
var player_hp := 5
var boss_defeated := false
var chapter_complete := false
var message := ""
var message_time := 0.0
var attack_cooldown := 0.0
var wolf_cooldown := 1.0
var touch_layer: CanvasLayer
var touch_buttons: Array[TouchScreenButton] = []
var waypoint_label: Label
var health_label: Label
var completion_panel: PanelContainer

func _ready() -> void:
    _build_world()
    _build_ui()
    _spawn_player()
    if Updater.resume_game:
        _restore_progress()
    else:
        _save_progress()
    _update_ui()
    if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
        _build_touch_controls()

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
    for edge in [-45.0,45.0]:
        var wall := _box("Limite", Vector3(edge,1.5,0), Vector3(1,3,90), Color(0.10,0.19,0.10))
        wall.get_child(0).hide()
        wall = _box("Limite", Vector3(0,1.5,edge), Vector3(90,3,1), Color(0.10,0.19,0.10))
        wall.get_child(0).hide()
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
    _make_golden_cat(Vector3(4,0,14))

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
    var obstacle := StaticBody3D.new()
    obstacle.position = p
    var collision := CollisionShape3D.new()
    var shape := CylinderShape3D.new()
    shape.radius = 0.48
    shape.height = tm.height
    collision.shape = shape
    collision.position.y = tm.height / 2.0
    obstacle.add_child(collision)
    add_child(obstacle)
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
    npc = n
    n.set_meta("kind","npc")
    n.set_meta("hint","Eldrin — Gardien de la forêt")
    register_interactable(n)
    if Models.attach(n, Models.QUEST_NPC, 1.8) != null:
        n.get_child(0).hide()
    _label_3d(n, "ELDRIN")

func _make_mushroom(p: Vector3, id: int) -> void:
    var root := Area3D.new()
    root.name = "Champignon lumineux " + str(id)
    root.position = p
    mushrooms.append(root)
    root.set_meta("kind","mushroom")
    root.set_meta("mushroom_id", id)
    root.set_meta("found",false)
    root.set_meta("hint","Ramasser le champignon lumineux")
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
    if Models.attach(root, Models.MUSHROOM, 0.9) != null:
        stem.hide()
        cap.hide()

func _make_wolf(p: Vector3) -> void:
    var w := _actor("Loup des ténèbres", p, Color(0.12,0.13,0.18), 2.5)
    wolf = w
    w.get_child(0).hide()
    _wolf_part(w, Vector3(0,0.9,0), Vector3(0.7,0.7,1.4), Color(0.10,0.12,0.16))
    _wolf_part(w, Vector3(0,1.25,-0.86), Vector3(0.55,0.53,0.56), Color(0.15,0.17,0.22))
    _wolf_part(w, Vector3(0,1.14,-1.28), Vector3(0.32,0.26,0.46), Color(0.08,0.09,0.11))
    for x in [-0.39,0.39]:
        for z in [-0.75,0.75]:
            _wolf_part(w, Vector3(x,0.35,z), Vector3(0.20,0.35,0.20), Color(0.09,0.11,0.15))
        _wolf_part(w, Vector3(x * 0.9,1.66,-0.83), Vector3(0.13,0.35,0.14), Color(0.11,0.13,0.17))
        _wolf_part(w, Vector3(x * 0.75,1.35,-1.18), Vector3(0.08,0.08,0.08), Color(1.0,0.3,0.15))
    _wolf_part(w, Vector3(0,0.95,1.5), Vector3(0.17,0.18,0.62), Color(0.10,0.12,0.16))
    var model := Models.attach(w, Models.BOSS, 2.5)
    if model != null:
        for child in w.get_children():
            if child is MeshInstance3D:
                child.hide()
    w.set_meta("kind","boss")
    w.set_meta("hint","Le Loup des ténèbres")
    register_interactable(w)
    _label_3d(w, "LOUP DES TÉNÈBRES")

func _wolf_part(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
    var node := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 1.0
    mesh.height = 2.0
    node.mesh = mesh
    node.scale = size
    node.position = pos
    _mat(node,color)
    parent.add_child(node)

func _make_portal(p: Vector3) -> void:
    var a := Area3D.new()
    portal = a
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
    _label_3d(a, "PORTAIL")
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
    var model := Models.attach(player, Models.PLAYER, 1.8)
    if model != null:
        mesh.hide()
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
    panel.custom_minimum_size = Vector2(370,130)
    layer.add_child(panel)
    var v := VBoxContainer.new()
    panel.add_child(v)
    status_label = Label.new()
    status_label.text = "CHAPITRE 1 — LA FORÊT DES MURMURES"
    v.add_child(status_label)
    quest_label = Label.new()
    v.add_child(quest_label)
    health_label = Label.new()
    v.add_child(health_label)
    waypoint_label = Label.new()
    v.add_child(waypoint_label)
    interact_label = Label.new()
    interact_label.position = Vector2(18,157)
    interact_label.add_theme_color_override("font_shadow_color", Color.BLACK)
    interact_label.add_theme_constant_override("shadow_offset_x", 2)
    interact_label.add_theme_constant_override("shadow_offset_y", 2)
    layer.add_child(interact_label)
    var settings_button := Button.new()
    settings_button.text = "⚙  Réglages"
    settings_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    settings_button.offset_left = -175
    settings_button.offset_right = -16
    settings_button.offset_top = 18
    settings_button.offset_bottom = 69
    settings_button.add_theme_font_size_override("font_size", 22)
    settings_button.pressed.connect(func(): Updater.show_settings(self))
    layer.add_child(settings_button)
    var menu_button := Button.new()
    menu_button.text = "Accueil"
    menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    menu_button.offset_left = -175
    menu_button.offset_right = -16
    menu_button.offset_top = 77
    menu_button.offset_bottom = 125
    menu_button.pressed.connect(func():
        _save_progress()
        get_tree().change_scene_to_file("res://scenes/menu.tscn"))
    layer.add_child(menu_button)

func _build_touch_controls() -> void:
    touch_layer = CanvasLayer.new()
    touch_layer.layer = 5
    add_child(touch_layer)
    _touch_button("↑","move_forward")
    _touch_button("←","move_left")
    _touch_button("↓","move_back")
    _touch_button("→","move_right")
    _touch_button("SAUT","jump")
    _touch_button("ACTION","interact")
    _layout_touch_controls()
    get_viewport().size_changed.connect(_layout_touch_controls)

func _touch_button(caption: String, action: String) -> void:
    var button := TouchScreenButton.new()
    var texture := Image.create(88,88,false,Image.FORMAT_RGBA8)
    texture.fill(Color(0.06,0.09,0.12,0.82))
    for x in range(88):
        for y in range(88):
            if x < 3 or y < 3 or x >= 85 or y >= 85:
                texture.set_pixel(x,y,Color(0.40,0.78,0.66,0.85))
    button.texture_normal = ImageTexture.create_from_image(texture)
    var pressed := texture.duplicate() as Image
    pressed.fill(Color(0.18,0.53,0.43,0.95))
    button.texture_pressed = ImageTexture.create_from_image(pressed)
    button.action = action
    button.passby_press = true
    if action == "interact":
        button.action = ""
        button.pressed.connect(interact)
    var label := Label.new()
    label.text = caption
    label.size = Vector2(88,88)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 19 if caption.length() > 2 else 32)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(label)
    touch_layer.add_child(button)
    touch_buttons.append(button)

func _layout_touch_controls() -> void:
    if touch_buttons.size() != 6:
        return
    var size := get_viewport().get_visible_rect().size
    var h := size.y
    var w := size.x
    var positions := [Vector2(112,h-222),Vector2(20,h-130),Vector2(112,h-130),Vector2(204,h-130),Vector2(w-208,h-130),Vector2(w-110,h-130)]
    for i in range(6):
        touch_buttons[i].position = positions[i]

func _process(delta: float) -> void:
    if chapter_complete:
        return
    save_timer += delta
    if save_timer >= 12.0:
        save_timer = 0.0
        _save_progress()
    if is_instance_valid(golden_cat):
        var t := Time.get_ticks_msec() / 1000.0
        golden_cat.position = Vector3(4.0 + sin(t * 0.22) * 2.4, 0.0, 14.0 + cos(t * 0.22) * 2.4)
        golden_cat.rotation.y = -t * 0.22
    message_time = maxf(0.0, message_time - delta)
    attack_cooldown = maxf(0.0, attack_cooldown - delta)
    wolf_cooldown = maxf(0.0, wolf_cooldown - delta)
    _find_target()
    if is_instance_valid(wolf) and boss_awake and not boss_defeated:
        var diff := player.global_position - wolf.global_position
        diff.y = 0
        if diff.length() > 1.6 and diff.length() < 12:
            wolf.position += diff.normalized() * delta * 1.65
        if diff.length() > 0.1:
            wolf.look_at(wolf.global_position + diff, Vector3.UP)
        if diff.length() < 2.5 and wolf_cooldown <= 0.0:
            wolf_cooldown = 1.25
            player_hp -= 1
            _say("Le loup te frappe ! Éloigne-toi puis reviens.",1.8)
            if player_hp <= 0:
                _respawn()
    if player.global_position.y < -10:
        _respawn()
    _update_ui()

func _say(text_value: String, seconds: float = 4.0) -> void:
    message = text_value
    message_time = seconds

func _respawn() -> void:
    player.position = Vector3(0,0.2,15)
    player.velocity = Vector3.ZERO
    player_hp = 5
    if not boss_defeated and is_instance_valid(wolf):
        boss_hp = 4
        boss_awake = false
        wolf.position = Vector3(0,0,-27)
    _say("Tu reprends ton souffle au point de départ. Progression conservée.")

func _find_target() -> void:
    interact_target = null
    if player == null:
        return
    var best := 3.5
    for n in get_tree().get_nodes_in_group("interactables"):
        if not is_instance_valid(n) or n.is_queued_for_deletion():
            continue
        var d: float = player.global_position.distance_to(n.global_position)
        if d < best:
            best = d
            interact_target = n

func _objective() -> Node3D:
    if not quest_started:
        return npc
    if mushrooms_found < 2:
        var nearest: Node3D
        var distance := INF
        for mushroom in mushrooms:
            if is_instance_valid(mushroom) and not mushroom.is_queued_for_deletion():
                var d := player.global_position.distance_to(mushroom.global_position)
                if d < distance:
                    nearest = mushroom
                    distance = d
        return nearest
    if not boss_defeated:
        return wolf
    return portal

func _update_ui() -> void:
    if not quest_started:
        quest_label.text = "Quête : parler à Eldrin"
    elif mushrooms_found < 2:
        quest_label.text = "Champignons lumineux : %d / 2" % mushrooms_found
    elif not boss_defeated:
        quest_label.text = "Vaincre le Loup des ténèbres : %d / 4" % (4 - boss_hp)
    else:
        quest_label.text = "Rejoindre le portail activé"
    health_label.text = "Vie : %d / 5" % player_hp
    var objective := _objective()
    if is_instance_valid(objective) and player:
        var diff := objective.global_position - player.global_position
        var local := player.global_basis.inverse() * diff
        var arrow := "↑" if local.z < -absf(local.x) else ("↓" if local.z > absf(local.x) else ("→" if local.x > 0 else "←"))
        waypoint_label.text = "Objectif %s  %d m" % [arrow,roundi(diff.length())]
    if message_time > 0.0:
        interact_label.text = message
    elif interact_target:
        interact_label.text = "ACTION / E — " + str(interact_target.get_meta("hint","Interagir"))
    else:
        interact_label.text = "Dirige-toi vers l’objectif. Sur mobile, glisse à droite pour tourner."

func interact() -> void:
    if chapter_complete:
        return
    _find_target()
    if interact_target == null:
        _say("Approche-toi de ton objectif.",1.6)
        return
    var kind: String = interact_target.get_meta("kind","")
    if kind == "npc":
        quest_started = true
        _say("Eldrin : trouve les deux champignons lumineux !")
    elif kind == "mushroom":
        if not quest_started:
            _say("Parle d’abord à Eldrin.")
            return
        if not interact_target.get_meta("found",false):
            interact_target.set_meta("found",true)
            mushrooms_found += 1
            collected.append(int(interact_target.get_meta("mushroom_id", 0)))
            interact_target.queue_free()
            if mushrooms_found == 2:
                _say("Les deux champignons sont réunis ! Va affronter le Loup des ténèbres.")
            else:
                _say("Champignon récupéré !")
    elif kind == "boss":
        if mushrooms_found != 2:
            _say("Réunis les deux champignons avant d'affronter le loup.")
            return
        if attack_cooldown > 0.0:
            return
        attack_cooldown = 0.6
        if not boss_awake:
            boss_awake = true
            wolf_cooldown = 1.4
        boss_hp -= 1
        if boss_hp <= 0:
            boss_defeated = true
            portal_open = true
            wolf.queue_free()
            _say("Loup vaincu ! Le portail est maintenant ouvert.")
        else:
            _say("Coup réussi ! Le loup prépare sa riposte.",1.2)
    elif kind == "portal":
        if portal_open:
            _finish_chapter()
        else:
            _say("Le portail est scellé. Termine la quête et vaincs le loup.")
    _save_progress()

func _finish_chapter() -> void:
    chapter_complete = true
    _save_progress()
    player.set_physics_process(false)
    player.set_process_unhandled_input(false)
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if is_instance_valid(touch_layer):
        touch_layer.visible = false
    var layer := CanvasLayer.new()
    layer.layer = 10
    add_child(layer)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(center)
    completion_panel = PanelContainer.new()
    center.add_child(completion_panel)
    var v := VBoxContainer.new()
    completion_panel.add_child(v)
    var title := Label.new()
    title.text = "CHAPITRE 1 TERMINÉ !"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",32)
    v.add_child(title)
    var detail := Label.new()
    detail.text = "Eldrin est sauvé. Le chapitre 2 sera disponible prochainement."
    v.add_child(detail)
    var restart := Button.new()
    restart.text = "Rejouer le chapitre"
    restart.custom_minimum_size.y = 52
    v.add_child(restart)
    restart.pressed.connect(func(): get_tree().reload_current_scene())

func _make_golden_cat(p: Vector3) -> void:
    golden_cat = Node3D.new()
    golden_cat.name = "Chat doré"
    golden_cat.position = p
    add_child(golden_cat)
    if Models.attach(golden_cat, Models.CAT, 0.75) == null:
        golden_cat.queue_free()
        golden_cat = null
        return
    _label_3d(golden_cat, "CHAT DORÉ")

func _save_progress() -> void:
    if not is_instance_valid(player):
        return
    var cfg := ConfigFile.new()
    cfg.set_value("chapter", "quest", quest_started)
    cfg.set_value("chapter", "collected", collected)
    cfg.set_value("chapter", "defeated", boss_defeated)
    cfg.set_value("chapter", "boss_hp", boss_hp)
    cfg.set_value("chapter", "hp", player_hp)
    cfg.set_value("chapter", "position", player.position)
    cfg.set_value("chapter", "finished", chapter_complete)
    cfg.save(SAVE_PATH)

func _restore_progress() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return
    quest_started = bool(cfg.get_value("chapter", "quest", false))
    collected.assign(cfg.get_value("chapter", "collected", []))
    mushrooms_found = mini(2, collected.size())
    for mushroom in mushrooms:
        if int(mushroom.get_meta("mushroom_id", -1)) in collected:
            mushroom.queue_free()
    boss_defeated = bool(cfg.get_value("chapter", "defeated", false))
    boss_hp = clampi(int(cfg.get_value("chapter", "boss_hp", 4)), 0, 4)
    portal_open = boss_defeated
    if boss_defeated and is_instance_valid(wolf):
        wolf.queue_free()
    player_hp = clampi(int(cfg.get_value("chapter", "hp", 5)), 1, 5)
    var saved = cfg.get_value("chapter", "position", Vector3(0,0.2,15))
    if saved is Vector3:
        player.position = saved
    if bool(cfg.get_value("chapter", "finished", false)):
        call_deferred("_finish_chapter")

func register_interactable(n: Node3D) -> void:
    n.add_to_group("interactables")

