extends RefCounted
## Shared PBR detail maps, lighting and palette; no extra download or renderer switch.
static var _textures: Dictionary = {}
const PALETTES = [
    ["#244d65","#c5e1c0","#99bca3","#ffe2b0",.0026,1.30,0.64,-40.0,-37.0],
    ["#2f75a3","#c8e8ed","#afd1e2","#e9f4ff",.0018,1.37,0.67,-48.0,-28.0],
    ["#142441","#52617e","#54637e","#bad9ff",.0065,1.00,0.69,-31.0,39.0],
    ["#355b92","#eed0bc","#c3b9c9","#ffe2be",.0021,1.37,0.65,-35.0,-44.0],
    ["#3c7ba9","#ffe0a6","#eac78b","#ffe3ae",.0015,1.43,0.62,-51.0,-47.0],
    ["#527fbd","#eaf1ff","#cdddf9","#fff6da",.0024,1.39,0.72,-43.0,-28.0],
    ["#192d4a","#b1778c","#697b9a","#ffd2aa",.0024,1.18,0.68,-34.0,-41.0],
    ["#759ddb","#ffe1df","#e8b3d2","#fff0d4",.0018,0.76,0.43,-39.0,-35.0]
]

static func light_environment(env:Environment,sun:DirectionalLight3D,chapter:int) -> void:
    var p:Array=PALETTES[clampi(chapter,1,8)-1]
    var sky:=env.sky.sky_material as ProceduralSkyMaterial
    if sky!=null:
        sky.sky_top_color=Color(p[0])
        sky.sky_horizon_color=Color(p[1])
        sky.sky_curve=.20
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_energy=float(p[6])
    env.fog_light_color=Color(p[2])
    env.fog_density=float(p[4])
    env.fog_sky_affect=.34
    env.adjustment_enabled=true
    env.adjustment_brightness=1.02 if chapter!=3 else 1.06
    env.adjustment_contrast=1.08 if chapter!=3 else 1.04
    env.adjustment_saturation=1.05 if chapter!=3 else .94
    if chapter==8:
        env.adjustment_brightness=.94
        env.adjustment_contrast=1.0
        env.adjustment_saturation=.96
    sun.light_color=Color(p[3])
    sun.light_energy=float(p[5])
    sun.rotation_degrees=Vector3(float(p[7]),float(p[8]),0)
    sun.shadow_enabled=true
    sun.shadow_bias=.18
    sun.shadow_normal_bias=1.8
    sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_blend_splits=true
    sun.directional_shadow_max_distance=72.0 if chapter!=3 else 60.0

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
    if not is_normal:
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
    elif "gold" in k or "metal" in k or "iron" in k or "rail" in k or "cuivre" in k:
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
