extends Node3D
const Checkpoint=preload("res://scripts/session_checkpoint.gd")
const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const Models = preload("res://scripts/model_assets.gd")
const Wardrobe = preload("res://scripts/chapter_wardrobe.gd")
const Visuals = preload("res://scripts/creature_visuals.gd")
const WorldBuilder = preload("res://scripts/world_builder.gd")
const WildlifeBrain = preload("res://scripts/wildlife_brain.gd")
const PortalScript = preload("res://scripts/portal.gd")
const TOUCH_CONTROLS = preload("res://scripts/touch_controls.gd")
const Chapter8Access=preload("res://scripts/chapter8_access.gd")
const Archive=preload("res://scripts/cinema_archive.gd")
var replay:Dictionary={}
const Films=preload("res://scripts/films.gd")
var film=Films.new()
var intro_seen:=false
var red_pulse:AudioStreamPlayer3D
var last_red_pulse:=0
const SAVE_PATH := "user://chapter1.cfg"
const XP_PER_RESCUE := 100
const XP_PER_LEVEL := 200
const RES := "res://assets/rescue/"
const NAMES := ["La forêt des murmures","La rivière éternelle","Les quatre lieux hantés","La cité magique","Le désert mystique","Le domaine des dieux","La gare gigantesque"]
const MAX_CHAPTERS := 10
const PLAYABLE_CHAPTERS := 7
const CH3 := "res://assets/glb/"
const RAT_BOSS := CH3+"rat guerrier boss du CH4 anime-compresse.glb"
const SCARAB_BOSS := CH3+"CH5-Scarabee-Boss-Anime.glb"
const HorseScript=preload("res://scripts/player_horse.gd")
const CH5_GUIDE := CH3+"celui qui dit la quête secondaire CH5 anime-compresse.glb"
const CH5_KEY := CH3+"CH5-Cle-Magique-Quete-Secondaire-Animee-Compressee.glb"
const CH7_BOSS := CH3+"CH7-Boss-de-la-Gare-Anime.glb"
const CH7_CONDUCTOR := CH3+"CH7-Conducteur-Anime.glb"
const CH7_LEVER := CH3+"CH7-Levier-Perdu-Anime.glb"
const CH7_ACTION := {"lynx_signaux":"signal_scan","bison_cuivre":"copper_stamp","loutre_aiguillages":"switch_play","mante_metallique":"metal_guard","blaireau_magnetique":"magnetic_sniff"}
const CH6_BOSS := CH3+"CH6-Boss-Divin-Anime.glb"
const CH6_THEON := CH3+"CH6-Theon-Demi-Dieu-Anime.glb"
const CH6_RELICS := ["CH6-Relique-Guerre-Animee.glb","CH6-Relique-Creation-Animee.glb","CH6-Relique-Invisibilite-Animee.glb","CH6-Relique-Prosperite-Animee.glb"]
const CH6_RELIC_NAMES := ["Relique de la guerre","Relique de la création","Relique de l’invisibilité","Relique de la prospérité"]
var scarab_attack := 0
var steam_pulse: AudioStreamPlayer3D
var last_pulse := 0
var departure_wait := 0.0
var departure_shot := 0.0
var departure_camera: Camera3D
var return_camera: Camera3D
var greeted := false
var brake_zone: MeshInstance3D
var chapter := 1
var highest_chapter := 1
var chapter_states: Dictionary = {}
var legacy_side_reward_unknown := false
var player_car: CharacterBody3D
var player_horse: CharacterBody3D
var saved_horse_position:=Vector3.INF
var saved_horse_yaw:=0.0
var saved_car_position := Vector3.INF
var saved_car_yaw := 0.0
var return_portal: Node3D
var return_portal_armed := false
var xp := 0
var rescued: Array[String] = []
var defeated_guards: Array[String] = []
var wildlife: Array[RefCounted] = []
var rescue_guards: Dictionary = {}
var collected: Array[int] = []
var quest_started := false
var side_done := false
var boss_defeated := false
var chapter_complete := false
var portal_open := false
var boss_awake := false
var boss_hp := 0
var boss_max := 0
var player_hp := 5
var cat_captured := false
var mushrooms_found := 0
var player: CharacterBody3D
var npc: Node3D
var wolf: Node3D
var portal: Node3D
var golden_cat: Node3D
var crab: Node3D
var creatures: Array[Node3D] = []
var mushrooms: Array[Node3D] = []
var enemies: Array[Dictionary] = []
var interact_target: Node3D
var builder: RefCounted
var world_root: Node3D
var spawn_position := Vector3.ZERO
var saved_position := Vector3.INF
var prev_z := 0.0
var portal_armed := false
var transitioning := false
var save_timer := 0.0
var elapsed := 0.0
var ui_timer := 0.0
var message := ""
var message_time := 0.0
var attack_cooldown := 0.0
var wolf_cooldown := 1.4
var boss_windup := false
var boss_origin := Vector3.ZERO
var status_label: Label
var quest_label: Label
var progress_label: Label
var side_label: Label
var health_label: Label
var interact_label: Label
var touch_layer: CanvasLayer
var mobile_controls: Control
var waypoint: Control
var side_waypoint: Control
var quest_marker: Label3D
var interaction_panel: PanelContainer
var health_bar: ProgressBar
var completion_panel: PanelContainer
var chapter8_loading:=false

func hero_level() -> int:
    return 1+int(xp/XP_PER_LEVEL)

func max_health() -> int:
    return 5+mini(6,hero_level()-1)

func hero_damage() -> int:
    return 1+mini(3,int((hero_level()-1)/3))

func enemy_level() -> int:
    return maxi(chapter,hero_level())

func enemy_max_hp(boss: bool) -> int:
    return (5 if boss else 2)+mini(8,int((enemy_level()-1)*.52))

func rescue_count() -> int:
    var count:=0
    var prefix:=str(chapter)+":"
    for id in rescued:
        if id.begins_with(prefix): count+=1
    return count

func _ready() -> void:
    replay=Archive.request(self)
    if not replay.is_empty():
        chapter=int(replay.chapter)
        highest_chapter=chapter
        # Construct the original 3D world from a detached story state.
        if replay.event=="outro":
            side_done=bool(replay.side_done)
            boss_defeated=true
            for data in _layout():rescued.append(str(chapter)+":"+String(data.id))
        player_hp=max_health()
    elif Updater.resume_game:
        _load_state()
    else:
        player_hp=max_health()
    # Never overwrite existing paid-progress saves while entitlement is unavailable.
    if not PlayAccess.can_access_chapter(chapter):
        set_process(false)
        set_physics_process(false)
        get_tree().call_deferred("change_scene_to_file", "res://scenes/menu.tscn")
        return
    _build_world()
    _build_ui()
    _spawn_player()
    AudioDirector.enter_chapter(self,chapter,player)
    if saved_position!=Vector3.INF:
        if chapter!=2: saved_position.y=maxf(saved_position.y,builder.height_at(saved_position.x,saved_position.z)+.20)
        player.position=saved_position
    if replay.is_empty() and Updater.resume_game:Checkpoint.restore(SAVE_PATH,chapter,player,player_car,player_horse)
    prev_z=player.position.z
    _update_gate()
    _update_ui()
    if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available(): _build_touch_controls()
    add_child(film)
    film.setup(self)
    if not replay.is_empty():
        _replay_film.call_deferred()
        return
    _save_progress()
    if not intro_seen and not chapter_complete: film.play("intro")
    _say("Bienvenue dans "+NAMES[chapter-1]+(" • Monde libéré, exploration libre." if chapter_complete else " • Libère les cinq créatures."),4.0)

func _replay_film()->void:
    var event:String=replay.event
    var focus_actor:Node3D
    if event=="rescue":
        for creature in creatures:
            if String(creature.get_meta("species"))==String(replay.subject):
                focus_actor=creature
                break
    elif event=="bonus_rescue":
        focus_actor=crab
    if event in ["rescue","bonus_rescue"]:
        if not is_instance_valid(focus_actor):
            Archive.finish(self)
            return
        var position:Vector3=focus_actor.global_position
        player.global_position=position+Vector3(-2.2,.12,2.4)
        if chapter==2:player.global_position=Vector3(clampf(position.x*.54,-4.0,4.0),5.15,position.z+2.7)
        var seal:=focus_actor.get_node_or_null("Sceau") as Node3D
        if seal:seal.hide()
    if film.enabled:film.play(event,focus_actor)
    else:Archive.finish(self)

func _layout() -> Array[Dictionary]:
    if chapter==1:
        return [
            {"id":"chat","name":"Chat doré","x":-35.0,"z":177.0,"model":Models.CAT,"height":.90,"color":Color("#ffdb62"),"clue":"Clairière dorée"},
            {"id":"biche","name":"Biche électrique","x":53.0,"z":104.0,"model":RES+"biche.glb","height":2.0,"color":Color("#f8de52"),"clue":"Arches lumineuses"},
            {"id":"renard","name":"Renard de feu","x":-66.0,"z":24.0,"model":RES+"renard.glb","height":1.5,"color":Color("#ff923b"),"clue":"Bois des braises"},
            {"id":"ours","name":"Ours de pierre","x":68.0,"z":-80.0,"model":RES+"ours.glb","height":2.6,"color":Color("#b9c9db"),"clue":"Ruines rocheuses"},
            {"id":"loup","name":"Loup de glace","x":-57.0,"z":-165.0,"model":RES+"loup.glb","height":1.9,"color":Color("#80d9ff"),"clue":"Clairière glacée"}]
    if chapter==3:
        return [
            {"id":"chat_fantome","name":"Chat fantôme","x":-43.0,"z":204.0,"model":CH3+"chat fantôme CH3.glb","height":1.1,"color":Color("#a7c7ff"),"clue":"Village abandonné"},
            {"id":"hibou","name":"Hibou fantôme","x":39.0,"z":95.0,"model":CH3+"Hibou fantôme CH3.glb","height":1.6,"color":Color("#a5d9ff"),"clue":"Forêt hantée"},
            {"id":"corbeau","name":"Corbeau des ombres","x":-48.0,"z":-3.0,"model":CH3+"corbeau des ombres CH3.glb","height":1.45,"color":Color("#c5afff"),"clue":"Lisière de la forêt"},
            {"id":"araignee","name":"Araignée hantée","x":34.0,"z":-91.0,"model":CH3+"l'araignée hante CH 3.glb","height":1.35,"color":Color("#c699ff"),"clue":"Immense cimetière"},
            {"id":"licorne","name":"Licorne sombre","x":-55.0,"z":-143.0,"model":CH3+"licorne sombre CH3.glb","height":2.5,"color":Color("#9ba6ee"),"clue":"Cimetière, chemin du château"}]
    if chapter==4:
        return [
            {"id":"chien_angelique","name":"Chien angélique","x":-36.0,"z":160.0,"model":CH3+"CH4-Chien-Angelique-Anime-Sans-Perte.glb","height":1.55,"color":Color("#fff3c8"),"clue":"Place centrale"},
            {"id":"paon_enchante","name":"Paon enchanté","x":48.0,"z":90.0,"model":CH3+"CH4-Paon-Enchante-Anime-Sans-Perte.glb","height":2.0,"color":Color("#81dfd9"),"clue":"Quartier commerçant"},
            {"id":"renard_runique","name":"Renard runique","x":-53.0,"z":18.0,"model":CH3+"CH4-Renard-Runique-Anime.glb","height":1.5,"color":Color("#ffac69"),"clue":"Quartier résidentiel"},
            {"id":"cerf_cristal","name":"Cerf de cristal","x":58.0,"z":-53.0,"model":CH3+"CH4-Cerf-de-Cristal-Anime.glb","height":2.5,"color":Color("#adf6ff"),"clue":"Quartier des tours"},
            {"id":"cameleon_enchante","name":"Caméléon enchanté","x":-38.0,"z":-112.0,"model":CH3+"CH4-Cameleon-Enchante-Anime.glb","height":1.4,"color":Color("#aef59b"),"clue":"Avenue du château"}]
    if chapter==5:
        return [
            {"id":"dromadaire_mystique","name":"Dromadaire mystique","x":-12.0,"z":124.0,"model":CH3+"CH5-Dromadaire-Mystique-Anime-Optimise.glb","height":3.0,"color":Color("#f9d984"),"clue":"Entrée du désert"},
            {"id":"lion_sables","name":"Lion des sables","x":18.0,"z":83.0,"model":CH3+"CH5-Lion-des-Sables-Anime-Optimise.glb","height":2.5,"color":Color("#ffb44d"),"clue":"Oasis"},
            {"id":"scorpion_braise","name":"Scorpion de braise","x":-20.0,"z":32.0,"model":CH3+"CH5-Scorpion-de-Braise-Anime-Optimise.glb","height":1.8,"color":Color("#ff824b"),"clue":"Rochers de braise"},
            {"id":"renard_desert","name":"Renard à neuf queues du désert","x":19.0,"z":-18.0,"model":CH3+"CH5-Renard-9-Queues-Anime-Optimise.glb","height":2.5,"color":Color("#efc493"),"clue":"Dunes"},
            {"id":"phenix_solaire","name":"Phénix solaire","x":-18.0,"z":-70.0,"model":CH3+"CH5-Phenix-Solaire-Anime-Optimise.glb","height":2.5,"color":Color("#ffad36"),"clue":"Ruines solaires","flying":true}]
    if chapter==7:
        return [
            {"id":"lynx_signaux","name":"Lynx des signaux","x":-17.0,"z":103.0,"model":CH3+"CH7-Lynx-des-Signaux-Anime.glb","height":1.55,"color":Color("#80ebff"),"clue":"Salle d’attente ouest"},
            {"id":"bison_cuivre","name":"Bison de cuivre","x":16.0,"z":63.0,"model":CH3+"CH7-Bison-de-Cuivre-Anime.glb","height":2.35,"color":Color("#ef975c"),"clue":"Quai de l’Express"},
            {"id":"loutre_aiguillages","name":"Loutre des aiguillages","x":-14.0,"z":20.0,"model":CH3+"CH7-Loutre-des-Aiguillages-Anime.glb","height":1.18,"color":Color("#7affdf"),"clue":"Quai des signaux"},
            {"id":"mante_metallique","name":"Mante métallique","x":15.0,"z":-27.0,"model":CH3+"CH7-Mante-Metallique-Anime.glb","height":1.8,"color":Color("#c6f0a2"),"clue":"Atelier de réparation est"},
            {"id":"blaireau_magnetique","name":"Blaireau magnétique","x":-13.0,"z":-84.0,"model":CH3+"CH7-Blaireau-Magnetique-Anime.glb","height":1.4,"color":Color("#a3abff"),"clue":"Galerie des tunnels"}]
    if chapter==6:
        return [
            {"id":"griffon_sacre","name":"Griffon sacré","x":-23.0,"z":110.0,"model":CH3+"CH6-Griffon-Sacre-Anime.glb","height":2.4,"color":Color("#e9cd75"),"clue":"Temple de la guerre","flying":true},
            {"id":"cerbere_nuages","name":"Cerbère des nuages","x":22.0,"z":65.0,"model":CH3+"CH6-Cerbere-des-Nuages-Anime.glb","height":2.3,"color":Color("#adb5ff"),"clue":"Cour des nuages"},
            {"id":"pegase_celeste","name":"Pégase céleste","x":-27.0,"z":20.0,"model":CH3+"CH6-Pegase-Celeste-Anime.glb","height":2.8,"color":Color("#a8e8ff"),"clue":"Temple du ciel","flying":true},
            {"id":"phenix_celeste","name":"Phénix céleste","x":26.0,"z":-28.0,"model":CH3+"CH6-Phenix-Celeste-Anime.glb","height":2.5,"color":Color("#ffbc52"),"clue":"Jardin du soleil","flying":true},
            {"id":"cerf_zeus","name":"Cerf de lumière de Zeus","x":-25.0,"z":-78.0,"model":CH3+"CH6-Cerf-Lumiere-Zeus-Anime.glb","height":2.7,"color":Color("#9ff5ff"),"clue":"Sanctuaire de Zeus"}]
    return [
        {"id":"pingouin","name":"Pingouin sauteur","x":-7.5,"z":224.0,"model":RES+"pingouin.glb","height":1.3,"color":Color("#b4efff"),"clue":"Premier belvédère"},
        {"id":"hippopotame","name":"Hippopotame","x":7.5,"z":118.0,"model":RES+"hippopotame.glb","height":2.0,"color":Color("#b3a5f2"),"clue":"Piliers des eaux calmes","aquatic":true},
        {"id":"tortue","name":"Tortue des cascades","x":-7.5,"z":20.0,"model":"res://assets/glb/tortue des cascades CH2.glb","height":1.65,"color":Color("#75f3b4"),"clue":"Cascades du milieu","aquatic":true},
        {"id":"serpent","name":"Serpent des courants","x":7.5,"z":-95.0,"model":"res://assets/glb/serpent des courants CH2.glb","height":1.8,"color":Color("#3dd9f2"),"clue":"Grotte du courant","aquatic":true},
        {"id":"baleine","name":"Baleine étoilée","x":-7.5,"z":-211.0,"model":"res://assets/glb/baleine étoilé CH2.glb","height":3.5,"color":Color("#96afff"),"clue":"Eaux étoilées","aquatic":true}]

func _build_world() -> void:
    world_root=Node3D.new()
    world_root.name="Environnement"
    add_child(world_root)
    var occupied: Array[Vector3]=[]
    var layout:=_layout()
    for data in layout: occupied.append(Vector3(data.x,0,data.z))
    if chapter==1:
        occupied.append_array([Vector3(0,0,230),Vector3(-4,0,208),Vector3(0,0,-230),Vector3(0,0,-207),Vector3(-48,0,125),Vector3(60,0,-25)])
    elif chapter==3:
        occupied.append_array([Vector3(0,0,274),Vector3(3,0,267),Vector3(-7,0,255),Vector3(-33,0,162),Vector3(34,0,28),Vector3(-33,0,-114),Vector3(0,0,-237),Vector3(0,0,-286)])
    elif chapter==4:
        occupied.append_array([Vector3(0,0,230),Vector3(-18,0,193),Vector3(18,0,172),Vector3(-57,0,72),Vector3(50,0,-87),Vector3(0,0,-210),Vector3(0,0,-244)])
    elif chapter==5:
        occupied.append_array([Vector3(0,0,140),Vector3(-8,0,135),Vector3(24,0,45),Vector3(0,0,-125),Vector3(0,0,-155)])
    elif chapter==6:
        occupied.append_array([Vector3(-8,0,132),Vector3(26,0,112),Vector3(-34,0,55),Vector3(35,0,-7),Vector3(-34,0,-67),Vector3(0,0,-125)])
    elif chapter==7:
        occupied.append_array([Vector3(14,0,119),Vector3(-14,0,-57),Vector3(0,0,-125)])
    if chapter>1: occupied.append(Vector3(0,0,_entry_z(chapter)+6.0))
    builder=WorldBuilder.new()
    builder.build(world_root,chapter,occupied)
    spawn_position=builder.spawn
    if chapter==4:
        var personal_cars:=get_tree().get_nodes_in_group("player_city_vehicle")
        if not personal_cars.is_empty():
            player_car=personal_cars[0]
            if saved_car_position.is_finite():
                player_car.position=saved_car_position
                player_car.rotation.y=saved_car_yaw
            player_car.set_meta("kind","player_car")
            player_car.set_meta("hint","Ta voiture magique")
            player_car.set_meta("label",_label_3d(player_car,"TA VOITURE • CONDUIRE",2.4,Color("#dabaFF")))
            register_interactable(player_car)
    var npc_pos: Vector3=builder.place(-4.0 if chapter==1 else 3.7,208.0 if chapter==1 else 283.0)
    if chapter==3: npc_pos=builder.place(-7,255)
    if chapter==4: npc_pos=builder.place(-18,193)
    if chapter==5: npc_pos=builder.place(-8,135)
    if chapter==6: npc_pos=builder.place(-8,132)
    if chapter==7: npc_pos=builder.place(14,119)
    _make_npc(npc_pos)
    if chapter==3:
        player_horse=HorseScript.new()
        player_horse.name="Cheval personnel"
        player_horse.home=builder.place(3,267)+Vector3.UP*.10
        player_horse.position=player_horse.home
        add_child(player_horse)
        player_horse.configure()
        if saved_horse_position.is_finite():
            player_horse.position=saved_horse_position
            player_horse.rotation.y=saved_horse_yaw
        player_horse.set_meta("kind","player_horse")
        player_horse.set_meta("hint","Ton cheval personnel")
        player_horse.set_meta("label",_label_3d(player_horse,"TON CHEVAL • MONTER",2.7,Color("#dfadff")))
        register_interactable(player_horse)
    for data in layout:
        _make_rescue(data)
        var id:=str(chapter)+":"+str(data.id)
        if id not in rescued and id not in defeated_guards:
            var offset:=Vector3(0,0,4.7) if chapter!=2 else Vector3(-signf(data.x)*4.0,0,3.8)
            var guard_pos: Vector3=builder.place(data.x+offset.x,data.z+offset.z)
            _make_enemy(guard_pos,"Gardien de "+String(data.name),false,id)
    if chapter==1:
        _make_pickup(builder.place(-48,125),1)
        _make_pickup(builder.place(60,-25),2)
        _make_enemy(builder.place(-30,60),"Sentinelle de brume",false)
        _make_enemy(builder.place(50,-136),"Gardien des ruines",false)
        boss_origin=builder.place(0,-207)
    elif chapter==2:
        for i in range(3): _make_pickup(Vector3(-3.4 if i%2==0 else 3.4,5,170-i*138),i+1)
        crab=Node3D.new()
        crab.name="Crabe à sauver"
        crab.position=Vector3(3.6,5,-178)
        add_child(crab)
        var crab_model:=_attach_or_fallback(crab,"res://assets/glb/crabe à sauver CH2.glb","crabe",.75)
        crab.set_meta("model",crab_model)
        crab.set_meta("animal_height",.75)
        crab.set_meta("species","crabe")
        var crab_seal:=Node3D.new()
        crab_seal.name="Sceau"
        crab.add_child(crab_seal)
        var ring:=MeshInstance3D.new()
        var torus:=TorusMesh.new()
        torus.inner_radius=.68
        torus.outer_radius=.84
        ring.mesh=torus
        ring.position.y=.12
        ring.material_override=Visuals.material(Color("#8be9ff"),1.1)
        crab_seal.add_child(ring)
        var crab_label:=_label_3d(crab,"CRABE À SAUVER",1.3,Color("#ffc877"))
        crab.set_meta("label",crab_label)
        if side_done: _release_crab()
        if not side_done:
            crab.set_meta("kind","crab")
            crab.set_meta("hint","Libérer le crabe")
            register_interactable(crab)
        _make_enemy(Vector3(-2,5,66),"Gardien du pont",false)
        _make_enemy(Vector3(2,5,-145),"Sentinelle des courants",false)
        boss_origin=Vector3(0,5,-269)
    elif chapter==3:
        _make_pickup(builder.place(-33,162),1)
        _make_pickup(builder.place(34,28),2)
        _make_pickup(builder.place(-33,-114),3)
        _make_enemy(builder.place(12,65),"Sentinelle de la forêt",false)
        _make_enemy(builder.place(-9,-125),"Gardien du cimetière",false)
        boss_origin=builder.place(0,-237)
    elif chapter==4:
        _make_pickup(builder.place(18,172),1)
        _make_pickup(builder.place(-57,72),2)
        _make_pickup(builder.place(50,-87),3)
        _make_enemy(builder.place(-15,49),"Sentinelle de la cité",false)
        _make_enemy(builder.place(15,-128),"Gardien du château",false)
        boss_origin=builder.place(0,-210)
    elif chapter==5:
        _make_pickup(builder.place(24,45),1)
        boss_origin=builder.place(0,-125)
    elif chapter==6:
        _make_pickup(builder.place(26,112),1)
        _make_pickup(builder.place(-34,55),2)
        _make_pickup(builder.place(35,-7),3)
        _make_pickup(builder.place(-34,-67),4)
        boss_origin=builder.place(0,-125)
    else:
        _make_pickup(builder.place(-14,-57),1)
        boss_origin=builder.place(0,-125)
        if side_done: _mount_station_lever(false)
    if not boss_defeated: _make_enemy(boss_origin,["Loup des ténèbres","Requin démentelé","Boss du château",("Rat guerrier" if ResourceLoader.exists(RAT_BOSS) else "Gardien du château (provisoire)"),"Scarabée","Gardien de l’Olympe","Gardien de la rotonde"][chapter-1],true)
    portal=PortalScript.new()
    portal.position=builder.exit
    add_child(portal)
    portal.set_meta("kind","portal")
    portal.set_meta("hint","Portail vers le chapitre "+str(chapter+1))
    register_interactable(portal)
    _label_3d(portal,"PORTE DES MONDES",6.65,Color("#9feaff"))
    if chapter>1:
        return_portal=PortalScript.new()
        return_portal.position=builder.place(0,spawn_position.z+6.0)
        add_child(return_portal)
        return_portal.name="Portail de retour"
        return_portal.set_meta("kind","return_portal")
        return_portal.set_meta("hint","Retour : "+NAMES[chapter-2])
        return_portal.set_open(true)
        register_interactable(return_portal)
        _label_3d(return_portal,"RETOUR • "+NAMES[chapter-2].to_upper(),6.65,Color("#9feaff"))
    quest_marker=_label_3d(self,"◆ QUÊTE SECONDAIRE",0,Color("#dfadff"))
    quest_marker.visibility_range_end=55
    quest_marker.hide()

func _attach_or_fallback(parent: Node3D,path: String,kind: String,height: float,max_width: float=0.0,max_length: float=0.0) -> Node3D:
    var model: Node3D=null
    if ResourceLoader.exists(path):
        model=Models.attach(parent,path,height,max_width,max_length)
    if model==null:
        model=Visuals.build(parent,kind,height)
    else:
        parent.set_meta("source_glb",path)
        if chapter>=3:
            var ap:=Models.animation_player(model)
            if ap!=null:
                for clip in ap.get_animation_list():
                    var lower:=String(clip).to_lower()
                    if lower in ["idle_clean","walk_clean","run_clean","fly_clean","glide_clean"] or lower.contains("loop") or lower.begins_with("repos") or lower.begins_with("marche") or lower.begins_with("course") or lower in ["idle","walk","run","fly","hover","flap","glide","sleep","repos","marche","course","vol","levitation","quest_wait","sky_patrol","cloud_guard","divine_blessing","ember_hover","station_idle","lever_idle","lever_engaged"]:
                        ap.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
                Models.play_preferred(ap,["idle_clean","idle","repos","hover","loop","levitation"] if chapter==5 else ["idle","repos","hover","loop","levitation"])
    return model

func _label_3d(parent: Node3D,caption: String,y: float=2.4,color: Color=Color("#fff0b0")) -> Label3D:
    var l:=Label3D.new()
    l.text=L10n.display(caption)
    l.position.y=y
    l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    l.font_size=42
    l.outline_size=12
    l.outline_modulate=Color("#081525")
    l.modulate=color
    l.visibility_range_end=40.0
    l.visibility_range_end_margin=8.0
    parent.add_child(l)
    return l

func _mat(node: MeshInstance3D,color: Color) -> void:
    node.material_override=Visuals.material(color)

func _make_npc(p: Vector3) -> void:
    npc=Node3D.new()
    npc.name=["Eldrin","Fée des eaux","Fantôme mystérieux","Architecte","Guide du désert","Théon","Conducteur de train"][chapter-1]
    npc.position=p
    add_child(npc)
    var npc_path: String=[Models.QUEST_NPC,RES+"fee.glb",CH3+"Fantome-Mysterieux-CH3-Anime-Optimise.glb",CH3+"CH4-Architecte.glb",CH5_GUIDE,CH6_THEON,CH7_CONDUCTOR][chapter-1]
    if chapter==4 and not ResourceLoader.exists(npc_path):
        npc_path="res://assets/guards/gardien-forestier.glb"
        npc.set_meta("provisional_model",true)
    var npc_model:=_attach_or_fallback(npc,npc_path,"hero",1.8)
    if chapter==5:
        assert(npc_model.name=="ModeleGLB","CH5 requires the original guide")
        assert(Models.animation_player(npc_model)!=null,"CH5 guide must be animated")
    if chapter==6:
        assert(npc_model.name=="ModeleGLB","CH6 requires Théon")
        var ap:=Models.animation_player(npc_model)
        assert(ap!=null and ap.has_animation("quest_explain"),"Théon requires dialogue animation")
        Models.play_preferred(ap,["quest_wait"])
    if chapter==7:
        var ap:=Models.animation_player(npc_model)
        assert(ap!=null and ap.has_animation("lever_pull"),"CH7 conductor required")
        if ap: ap.play("quest_wait")
    npc.set_meta("kind","npc")
    npc.set_meta("hint",npc.name+" — quête secondaire")
    register_interactable(npc)
    _label_3d(npc,npc.name.to_upper(),2.4,Color("#ffe796"))

func _make_rescue(data: Dictionary) -> void:
    var n:=Node3D.new()
    n.name=String(data.name)
    n.add_to_group("ambient_fauna")
    n.position=builder.place(data.x,data.z)
    add_child(n)
    var animal:=Node3D.new()
    animal.name="Animal"
    n.add_child(animal)
    var aquatic: bool=data.get("aquatic",false)
    # Aquatic captives are held IN the accessible terrace, not below or beyond
    # its outer railing. After rescue they return to the nearby water surface.
    if aquatic:
        animal.position.y=.35
    var model:=_attach_or_fallback(animal,data.model,data.id,data.height,3.8 if aquatic else (5.5 if chapter==3 else 0.0),10.5 if aquatic else (6.0 if chapter==3 else 0.0))
    if chapter>=5:
        assert(model.name=="ModeleGLB","Original animal required: "+String(data.model))
        n.set_meta("source_glb",String(data.model))
        var ap:=Models.animation_player(model)
        if data.get("flying",false):
            animal.position.y=.6
            Models.play_preferred(ap,["fly_clean","idle_clean"] if chapter==5 else ["sky_patrol","fly","hover"])
        elif chapter==7:
            assert(ap!=null and ap.has_animation(CH7_ACTION[data.id]),"CH7 animal animation missing")
            if ap: ap.play("station_idle")
        elif chapter==6: Models.play_preferred(ap,["cloud_guard","divine_blessing","idle"])
    var visual_bounds:=Models.mesh_bounds(model)
    var actual_height:=maxf(.25,visual_bounds.size.y) if model.name=="ModeleGLB" else float(data.height)
    if aquatic:
        model.set_meta("display_height",actual_height)
        var pedestal:=CylinderMesh.new()
        pedestal.top_radius=1.0
        pedestal.bottom_radius=1.07
        pedestal.height=.14
        pedestal.radial_segments=24
        var platform:=MeshInstance3D.new()
        platform.name="SocleAquatique"
        platform.mesh=pedestal
        platform.position.y=.1
        platform.material_override=Visuals.material(data.color,.65)
        n.add_child(platform)
    var id:=str(chapter)+":"+str(data.id)
    n.set_meta("id",id)
    n.set_meta("kind","rescue")
    n.set_meta("hint","Libérer "+String(data.name))
    n.set_meta("clue",data.clue)
    n.set_meta("aquatic",aquatic)
    n.set_meta("flying",data.get("flying",false))
    n.set_meta("model",model)
    n.set_meta("home",animal.position)
    n.set_meta("species",data.id)
    n.set_meta("animal_height",actual_height)
    var seal:=Node3D.new()
    seal.name="Sceau"
    n.add_child(seal)
    var tor:=MeshInstance3D.new()
    var t:=TorusMesh.new()
    t.inner_radius=.88
    t.outer_radius=1.07
    t.rings=25
    t.ring_segments=8
    tor.mesh=t
    tor.position.y=.12
    tor.material_override=Visuals.material(data.color,1.3)
    seal.add_child(tor)
    for i in range(6):
        var a:=i*TAU/6
        var gem:=Visuals.ball(seal,Vector3(cos(a)*1.0,.62,sin(a)*1.0),Vector3(.14,.64,.14),Visuals.material(data.color,1.35),true)
        gem.rotation.z=-.13
    var label:=_label_3d(n,String(data.name).to_upper(),maxf(2.8,actual_height+1.05),data.color)
    n.set_meta("label",label)
    creatures.append(n)
    if id in rescued:
        seal.hide()
        label.text=L10n.display(String(data.name)+" • LIBÉRÉ")
        label.modulate=Color("#8af4c2")
        _start_wildlife(n)
    else:
        register_interactable(n)
    if data.id=="chat":
        golden_cat=n
        cat_captured=id in rescued

func _make_pickup(p: Vector3,id: int) -> void:
    var n:=Node3D.new()
    n.name="Levier perdu" if chapter==7 else CH6_RELIC_NAMES[id-1] if chapter==6 else ("Clé magique" if chapter==5 else ["Champignon ","Orbe bleue ","Âme fantomatique ","Plan disparu "][chapter-1]+str(id))
    n.position=p
    add_child(n)
    if chapter==1:
        var model:=_attach_or_fallback(n,Models.MUSHROOM,"hero",.95) if ResourceLoader.exists(Models.MUSHROOM) else null
        if model==null:
            Visuals.limb(n,Vector3(0,0,0),Vector3(0,.61,0),.14,Visuals.material(Color("#a4dfbb")))
            Visuals.ball(n,Vector3(0,.64,0),Vector3(.72,.31,.72),Visuals.material(Color("#56ffe1"),1.25))
    elif chapter==3:
        var alma:=_attach_or_fallback(n,CH3+"Esprit-de-Flamme-Bleue-Aura.glb","hero",1.3)
        alma.position.y=.35
        var ap:=Models.animation_player(alma)
        if ap!=null: Models.play_preferred(ap,["aura","idle","loop"])
        # Soft emissive ring independent from the original aura, to keep the item visible on mobile.
        var ring:=MeshInstance3D.new()
        var torus:=TorusMesh.new()
        torus.inner_radius=.38
        torus.outer_radius=.49
        torus.rings=18
        torus.ring_segments=8
        ring.mesh=torus
        ring.material_override=Visuals.material(Color("#6bdfff"),1.4)
        ring.position.y=.15
        n.add_child(ring)
    elif chapter==4:
        var plan:=_attach_or_fallback(n,CH3+"CH4-Plans-Disparus-Animes-Sans-Perte.glb","hero",.85,3.8,3.8)
        plan.position.y=.55
        # The supplied rig contains 3 independent bones, one per plan.
        # Collapse the two unused bones while retaining the selected animated plan.
        var skeletons:=plan.find_children("*","Skeleton3D",true,false)
        if not skeletons.is_empty():
            var sk:=skeletons[0] as Skeleton3D
            for i in range(1,4):
                var bone:=sk.find_bone("Plan_"+str(i))
                if bone<0: continue
                if i!=id:
                    sk.set_bone_global_pose_override(bone,Transform3D(Basis.from_scale(Vector3.ONE*.0001),sk.get_bone_global_pose(bone).origin),1.0,true)
            n.set_meta("plan_bone",id)
        var ap:=Models.animation_player(plan)
        if ap!=null:
            for clip in ap.get_animation_list():
                if String(clip).to_lower().contains("levitation"):
                    ap.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
            Models.play_preferred(ap,["levitation"])
    elif chapter==5:
        var key:=_attach_or_fallback(n,CH5_KEY,"hero",.95)
        assert(key.name=="ModeleGLB","CH5 requires the original magic key")
        key.position.y=.35
        var key_anim:=Models.animation_player(key)
        assert(key_anim!=null,"CH5 key must be animated")
        if key_anim!=null:
            Models.play_preferred(key_anim,["levitation","hover","idle","loop"])
            if key_anim.current_animation!="": key_anim.get_animation(key_anim.current_animation).loop_mode=Animation.LOOP_LINEAR
    elif chapter==7:
        var lever:=_attach_or_fallback(n,CH7_LEVER,"hero",1.20)
        var ap:=Models.animation_player(lever)
        assert(ap!=null and ap.has_animation("lever_idle"),"CH7 lever missing")
        if ap: ap.play("lever_idle")
    elif chapter==6:
        var relic:=_attach_or_fallback(n,CH3+CH6_RELICS[id-1],"hero",1.25)
        assert(relic.name=="ModeleGLB","CH6 original relic required")
        relic.position.y=.35
        var ap:=Models.animation_player(relic)
        assert(ap!=null,"CH6 animated relic required")
        if ap!=null:
            Models.play_preferred(ap,["levitation","rotation","idle","loop","aura"])
            if ap.current_animation!="": ap.get_animation(ap.current_animation).loop_mode=Animation.LOOP_LINEAR
    else:
        if ResourceLoader.exists(RES+"orbes.glb"):
            var pack:=load(RES+"orbes.glb") as PackedScene
            var orb:=pack.instantiate() as Node3D
            n.add_child(orb)
            # Retain exactly one original sphere; center independent of the three-orb arrangement.
            var one:=orb.find_child("Orbe_1",true,false) as Node3D
            if one!=null:
                for idx in [2,3]:
                    var other:=orb.find_child("Orbe_"+str(idx),true,false) as Node3D
                    if other: other.hide()
                var offset:=one.position
                orb.position=Vector3(0,.85,0)-offset
            var ap:=Models.animation_player(orb)
            if ap!=null: Models.play_preferred(ap,["idle"])
        else:
            Visuals.ball(n,Vector3(0,.85,0),Vector3.ONE*.65,Visuals.material(Color("#54caff"),1.5))
    n.set_meta("kind","pickup")
    n.set_meta("pickup_id",id)
    n.set_meta("hint","Ramasser "+n.name)
    _label_3d(n,n.name.to_upper(),1.7,Color("#79f4ff"))
    mushrooms.append(n)
    if id in collected: n.hide()
    else: register_interactable(n)

func _make_enemy(p: Vector3,title: String,boss: bool,guard_id: String="") -> void:
    var n:=Node3D.new()
    n.name=title
    n.position=p
    add_child(n)
    var model_path: String=Models.BOSS if chapter==1 and boss else ("res://assets/glb/requin dementelé boss du CH2.glb" if chapter==2 and boss else RES+"loup.glb")
    if chapter==3 and boss: model_path=CH3+"boss du CH 3.glb"
    if chapter==4 and boss: model_path=RAT_BOSS if ResourceLoader.exists(RAT_BOSS) else "res://assets/guards/garde-capitaine.glb"
    if chapter==5 and boss: model_path=SCARAB_BOSS
    if chapter==6 and boss: model_path=CH6_BOSS
    if chapter==7 and boss: model_path=CH7_BOSS
    var model: Node3D
    if not boss:
        # Humans guard the captives and patrol; animal bosses remain as designed by Yvane.
        var variant:="garde-capitaine" if absi(hash(title))%3==0 else ("gardien-forestier" if chapter==1 else "garde-riviere")
        model=_attach_or_fallback(n,"res://assets/guards/"+variant+".glb","hero",1.82 if guard_id!="" else 1.77)
        n.set_meta("human_guard",true)
    elif chapter==5:
        model=Models.attach(n,SCARAB_BOSS,3.8,8.5,8.5)
        assert(model!=null,"Missing original CH5 Scarabée")
        n.set_meta("source_glb",SCARAB_BOSS)
        var ap:=Models.animation_player(model)
        for clip in ["idle","walk","run_charge"]:
            if ap.has_animation(clip): ap.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
        ap.play("idle")
    elif chapter==7:
        model=_attach_or_fallback(n,CH7_BOSS,"gardien",3.9)
        var ap:=Models.animation_player(model)
        assert(ap!=null and ap.has_animation("rail_slam"),"CH7 rhino missing")
        Models.play_preferred(ap,["idle","rest"])
        brake_zone=MeshInstance3D.new()
        var rim:=TorusMesh.new()
        rim.inner_radius=5.0
        rim.outer_radius=5.2
        rim.rings=48
        rim.ring_segments=6
        brake_zone.mesh=rim
        brake_zone.position.y=.12
        brake_zone.material_override=Visuals.material(Color("#ff5427"),1.25)
        n.add_child(brake_zone)
        brake_zone.hide()
    elif chapter==6:
        model=_attach_or_fallback(n,CH6_BOSS,"gardien",4.4)
        assert(model.name=="ModeleGLB","CH6 boss required")
        var ap:=Models.animation_player(model)
        assert(ap!=null and ap.has_animation("thunder_slam"),"CH6 boss animations required")
        Models.play_preferred(ap,["idle","rest"])
    else:
        model=_attach_or_fallback(n,model_path,"requin" if chapter==2 else "gardien",4.0 if chapter==3 else (3.4 if chapter==4 else 3.0))
    if chapter==4 and boss and model_path!=RAT_BOSS: n.set_meta("provisional_model",true)
    if guard_id!="":
        # Red seal identifies hostile guards independently of the creature's own color.
        var ring:=MeshInstance3D.new()
        var torus:=TorusMesh.new()
        torus.inner_radius=.68
        torus.outer_radius=.76
        torus.rings=18
        torus.ring_segments=6
        ring.mesh=torus
        ring.position.y=.12
        ring.material_override=Visuals.material(Color("#ff626b"),.85)
        n.add_child(ring)
        ring.name="SceauGardien"
        n.set_meta("guard_id",guard_id)
        rescue_guards[guard_id]=n
    n.set_meta("kind","boss" if boss else "enemy")
    n.set_meta("hint",title)
    n.set_meta("model",model)
    n.add_to_group("combat_targets")
    var label:=_label_3d(n,title.to_upper(),(5.2 if chapter>=5 else (4.5 if chapter==3 else (3.9 if chapter==4 else 3.4))) if boss else 2.0,Color("#ff9d9a"))
    if boss:
        wolf=n
        boss_max=enemy_max_hp(true)
        boss_hp=boss_max if boss_hp<=0 else clampi(boss_hp,1,boss_max)
        boss_awake=false
        label.text=L10n.display(title+" • niv. "+str(enemy_level()))
    else:
        var hp:=enemy_max_hp(false)+(1 if guard_id!="" else 0)
        enemies.append({"node":n,"origin":p,"hp":hp,"max_hp":hp,"cooldown":1.5,"aggro":false,"defeated":false,"label":label,"guard_id":guard_id,"anim":Models.animation_player(model),"motion":"","windup":false})

func _spawn_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Joueur"
    player.set_meta("hero_name","John")
    player.set_script(PLAYER_SCRIPT)
    player.position = spawn_position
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
    if model == null:
        model = Visuals.build(player, "hero", 1.8)
    if model != null:
        mesh.hide()
    var cam_pivot := Node3D.new()
    cam_pivot.name = "CameraPivot"
    cam_pivot.position.y = 1.63
    player.add_child(cam_pivot)
    var arm := SpringArm3D.new()
    arm.name = "CameraArm"
    arm.spring_length = 5.2
    arm.margin = 0.22
    var camera_shape := SphereShape3D.new()
    camera_shape.radius = 0.18
    arm.shape = camera_shape
    cam_pivot.add_child(arm)
    arm.add_excluded_object(player.get_rid())
    var cam := Camera3D.new()
    cam.fov = 65.0
    cam.rotation_degrees.x = -5.0
    cam.current = true
    arm.add_child(cam)
    Wardrobe.apply(model,chapter)
    player.configure_model(model, mesh, col, cam_pivot)

func _hud_style(color: Color, fill: Color = Color("#091427e6")) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.shadow_color = Color(0.0,0.0,0.0,.38)
    style.shadow_size = 5
    style.shadow_offset = Vector2(0,3)
    style.border_color = color
    style.set_border_width_all(2)
    style.set_corner_radius_all(12)
    style.content_margin_left = 16
    style.content_margin_right = 16
    style.content_margin_top = 9
    style.content_margin_bottom = 9
    return style

func _hud_label(text_value: String, color: Color, font_size: int) -> Label:
    var label := Label.new()
    label.text = L10n.display(text_value)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_outline_color", Color("#081224"))
    label.add_theme_constant_override("outline_size", 4)
    label.add_theme_font_size_override("font_size", font_size)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return label

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(18,18)
    panel.custom_minimum_size = Vector2(435, 145)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var chapter_accent := Color(Wardrobe.PROFILES[clampi(chapter,1,10)-1][5]).lightened(.28)
    panel.add_theme_stylebox_override("panel", _hud_style(chapter_accent))
    layer.add_child(panel)
    var v := VBoxContainer.new()
    v.mouse_filter = Control.MOUSE_FILTER_IGNORE
    v.add_theme_constant_override("separation", 4)
    panel.add_child(v)
    status_label = _hud_label("CHAPITRE 1 • FORÊT DES MURMURES", Color("#ffda79"), 18)
    v.add_child(status_label)
    quest_label = _hud_label("", Color("#e6f4ff"), 23)
    quest_label.custom_minimum_size.x = 410
    quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    v.add_child(quest_label)
    progress_label = _hud_label("", Color("#83f3bc"), 19)
    v.add_child(progress_label)
    side_label = _hud_label("", Color("#e2baff"), 17)
    side_label.custom_minimum_size.x = 410
    side_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    v.add_child(side_label)
    var health_row := HBoxContainer.new()
    health_row.add_theme_constant_override("separation", 12)
    v.add_child(health_row)
    health_label = _hud_label("", Color("#ff9393"), 21)
    health_row.add_child(health_label)
    health_bar = ProgressBar.new()
    health_bar.max_value = max_health()
    health_bar.value = 5
    health_bar.show_percentage = false
    health_bar.custom_minimum_size = Vector2(205, 18)
    health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    health_bar.add_theme_stylebox_override("background", _hud_style(Color("#39536b"), Color("#1a2539")))
    health_bar.add_theme_stylebox_override("fill", _hud_style(Color("#ff9696"), Color("#ed465d")))
    health_row.add_child(health_bar)
    waypoint=preload("res://scripts/waypoint.gd").new()
    waypoint.heading="QUÊTE PRINCIPALE"
    waypoint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    waypoint.offset_left=-166
    waypoint.offset_right=66
    waypoint.offset_top=18
    waypoint.offset_bottom=158
    layer.add_child(waypoint)
    side_waypoint=preload("res://scripts/waypoint.gd").new()
    side_waypoint.heading="QUÊTE SECONDAIRE"
    side_waypoint.is_secondary=true
    side_waypoint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    side_waypoint.offset_left=78
    side_waypoint.offset_right=310
    side_waypoint.offset_top=18
    side_waypoint.offset_bottom=158
    layer.add_child(side_waypoint)
    interaction_panel = PanelContainer.new()
    interaction_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    interaction_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    interaction_panel.offset_left = -330
    interaction_panel.offset_right = 330
    interaction_panel.offset_top = -112
    interaction_panel.offset_bottom = -27
    interaction_panel.add_theme_stylebox_override("panel", _hud_style(Color("#35dda6")))
    layer.add_child(interaction_panel)
    interact_label = _hud_label("", Color("#e9fff7"), 24)
    interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    interact_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    interact_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    interaction_panel.add_child(interact_label)
    var settings_button := Button.new()
    settings_button.text = L10n.display("⚙  Réglages")
    settings_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    settings_button.offset_left = -175
    settings_button.offset_right = -16
    settings_button.offset_top = 18
    settings_button.offset_bottom = 69
    settings_button.add_theme_font_size_override("font_size", 22)
    settings_button.pressed.connect(func(): Updater.show_settings(self))
    layer.add_child(settings_button)
    var menu_button := Button.new()
    menu_button.text = L10n.display("Accueil")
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
    if is_instance_valid(mobile_controls):
        return
    touch_layer = CanvasLayer.new()
    touch_layer.layer = 5
    add_child(touch_layer)
    mobile_controls = TOUCH_CONTROLS.new()
    mobile_controls.name = "CommandesMobile"
    touch_layer.add_child(mobile_controls)


func register_interactable(n: Node3D) -> void:
    n.add_to_group("interactables")

func _process(delta: float) -> void:
    if transitioning or not is_instance_valid(player): return
    if film.active:
        if chapter==7 and replay.is_empty(): _station_departure_tick(delta)
        film.step(delta)
        return
    if not replay.is_empty():return
    elapsed+=delta
    save_timer+=delta
    ui_timer+=delta
    message_time=maxf(0,message_time-delta)
    attack_cooldown=maxf(0,attack_cooldown-delta)
    if save_timer>=12.0:
        save_timer=0.0
        _save_progress()
    if ui_timer>=.09:
        ui_timer=0
        builder.animate_near(player.position,elapsed)
        _find_target()
        _update_ui()
    if is_instance_valid(mobile_controls):
        if mobile_controls.consume_interact(): interact()
        if mobile_controls.consume_attack() or (mobile_controls.held("attack") and attack_cooldown<=0): attack()
    if chapter==7: _station_departure_tick(delta)
    if film.active: return
    _animate_rescues(delta)
    _enemy_tick(delta)
    _check_portal()
    if player.position.y < -6 or (chapter==2 and player.position.y < 2.4 and absf(player.position.x)>6.2):
        _respawn()

func _start_wildlife(n: Node3D) -> void:
    if n.has_meta("wildlife"): return
    var animal:=n.get_node("Animal") as Node3D
    var pedestal:=n.get_node_or_null("SocleAquatique") as Node3D
    if pedestal!=null: pedestal.hide()
    n.position+=animal.position
    animal.position=Vector3.ZERO
    var brain:=WildlifeBrain.new()
    brain.configure(n,n.get_meta("model"),builder,str(n.get_meta("species")),chapter,bool(n.get_meta("aquatic",false)),float(n.get_meta("animal_height")))
    n.set_meta("wildlife",true)
    if bool(n.get_meta("aquatic",false)):
        var label:Label3D=n.get_meta("label")
        label.position.y=maxf(2.1,float(n.get_meta("animal_height"))+.8)
    wildlife.append(brain)

func _release_crab() -> void:
    if not is_instance_valid(crab) or crab.has_meta("wildlife"): return
    crab.remove_from_group("interactables")
    var seal:=crab.get_node_or_null("Sceau") as Node3D
    if seal:seal.hide()
    var label: Label3D=crab.get_meta("label")
    label.text=L10n.display("Crabe • LIBÉRÉ")
    label.modulate=Color("#8af4c2")
    var brain:=WildlifeBrain.new()
    var visual:=crab.get_node_or_null("ModeleGLB") as Node3D
    if visual==null: visual=crab.get_node("ModeleProvisoire") as Node3D
    brain.configure(crab,visual,builder,"crabe",chapter,false,.75)
    crab.set_meta("wildlife",true)
    wildlife.append(brain)

func _physics_process(delta: float) -> void:
    if transitioning or not is_instance_valid(player): return
    if not replay.is_empty():return
    if builder!=null: builder.tick_life(delta,player.position)
    if film.active: return
    for brain in wildlife:
        brain.tick(delta,player)

func _animate_rescues(delta: float) -> void:
    for n in creatures:
        var animal:=n.get_node("Animal") as Node3D
        # No distance-based hiding for the five CH5 originals; normal renderer frustum culling applies.
        animal.visible=chapter==5 or n.position.distance_squared_to(player.position)<(19600.0 if n.get_meta("aquatic",false) else 10000.0)
        var seal:=n.get_node_or_null("Sceau") as Node3D
        if is_instance_valid(seal) and seal.visible:
            seal.rotation.y+=delta*.7
        if n.get_meta("id") in rescued: continue
        var a:=n.get_node("Animal") as Node3D
        var model: Node3D=n.get_meta("model")
        var home: Vector3=n.get_meta("home")
        if n.get_meta("aquatic",false):
            a.position.y=home.y+sin(elapsed*1.3)*.10
        if (chapter==5 and n.get_meta("species")=="phenix_solaire") or (chapter==6 and n.get_meta("flying",false)):
            a.position.y=home.y+sin(elapsed*1.6)*.18
        if chapter==7 and animal.visible:
            var ap:=Models.animation_player(model)
            if ap:
                var close:=n.position.distance_squared_to(player.position)<75.0
                var timer:=float(n.get_meta("next_gesture",0.0))
                if close and not n.get_meta("alerted",false):
                    ap.play("alert_rail",.17)
                    n.set_meta("alerted",true)
                    n.set_meta("next_gesture",elapsed+4.0)
                elif elapsed>=timer and ap.current_animation=="station_idle":
                    ap.play(CH7_ACTION[n.get_meta("species")],.22)
                    n.set_meta("next_gesture",elapsed+7.0+absf(fmod(n.position.z,4.0)))
                elif not ap.is_playing(): ap.play("station_idle",.25)
                if not close: n.set_meta("alerted",false)
        if model.name=="ModeleProvisoire":
            model.rotation.y=sin(elapsed*1.1)*.14

func _scarab_tick(delta: float) -> void:
    if not is_instance_valid(wolf) or boss_defeated or rescue_count()<5: return
    var diff:=player.position-wolf.position
    diff.y=0
    var d:=diff.length()
    if d<14.0: boss_awake=true
    if not boss_awake: return
    var ap:=Models.animation_player(wolf.get_meta("model"))
    if d>.1: wolf.look_at(wolf.position+diff,Vector3.UP,true)
    wolf_cooldown-=delta
    if boss_windup:
        if wolf_cooldown<=0:
            boss_windup=false
            scarab_attack+=1
            ap.play("attack_mandibles" if scarab_attack%2==1 else "attack_slam",.08)
            wolf_cooldown=1.6
            if d<4.2 and player.is_on_floor(): _damage_player(1)
        return
    if ap.current_animation in ["attack_mandibles","attack_slam","hit"] and ap.is_playing(): return
    if d>3.7 and d<23:
        wolf.position+=diff.normalized()*delta*2.35
        wolf.position.x=clampf(wolf.position.x,-15.0,15.0)
        wolf.position.z=clampf(wolf.position.z,-143.0,-105.0)
        wolf.position.y=builder.height_at(wolf.position.x,wolf.position.z)
        Models.play_preferred(ap,["walk"])
    else:
        Models.play_preferred(ap,["idle"])
    if d<4.8 and wolf_cooldown<=0:
        boss_windup=true
        ap.play("defend" if scarab_attack%2==0 else "magic_aura",.1)
        wolf_cooldown=.85
        _say("Le Scarabée prépare son attaque — recule ou saute !",1.3)

func _olympus_boss_tick(delta:float) -> void:
    if not is_instance_valid(wolf) or boss_defeated or rescue_count()<5: return
    var diff:=player.position-wolf.position
    diff.y=0
    var d:=diff.length()
    var ap:=Models.animation_player(wolf.get_meta("model"))
    if not boss_awake and d<14:
        boss_awake=true
        Models.play_preferred(ap,["boss_intro"],false)
        _say("Le gardien de l’Olympe s’éveille !",2.0)
    if not boss_awake: return
    if d>.1: wolf.look_at(wolf.position+diff,Vector3.UP,true)
    wolf_cooldown-=delta
    if boss_windup:
        if wolf_cooldown<=0:
            boss_windup=false
            scarab_attack+=1
            Models.play_preferred(ap,["phase_rage" if boss_hp*2<=boss_max and scarab_attack%2==0 else "thunder_slam"],false)
            if d<5.2 and player.is_on_floor(): _damage_player(1)
            wolf_cooldown=1.8
        return
    if ap!=null and ap.is_playing() and ap.current_animation in ["boss_intro","thunder_slam","phase_rage"]: return
    if d>4.0 and d<24:
        wolf.position+=diff.normalized()*delta*2.7
        wolf.position.x=clampf(wolf.position.x,-15,15)
        wolf.position.z=clampf(wolf.position.z,-140,-110)
        wolf.position.y=builder.height_at(wolf.position.x,wolf.position.z)
        Models.play_preferred(ap,["walk","run"])
    else: Models.play_preferred(ap,["idle","rest"])
    if d<5.5 and wolf_cooldown<=0:
        boss_windup=true
        Models.play_preferred(ap,["thunder_charge"],false)
        wolf_cooldown=.95
        _say("Foudre divine imminente — recule ou saute !",1.4)

func _station_sound(anchor:Node3D, effect:String, db:float, reach:float) -> AudioStreamPlayer3D:
    var sound:=AudioStreamPlayer3D.new()
    sound.bus=&"SoundFX"
    sound.stream=load("res://assets/gare/"+effect+".wav")
    sound.unit_size=8.0
    sound.max_distance=reach
    sound.volume_db=db
    sound.max_db=db
    anchor.add_child(sound)
    if effect!="piston":
        sound.finished.connect(sound.queue_free)
        sound.play()
    return sound

func _mount_station_lever(animate:bool) -> void:
    # Reuse the unique quest prop, even on a saved game.
    var lever: Node3D=mushrooms[0]
    lever.position=npc.position+Vector3(.80,0,.35)
    lever.show()
    if lever.is_in_group("interactables"): lever.remove_from_group("interactables")
    for child in lever.get_children():
        if child is Label3D: child.hide()
    var ap:=Models.animation_player(lever)
    if ap: ap.play("lever_pull" if animate else "lever_engaged")
    if not animate:
        builder.station.start_train()
        return
    var conductor:=Models.animation_player(npc)
    if conductor: conductor.play("lever_pull",.12)
    _station_sound(lever,"enclenchement",-8,28)
    departure_wait=1.65
    if film.enabled:
        film.play("departure")
        return
    departure_shot=5.0
    return_camera=get_viewport().get_camera_3d()
    departure_camera=Camera3D.new()
    add_child(departure_camera)
    departure_camera.fov=58
    departure_camera.position=npc.position+Vector3(-2.2,2.1,3.8)
    departure_camera.look_at(npc.position+Vector3(.45,1.05,0))
    departure_camera.make_current()

func _station_departure_tick(delta: float) -> void:
    var ap:=Models.animation_player(npc)
    if not greeted and not quest_started and npc.position.distance_squared_to(player.position)<75:
        greeted=true
        if ap: ap.play("quest_greeting",.2)
    if departure_wait>0:
        departure_wait=maxf(0.0,departure_wait-delta)
        if departure_wait<=0:
            var lever_ap:=Models.animation_player(mushrooms[0])
            if lever_ap: lever_ap.play("lever_engaged",.1)
            if ap: ap.play("departure_signal",.12)
            builder.station.start_train()
            _station_sound(builder.station.special_train,"sifflet",-7,88)
    elif ap and not ap.is_playing(): ap.play("quest_wait",.22)
    if builder.station.train_running:
        if not is_instance_valid(steam_pulse):
            steam_pulse=_station_sound(builder.station.special_train,"piston",-9,48)
            steam_pulse.max_polyphony=2
        var pulse:=int(builder.station.distance/2.5)
        if pulse!=last_pulse:
            last_pulse=pulse
            steam_pulse.pitch_scale=.88+builder.station.speed*.018
            steam_pulse.play()
        if not is_instance_valid(red_pulse):
            red_pulse=_station_sound(builder.station.red_train,"piston",-9.5,50)
            red_pulse.max_polyphony=2
        var cycle:=int(builder.station.red_distance/2.75)
        if cycle!=last_red_pulse:
            last_red_pulse=cycle
            red_pulse.pitch_scale=.72+builder.station.red_speed*.019
            red_pulse.play()
    if is_instance_valid(departure_camera):
        departure_shot-=delta
        if departure_shot<=0 or player.position.distance_squared_to(npc.position)>32:
            if is_instance_valid(return_camera): return_camera.make_current()
            departure_camera.queue_free()
            departure_camera=null
        else:
            var t:=1.0-smoothstep(2.1,3.9,departure_shot)
            departure_camera.position=npc.position+Vector3(-2.2,2.1,3.8).lerp(Vector3(-3.0,4.0,7.0),t)
            var aim:=npc.position+Vector3(.45,1.05,0)
            var engine:Vector3=builder.station.special_train.position+Vector3(0,2.4,1.5)
            departure_camera.look_at(aim.lerp(engine,t))

func _station_boss_tick(delta:float) -> void:
    if not is_instance_valid(wolf) or boss_defeated or rescue_count()<5: return
    var diff:=player.position-wolf.position
    diff.y=0
    var d:=diff.length()
    var ap:=Models.animation_player(wolf.get_meta("model"))
    if not boss_awake and d<15:
        boss_awake=true
        if ap: ap.play("boss_intro",.15)
        _say("Le gardien de la rotonde se réveille !",2.0)
    if not boss_awake: return
    var rage:=boss_hp*2<=boss_max
    if d>.1: wolf.look_at(wolf.position+diff,Vector3.UP,true)
    wolf_cooldown-=delta
    if boss_windup:
        brake_zone.scale=Vector3.ONE*lerpf(.25,1.0,clampf(1.0-wolf_cooldown/(.78 if rage else 1.15),0,1))
        if wolf_cooldown<=0:
            boss_windup=false
            brake_zone.hide()
            _station_sound(wolf,"impact",-7,34)
            scarab_attack+=1
            if ap: ap.play("phase_rage" if rage and scarab_attack%2==0 else "rail_slam",.08)
            if d<5.2 and player.is_on_floor(): _damage_player(1)
            wolf_cooldown=1.4 if rage else 2.0
        return
    if ap and ap.is_playing() and ap.current_animation in ["boss_intro","rail_slam","phase_rage"]: return
    if d>3.8 and d<26:
        wolf.position+=diff.normalized()*delta*(4.4 if rage else 2.7)
        wolf.position.x=clampf(wolf.position.x,-14,14)
        wolf.position.z=clampf(wolf.position.z,-139,-111)
        Models.play_preferred(ap,["run","walk"] if rage else ["walk","run"])
    else: Models.play_preferred(ap,["idle","rest"])
    if d<5.5 and wolf_cooldown<=0:
        boss_windup=true
        if ap: ap.play("brake_charge",.1)
        brake_zone.scale=Vector3.ONE*.25
        brake_zone.show()
        wolf_cooldown=.78 if rage else 1.15
        _say("Choc sur les rails ! Saute ou sors du cercle !",1.3)

func _enemy_tick(delta: float) -> void:
    if chapter==7:
        _station_boss_tick(delta)
    elif chapter==6:
        _olympus_boss_tick(delta)
    elif chapter==5:
        _scarab_tick(delta)
    elif is_instance_valid(wolf) and not boss_defeated and rescue_count()>=5:
        var diff:=player.position-wolf.position
        diff.y=0
        if diff.length()<9.0: boss_awake=true
        if boss_awake:
            wolf_cooldown-=delta
            if diff.length()>2.1 and diff.length()<14:
                wolf.position+=diff.normalized()*delta*(1.9+minf(1.0,enemy_level()*.05))
                if chapter!=2: wolf.position.y=builder.height_at(wolf.position.x,wolf.position.z)
                else: wolf.position.x=clampf(wolf.position.x,-4.5,4.5)
            if chapter>=3:
                wolf.position.x=clampf(wolf.position.x,-14.0,14.0)
                wolf.position.z=clampf(wolf.position.z,-256.0,-210.0) if chapter==3 else clampf(wolf.position.z,-235.0,-184.0)
                var ap:=Models.animation_player(wolf.get_meta("model"))
                if ap!=null and not boss_windup:
                    if chapter==4 and wolf.get_meta("source_glb","")==RAT_BOSS:
                        # Keep the actual melee clip playing instead of cutting it off on the next frame.
                        if not (ap.current_animation=="attack_melee" and ap.is_playing()):
                            var locomotion: String = "walk" if diff.length()>2.1 and diff.length()<14 else "idle"
                            if ap.current_animation!=locomotion: ap.play(locomotion,.18)
                    else:
                        Models.play_preferred(ap,["walk","run"] if diff.length()>2.1 and diff.length()<14 else ["idle"])
            if diff.length()>.1:
                # The Rat's supplied skeleton faces +Z (eyes and toes), not Godot's camera -Z.
                wolf.look_at(wolf.position+diff,Vector3.UP,chapter==4 and wolf.get_meta("source_glb","")==RAT_BOSS)
            if diff.length()<3.0 and wolf_cooldown<=0:
                if not boss_windup:
                    boss_windup=true
                    if chapter==4 and wolf.get_meta("source_glb","")==RAT_BOSS:
                        Models.play_preferred(Models.animation_player(wolf.get_meta("model")),["guard"])
                    elif chapter>=3: Models.play_preferred(Models.animation_player(wolf.get_meta("model")),["roar","attack_melee","attack"])
                    wolf_cooldown=.72
                    _say("Le gardien prépare une attaque — recule ou saute !",1.0)
                else:
                    boss_windup=false
                    if chapter>=3: Models.play_preferred(Models.animation_player(wolf.get_meta("model")),["attack_melee","attack","claw"])
                    wolf_cooldown=maxf(1.2,2.1-enemy_level()*.04)
                    if diff.length()<2.7 and player.is_on_floor(): _damage_player(1)
            elif boss_windup and diff.length()>=3.0 and wolf_cooldown<=0:
                boss_windup=false
                wolf_cooldown=1.2
    for e in enemies:
        if e.defeated or not is_instance_valid(e.node): continue
        var n: Node3D=e.node
        var difference:=player.position-n.position
        difference.y=0
        var d:=difference.length()
        var visual:Node3D=n.get_meta("model")
        visual.visible=d<85.0
        var new_max:=enemy_max_hp(false)+(1 if String(e.guard_id)!="" else 0)
        if new_max>int(e.max_hp):
            e.hp+=new_max-int(e.max_hp)
            e.max_hp=new_max
        var label: Label3D=e.label
        label.text=L10n.display(n.name+" • niv. "+str(enemy_level())+" • "+str(e.hp))
        # Short detection radius and bounded pursuit, always allowing disengagement.
        var guard:=String(e.guard_id)!=""
        var motion:="idle"
        if d<(6.2 if guard else 5.4): e.aggro=true
        if d>11 or n.position.distance_to(e.origin)>(7.5 if guard else 9.0):
            e.aggro=false
            e.windup=false
        if e.aggro:
            e.cooldown-=delta
            if d>2.7 and e.windup:
                e.windup=false
                e.cooldown=.65
            if d>1.8 and not e.windup:
                n.position+=difference.normalized()*delta*(1.45+minf(.65,enemy_level()*.035))
                motion="walk"
            elif e.cooldown<=0:
                if guard and not e.windup:
                    e.windup=true
                    e.cooldown=.65
                    _say("Attention, le gardien prépare un coup !",.8)
                else:
                    e.windup=false
                    e.cooldown=2.2
                    motion="attack"
                    if d<2.7 and player.is_on_floor(): _damage_player(1)
            if e.windup: motion="warning"
            if d>.1: n.look_at(n.position+difference,Vector3.UP)
        elif n.position.distance_to(e.origin)>.4:
            motion="walk"
            n.position=n.position.move_toward(e.origin,delta*1.4)
        if chapter==7: n.position.x=clampf(n.position.x,-19.5,19.5)
        if chapter!=2: n.position.y=builder.height_at(n.position.x,n.position.z)
        else: n.position.x=clampf(n.position.x,-4.8,4.8)
        if guard:
            var ring:=n.get_node_or_null("SceauGardien") as MeshInstance3D
            if ring!=null:
                ring.scale=Vector3.ONE*(1.0+.18*sin(elapsed*16.0) if e.windup else 1.0)
        var anim: AnimationPlayer=e.anim
        if anim!=null:
            if d>75:
                if anim.is_playing(): anim.pause()
                e.motion=""
            elif motion!=e.motion or not anim.is_playing():
                if motion=="idle": Models.play_preferred(anim,["idle","rest"])
                elif motion=="walk": Models.play_preferred(anim,["walk","run"])
                elif motion=="warning": Models.play_preferred(anim,["roar","look","idle"])
                else: Models.play_preferred(anim,["attack_melee","bite","attack","roar"])
                if not anim.is_playing() and anim.current_animation!="": anim.play()
                e.motion=motion

func _damage_player(n: int) -> void:
    AudioDirector.effect(player,"hit")
    player_hp=maxi(0,player_hp-n)
    _say("Impact ! Éloigne-toi pour éviter la prochaine attaque.",1.5)
    if player_hp<=0: _respawn()

func _respawn() -> void:
    if player.is_driving():
        var mount:=player.driving_vehicle as CharacterBody3D
        player.leave_vehicle(spawn_position)
        mount.position=mount.home if mount==player_horse else Vector3(5.5,.10,226)
        mount.rotation.y=0.0
    player.position=spawn_position
    player.velocity=Vector3.ZERO
    player_hp=max_health()
    boss_awake=false
    boss_windup=false
    if is_instance_valid(brake_zone): brake_zone.hide()
    wolf_cooldown=1.4
    if is_instance_valid(wolf):
        wolf.position=boss_origin
        boss_hp=boss_max
    for e in enemies:
        if not e.defeated and is_instance_valid(e.node):
            e.node.position=e.origin
            e.aggro=false
            e.windup=false
            e.cooldown=1.5
    portal_armed=false
    return_portal_armed=false
    prev_z=player.position.z
    _say("Tu reprends ton souffle. Les créatures libérées et ton niveau sont conservés.",3.5)
    _save_progress()

func _say(value: String,seconds: float=4.0) -> void:
    message=value
    message_time=seconds

func _find_target() -> void:
    interact_target=null
    if player.is_driving():
        interact_target=player.driving_vehicle
        return
    var best:=3.6
    for n in get_tree().get_nodes_in_group("interactables"):
        if not is_instance_valid(n) or not n.is_visible_in_tree() or n.is_queued_for_deletion(): continue
        var d:=player.position.distance_to(n.position)
        if d<best:
            best=d
            interact_target=n

func _side_objective() -> Node3D:
    if chapter==5 and not is_instance_valid(npc): return null
    if side_done: return null
    if not quest_started: return npc
    var best_pick: Node3D
    var best_dist:=INF
    for pickup in mushrooms:
        if not pickup.visible or pickup.get_meta("pickup_id") in collected: continue
        var dd:=player.position.distance_to(pickup.position)
        if dd<best_dist:
            best_pick=pickup
            best_dist=dd
    if best_pick!=null: return best_pick
    if chapter==2 and is_instance_valid(crab): return crab
    return npc

func _objective() -> Node3D:
    if _chapter8_unlocked():return portal
    var nearest: Node3D
    var distance:=INF
    for n in creatures:
        if n.get_meta("id") in rescued: continue
        var d:=player.position.distance_to(n.position)
        if d<distance:
            nearest=n
            distance=d
    if nearest!=null:
        var id:=String(nearest.get_meta("id"))
        if _guard_alive(id): return rescue_guards[id]
        return nearest
    if not boss_defeated and is_instance_valid(wolf): return wolf
    if chapter_complete and chapter>=PLAYABLE_CHAPTERS: return return_portal
    return portal

func _guard_alive(id: String) -> bool:
    return id not in defeated_guards and is_instance_valid(rescue_guards.get(id)) and not rescue_guards[id].is_queued_for_deletion()

func _side_goal() -> String:
    if chapter==5 and not is_instance_valid(npc): return ""
    if side_done: return "✓ Mission secondaire accomplie"
    if not quest_started: return "Secondaire : parler à "+npc.name
    if chapter==7: return "Rapporter le levier au conducteur" if 1 in collected else "Le levier perdu • Atelier ouest"
    var needed:=4 if chapter==6 else (1 if chapter==5 else (2 if chapter==1 else 3))
    if collected.size()<needed: return ["Champignons","Orbes bleues","Les âmes perdues","Les plans disparus","Clé magique","Reliques mythiques"][chapter-1]+" : %d / %d"%[collected.size(),needed]
    return ["Retourner voir Eldrin","Libérer le crabe","Retourner voir le fantôme","Retourner voir l’architecte","Rapporter la clé au guide","Rapporter les quatre reliques à Théon"][chapter-1]

func _interaction_caption() -> String:
    if player.is_driving(): return "DESCENDRE" if player.is_riding() else "SORTIR"
    if not is_instance_valid(interact_target): return "ATTRAPER"
    match str(interact_target.get_meta("kind","")):
        "npc": return "PARLER"
        "pickup": return "RAMASSER"
        "rescue","crab": return "LIBÉRER"
        "portal": return "CHAPITRE 8" if _chapter8_unlocked() else ("REVOIR" if chapter_complete and film.enabled else "PORTAIL")
        "return_portal": return "PORTAIL"
        "city_object": return "EXAMINER"
        "player_car": return "CONDUIRE"
        "player_horse": return "MONTER"
    return "ATTRAPER"

func _update_ui() -> void:
    if status_label==null: return
    status_label.text=L10n.display("CHAPITRE %d • %s"%[chapter,String(NAMES[chapter-1]).to_upper()])
    var target_name: String=""
    var tint:=Color("#68f0bd")
    var objective:=_objective()
    if _chapter8_unlocked():
        quest_label.text=L10n.display("Chapitre 8 ouvert • Royaume des Bonbons")
        target_name="Chapitre 8"
        tint=Color("#ffd99f")
    elif rescue_count()<5:
        quest_label.text=L10n.display("Créatures libérées : %d / 5"%rescue_count())
        if is_instance_valid(objective):
            target_name=String(objective.name)
            if objective.has_meta("guard_id"): tint=Color("#ffb069")
    elif not boss_defeated:
        quest_label.text=L10n.display("Boss : %d / %d PV • niv. %d"%[boss_hp,boss_max,enemy_level()])
        target_name="Scarabée" if chapter==5 else "Gardien"
        tint=Color("#ff8891")
    else:
        quest_label.text=L10n.display("Monde libéré • explore ou retourne en arrière" if chapter_complete else "Traverse la porte lumineuse")
        target_name="Retour" if chapter_complete and chapter>=PLAYABLE_CHAPTERS else "Portail"
        tint=Color("#78dcff")
    progress_label.text=L10n.display("JOHN  •  NIV. %d   •   XP %d / %d   •   Libérées : %d"%[hero_level(),xp%XP_PER_LEVEL,XP_PER_LEVEL,rescued.size()])
    side_label.text=L10n.display(_side_goal())
    side_label.visible=not side_label.text.is_empty()
    health_label.text=L10n.display("VIE %d / %d"%[player_hp,max_health()])
    health_bar.max_value=max_health()
    health_bar.value=player_hp
    if is_instance_valid(objective):
        var diff:=objective.position-player.position
        waypoint.update_target(player.camera_basis().inverse()*diff,diff.length(),target_name,tint)
    else: waypoint.hide()
    var secondary:=_side_objective()
    if is_instance_valid(secondary):
        var secondary_diff:=secondary.position-player.position
        var secondary_title:=String(secondary.name)
        if secondary==npc: secondary_title=("Parler à " if not quest_started else "Retour : ")+String(npc.name)
        side_waypoint.update_target(player.camera_basis().inverse()*secondary_diff,secondary_diff.length(),secondary_title,Color("#dba5ff"))
        quest_marker.position=secondary.position+Vector3(0,3.3 if secondary==npc else 2.5,0)
        quest_marker.show()
    else:
        side_waypoint.hide()
        quest_marker.hide()
    var caption:=_interaction_caption()
    if is_instance_valid(mobile_controls):
        mobile_controls.set_driving(player.is_driving(),player.is_riding())
        mobile_controls.set_interaction(caption,is_instance_valid(interact_target))
        mobile_controls.set_attack_ready(is_instance_valid(_combat_target()) and attack_cooldown<=0)
    var attack_target:=_combat_target()
    interaction_panel.visible=message_time>0 or is_instance_valid(interact_target) or is_instance_valid(attack_target)
    if player.is_driving():
        interact_label.text=L10n.display("%d km/h • "%roundi(absf(player.driving_vehicle.speed)*3.6)+(message if message_time>0 else ("Arrête le cheval puis DESCENDRE • Portails à pied." if player.is_riding() else "Freine puis SORTIR • Les portails se traversent à pied.")))
    elif message_time>0: interact_label.text=L10n.display(message)
    elif is_instance_valid(interact_target):
        interact_label.text=L10n.display((("E • " if not is_instance_valid(mobile_controls) else "")+caption+" — "+str(interact_target.get_meta("hint","Interagir"))))
    elif is_instance_valid(attack_target): interact_label.text=L10n.display(("F • " if not is_instance_valid(mobile_controls) else "")+"ATTAQUE — "+String(attack_target.name))

func _gain_xp(amount: int) -> void:
    var old_level:=hero_level()
    xp+=amount
    if hero_level()>old_level:
        player_hp=max_health()
        _say("NIVEAU %d ! Vie maximale et compétences améliorées."%hero_level(),3.0)

func _award_side_reward(amount: int) -> String:
    # Schema 2 discarded previous side quests. Do not grant a possible second reward.
    if legacy_side_reward_unknown: return " (ancienne sauvegarde : récompense non répétée)"
    _gain_xp(amount)
    return " +%d XP"%amount

func _update_gate() -> void:
    portal_open=(rescue_count()>=5 and boss_defeated) or _chapter8_unlocked()
    if is_instance_valid(portal): portal.set_open(portal_open)
    if is_instance_valid(wolf) and not boss_awake and rescue_count()>=5 and not boss_defeated:
        var new_hp:=enemy_max_hp(true)
        if boss_max!=new_hp:
            boss_max=new_hp
            boss_hp=boss_max

func interact() -> void:
    if transitioning or film.active or not replay.is_empty(): return
    if player.dismount_remaining>0.0:return
    if player.is_driving():
        if player.is_riding() and player.mount_remaining>0.0:return
        var mount:=player.driving_vehicle as CharacterBody3D
        var horse: bool=player.is_riding()
        if absf(mount.speed)>1.0 or (horse and not mount.is_on_floor()):
            _say("Arrête le cheval avant de descendre." if horse else "Arrête la voiture avant de descendre.",2.0)
            return
        var ground: Vector3=mount.safe_exit_position(player)
        if not ground.is_finite():
            _say("Pas de sortie sûre ici. Déplace ta monture." if horse else "Pas de sortie sûre ici. Déplace la voiture.",2.5)
            return
        player.leave_vehicle(ground)
        _say("Tu es descendu du cheval." if horse else "Voiture garée. Tu peux reprendre ton exploration à pied.",2.5)
        _find_target()
        _save_progress()
        _update_ui()
        return
    _find_target()
    if interact_target==null:
        _say("Approche-toi de ton objectif.",1.6)
        return
    var n:=interact_target
    match str(n.get_meta("kind","")):
        "player_horse":
            player.enter_vehicle(player_horse)
            _say("Joystick pour diriger • GALOP • SAUTER • FREIN pour arrêter.",4.0)
        "player_car":
            player.enter_vehicle(player_car)
            _say("Joystick : avancer, reculer, tourner • FREIN • BOOST",4.0)
        "rescue":
            var id:=str(n.get_meta("id"))
            if id in rescued: return
            if _guard_alive(id):
                _say("Vaincs d’abord le gardien pour briser le sceau de "+String(n.name)+".",3.0)
                return
            rescued.append(id)
            n.remove_from_group("interactables")
            n.get_node("Sceau").hide()
            var label: Label3D=n.get_meta("label")
            label.text=L10n.display(n.name+" • LIBÉRÉ")
            label.modulate=Color("#79ffb5")
            if n==golden_cat: cat_captured=true
            if film.enabled: film.play("rescue",n)
            else: _start_wildlife(n)
            if chapter in [6,7] and not film.enabled:
                var ap:=Models.animation_player(n)
                Models.play_preferred(ap,["rescue_joy"],false)
            _say(n.name+" libéré ! +100 XP",2.4)
            _gain_xp(XP_PER_RESCUE)
            _update_gate()
            if rescue_count()==5 and not boss_defeated:
                _say("Les cinq créatures sont libres ! Le gardien est accessible.",4.0)
        "npc":
            player.play_interaction("talk",n.global_position)
            if chapter==3:
                var ghost_ap:=Models.animation_player(npc)
                if ghost_ap!=null:
                    Models.play_preferred(ghost_ap,["remerciement"] if collected.size()==3 else ["dialogue"])
                    var ghost_ref: WeakRef=weakref(ghost_ap)
                    get_tree().create_timer(3.0).timeout.connect(func():
                        var ap: AnimationPlayer=ghost_ref.get_ref() as AnimationPlayer
                        if is_instance_valid(ap): Models.play_preferred(ap,["idle"]))
            quest_started=true
            if chapter==7:
                if side_done:
                    _say("Conducteur — Les deux trains roulent de nouveau. Merci !")
                elif 1 in collected:
                    side_done=true
                    _mount_station_lever(true)
                    _say("Conducteur — L’Express et le train rouge reprennent du service !"+_award_side_reward(140),4.6)
                else:
                    var conductor:=Models.animation_player(npc)
                    if conductor: conductor.play("quest_explain",.15)
                    _say("Conducteur — L’Express et le train rouge sont bloqués. Retrouve le levier dans l’atelier ouest et rapporte-le-moi.",6.2)
            elif chapter==6:
                if side_done:
                    _say("Théon : l’Olympe te remercie, héros.")
                elif collected.size()==4 and 1 in collected and 2 in collected and 3 in collected and 4 in collected:
                    side_done=true
                    _say("Théon : les quatre reliques sont réunies !"+_award_side_reward(160),5.0)
                else:
                    _say("Théon : retrouve les reliques de la guerre, de la création, de l’invisibilité et de la prospérité. Rapporte-les-moi.",7.0)
                var ap:=Models.animation_player(npc)
                Models.play_preferred(ap,["quest_reward"] if side_done else ["quest_explain"],false)
                if ap!=null:
                    var ref:WeakRef=weakref(ap)
                    get_tree().create_timer(4.0).timeout.connect(func():
                        var a:=ref.get_ref() as AnimationPlayer
                        if is_instance_valid(a): Models.play_preferred(a,["quest_wait"]))
            elif chapter==5:
                if side_done: _say("Guide : merci, la clé magique est à l’abri.")
                elif 1 in collected:
                    side_done=true
                    _say("Guide : tu as retrouvé la clé magique ! Mission accomplie."+_award_side_reward(100))
                else: _say("Guide du désert : retrouve la clé magique perdue dans les dunes et rapporte-la-moi. C’est facultatif.",6.0)
                var guide_ap:=Models.animation_player(npc)
                if guide_ap!=null:
                    Models.play_preferred(guide_ap,["remerciement","thank","bow","wave"] if side_done else ["talk","dialogue","speak","point","wave"],false)
                    var guide_ref: WeakRef=weakref(guide_ap)
                    get_tree().create_timer(4.0).timeout.connect(func():
                        var ap:=guide_ref.get_ref() as AnimationPlayer
                        if is_instance_valid(ap): Models.play_preferred(ap,["idle","repos"]))
            elif side_done: _say("Merci, les plans de la ville sont réunis." if chapter==4 else ("Merci, aventurier. Les trois âmes sont réunies." if chapter==3 else "Merci, aventurier. La rivière et la forêt se souviennent de toi."))
            elif chapter==1 and collected.size()==2:
                side_done=true
                _say("Eldrin : les deux champignons sont réunis. Mission accomplie !"+_award_side_reward(40))
            elif chapter==1: _say("Eldrin : retrouve mes deux champignons dans les bois. C'est facultatif.")
            elif chapter==3 and collected.size()==3:
                side_done=true
                _say("Les âmes perdues : les trois âmes sont réunies ! Mission accomplie."+_award_side_reward(100))
            elif chapter==3: _say("Fantôme mystérieux : retrouve les trois âmes perdues. C'est facultatif.")
            elif chapter==4 and collected.size()==3:
                side_done=true
                _say("Les plans disparus : les trois plans sont réunis ! Mission accomplie."+_award_side_reward(100))
            elif chapter==4: _say("Architecte : retrouve exactement trois plans perdus dans les quartiers, puis rapporte-les-moi.")
            else: _say("Fée : retrouve les trois orbes bleues puis libère le crabe. C'est facultatif.")
            if film.enabled and not film.active:
                film.play("quest",npc)
        "pickup":
            if not quest_started:
                _say("Parle d'abord au donneur de mission.")
                return
            var id:=int(n.get_meta("pickup_id"))
            if id in collected: return
            player.play_interaction("pickup" if chapter in [1,5,7] else "reach",n.global_position)
            collected.append(id)
            AudioDirector.effect(n,"pickup")
            mushrooms_found=collected.size()
            if chapter==7:
                var pickup_ap:=Models.animation_player(n)
                if pickup_ap: pickup_ap.play("lever_collect")
                get_tree().create_timer(.72).timeout.connect(func():
                    if is_instance_valid(n) and not side_done: n.hide())
            else: n.hide()
            n.remove_from_group("interactables")
            _say(n.name+" récupéré !",2.5)
        "crab":
            if side_done: return
            if not quest_started or collected.size()<3:
                _say("Les trois orbes bleues dissipent le sceau du crabe.")
                return
            side_done=true
            if film.enabled:
                crab.get_node("Sceau").hide()
                film.play("bonus_rescue",crab)
            else:_release_crab()
            _say("Crabe libéré ! Mission secondaire accomplie."+_award_side_reward(100))
        "city_object":
            player.play_interaction("use" if n.has_meta("magic_light") else "inspect",n.global_position)
            if n.has_meta("magic_light"):
                var magic: OmniLight3D=n.get_meta("magic_light")
                magic.visible=not magic.visible
                _say("Lumière de la fontaine "+("activée." if magic.visible else "désactivée."),3.0)
            else:
                _say(str(n.get_meta("description","Objet de la cité.")),4.0)
        "return_portal":
            _say("Traverse la lumière vers le monde précédent, déjà libéré.")
        "portal":
            if _chapter8_unlocked():
                _say("Traverse la lumière pour entrer dans le Royaume des Bonbons.")
            elif chapter_complete and film.enabled: film.play("outro")
            elif chapter_complete and chapter>=PLAYABLE_CHAPTERS: _say("Le monde suivant reste à découvrir. Tu peux explorer ou reprendre le portail de retour.")
            elif portal_open: _say("Avance à travers la lumière pour rejoindre le chapitre suivant.")
            else: _say("La porte attend les cinq créatures et la victoire sur le gardien.")
    _save_progress()
    _update_ui()

func _combat_target() -> Node3D:
    if not is_instance_valid(player) or player.is_driving(): return null
    var best:=INF
    var target: Node3D
    for n in get_tree().get_nodes_in_group("combat_targets"):
        if not is_instance_valid(n) or not n.is_visible_in_tree() or n.is_queued_for_deletion(): continue
        var distance:=player.position.distance_to(n.position)
        var reach:=5.0 if chapter>=5 and n==wolf else 3.65
        if distance<best and distance<reach:
            target=n
            best=distance
    return target

func attack() -> void:
    if not replay.is_empty():return
    if film.active: return
    if transitioning or attack_cooldown>0 or player.is_driving(): return
    var n:=_combat_target()
    if not is_instance_valid(n):
        player.play_attack(player.position+player.camera_basis()*Vector3(0,0,-1))
        attack_cooldown=.55
        return
    player.play_attack(n.position)
    attack_cooldown=.55
    match str(n.get_meta("kind","")):
        "boss":
            if rescue_count()<5:
                _say("Libère d'abord les cinq créatures. Le gardien est encore scellé.")
                return
            AudioDirector.effect(n,"hit")
            boss_awake=true
            boss_hp=maxi(0,boss_hp-hero_damage())
            if boss_hp==0:
                boss_defeated=true
                n.remove_from_group("combat_targets")
                if chapter in [6,7]:
                    if is_instance_valid(brake_zone): brake_zone.hide()
                    var ap:=Models.animation_player(n)
                    Models.play_preferred(ap,["boss_defeat"],false)
                    var ref:WeakRef=weakref(n)
                    get_tree().create_timer(2.2).timeout.connect(func():
                        var defeated:=ref.get_ref() as Node3D
                        if is_instance_valid(defeated): defeated.queue_free())
                else: n.queue_free()
                _update_gate()
                _say(("Scarabée vaincu !" if chapter==5 else "Gardien vaincu !")+" La porte des mondes s'illumine. Traverse-la à pied.",4.0)
            else:
                _say("Coup réussi • "+str(boss_hp)+" PV restants",1.1)
        "enemy":
            for e in enemies:
                if e.node==n and not e.defeated:
                    AudioDirector.effect(n,"hit")
                    e.hp-=hero_damage()
                    e.aggro=true
                    if e.hp<=0:
                        e.defeated=true
                        n.remove_from_group("combat_targets")
                        n.queue_free()
                        if String(e.guard_id)!="":
                            if String(e.guard_id) not in defeated_guards: defeated_guards.append(String(e.guard_id))
                            _say("Gardien vaincu ! Tu peux maintenant libérer la créature.",3.0)
                        else:
                            _say("Sentinelle apaisée. Reprends tes recherches.")
                    break
    _save_progress()
    _update_ui()

func _check_portal() -> void:
    if film.active or not replay.is_empty(): return
    if player.is_driving():
        portal_armed=false
        return_portal_armed=false
        prev_z=player.position.z
        return
    if transitioning:
        prev_z=player.position.z
        return
    if is_instance_valid(return_portal):
        var back_diff:=player.position-return_portal.position
        if absf(back_diff.x)<2.8 and back_diff.y>-.6 and back_diff.y<4.6 and back_diff.z<-.22 and back_diff.z>-3.6:
            return_portal_armed=true
        if absf(back_diff.x)>3.4 or absf(back_diff.z)>5.0: return_portal_armed=false
        if return_portal_armed and prev_z<return_portal.position.z+.08 and player.position.z>=return_portal.position.z+.08 and absf(back_diff.x)<2.65 and back_diff.y>-.6 and back_diff.y<4.6:
            _travel_to(chapter-1)
            return
    if portal_open and (_chapter8_unlocked() or not (chapter_complete and chapter>=PLAYABLE_CHAPTERS)):
        var diff:=player.position-portal.position
        if absf(diff.x)<2.8 and diff.y>-.6 and diff.y<4.6 and diff.z>0.22 and diff.z<3.6: portal_armed=true
        if absf(diff.x)>3.4 or absf(diff.z)>5.0: portal_armed=false
        if portal_armed and prev_z>portal.position.z-.08 and player.position.z<=portal.position.z-.08 and absf(diff.x)<2.65 and diff.y>-.6 and diff.y<4.6:
            if _chapter8_unlocked():_enter_chapter8()
            else:_finish_chapter()
            return
    prev_z=player.position.z

func _entry_z(index: int) -> float:
    return [230.0,300.0,274.0,230.0,140.0,140.0,140.0][index-1]

func _arrival(index: int, from_later: bool) -> Vector3:
    var z: float=[-230.0,-300.0,-286.0,-244.0,-155.0,-155.0,-155.0][index-1]+6.0 if from_later else _entry_z(index)
    return Vector3(0,5.25 if index==2 else .25,z)

func _remember_chapter() -> void:
    if chapter==4 and is_instance_valid(player_car):
        saved_car_position=player_car.position
        saved_car_yaw=player_car.rotation.y
    if chapter==3 and is_instance_valid(player_horse):
        saved_horse_position=player_horse.position
        saved_horse_yaw=player_horse.rotation.y
    chapter_states[str(chapter)]={"intro_seen":intro_seen,"quest":quest_started,"collected":collected.duplicate(),"side_done":side_done,"defeated":boss_defeated,"boss_hp":boss_hp,"finished":chapter_complete,"legacy_reward_unknown":legacy_side_reward_unknown}

func _restore_chapter(index: int) -> void:
    var data: Dictionary=chapter_states.get(str(index),{})
    intro_seen=bool(data.get("intro_seen",data.get("finished",false)))
    quest_started=bool(data.get("quest",false))
    collected.assign(data.get("collected",[]))
    mushrooms_found=collected.size()
    side_done=bool(data.get("side_done",false))
    boss_defeated=bool(data.get("defeated",false))
    boss_hp=int(data.get("boss_hp",0))
    chapter_complete=bool(data.get("finished",false))
    legacy_side_reward_unknown=bool(data.get("legacy_reward_unknown",false))

func _travel_to(destination: int) -> void:
    if not PlayAccess.can_access_chapter(destination):
        PlayAccess.show_unlock(self)
        return
    if transitioning or destination<1 or destination>min(PLAYABLE_CHAPTERS,highest_chapter) or abs(destination-chapter)!=1: return
    transitioning=true
    player.set_physics_process(false)
    if is_instance_valid(mobile_controls): mobile_controls.clear_all()
    _remember_chapter()
    var from_later:=destination<chapter
    chapter=destination
    _restore_chapter(chapter)
    var arrival:=_arrival(chapter,from_later)
    _save_state(arrival)
    Updater.resume_game=true
    get_tree().call_deferred("reload_current_scene")

func _film_finished(event:String,subject:Node3D) -> void:
    if not replay.is_empty():
        Archive.finish(self)
        return
    if event=="intro":
        intro_seen=true
        _save_progress()
    elif event=="rescue" and is_instance_valid(subject):
        _start_wildlife(subject)
        _save_progress()
    elif event=="bonus_rescue":
        _release_crab()
        _save_progress()
    elif event=="departure":
        if departure_wait>0: _station_departure_tick(departure_wait+.01)
        _save_progress()
    elif event=="outro" and not chapter_complete:
        _commit_completion()

func _finish_chapter() -> void:
    if transitioning or not portal_open or film.active or not replay.is_empty(): return
    if film.enabled and not chapter_complete:
        portal_armed=false
        _save_progress()
        film.play("outro")
        return
    _commit_completion()

func _commit_completion() -> void:
    chapter_complete=true
    if chapter == 1 and not PlayAccess.can_access_chapter(2):
        portal_armed=false
        player.position=portal.position+Vector3(0,.25,6.0)
        player.velocity=Vector3.ZERO
        prev_z=player.position.z
        _save_progress()
        PlayAccess.show_unlock(self)
        return
    if chapter<PLAYABLE_CHAPTERS:
        highest_chapter=maxi(highest_chapter,chapter+1)
        _travel_to(chapter+1)
    elif chapter==7:
        # The chapter 7 gateway naturally leads into chapter 8 after the exit film.
        _enter_chapter8()
    else:
        transitioning=true
        if is_instance_valid(mobile_controls): mobile_controls.clear_all()
        _save_progress()
        _show_completion()

func _show_completion() -> void:
    player.set_physics_process(false)
    player.set_process_unhandled_input(false)
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    if is_instance_valid(touch_layer): touch_layer.visible=false
    var layer:=CanvasLayer.new()
    layer.layer=10
    add_child(layer)
    var center:=CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(center)
    completion_panel=PanelContainer.new()
    completion_panel.add_theme_stylebox_override("panel",_hud_style(Color("#75deff")))
    center.add_child(completion_panel)
    var v:=VBoxContainer.new()
    v.add_theme_constant_override("separation",18)
    completion_panel.add_child(v)
    var title:=_hud_label(NAMES[chapter-1].to_upper()+" — CHAPITRE TERMINÉ",Color("#8dffce"),30)
    v.add_child(title)
    var detail:=_hud_label("Chapitre %d terminé • Niveau %d • %d créatures libérées"%[chapter,hero_level(),rescued.size()],Color.WHITE,23)
    v.add_child(detail)
    v.add_child(_hud_label("Tu as atteint la porte du chapitre %d."%(chapter+1),Color("#d0e7f2"),19))
    var explore:=Button.new()
    explore.text=L10n.display("Continuer à explorer")
    explore.custom_minimum_size.y=54
    v.add_child(explore)
    explore.pressed.connect(func():
        layer.queue_free()
        transitioning=false
        player.set_physics_process(true)
        player.set_process_unhandled_input(true)
        if is_instance_valid(touch_layer): touch_layer.visible=true
        else: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
        player.position=portal.position+Vector3(0,.25,6.0)
        player.velocity=Vector3.ZERO
        prev_z=player.position.z
        _save_progress())
    var back:=Button.new()
    back.text=L10n.display("Retour à l'accueil")
    back.custom_minimum_size.y=54
    v.add_child(back)
    back.pressed.connect(func():get_tree().change_scene_to_file("res://scenes/menu.tscn"))

func _save_state(position: Vector3,exact:bool=false) -> Error:
    if not replay.is_empty():return ERR_UNAVAILABLE
    var cfg:=ConfigFile.new()
    _remember_chapter()
    cfg.set_value("chapter","schema",3)
    cfg.set_value("chapter","highest",highest_chapter)
    cfg.set_value("chapter","world_states",chapter_states)
    cfg.set_value("chapter","index",chapter)
    cfg.set_value("chapter","xp",xp)
    cfg.set_value("chapter","rescued",rescued)
    cfg.set_value("chapter","defeated_guards",defeated_guards)
    cfg.set_value("chapter","quest",quest_started)
    cfg.set_value("chapter","collected",collected)
    cfg.set_value("chapter","side_done",side_done)
    cfg.set_value("chapter","defeated",boss_defeated)
    cfg.set_value("chapter","boss_hp",boss_hp)
    cfg.set_value("chapter","hp",player_hp)
    cfg.set_value("chapter","position",position)
    cfg.set_value("chapter","finished",chapter_complete)
    cfg.set_value("chapter","city_car_position",saved_car_position)
    cfg.set_value("chapter","city_car_yaw",saved_car_yaw)
    cfg.set_value("chapter","horse_position",saved_horse_position)
    cfg.set_value("chapter","horse_yaw",saved_horse_yaw)
    cfg.set_value("chapter","cat_captured","1:chat" in rescued)
    if exact:
        Checkpoint.capture(cfg,player,chapter)
        return Checkpoint.atomic_save(cfg,SAVE_PATH)
    return cfg.save(SAVE_PATH)

func can_save_and_quit()->bool:
    return replay.is_empty() and not transitioning and not film.active and is_instance_valid(player)

func save_and_quit()->bool:
    if not can_save_and_quit():return false
    return _save_state(player.position,true)==OK

func _save_progress() -> void:
    if not replay.is_empty() or not is_instance_valid(player): return
    var p:=player.position
    if player.is_driving():
        var safe: Vector3=player.driving_vehicle.safe_exit_position(player)
        p=safe if safe.is_finite() else spawn_position
    _save_state(p)

func _load_state() -> void:
    var cfg:=ConfigFile.new()
    if cfg.load(SAVE_PATH)!=OK: return
    var car_position=cfg.get_value("chapter","city_car_position",Vector3.INF)
    var car_yaw=float(cfg.get_value("chapter","city_car_yaw",0.0))
    if car_position is Vector3 and car_position.is_finite() and absf(car_position.x)<140 and absf(car_position.z)<254 and car_position.y>=-.2 and car_position.y<4 and is_finite(car_yaw):
        saved_car_position=car_position
        saved_car_yaw=car_yaw
    var horse_position=cfg.get_value("chapter","horse_position",Vector3.INF)
    var horse_yaw=float(cfg.get_value("chapter","horse_yaw",0.0))
    if horse_position is Vector3 and horse_position.is_finite() and absf(horse_position.x)<140 and absf(horse_position.z)<290 and horse_position.y>=-.2 and horse_position.y<30 and is_finite(horse_yaw):
        saved_horse_position=horse_position
        saved_horse_yaw=horse_yaw
    var schema:=int(cfg.get_value("chapter","schema",1))
    var old:=schema<2
    chapter=clampi(int(cfg.get_value("chapter","index",1)),1,PLAYABLE_CHAPTERS)
    highest_chapter=clampi(int(cfg.get_value("chapter","highest",chapter)),chapter,PLAYABLE_CHAPTERS)
    rescued.assign(cfg.get_value("chapter","rescued",[]))
    defeated_guards.assign(cfg.get_value("chapter","defeated_guards",[]))
    xp=maxi(0,int(cfg.get_value("chapter","xp",0)))
    if old and bool(cfg.get_value("chapter","cat_captured",false)) and "1:chat" not in rescued:
        rescued.append("1:chat")
        xp+=100
    collected.assign(cfg.get_value("chapter","collected",[]))
    quest_started=bool(cfg.get_value("chapter","quest",false))
    side_done=bool(cfg.get_value("chapter","side_done",false))
    boss_defeated=bool(cfg.get_value("chapter","defeated",false))
    chapter_complete=not old and bool(cfg.get_value("chapter","finished",false))
    boss_hp=int(cfg.get_value("chapter","boss_hp",0))
    mushrooms_found=collected.size()
    player_hp=clampi(int(cfg.get_value("chapter","hp",max_health())),1,max_health())
    if not old:
        var p=cfg.get_value("chapter","position",Vector3.INF)
        if p is Vector3 and p.is_finite() and absf(p.x)<144 and absf(p.z)<320 and p.y>=-5:
            saved_position=p

    if schema>=3:
        chapter_states=cfg.get_value("chapter","world_states",{})
        if chapter_states.has(str(chapter)): _restore_chapter(chapter)
        if chapter==7 and Chapter8Access.completed_chapter7(cfg):
            chapter_complete=true
            boss_defeated=true
        var olympus: Dictionary=chapter_states.get("6",{})
        if olympus.get("finished",false) and olympus.get("defeated",false):
            highest_chapter=maxi(highest_chapter,7)
        if chapter<PLAYABLE_CHAPTERS and chapter_complete and boss_defeated:
            highest_chapter=maxi(highest_chapter,chapter+1)
    else:
        # Earlier saves kept rescued IDs globally but discarded prior quest fields.
        for index in range(1,chapter):
            chapter_states[str(index)]={"defeated":true,"finished":true,"legacy_reward_unknown":true}
        _remember_chapter()
        if chapter<PLAYABLE_CHAPTERS and chapter_complete and boss_defeated:
            chapter+=1
            highest_chapter=maxi(highest_chapter,chapter)
            _restore_chapter(chapter)
            saved_position=_arrival(chapter,false)





func _chapter8_unlocked()->bool:
    return chapter==7 and chapter_complete and boss_defeated

func _enter_chapter8():
    if not PlayAccess.can_access_chapter(8):
        PlayAccess.show_unlock(self)
        return
    if chapter8_loading or not _chapter8_unlocked():return
    if Chapter8Access.mark_campaign()!=OK:
        _say("Impossible d’enregistrer la progression. Réessaie.",4.0)
        return
    _save_state(portal.position+Vector3(0,.25,6.0))
    get_tree().root.set_meta("arrival_from",7)
    chapter8_loading=true
    transitioning=true
    if is_instance_valid(mobile_controls):mobile_controls.clear_all()
    get_tree().call_deferred("change_scene_to_file",Chapter8Access.CH8_SCENE)


