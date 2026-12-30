extends RefCounted
# Procedural plant species: compact coloured geometry, instanced in spatial tiles.
# Wind bends only the flexible silhouettes. Contact with the hero adds another bend.
var rng:=RandomNumberGenerator.new()
var builder
var material: ShaderMaterial
var count:=0
var species_counts: Dictionary={}
var root: Node3D
var st: SurfaceTool
var mesh_cache: Dictionary={}
var phase:=0.0

func build(b, kinds: Array, zones: Array) -> void:
    builder=b
    rng.seed=90543+b.chapter*1337
    root=Node3D.new()
    root.name="Flore vivante"
    b.world.add_child(root)
    var shader:=Shader.new()
    shader.code="""shader_type spatial;
render_mode cull_disabled;
uniform vec3 hero_pos = vec3(500.0,0.0,500.0);
uniform float wind_strength = 0.13;
varying float glow;
void vertex(){
    vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    float tip=clamp(VERTEX.y,0.0,1.0);
    float gust=sin(TIME*1.72+wp.x*.19+wp.z*.13)+sin(TIME*3.1+wp.z*.7)*.30;
    VERTEX.x += gust*wind_strength*tip*tip;
    VERTEX.z += cos(TIME*1.4+wp.z*.29)*wind_strength*.6*tip*tip;
    vec2 d=wp.xz-hero_pos.xz;
    float contact=(1.0-smoothstep(.35,1.6,length(d)))*(1.0-smoothstep(.4,2.0,abs(wp.y-hero_pos.y)));
    VERTEX.xz += normalize(d+vec2(.001))*contact*tip*.34;
    glow=COLOR.a;
}
void fragment(){ALBEDO=COLOR.rgb;ROUGHNESS=.88;EMISSION=COLOR.rgb*max(glow-.72,0.0)*.8;}
"""
    material=ShaderMaterial.new()
    material.shader=shader
    material.set_shader_parameter("wind_strength",.095 if b.chapter==5 else .14)
    var buckets: Dictionary={}
    for z in zones:
        for i in range(38 if b.chapter!=4 else 32):
            var species: String=kinds[i%kinds.size()]
            var side: float=-1.0 if i%4<2 else 1.0
            var zz: float=float(z)+rng.randf_range(-15,15)
            var xx: float=0.0
            var yy: float=0.0
            if b.chapter==1:
                xx=b.path_x(zz)+side*rng.randf_range(5.5,21.0)
                yy=b.height_at(xx,zz)
            elif b.chapter==2:
                xx=side*rng.randf_range(8.7,16.0) if species=="lily" else side*rng.randf_range(43,47)
                yy=.21
            elif b.chapter==3:
                xx=side*rng.randf_range(6.7,16.0)
                yy=b.height_at(xx,zz)
            elif b.chapter==4:
                # Small garden islands off the traffic lanes; not a carpet across the roads.
                xx=side*rng.randf_range(12.1,14.4)
                if zz>150: xx=side*rng.randf_range(19,43)
                yy=.05
            else:
                xx=side*rng.randf_range(7.7,23.0)
                if species=="dry" and float(z)==71.0:
                    var angle:=rng.randf_range(0,TAU)
                    xx=38.0+cos(angle)*rng.randf_range(10.4,12.0)
                    zz=85.0+sin(angle)*rng.randf_range(10.4,12.0)
                yy=b.height_at(xx,zz)
            var p:=Vector3(xx,yy,zz)
            if b._near_reserved(p,4.4): continue
            if b.chapter==3 and absf(zz-194.0)<3.2 and absf(xx)<4: continue
            var key:=species+"|"+str(floori(xx/40.0))+"|"+str(floori(zz/44.0))
            if not buckets.has(key): buckets[key]={"species":species,"transforms":[]}
            var scale_v:=rng.randf_range(.66,1.42)
            if species=="lily": scale_v*=.8
            var tr:=Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*scale_v),p)
            buckets[key].transforms.append(tr)
            species_counts[species]=int(species_counts.get(species,0))+1
            count+=1
    for key in buckets:
        var data: Dictionary=buckets[key]
        var mesh: ArrayMesh=_mesh(data.species)
        var mm:=MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.mesh=mesh
        mm.instance_count=data.transforms.size()
        var origin: Vector3=data.transforms[0].origin
        for i in range(mm.instance_count):
            var tr: Transform3D=data.transforms[i]
            tr.origin-=origin
            mm.set_instance_transform(i,tr)
        var visual:=MultiMeshInstance3D.new()
        visual.name="Flore_"+data.species
        visual.multimesh=mm
        visual.material_override=material
        visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        visual.visibility_range_end=55.0 if b.chapter!=2 else 72.0
        visual.visibility_range_end_margin=9.0
        visual.position=origin
        root.add_child(visual)

func tick(hero: Vector3) -> void:
    if material!=null: material.set_shader_parameter("hero_pos",hero)

func _tri(a: Vector3,b: Vector3,c: Vector3,col: Color) -> void:
    for v in [a,b,c]:
        st.set_color(col)
        st.add_vertex(v)

func _blade(a: Vector3,b: Vector3,width: float,col: Color) -> void:
    var direction:=b-a
    var side:=Vector3(-direction.z,0,direction.x)
    if side.length_squared()<.0001: side=Vector3.RIGHT
    side=side.normalized()*width
    var mid:=a.lerp(b,.55)+Vector3.UP*.025
    _tri(a,mid-side,b,col.darkened(.09))
    _tri(a,b,mid+side,col)

func _tube(a: Vector3,b: Vector3,r0: float,r1: float,col: Color,segments:=7) -> void:
    var axis:=(b-a).normalized()
    var u:=axis.cross(Vector3.RIGHT)
    if u.length_squared()<.001: u=axis.cross(Vector3.UP)
    u=u.normalized()
    var v:=axis.cross(u).normalized()
    for i in range(segments):
        var t:=float(i)*TAU/segments
        var q:=float(i+1)*TAU/segments
        var n:=u*cos(t)+v*sin(t)
        var m:=u*cos(q)+v*sin(q)
        var c:=col.darkened(.10 if i%2==0 else .0)
        _tri(a+n*r0,a+m*r0,b+m*r1,c)
        _tri(a+n*r0,b+m*r1,b+n*r1,c)
        _tri(b,b+n*r1,b+m*r1,c)

func _petals(center: Vector3,radius: float,col: Color,petals:=5) -> void:
    for i in range(petals):
        var a:=float(i)*TAU/petals
        var d:=Vector3(cos(a),0,sin(a))
        var s:=Vector3(-d.z,0,d.x)
        var tip:=center+d*radius+Vector3.UP*.065
        _tri(center,center+d*radius*.55+s*radius*.34,tip,col)
        _tri(center,tip,center+d*radius*.55-s*radius*.34,col.lightened(.10))
    _tube(center-Vector3.UP*.015,center+Vector3.UP*.045,radius*.21,radius*.15,Color("#f9ce57"),6)

func _mesh(kind: String) -> ArrayMesh:
    if mesh_cache.has(kind): return mesh_cache[kind]
    st=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var green:=Color("#4c9a53")
    match kind:
        "fern":
            for i in range(7):
                var a:=float(i)*TAU/7
                var d:=Vector3(cos(a),0,sin(a))
                var s:=Vector3(-d.z,0,d.x)
                var last:=Vector3.ZERO
                for j in range(1,8):
                    var t:=float(j)/7
                    var p:=d*t*.75+Vector3.UP*(sin(t*PI*.78)*.55)
                    _tube(last,p,.013,.008,green,5)
                    for side in [-1,1]:
                        _blade(p,p+d*.13+s*side*.24*(1-t*.7)+Vector3.UP*.055,.05,green.lightened(t*.22))
                    last=p
        "flowers","garden":
            for i in range(6):
                var a:=float(i)*TAU/6
                var d:=Vector3(cos(a),0,sin(a))
                var base:=d*.12
                var top:=base+d*(.18+i*.02)+Vector3.UP*(.40+.09*(i%3))
                _tube(base,top,.019,.013,Color("#40783e"),6)
                _blade(base.lerp(top,.3),base.lerp(top,.3)+d*.20+Vector3.UP*.10,.075,green)
                _blade(base.lerp(top,.6),base.lerp(top,.6)-d*.18+Vector3.UP*.11,.07,green)
                var petals: Array=[Color("#f9c95b"),Color("#e9a1d2"),Color("#b984ef")] if kind=="flowers" else [Color("#8fafff"),Color("#f3a5db"),Color("#a77ce7")]
                _petals(top,.14,petals[i%3])
        "reeds","dry":
            for i in range(11):
                var a:=float(i)*TAU/11
                var d:=Vector3(cos(a),0,sin(a))
                var h:=.92 if kind=="reeds" else .42
                var c:=Color("#78934d") if kind=="reeds" else Color("#bc9a58")
                var top:=d*(.25+.02*i)+Vector3.UP*(h*(.68+.06*(i%6)))
                _blade(Vector3.ZERO,top,.055 if kind=="reeds" else .042,c)
                if i%3==0:
                    _tube(Vector3.ZERO,top,.012,.008,c,5)
                    _tube(top-Vector3.UP*.16,top+Vector3.UP*.08,.038,.025,Color("#78512d") if kind=="reeds" else Color("#e8bf79"),6)
        "lily":
            for k in range(3):
                var center:=Vector3(cos(k*TAU/3)*.33,.012,sin(k*TAU/3)*.33)
                for i in range(1,15):
                    var a:=i*TAU/16
                    var b:=(i+1)*TAU/16
                    _tri(center,center+Vector3(cos(a)*.35,0,sin(a)*.35),center+Vector3(cos(b)*.35,0,sin(b)*.35),Color("#468c5b").lightened(.025*(i%3)))
            _petals(Vector3(0,.065,0),.24,Color("#f5a3c8"),9)
        "thorn":
            for i in range(6):
                var a:=float(i)*TAU/6
                var d:=Vector3(cos(a),0,sin(a))
                var p:=d*.32+Vector3.UP*.4
                var tip:=d*.64+Vector3.UP*.68
                _tube(Vector3.ZERO,p,.035,.023,Color("#53475c"))
                _tube(p,tip,.023,.009,Color("#65506c"))
                _blade(p,p+d*.24+Vector3.UP*.11,.063,Color("#69597d"))
                _tube(p,p+Vector3.UP*.16-d*.06,.014,0.0,Color("#bb9db7"),4)
        "mushroom":
            for i in range(4):
                var c:=Vector3(cos(i*TAU/4)*.22,0,sin(i*TAU/4)*.22)
                var h:=.30+i*.045
                _tube(c,c+Vector3.UP*h,.045,.040,Color("#9fa7cc"),7)
                _tube(c+Vector3.UP*(h-.035),c+Vector3.UP*(h+.1),.18,.075,Color("#8b85e6").lightened(.10*(i%2)),10)
                _tube(c+Vector3.UP*(h-.065),c+Vector3.UP*(h-.018),.115,.18,Color("#6bcef1"),10)
        "hedge":
            for i in range(14):
                var a:=float(i)*TAU/14
                var d:=Vector3(cos(a),0,sin(a))
                var p:=d*.25+Vector3.UP*(.35+.07*(i%4))
                _tube(Vector3.ZERO,p,.018,.009,Color("#3d754d"),5)
                for j in range(3):
                    var dir:=Vector3(cos(a+j*1.4),.15,sin(a+j*1.4))
                    _blade(p,p+dir*.28,.14,Color("#488f68").lightened(.05*j))
                if i%4==0:_petals(p+Vector3.UP*.08,.09,Color("#f4dfb2"))
        "cactus":
            _tube(Vector3.ZERO,Vector3.UP*.63,.14,.12,Color("#5d9359"),10)
            _tube(Vector3.UP*.63,Vector3.UP*.76,.12,.028,Color("#649a5a"),10)
            for s in [-1,1]:
                var start:=Vector3(0,.27+float(s+1)*.055,0)
                var elbow:=start+Vector3(s*.23,.08,0)
                _tube(start,elbow,.083,.075,Color("#52884e"),8)
                _tube(elbow,elbow+Vector3.UP*.31,.075,.05,Color("#6a9c5e"),8)
            _petals(Vector3(0,.77,0),.11,Color("#edbb57"),6)
    st.generate_normals()
    var m:=st.commit()
    mesh_cache[kind]=m
    return m
