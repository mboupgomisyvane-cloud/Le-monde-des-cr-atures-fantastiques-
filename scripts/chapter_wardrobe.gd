extends RefCounted
## A wardrobe made from the original rigged Yvane V4 clothing and arm meshes.
## The source head, skin, rig, animation library and collision capsule are never changed.
const CLOTH = preload("res://shaders/wardrobe.gdshader")
const REFERENCE = preload("res://assets/wardrobe/chapter_reference.webp")
const PROFILES = [
    ["Explorateur des murmures","#414c38","#262922","#4b3b32","#252622","#756b4c",0],
    ["Veste des courants","#24515c","#172e35","#273237","#26343a","#90b4b4",1],
    ["Manteau des ombres","#292b30","#374253","#26272a","#1b1b20","#81858a",2],
    ["Uniforme de la cité","#26334a","#212b40","#353b47","#232733","#c2a265",3],
    ["Voyageur des sables","#ad9879","#b5a58b","#9a8b71","#7b674d","#9b5540",4],
    ["Armure du domaine","#d4cbb6","#9c8b73","#353238","#51493d","#d3bb80",5],
    ["Veste de la gare","#2d4359","#a4a9aa","#25384a","#252d36","#8498aa",6],
    ["Blouson du royaume","#782d42","#e2d4c7","#302e36","#332c35","#d8b7a5",7],
    ["Tenue des aurores","#416977","#a9d6d5","#263e4d","#26333e","#9bdce0",8],
    ["Tenue de l’ultime aventure","#272f49","#777e9b","#25293a","#26293a","#dbc385",9],
    ["Tenue de fermier","#a73932","#342325","#345c81","#795039","#d3ae5e",10]
]

static func apply(visual: Node3D, chapter: int) -> void:
    if visual == null: return
    var index := clampi(chapter,1,PROFILES.size())-1
    if int(visual.get_meta("wardrobe_chapter",0)) == index+1: return
    # Spawned once per chapter (including portal returns and restored saves).
    var p: Array = PROFILES[index]
    var skels := visual.find_children("*","Skeleton3D",true,false)
    if skels.is_empty(): return
    var rig := skels[0] as Skeleton3D
    var previous := rig.get_node_or_null("CHKWardrobeDetails")
    if previous != null:
        rig.remove_child(previous)
        previous.queue_free()
    var details := Node3D.new()
    details.name="CHKWardrobeDetails"
    rig.add_child(details)
    for node in visual.find_children("*","MeshInstance3D",true,false):
        var mesh := node as MeshInstance3D
        var n := String(mesh.name)
        if not n.begins_with("OUTFIT_0__") and not n.begins_with("BODY__Bras_Peau"): continue
        if not mesh.has_meta("wardrobe_original_mesh"): mesh.set_meta("wardrobe_original_mesh",mesh.mesh)
        mesh.mesh=mesh.get_meta("wardrobe_original_mesh")
        mesh.show()
        mesh.material_override=null
        var region := 0
        if n.contains("Manche"): region=1
        elif n.contains("Ceinture"): region=2
        elif n.contains("Pantalon"): region=3
        elif n.contains("Chaussure"): region=4
        elif n.contains("Bras_Peau"): region=5
        if region==5 and index==4: continue # desert costume keeps the original exposed forearms
        if region==5:
            # Convert the rigged original arm to a full sleeve with extra cloth clearance.
            # Hands and fingers are separate original meshes and are untouched.
            mesh.mesh=_tailor(mesh.mesh,region,index)
        elif region==0 or region==1 or region==3 or region==4:
            mesh.mesh=_tailor(mesh.mesh,region,index)
        else:
            mesh.mesh=_tailor(mesh.mesh,region,index)
        mesh.material_override=_cloth(p,region,index,mesh.get_meta("wardrobe_original_mesh"))
    if index==4:
        _scarf(rig,details,Color(p[5]))
    elif index==5:
        _armor(rig,details,Color(p[4]),Color(p[5]))
    elif index==10:
        _farm_hat(rig,details)
    visual.set_meta("wardrobe_chapter",index+1)
    visual.set_meta("wardrobe_name",p[0])

# UV2 encodes the undeformed coordinates of each garment vertex. This keeps
# stitching, panels, lapels and closures fixed to the fabric during animations.
static func _tailor(source: Mesh, region: int, style: int) -> ArrayMesh:
    var result := ArrayMesh.new()
    for i in range(source.get_surface_count()):
        var a := source.surface_get_arrays(i)
        var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
        var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
        var uv2 := PackedVector2Array()
        var colors := PackedColorArray()
        uv2.resize(v.size())
        colors.resize(v.size())
        for j in range(v.size()):
            var pos := v[j]
            uv2[j]=Vector2(pos.x,pos.y)
            colors[j]=Color(clampf((pos.z+.25)*2.0,0,1),0,0,1)
            if region==5:
                pos += normals[j]*(.011 if style!=5 else .017)
            elif region==0:
                var expand := .007 if style==4 else (.014 if style==5 else .011)
                pos+=normals[j]*expand
                if style==2 and pos.y<1.10:
                    var lower:=1.0-smoothstep(.88,1.10,pos.y)
                    pos.y-=.10*lower
                    pos.x*=1.0+.11*lower
                    pos.z*=1.0+.13*lower
                if style==8 or style==9: pos+=normals[j]*.004
            elif region==1 and style==5:
                pos+=normals[j]*.018
            elif region==3 and style==4:
                pos+=normals[j]*.008
            v[j]=pos
        a[Mesh.ARRAY_VERTEX]=v
        a[Mesh.ARRAY_TEX_UV2]=uv2
        a[Mesh.ARRAY_COLOR]=colors
        result.add_surface_from_arrays(source.surface_get_primitive_type(i),a)
    return result

static func _cloth(p:Array,region:int,style:int,original:Mesh) -> ShaderMaterial:
    var m:=ShaderMaterial.new()
    m.shader=CLOTH
    m.set_shader_parameter("outer_color",Color(p[1]))
    m.set_shader_parameter("inner_color",Color(p[2]))
    m.set_shader_parameter("pants_color",Color(p[3]))
    m.set_shader_parameter("boot_color",Color(p[4]))
    m.set_shader_parameter("accent_color",Color(p[5]))
    m.set_shader_parameter("region",region)
    m.set_shader_parameter("style",style)
    m.set_shader_parameter("costume_reference",REFERENCE)
    if region!=5 and original.get_surface_count()>0:
        var old_mat:=original.surface_get_material(0) as StandardMaterial3D
        if old_mat!=null and old_mat.albedo_texture!=null:
            m.set_shader_parameter("photo_detail",old_mat.albedo_texture)
            m.set_shader_parameter("has_photo_detail",true)
    return m

static func _mat(color:Color,metal:float=0.0) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=color
    m.metallic=metal
    m.roughness=.38 if metal>.1 else .82
    return m

static func _attachment(rig:Skeleton3D,details:Node3D,bone:String) -> BoneAttachment3D:
    var a:=BoneAttachment3D.new()
    a.name="Wardrobe_"+bone
    # Keep BoneAttachment directly beneath Skeleton3D for its native pose binding.
    rig.add_child(a)
    a.bone_name=bone
    a.set_meta("wardrobe_accessory",true)
    # It must remain a Skeleton child; details owns its lifetime via tree_exiting.
    details.tree_exiting.connect(a.queue_free,CONNECT_ONE_SHOT)
    return a

static func _shape(parent:Node3D,mesh:Mesh,pos:Vector3,mat:Material,scale_v:Vector3=Vector3.ONE) -> MeshInstance3D:
    var n:=MeshInstance3D.new()
    n.mesh=mesh
    n.material_override=mat
    parent.add_child(n)
    n.position=pos
    n.scale=scale_v
    return n

static func _scarf(rig:Skeleton3D,details:Node3D,color:Color) -> void:
    var chest:=_attachment(rig,details,"Chest")
    var fabric:=_mat(color)
    var ring:=TorusMesh.new()
    ring.inner_radius=.068
    ring.outer_radius=.109
    ring.rings=32
    ring.ring_segments=12
    _shape(chest,ring,Vector3(0,.202,.005),fabric,Vector3(1,.75,1))
    # Three tapered folded textile strips, draped at the right shoulder.
    for i in range(3):
        var fold:=CapsuleMesh.new()
        fold.radius=.027
        fold.height=.28-float(i)*.026
        fold.radial_segments=12
        fold.rings=5
        var strip:=_shape(chest,fold,Vector3(.080+float(i)*.023,.040-float(i)*.019,.129),fabric,Vector3(1,.96,.28))
        strip.rotation.z=-.16-float(i)*.10

static func _armor(rig:Skeleton3D,details:Node3D,color:Color,trim:Color) -> void:
    for side in ["L","R"]:
        var a:=_attachment(rig,details,"UpperArm_"+side)
        var plate:=SphereMesh.new()
        plate.radius=.10
        plate.height=.18
        plate.radial_segments=16
        plate.rings=8
        var sign_v:=1.0 if side=="L" else -1.0
        _shape(a,plate,Vector3(sign_v*.020,.016,0),_mat(trim,.45),Vector3(1.05,.65,.82))
        _shape(a,plate,Vector3(sign_v*.023,.025,.002),_mat(color.lightened(.34),.6),Vector3(.90,.59,.78))

static func _farm_hat(rig:Skeleton3D,details:Node3D)->void:
    var bone:="Head" if rig.find_bone("Head")>=0 else "head"
    if rig.find_bone(bone)<0:return
    var head:=_attachment(rig,details,bone)
    var straw:=_mat(Color("#c8a05a"))
    var band:=_mat(Color("#634b30"))
    var brim:=CylinderMesh.new()
    brim.top_radius=.205
    brim.bottom_radius=.205
    brim.height=.025
    brim.radial_segments=40
    _shape(head,brim,Vector3(0,.177,0),straw)
    var crown:=CylinderMesh.new()
    crown.top_radius=.099
    crown.bottom_radius=.133
    crown.height=.136
    crown.radial_segments=36
    _shape(head,crown,Vector3(0,.254,0),straw)
    var trim:=CylinderMesh.new()
    trim.top_radius=.133
    trim.bottom_radius=.134
    trim.height=.026
    trim.radial_segments=36
    _shape(head,trim,Vector3(0,.203,0),band)
