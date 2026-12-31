extends RefCounted

const ROOT := "res://assets/glb/"
const PLAYER := ROOT + "Hero-Yvane-V4-Open3D.glb"
const CAT := ROOT + "chat doré-local-dc9e22af.glb"
const BOSS := ROOT + "boss du chapitre 1-anime.glb"
const QUEST_NPC := ROOT + "missions secondaires CH 1.glb"
const MUSHROOM := ROOT + "champignons lumineux pour la 1 mission secondaire.glb"

# Calculate imported geometry in a stable external pivot. Animation tracks may
# target the imported root; never apply the display scale/centering to that root.
static func mesh_bounds(node: Node3D) -> AABB:
    var bounds := AABB()
    var initialized := false
    for m in node.find_children("*", "MeshInstance3D", true, false):
        var mesh := m as MeshInstance3D
        if mesh.mesh == null: continue
        var transform := node.global_transform.affine_inverse() * mesh.global_transform
        var box := transform * mesh.get_aabb()
        if not initialized:
            bounds = box
            initialized = true
        else:
            bounds = bounds.merge(box)
    return bounds

static func attach(parent: Node3D, path: String, height: float, max_width: float=0.0, max_length: float=0.0) -> Node3D:
    if not ResourceLoader.exists(path):
        push_warning("Modèle absent : " + path)
        return null
    var packed := load(path) as PackedScene
    if packed == null: return null
    var model := packed.instantiate() as Node3D
    if model == null: return null
    var pivot := Node3D.new()
    pivot.name = "ModeleGLB"
    parent.add_child(pivot)
    var normalizer:=Node3D.new()
    normalizer.name="Normalisation"
    pivot.add_child(normalizer)
    normalizer.add_child(model)
    var bounds := mesh_bounds(pivot)
    # Long aquatic animals occupy the length of the continuous bridge.
    # This keeps their full body inside the viewing terrace.
    if max_width>0.0 and bounds.size.x>bounds.size.z:
        normalizer.rotation.y=PI/2.0
        bounds=mesh_bounds(pivot)
    if bounds.size.y>0.0001:
        var factor:=height/bounds.size.y
        if max_width>0.0 and bounds.size.x>0.0001: factor=minf(factor,max_width/bounds.size.x)
        if max_length>0.0 and bounds.size.z>0.0001: factor=minf(factor,max_length/bounds.size.z)
        normalizer.scale=Vector3.ONE*factor
        normalizer.position=-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
    improve_filtering(pivot)
    pivot.set_meta("display_bounds",mesh_bounds(pivot))
    pivot.set_meta("source_glb",path)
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
    if target == "":
        var synonyms: Dictionary={"idle":["repos","observation"],"walk":["marche"],"run":["course","galop"],"fly":["vol"],"hover":["levitation"],"attack":["attaque"]}
        for term in candidates:
            for synonym in synonyms.get(String(term),[]):
                for clip in names:
                    if String(clip).to_lower().contains(synonym):
                        target=String(clip)
                        break
                if target!="": break
            if target!="": break
    if target == "" and fallback:
        for clip in names:
            if String(clip).to_lower() != "reset":
                target = String(clip)
                break
    if target != "" and anim.current_animation != target:
        anim.play(target, 0.18)


# Preserve every imported texture, normal and PBR setting. Improve sampler quality only.
static func improve_filtering(node:Node3D) -> void:
    for child in node.find_children("*","MeshInstance3D",true,false):
        var mesh:=child as MeshInstance3D
        if mesh.mesh==null:continue
        for i in range(mesh.mesh.get_surface_count()):
            var m:=mesh.get_active_material(i) as StandardMaterial3D
            if m!=null and m.albedo_texture!=null:
                m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
