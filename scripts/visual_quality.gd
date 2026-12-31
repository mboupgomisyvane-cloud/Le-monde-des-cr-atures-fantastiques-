extends RefCounted
## Shared PBR detail maps, lighting and palette; no extra download or renderer switch.
static var _textures: Dictionary = {}
const Atmosphere=preload("res://scripts/world_atmosphere.gd")
# Zenith, horizon, distance haze, key light, density, key/fill, sun angles, bounce.
const PALETTES = [
    ["#175474","#efd6a4","#759e92","#ffdc9c",.0039,.98,.44,-35.,-37.,"#a4c4e6"],
    ["#236994","#f1e7cd","#8bbacf","#ffedcd",.0022,.95,.43,-46.,-28.,"#afc9df"],
    ["#10162f","#6e5f87","#505576","#b2d8ff",.0070,.85,.58,-31.,39.,"#a1beec"],
    ["#2b5684","#f1ad89","#ae9aa4","#ffcb93",.0028,.94,.46,-30.,-44.,"#baccec"],
    ["#196388","#ffce8b","#daac67","#ffdb95",.0028,.82,.39,-43.,-47.,"#d1d1e4"],
    ["#155294","#e8c889","#7c9fbe","#ffda9d",.0037,.78,.36,-34.,-32.,"#a7c7ec"],
    ["#182a48","#b36b76","#687b9c","#ffc390",.0028,.84,.51,-32.,-41.,"#b8cdec"],
    ["#526ac5","#ffbdae","#bd87b1","#ffe3b5",.0046,.79,.39,-37.,-35.,"#e2cbf4"]
]

static func light_environment(env:Environment,sun:DirectionalLight3D,chapter:int) -> void:
    var p:Array=PALETTES[clampi(chapter,1,8)-1]
    var sky:=env.sky.sky_material as ProceduralSkyMaterial if env.sky!=null else null
    if sky!=null:
        sky.sky_top_color=Color(p[0])
        sky.sky_horizon_color=Color(p[1])
        sky.ground_horizon_color=Color(p[1]).darkened(.14)
        sky.sky_curve=.29
        sky.sun_angle_max=0.0 if chapter==3 else 8.0
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color(p[9])
    env.ambient_light_energy=float(p[6])
    env.fog_light_color=Color(p[2])
    env.fog_density=float(p[4])
    env.fog_sky_affect=.20
    # Stay in the LDR range of Compatibility on Android. Correct the lights
    # before clipping, including the sky's diffuse contribution to light marble.
    env.ambient_light_sky_contribution=0.0
    env.adjustment_enabled=true
    env.adjustment_brightness=.985 if chapter!=3 else 1.04
    env.adjustment_contrast=1.025
    env.adjustment_saturation=1.035 if chapter!=3 else .96
    sun.light_color=Color(p[3])
    sun.light_energy=float(p[5])
    sun.rotation_degrees=Vector3(float(p[7]),float(p[8]),0)
    sun.shadow_enabled=true
    sun.shadow_bias=.12
    sun.shadow_normal_bias=1.53
    sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_blend_splits=true
    sun.directional_shadow_split_1=.23
    sun.directional_shadow_max_distance=68.0 if chapter!=3 else 60.0

static func attach_life(world:Node3D,player:Node3D,chapter:int):
    var atmosphere=Atmosphere.new()
    atmosphere.name="Atmosphere"
    world.add_child(atmosphere)
    atmosphere.install(world,player,chapter,texture_for("relief",false))
    return atmosphere

static func texture_for(category:String,is_normal:bool) -> NoiseTexture2D:
    var key:=category+str(is_normal)
    if _textures.has(key): return _textures[key]
    var noise:=FastNoiseLite.new()
    noise.seed=193+category.hash()%100
    noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    noise.frequency=.056 if category=="stone" else (.10 if category=="wood" else .18)
    noise.fractal_octaves=3
    var t:=NoiseTexture2D.new()
    t.width=256
    t.height=256
    t.seamless=true
    t.generate_mipmaps=true
    t.noise=noise
    t.as_normal_map=is_normal
    t.bump_strength=1.7 if category=="stone" else .85
    if not is_normal and category!="relief":
        var g:=Gradient.new()
        g.set_color(0,Color("#b9b9b9"))
        g.set_color(1,Color("#ffffff"))
        t.color_ramp=g
    _textures[key]=t
    return t

static func detail_material(m:StandardMaterial3D,key:String,emissive:float=0.0) -> void:
    if emissive>0.0: return
    var k:=key.to_lower()
    var category:="stone"
    if "wood" in k or "bark" in k or "timber" in k or "tronc" in k or "bois" in k: category="wood"
    elif "leaf" in k or "grass" in k or "bush" in k or "herbe" in k: category="ground"
    elif "gold" in k or "metal" in k or "iron" in k or "rail" in k or "cuivre" in k or k=="olympe_or":
        m.metallic=.48
        m.roughness=.43
        category="metal"
    elif "glass" in k or "water" in k or "vitre" in k or "eau" in k: return
    if category=="wood":m.roughness=.77
    if k.begins_with("candy"):
        m.albedo_texture=texture_for("stone",false)
        m.uv1_triplanar=true
        m.uv1_scale=Vector3.ONE*.065
        m.normal_enabled=false
        m.roughness=.94
        m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        return
    m.albedo_texture=texture_for(category,false)
    m.normal_enabled=true
    m.normal_texture=texture_for(category,true)
    m.normal_scale=.44 if category=="stone" else .25
    m.uv1_triplanar=true
    m.uv1_scale=Vector3.ONE*(.45 if category=="stone" else .9)
    m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
