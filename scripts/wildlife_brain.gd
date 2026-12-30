extends RefCounted
## Local animal AI: independent territory, needs, avoidance and species-specific locomotion.
const Models = preload("res://scripts/model_assets.gd")
enum State { REST, WANDER, FORAGE, WATCH, FLEE }
var body: Node3D
var model: Node3D
var anim: AnimationPlayer
var terrain: RefCounted
var species: String
var chapter: int
var aquatic: bool
var home: Vector3
var goal: Vector3
var state := State.REST
var rng := RandomNumberGenerator.new()
var clock := 0.0
var remaining := 0.0
var alert_cooldown := 0.0
var blocked_for := 0.0
var speed := 1.7
var radius := 10.0
var caution := 2.4
var visual_origin: Vector3
var visual_rotation: Vector3
var current_clip := ""
var changing := true
var animation_moving := false
var water_height := 0.0
var distance_walked := 0.0
var state_changes := 0

func configure(actor: Node3D, visual: Node3D, world: RefCounted, kind: String, ch: int, swims: bool, height: float) -> void:
    body=actor
    model=visual
    terrain=world
    species=kind
    chapter=ch
    aquatic=swims
    rng.seed=hash(kind+":"+str(ch))
    match species:
        "chat": speed=2.1; radius=19.0; caution=2.1
        "biche": speed=2.7; radius=24.0; caution=3.0
        "renard": speed=2.4; radius=20.0; caution=2.7
        "ours": speed=1.3; radius=15.0; caution=2.0
        "loup": speed=2.5; radius=23.0; caution=2.8
        "pingouin": speed=1.45; radius=14.0; caution=1.8
        "hippopotame": speed=1.4; radius=21.0
        "tortue": speed=.85; radius=16.0
        "serpent": speed=2.1; radius=28.0
        "baleine": speed=2.8; radius=34.0
        "crabe": speed=.9; radius=9.0; caution=1.6
        "chat_fantome": speed=2.0; radius=13.0
        "hibou","corbeau": speed=2.0; radius=13.0
        "araignee": speed=1.3; radius=12.0
        "licorne": speed=2.5; radius=16.0
        "chien_angelique": speed=2.2; radius=15.0; caution=2.3
        "paon_enchante": speed=1.35; radius=11.0; caution=2.6
        "renard_runique": speed=2.5; radius=15.0; caution=3.0
        "cerf_cristal": speed=2.8; radius=16.0; caution=3.5
        "cameleon_enchante": speed=.9; radius=9.0; caution=1.6
        "dromadaire_mystique": speed=1.4; radius=18.0
        "lion_sables": speed=2.2; radius=17.0
        "renard_desert": speed=2.3; radius=14.0
        "scorpion_braise": speed=1.3; radius=12.0
        "phenix_solaire": speed=2.9; radius=18.0
        "griffon_sacre","pegase_celeste","phenix_celeste": speed=2.8; radius=15.0
        "cerbere_nuages": speed=1.9; radius=14.0
        "lynx_signaux": speed=2.6; radius=6.0; caution=2.8
        "bison_cuivre": speed=1.35; radius=5.0
        "loutre_aiguillages": speed=2.1; radius=7.0
        "mante_metallique": speed=1.25; radius=5.0
        "blaireau_magnetique": speed=1.55; radius=6.0
        "cerf_zeus": speed=2.6; radius=16.0
    home=body.position
    if aquatic:
        # Remain close to the terrace on the visible surface. A low previous
        # waterline and opaque water obscured the original models on mobile.
        home.x=signf(home.x)*15.2
        water_height=.32
        home.y=water_height
        body.position=home
    goal=home
    anim=Models.animation_player(model)
    visual_origin=model.position
    visual_rotation=model.rotation
    remaining=rng.randf_range(.8,2.1)
    clock=rng.randf_range(0,8)

func _bounded(p: Vector3) -> Vector3:
    var flat:=Vector2(p.x-home.x,p.z-home.z)
    if flat.length()>radius:
        flat=flat.limit_length(radius)
        p.x=home.x+flat.x
        p.z=home.z+flat.y
    if aquatic:
        p.x=signf(home.x)*clampf(absf(p.x),13.5,23.5)
        p.z=clampf(p.z,-294,294)
        p.y=water_height
    elif chapter==2:
        # Keep the animal on the longitudinal deck. Only the local terrace is wider.
        p.z=clampf(p.z,-291,291)
        var width:=8.4 if species=="pingouin" and absf(p.z-home.z)<5.5 else 4.85
        p.x=clampf(p.x,-width,width)
        p.y=5.0
    else:
        p.x=clampf(p.x,-138,138)
        p.z=clampf(p.z,-291 if chapter==3 else -241,291 if chapter==3 else 241)
        if chapter==5:
            p.x=clampf(p.x,-90,90)
            p.z=clampf(p.z,-160,160)
        if chapter==6:
            p.x=clampf(p.x,-48,48)
            p.z=clampf(p.z,-158,156)
        if chapter==7:
            p.x=clampf(p.x,-19,19)
            p.z=clampf(p.z,-105,125)
        p.y=terrain.height_at(p.x,p.z)
    return p

func _choose_goal() -> void:
    var a:=rng.randf_range(0,TAU)
    var dist:=rng.randf_range(radius*.27,radius*.92)
    goal=_bounded(home+Vector3(cos(a)*dist,0,sin(a)*dist))
    # Penguins return toward the center before leaving their widened terrace.
    if chapter==2 and not aquatic and absf(body.position.x)>5.0:
        goal=_bounded(Vector3(signf(body.position.x)*3.7,5,body.position.z))

func _set_state(next: State, duration: float) -> void:
    state=next
    remaining=duration
    changing=true
    state_changes+=1

func _decide() -> void:
    if state==State.WANDER or state==State.FLEE:
        var choice:=rng.randf()
        if choice<.42: _set_state(State.FORAGE,rng.randf_range(2.6,5.6))
        elif choice<.7: _set_state(State.WATCH,rng.randf_range(1.6,3.8))
        else: _set_state(State.REST,rng.randf_range(2.1,5.0))
    else:
        _choose_goal()
        _set_state(State.WANDER,rng.randf_range(5.5,13.0))

func _clip(candidates: Array) -> String:
    if anim==null: return ""
    # Exact first prevents selecting swim_idle instead of swim.
    for term in candidates:
        for clip in anim.get_animation_list():
            if String(clip).to_lower()==term: return String(clip)
    for term in candidates:
        for clip in anim.get_animation_list():
            if String(clip).to_lower().contains(String(term)): return String(clip)
    var alternatives: Dictionary={"walk":["marche"],"run":["course","galop"],"idle":["repos"],"rest":["repos"],"sleep":["repos"],"look":["observation","regard"],"sniff":["observation"],"fly":["vol"],"eat":["langue","observation"]}
    for term in candidates:
        for synonym in alternatives.get(String(term),[]):
            for clip in anim.get_animation_list():
                if String(clip).to_lower().contains(String(synonym)): return String(clip)
    return ""

func _refresh_animation(moving: bool) -> void:
    var options: Array
    if moving:
        options=["swim","walk","run"] if aquatic else (["hop","walk","run"] if species=="pingouin" else (["run","course","walk","marche"] if state==State.FLEE else ["walk","marche","run","course"]))
        if species=="crabe": options=["sidestep","walk","crawl","run"]
        if species in ["hibou","corbeau"]: options=["fly","flap","glide","walk"]
    elif state==State.FORAGE:
        options=["eat","sniff","look","idle"] if not aquatic else ["swim_idle","idle"]
    elif state==State.WATCH:
        options=["look","look_around","idle"]
    else:
        options=["swim_idle","idle","rest"] if aquatic else ["sleep","rest","idle"]
    if chapter==5:
        options=["fly_clean","glide_clean"] if species=="phenix_solaire" else (["run_clean","walk_clean"] if moving and state==State.FLEE else (["walk_clean"] if moving else ["idle_clean"]))
    if chapter==6:
        if species in ["griffon_sacre","pegase_celeste","phenix_celeste"]: options=["sky_patrol"] if moving else ["ember_hover","wing_celebrate","sky_patrol"]
        else: options=["run","walk"] if moving else ["alert_sniff","cloud_guard","divine_blessing","idle"]
        if anim.current_animation=="rescue_joy" and anim.is_playing(): return
    if chapter==7:
        if anim.current_animation=="rescue_joy" and anim.is_playing(): return
        if moving: options=["run","walk"] if state==State.FLEE else ["walk","run"]
        elif state==State.WATCH: options=["alert_rail","station_idle"]
        elif state==State.FORAGE: options=["gentle_bow","station_idle"]
        else: options=["station_idle"]
    var clip:=_clip(options)
    if clip!="":
        if clip!=current_clip or not anim.is_playing():
            anim.play(clip,.22)
        current_clip=clip
        anim.speed_scale=1.12 if state==State.FLEE else 1.0
    changing=false
    animation_moving=moving

func _safe_step(direction: Vector3, step: float, hero: CharacterBody3D) -> Vector3:
    var p:=body.position
    if aquatic: return _bounded(p+direction*step)
    var space:=body.get_world_3d().direct_space_state
    var excluded: Array[RID]=[]
    if is_instance_valid(hero): excluded.append(hero.get_rid())
    # Try the desired direction, then small side-stepping angles. No navigation bake needed.
    for angle in [0.0,.62,-.62,1.2,-1.2]:
        var dir:=direction.rotated(Vector3.UP,angle)
        var q:=_bounded(p+dir*step)
        var displacement:=Vector2(q.x-p.x,q.z-p.z)
        if displacement.length()<step*.35: continue
        if chapter==2 and absf(p.x)>5.0 and absf(q.z-home.z)>5.5: continue
        var probe_end:=q+dir*.42+Vector3(0,.52,0)
        var probe:=PhysicsRayQueryParameters3D.create(p+Vector3(0,.52,0),probe_end,1,excluded)
        if not space.intersect_ray(probe).is_empty(): continue
        var ground:=PhysicsRayQueryParameters3D.create(q+Vector3(0,1.1,0),q-Vector3(0,1.3,0),1,excluded)
        var hit:=space.intersect_ray(ground)
        if hit.is_empty() or hit.normal.y<.56: continue
        if chapter==2 and absf(float(hit.position.y)-5.0)>.18: continue
        if absf(float(hit.position.y)-p.y)>maxf(.65,step*2.4): continue
        q.y=float(hit.position.y)
        return q
    return p

func tick(delta: float, hero: CharacterBody3D) -> void:
    if not is_instance_valid(body): return
    clock+=delta
    remaining-=delta
    alert_cooldown=maxf(0,alert_cooldown-delta)
    var p:=body.position
    if not aquatic and is_instance_valid(hero):
        var away:=p-hero.position
        away.y=0
        # A nearby running hero may startle an animal; it escapes, never chases.
        var hero_speed:=Vector2(hero.velocity.x,hero.velocity.z).length()
        if state!=State.FLEE and alert_cooldown<=0 and away.length()<caution and hero_speed>3.0:
            if away.length()<.05: away=Vector3.RIGHT
            goal=_bounded(p+away.normalized()*rng.randf_range(5,9))
            _set_state(State.FLEE,2.4)
            alert_cooldown=5.0
    if remaining<=0: _decide()
    var moved:=false
    if state in [State.WANDER,State.FLEE]:
        var difference:=goal-body.position
        difference.y=0
        if difference.length()<.5:
            _decide()
        else:
            var direction:=difference.normalized()
            var step:=minf(difference.length(),speed*(1.55 if state==State.FLEE else 1.0)*delta)
            var q:=_safe_step(direction,step,hero)
            var actual:=q-body.position
            actual.y=0
            moved=actual.length()>.0001
            if moved:
                distance_walked+=actual.length()
                body.position=q
                body.rotation.y=lerp_angle(body.rotation.y,(atan2(actual.x,actual.z) if chapter==7 else atan2(-actual.x,-actual.z)),minf(1,delta*5.0))
                blocked_for=0
            else:
                blocked_for+=delta
                if blocked_for>.65:
                    _choose_goal()
                    blocked_for=0
    elif state==State.WATCH and is_instance_valid(hero) and body.position.distance_to(hero.position)<6:
        var look:=hero.position-body.position
        if Vector2(look.x,look.z).length()>.4:
            body.rotation.y=lerp_angle(body.rotation.y,(atan2(look.x,look.z) if chapter==7 else atan2(-look.x,-look.z)),delta*1.9)
    if aquatic:
        body.position.y=water_height+sin(clock*.9)*.075
    if changing or moved!=animation_moving or (anim!=null and not anim.is_playing()): _refresh_animation(moved)
    if species in ["hibou","corbeau","phenix_solaire","griffon_sacre","pegase_celeste","phenix_celeste"] and model.name!="ModeleProvisoire":
        var lift:=2.1+sin(clock*1.65)*.35 if species in ["phenix_solaire","griffon_sacre","pegase_celeste","phenix_celeste"] else (1.6+sin(clock*1.65)*.25 if moved else 0.0)
        model.position.y=lerpf(model.position.y,visual_origin.y+lift,minf(1.0,delta*2.6))
    if model.name=="ModeleProvisoire" or current_clip=="":
        # Lightweight whole-body fallback for unrigged assets; no invented skeletal clips.
        var bob:=absf(sin(clock*8.0))*.055 if moved else sin(clock*1.8)*.015
        model.position=visual_origin+Vector3(0,bob,0)
        model.rotation=visual_rotation+Vector3(sin(clock*3.0)*.035 if moved else 0,0,sin(clock*5.0)*.045 if moved else 0)

