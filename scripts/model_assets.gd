extends RefCounted

const ROOT := "res://assets/glb/"
const PLAYER := ROOT + "perso principal.glb"
const CAT := ROOT + "chat doré-local-dc9e22af.glb"
const BOSS := ROOT + "boss du chapitre 1-anime.glb"
const QUEST_NPC := ROOT + "missions secondaires CH 1.glb"
const MUSHROOM := ROOT + "champignons lumineux pour la 1 mission secondaire.glb"

static func attach(parent: Node3D, path: String, height: float) -> Node3D:
    if not ResourceLoader.exists(path):
        push_warning("Modèle absent : " + path)
        return null
    var packed := load(path) as PackedScene
    if packed == null:
        return null
    var model := packed.instantiate() as Node3D
    if model == null:
        return null
    var pivot := Node3D.new()
    pivot.name = "ModeleGLB"
    parent.add_child(pivot)
    pivot.add_child(model)
    var meshes := model.find_children("*", "MeshInstance3D", true, false)
    var bounds := AABB()
    var initialized := false
    for m in meshes:
        var mesh := m as MeshInstance3D
        if mesh.mesh == null:
            continue
        var transform := pivot.global_transform.affine_inverse() * mesh.global_transform
        var box := transform * mesh.get_aabb()
        if not initialized:
            bounds = box
            initialized = true
        else:
            bounds = bounds.merge(box)
    if initialized and bounds.size.y > 0.0001:
        var factor := height / bounds.size.y
        model.scale *= factor
        model.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
    var anim := animation_player(pivot)
    if anim != null:
        play_preferred(anim, ["idle", "repos", "stand", "rest"])
    return pivot

static func animation_player(node: Node) -> AnimationPlayer:
    if node == null:
        return null
    var found := node.find_children("*", "AnimationPlayer", true, false)
    return found[0] as AnimationPlayer if not found.is_empty() else null

static func play_preferred(anim: AnimationPlayer, candidates: Array, fallback: bool = true) -> void:
    if anim == null:
        return
    var names := anim.get_animation_list()
    if names.is_empty():
        return
    var target := ""
    for term in candidates:
        for clip in names:
            if String(clip).to_lower().contains(String(term)):
                target = String(clip)
                break
        if target != "":
            break
    if target == "" and fallback:
        for clip in names:
            if String(clip).to_lower() != "reset":
                target = String(clip)
                break
    if target != "" and anim.current_animation != target:
        anim.play(target, 0.18)
