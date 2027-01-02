extends Node
## Automatic positional Foley and brief, non-interactive incidental dialogue.
const Words=preload("res://scripts/immersion_words.gd")
const ROOT="res://assets/sfx209/"
const COUNTS={"grass":3,"gravel":4,"stone":3,"wood":3,"sand":3,"paw":4,"hoof":4,"heavy":2,"bird":3,"hop":2,"cloth":1,"swing":3,"hit":6,"pickup":5,"land":1,"block":1}
var rng:=RandomNumberGenerator.new()
var clock:=0.
var tick_accum:=0.
var cooldown:=1.0
var trackers:Dictionary={}
var recent:Dictionary={}
var speakers:Dictionary={}
var sfx:Array[AudioStreamPlayer3D]=[]
var cached:Dictionary={}
var last_clip:Dictionary={}
var lines:Dictionary={}
var speech:AudioStreamPlayer3D
var caption:Label3D
var speech_id:=0
var last_line:=-1
var last_chapter:=0

func _ready()->void:
    rng.randomize()
    lines=Words.catalogue()

func choose_variant(kind:String,anchor_id:int)->int:
    var count:=int(COUNTS.get(kind,1))
    var key:=str(anchor_id)+":"+kind
    var prev:=int(last_clip.get(key,-1))
    var value:=rng.randi_range(0,count-1)
    if count>1 and value==prev:value=(value+1+rng.randi_range(0,count-2))%count
    last_clip[key]=value
    if last_clip.size()>500:last_clip.clear()
    return value

func _get_stream(file:String)->AudioStream:
    if cached.has(file):return cached[file]
    if not ResourceLoader.exists(file):return null
    var clip:=load(file) as AudioStream
    if clip!=null:cached[file]=clip
    return clip

func play_fx(anchor:Node3D,kind:String,listener:Node3D,volume:float=-10.)->bool:
    if not is_instance_valid(anchor) or not anchor.is_inside_tree() or not is_instance_valid(listener) or not listener.is_inside_tree() or get_tree().paused or not COUNTS.has(kind):return false
    if sfx.size()>=10 or anchor.global_position.distance_to(listener.global_position)>21.:return false
    var idx:=choose_variant(kind,anchor.get_instance_id())
    var clip:=_get_stream(ROOT+kind+str(idx)+".ogg")
    if clip==null:return false
    var p:=AudioStreamPlayer3D.new()
    p.stream=clip
    p.bus=&"SoundFX"
    p.volume_db=volume
    p.pitch_scale=rng.randf_range(.91,1.10)
    p.unit_size=3.0
    p.max_distance=24.
    # Place the one-shot at the hit location, so a defeated enemy may vanish
    # without cutting off the sound.
    var scene:=get_tree().current_scene
    if scene==null:return false
    scene.add_child(p)
    p.global_position=anchor.global_position+Vector3.UP*.35
    sfx.append(p)
    p.finished.connect(func():
        sfx.erase(p)
        if is_instance_valid(p):p.queue_free())
    p.tree_exited.connect(func():sfx.erase(p))
    p.play()
    return true

func surface_for(number:int,point:Vector3,owner:Node)->String:
    if number==2 or number==9:return "wood"
    if number==5:return "sand"
    if number in [3,4,6,7,10]:return "stone"
    if number==1:
        var builder:Variant=owner.get("builder") if "builder" in owner else null
        if builder!=null and builder.has_method("path_x"):
            if absf(point.x-float(builder.path_x(point.z)))<4.8:return "gravel"
        return "grass"
    if number==11 and absf(point.x)<40. and absf(point.z)<36.:return "gravel"
    if number==11:return "grass"
    return "stone"

func _animal_step(n:Node3D)->String:
    var habitat:=str(n.get_meta("habitat",""))
    if habitat in ["water","fly","fly_high"] or bool(n.get_meta("aquatic",false)):return ""
    var name:=(str(n.name)+" "+str(n.get_meta("species",""))+" "+str(n.get_meta("ambient_sound",""))+" "+str(n.get_meta("source_glb",""))).to_lower()
    for word in ["lucane","mante","luciole","limace","fourmi","coccinelle","grillon","papillon","mouche","chauve","hanneton","araignée","araignee","tarentule","sauterelle","tenebrion","fourmilion","crabe","ecrevisse","serpent","anguille","baleine","hibou","corbeau","phénix","phenix","pegase","pégase","griffon"]:
        if name.contains(word):return ""
    for word in ["cheval","horse","âne","donkey","vache","cow","biche","cerf","mouton","sheep","bison","licorne","dromadaire"]:
        if name.contains(word):return "hoof"
    for word in ["lapin","rabbit","gerboise","crapaud","grenouille"]: 
        if name.contains(word):return "hop"
    for word in ["canard","duck","poule","hen","coq","rooster","dindon","turkey","oie","goose","paon","perroquet"]:
        if name.contains(word):return "bird"
    for word in ["ours","bear","crocodile","hippopotame","elephant","éléphant","gorille","dragon","tigre","lion","panda","cochon","pig"]:
        if name.contains(word):return "heavy"
    return "paw"

func _step(n:Node3D,kind:String,stride:float,listener:Node3D,dt:float,volume:float,grounded:bool=true)->void:
    if kind.is_empty() or not is_instance_valid(n) or not n.is_inside_tree():return
    var id:=n.get_instance_id()
    var pos:=n.global_position
    var rec:Dictionary=trackers.get(id,{"pos":pos,"distance":0.,"seen":clock})
    var old:Vector3=rec.pos
    var moved:=Vector2(pos.x-old.x,pos.z-old.z).length()
    rec.pos=pos
    rec.seen=clock
    if not grounded or moved>maxf(2.8,dt*22.) or moved<.025:
        if moved>2.8 or not grounded:rec.distance=0.
    else:
        rec.distance=float(rec.distance)+moved
        if float(rec.distance)>=stride:
            rec.distance=fmod(float(rec.distance),stride)
            play_fx(n,kind,listener,volume)
    trackers[id]=rec

func tick(dt:float,owner:Node3D,hero:Node3D,number:int)->void:
    clock+=dt
    cooldown=maxf(0.,cooldown-dt)
    tick_accum+=dt
    if tick_accum<.105:return
    var elapsed:=tick_accum
    tick_accum=0.
    if not is_instance_valid(owner) or not owner.is_inside_tree() or not is_instance_valid(hero) or not hero.is_inside_tree():return
    if hero.has_method("is_driving") and hero.is_driving():
        if hero.is_riding() and is_instance_valid(hero.driving_vehicle):
            var horse:CharacterBody3D=hero.driving_vehicle
            _step(horse,"hoof",1.3,hero,elapsed,-13.,horse.is_on_floor())
    elif hero is CharacterBody3D:
        _step(hero,surface_for(number,hero.global_position,owner),1.05,hero,elapsed,-10.,hero.is_on_floor())
    var nearest:Array[Node3D]=[]
    for group in ["ambient_people","ambient_fauna"]:
        for node in get_tree().get_nodes_in_group(group):
            if node is Node3D and is_instance_valid(node) and node.is_visible_in_tree() and not node.is_queued_for_deletion() and node.global_position.distance_to(hero.global_position)<16.:
                nearest.append(node)
    nearest.sort_custom(func(a:Node3D,b:Node3D):return a.global_position.distance_squared_to(hero.global_position)<b.global_position.distance_squared_to(hero.global_position))
    for i in range(mini(12,nearest.size())):
        var n:=nearest[i]
        if n.is_in_group("ambient_people"):
            _step(n,surface_for(number,n.global_position,owner),.82,hero,elapsed,-19.,not n is CharacterBody3D or n.is_on_floor())
        else:
            _step(n,_animal_step(n),.7,hero,elapsed,-22.)
    for id in trackers.keys():
        if clock-float(trackers[id].seen)>3.0:trackers.erase(id)
    var close_people:Dictionary={}
    for n in nearest:
        if n.is_in_group("ambient_people") and n.global_position.distance_to(hero.global_position)<=5.:close_people[n.get_instance_id()]=true
    for id in recent.keys():
        if not close_people.has(id):recent.erase(id)
    if number<=10 and cooldown<=0. and not is_instance_valid(speech):
        _greet(owner,hero,number,nearest)
    # Clean expired per-NPC cooldowns for despawning citizens.
    for id in speakers.keys():
        if clock-float(speakers[id])>120.:speakers.erase(id)

func _phase(owner:Node)->int:
    if "boss_defeated" in owner and bool(owner.get("boss_defeated")):return 2
    if owner.has_method("rescue_count") and int(owner.rescue_count())>=5:return 1
    if "freed" in owner and owner.get("freed").size()>=5:return 1
    return 0

func candidate_lines(phase:int)->Array[int]:
    # Two chapter-specific sentences per phase and two universal greetings.
    return [phase*2,phase*2+1,6,7]

func _greet(owner:Node3D,hero:Node3D,number:int,nearby:Array[Node3D])->void:
    if "attack_motion" in hero and float(hero.get("attack_motion"))>0.:return
    if "interaction_motion" in hero and float(hero.get("interaction_motion"))>0.:return
    if hero.has_method("is_driving") and hero.is_driving():return
    var options:Array[Node3D]=[]
    for n in nearby:
        if not n.is_in_group("ambient_people"):continue
        var distance:=n.global_position.distance_to(hero.global_position)
        var id:=n.get_instance_id()
        if distance>5.0:
            recent.erase(id)
            continue
        if distance>3.5 or recent.has(id) or clock-float(speakers.get(id,-100.))<40.:continue
        recent[id]=true
        options.append(n)
    if options.is_empty():return
    var n:Node3D=options[0]
    var lang:String=L10n.language
    var by_lang:Dictionary=lines.get(lang,{})
    var local:Array=by_lang.get(str(number),[])
    var general:Array=by_lang.get("generic",[])
    if local.size()!=6 or general.size()!=2:return
    var pool:=candidate_lines(_phase(owner))
    if last_chapter==number:pool.erase(last_line)
    # Most greetings refer to the current chapter rather than generic greetings.
    var idx:int=pool[0] if rng.randf()<.5 else pool[rng.randi_range(0,pool.size()-1)]
    var phrase:String=local[idx] if idx<6 else general[idx-6]
    var profile:=absi(str(n.name).hash())%2
    var path:=Words.ROOT+lang+"/"+("ch%02d_%d_%d"%[number,idx,profile] if idx<6 else "generic_%d_%d"%[idx-6,profile])+".ogg"
    var clip:=_get_stream(path)
    if clip==null:return
    last_line=idx
    last_chapter=number
    speakers[n.get_instance_id()]=clock
    cooldown=rng.randf_range(9.,14.)
    speech=AudioStreamPlayer3D.new()
    speech.stream=clip
    speech.bus=&"Voice"
    speech.volume_db=-5.
    speech.unit_size=4.
    speech.max_distance=12.
    n.add_child(speech)
    speech.position.y=1.55
    caption=Label3D.new()
    caption.text=phrase
    caption.font=L10n.font()
    caption.font_size=38
    caption.pixel_size=.007
    caption.outline_size=7
    caption.modulate=Color("#fff5d5")
    caption.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    caption.no_depth_test=false
    caption.position.y=2.3
    n.add_child(caption)
    var p:=speech
    var sub:=caption
    p.finished.connect(func():
        if is_instance_valid(sub):sub.queue_free()
        if is_instance_valid(p):p.queue_free())
    p.tree_exited.connect(func():
        if speech==p:speech=null
        if caption==sub:caption=null)
    p.play()

func speaking()->bool:
    return is_instance_valid(speech) and speech.playing

func silence()->void:
    if is_instance_valid(speech):
        speech.stop()
        speech.queue_free()
    if is_instance_valid(caption):caption.queue_free()
    speech=null
    caption=null
    for p in sfx.duplicate():
        if is_instance_valid(p):
            p.stop()
            p.queue_free()
    sfx.clear()

func reset()->void:
    silence()
    trackers.clear()
    speakers.clear()
    recent.clear()
    last_clip.clear()
    cooldown=1.5
    tick_accum=0.
    last_line=-1
    last_chapter=0
