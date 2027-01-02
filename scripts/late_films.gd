extends "res://scripts/films.gd"
## Chapters 8–10. All cuts use the live actors. Completion and skip have a
## single exit path, so a portal transition cannot fire twice.
const WORLDS=["Royaume des Bonbons","L’usine du Père Noël","Le Sanctuaire de cristal"]
const PEOPLE=["Pâtissier magique","Père Noël","Maître Sélian"]
const BEGIN=[
    ["Le parfum du caramel se mêle à une odeur de brûlé. Quelque chose cloche au château.",
     "Le dragon fraise et ses quatre amis sont prisonniers des gardiens.",
     "John ! Si tu passes par là, j’ai perdu trois bonbons magiques."],
    ["Derrière les portes de l’usine, les jouets s’empilent. Le traîneau n’est toujours pas parti.",
     "L’ours en peluche garde les machines. Pour l’atteindre, libère les cinq créatures.",
     "J’ai égaré trois cadeaux. Pas question de laisser trois enfants sans rien !"],
    ["Voici le dixième monde. Sous le cristal, cinq cœurs battent encore.",
     "Le dragon veille sur le passage qui mène au Tisseur.",
     "John, les trois éclats d’aurore peuvent encore éclairer le chemin du retour."]]
const END=[
    ["Le château est libre ! Je sens à nouveau le parfum des bonbons.",
     "Étoile, Rubis et Saphir sont réunis. Tu as sauvé ma recette !",
     "Je reste ici, John. Reviens me voir si tu trouves les trois bonbons.",
     "Une clochette tinte de l’autre côté du portail. Et des flocons traversent la cour…"],
    ["L’ours est vaincu. Les cinq créatures ont repris leur place dans l’atelier.",
     "Les trois cadeaux sont à bord. Merci, John !",
     "Je vais continuer à chercher les cadeaux. Tu pourras revenir m’aider.",
     "Le dernier portail s’ouvre. Derrière la glace, une lumière répond à John."],
    ["Je voulais qu’ils restent avec moi. À force de tisser leurs liens, je me suis enfermé aussi.",
     "Les trois éclats brillent de nouveau. Même dans la nuit, chacun retrouvera sa maison.",
     "Le soleil se lève, John. Je veillerai sur le sanctuaire et sur les éclats d’aurore.",
     "Tu peux venir avec nous. Cette fois, la porte restera ouverte."]]
const RETURN_HOME=[
    ["Narratrice","Dix mondes plus tard, John reconnut le sentier de la clairière."],
    ["John","Tu te souviens ? C’est ici que tu m’as appelé, le premier soir."],
    ["Narratrice","Une petite lumière se posa sur le chemin. Puis une autre. Puis cinquante."],
    ["John","Quand vous voudrez revenir, vous saurez où me trouver."],
    ["Narratrice","Cette fois, chacun choisit son chemin. Et aucun ne le fit seul."]]
const RESCUED=[
    ["Merci ! Le château est juste derrière la forêt de sucettes.","Merci ! Je peux enfin dérouler ma queue.","Merci ! J’ai retrouvé le chemin de mon terrier.","Merci ! Mes ailes ne collent plus.","Merci ! La rivière de chocolat m’attend."],
    ["Merci ! J’entends les rouages tourner.","Merci ! Mes rubans sont dénoués.","Merci ! Je retrouve mes amis de l’atelier.","Merci, John ! Je vais prévenir les lutins.","Merci ! D’ici, je vois le traîneau."],
    ["Merci ! Je sens la glace céder.","Merci ! Mes mains sont libres.","Merci ! Je peux bondir à nouveau.","Merci ! Je retrouve enfin les miens.","Merci ! L’eau circule entre mes tentacules."]]
var on_end:Callable
var paused_nodes:Array=[]
var old_pose:Transform3D
var npc_pose:Transform3D
var npc:Node3D
var lead:Node3D
var glen:Node3D
var dust:Node3D
var framing:=""
var before_clip:=""
var portal_start:=Vector3.ZERO
var hide_hero:=false

func setup(game,number:int=8) -> void:
    super.setup(game,number)
    set_process(false)

func play(event:String,subject:Node3D=null,done:Callable=Callable(),words:String="") -> void:
    if active:return
    if not enabled:
        if done.is_valid():done.call()
        return
    active=true
    AudioDirector.begin_cinema(self,audio_player)
    kind=event
    actor=subject
    on_end=done
    total=0.0
    idx=-1
    var c:=chapter_no-8
    var label:String=PEOPLE[c]
    npc=g.actors.back()
    lead=g.player.visual
    old_pose=lead.global_transform
    npc_pose=npc.global_transform
    hide_hero=not lead.visible
    before_clip=g.player.anim.current_animation if is_instance_valid(g.player.anim) else ""
    rows.clear()
    title.text=L10n.display("CHAPITRE %d    /    %s"%[chapter_no,WORLDS[c].to_upper()])
    match event:
        "intro":
            for k in range(3):rows.append(["i%d_%d"%[chapter_no,k],label if k==2 else "Narratrice",BEGIN[c][k]])
        "outro":
            title.text=L10n.display("CHAPITRE %d    /    MONDE LIBÉRÉ"%chapter_no)
            for k in [0,1 if g.quest.state=="completed" else 2,3]:
                var role:String=(["Le Tisseur",label,"John"][rows.size()] if c==2 else ["John",label,"Narratrice"][rows.size()])
                rows.append(["o%d_%d"%[chapter_no,k],role,END[c][k]])
        "finale":
            title.text=L10n.display("ÉPILOGUE    /    LE CHEMIN DU RETOUR")
            for k in range(RETURN_HOME.size()):rows.append(["f%d"%k,RETURN_HOME[k][0],RETURN_HOME[k][1]])
        "rescue":
            var rank:=clampi(int(g.replay.get("rank",g.freed.size())),1,5)
            var key:=clampi(g.actors.find(subject),0,4)
            var creature_name:String=subject.get_meta("title","Créature")
            title.text=L10n.display("%s    /    %d SUR 5"%[creature_name.to_upper(),rank])
            rows.append(["h%d"%rank,"John",Lines.HERO[rank-1]])
            rows.append(["a_"+String(subject.name),creature_name,RESCUED[c][key]])
        "boss":
            rows.append(["b%d_%s"%[chapter_no,str(words.hash())],"Narratrice",words if not words.is_empty() else "Le dernier sceau s’est brisé. Le combat commence !"])
        _:
            var phrase:=words.strip_edges()
            if phrase.is_empty():phrase=BEGIN[c][2]
            rows.append(["q%d_%s"%[chapter_no,str(phrase.hash())],label,phrase])
    old_camera=get_viewport().get_camera_3d()
    old_mouse=Input.mouse_mode
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    for target in [g,g.player,g.boss]+g.actors:
        if not is_instance_valid(target):continue
        paused_nodes.append([target,target.is_processing(),target.is_physics_processing(),target.is_processing_unhandled_input()])
        target.set_process(false)
        target.set_physics_process(false)
        target.set_process_unhandled_input(false)
    for child in g.get_children():
        if child is CanvasLayer and child.visible:
            hidden.append(child)
            child.hide()
    for badge in g.find_children("*","Label3D",true,false):
        if badge.visible:
            hidden.append(badge)
            badge.hide()
    if is_instance_valid(g.mobile_controls):
        g.mobile_controls.clear_all()
        g.mobile_controls.set_process_input(false)
    g.player.velocity=Vector3.ZERO
    camera=Camera3D.new()
    camera.near=.045
    add_child(camera)
    camera.make_current()
    _lamp()
    if kind in ["intro","outro","rescue","finale"]:
        var path:="res://assets/cinema/"+("outro" if kind=="finale" else kind)+".ogg"
        if ResourceLoader.exists(path):
            cue.stream=load(path)
            cue.pitch_scale=1.0+.03*c
            cue.play()
    if kind=="finale":
        # The world lights and sky in the sanctuary deliberately differ from dawn.
        for light in g.world.find_children("*","DirectionalLight3D",true,false):
            if light.visible:
                hidden.append(light)
                light.hide()
        key_light.light_energy=.17
        glen=load("res://scripts/story_glen.gd").new()
        g.add_child(glen)
        glen.position=Vector3(0,320,0)
        glen.build(true)
        camera.environment=glen.atmosphere
    layer.show()
    _sound_label()
    set_process_input(true)
    set_process(true)
    next_line()

func _process(delta:float) -> void:
    if active:step(delta)

func _prepare_shot() -> void:
    var c:=chapter_no-8
    framing="portrait"
    lead.visible=not hide_hero
    if kind=="finale":
        framing="home"
        if idx==4:title.text=L10n.display("LE MONDE DES CRÉATURES FANTASTIQUES    /    FIN")
        return
    if chapter_no==9 and kind=="intro" and idx==0 and is_instance_valid(g.sleigh):
        # The opening dialogue is about the waiting sleigh: film the exact
        # gameplay GLB at the dock, not a second decorative stand-in.
        framing="sleigh_intro"
        focus=g.sleigh.global_position+Vector3.UP*1.28
        origin=focus+Vector3(-5.4,2.1,-6.5)
    elif kind=="intro" and idx==0:
        framing="vista"
        origin=[Vector3(-8,10,26),Vector3(-6,8,50),Vector3(-8,10,58)][c]
        focus=[Vector3(0,2.4,-35),Vector3(4,2.5,13),Vector3(4,2.8,25)][c]
    elif kind=="outro" and idx==2:
        framing="exit"
        var gate:Vector3=g.portal.global_position
        portal_start=gate+Vector3(0,.01,4.2)
        lead.global_position=portal_start
        lead.global_rotation=Vector3(0,PI,0)
        Models.play_preferred(g.player.anim,["walk"])
        focus=gate+Vector3.UP*2.18
        origin=_clear(focus,Vector3(-2.2,.82,11.4))
        _swarm(focus,36)
    elif kind=="rescue":
        if idx==0:
            var ray:Vector3=actor.global_position-lead.global_position
            lead.global_rotation=Vector3(0,atan2(ray.x,ray.z),0)
            Models.play_preferred(g.player.anim,["zz_hero_motion/reach_right","wave","talk"],false)
            _bind_face(lead)
            var aim_hero:Vector3=lead.global_position+Vector3.UP*1.25
            var aim_creature:Vector3=actor.global_position+Vector3.UP*.95
            focus=aim_hero.lerp(aim_creature,.52)
            var axis:Vector3=aim_creature-aim_hero
            axis.y=0
            var side:=axis.normalized().cross(Vector3.UP)
            if side.length()<.1:side=Vector3.RIGHT
            origin=_clear(focus,side*maxf(3.9,axis.length()*1.3)+Vector3.UP*1.5+Vector3(0,0,1.6))
            _swarm(actor.global_position+Vector3.UP,32)
        else:
            Models.play_preferred(Models.animation_player(actor),["rescue_joy","happy","bow","look","idle"],false)
            _bind_face(actor)
            _subject(actor)
    elif kind=="boss":
        _subject(actor if is_instance_valid(actor) else g.boss)
    elif kind=="intro" and idx==1:
        _subject(g.actors[0] if c==0 else g.boss)
    elif kind=="outro" and idx==0:
        if c==2 and is_instance_valid(g.boss):
            _subject(g.boss)
        else:
            lead.global_position=g.portal.global_position+Vector3(0,.02,4.2)
            lead.global_rotation=Vector3(0,.38,0)
            Models.play_preferred(g.player.anim,["talk","wave"])
            _bind_face(lead)
            _close(lead,1.8,true)
    else:
        if kind=="quest":
            var diff:Vector3=lead.global_position-npc.global_position
            if diff.length_squared()>.01:
                npc.global_rotation=Vector3(0,atan2(diff.x,diff.z),0)
                lead.global_rotation=Vector3(0,atan2(-diff.x,-diff.z),0)
            Models.play_preferred(g.player.anim,["idle_breath"])
        var ap:=Models.animation_player(npc)
        Models.play_preferred(ap,["bow","wave"] if g.quest.state=="completed" else ["quest_explain","talk","point","wave"],false)
        _bind_face(npc)
        _close(npc,1.8,true)

func _subject(subject:Node3D) -> void:
    if not is_instance_valid(subject):
        _close(npc,1.8,true)
        return
    var model:=subject.get_node_or_null("ModeleGLB") as Node3D
    var size:=Vector3(1.0,2.3,1.0)
    if is_instance_valid(model) and model.has_meta("display_bounds"):size=model.get_meta("display_bounds").size
    _close(subject,maxf(size.y,maxf(size.x,size.z)*.73),false)

func _close(subject:Node3D,h:float,humanoid:bool) -> void:
    var direction:=subject.global_basis.z.normalized()
    direction.y=0
    if direction.length_squared()<.2:direction=Vector3.BACK
    focus=subject.global_position+Vector3.UP*h*(.71 if humanoid else .52)
    var offset:=direction.normalized().rotated(Vector3.UP,-.53 if humanoid else .32)
    origin=_clear(focus,offset*maxf(2.15,h*(1.48 if humanoid else 2.0))+Vector3.UP*.18)
    if subject!=lead and Geometry3D.get_closest_point_to_segment(lead.global_position+Vector3.UP*1.25,origin,focus).distance_to(lead.global_position+Vector3.UP*1.25)<.53:lead.hide()

func _swarm(at:Vector3,count:int) -> void:
    dust=Node3D.new()
    g.add_child(dust)
    dust.global_position=at
    var mat:=FX.material(Color(COLORS[chapter_no-1]),.32)
    for k in count:
        var mote:=FX.ball(dust,Vector3.ZERO,Vector3(.035,.095,.035),mat,true)
        mote.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _shot(t:float) -> void:
    var e:=smoothstep(0,1,t)
    var eye:=origin
    var aim:=focus
    match framing:
        "home":
            glen.home(camera,idx,e,total)
            return
        "sleigh_intro":
            eye=aim+(origin-aim).rotated(Vector3.UP,.48*e)*(1.0-.17*e)
            camera.fov=56.0-6.0*e
            aim.y+=.10*e
        "vista":
            eye=origin+Vector3(10*e,-5*e,-14*e)
            camera.fov=66-12*e
            aim.x-=e*4
        "exit":
            lead.global_position=portal_start+Vector3.FORWARD*(4.15*t)
            eye=aim+(eye-aim).rotated(Vector3.UP,e*.29)*(1.0-e*.51)
            eye.y-=e*.75
            camera.fov=61-12*e
            _gate_fade(t)
        _:
            eye=aim+(eye-aim).rotated(Vector3.UP,(e-.5)*.32)*(1-.13*e)
            aim.y+=e*.085
            camera.fov=53.0-4*e
    if is_instance_valid(dust):
        for k in dust.get_child_count():
            var mote:=dust.get_child(k) as Node3D
            var f:=fposmod(k*.381+total*.36,1.0)
            var a:=k*2.399963+total*.89
            var fade:=maxf(.02,sin(PI*f))
            if kind=="outro":
                var radius:=2.66-f*.82
                mote.position=Vector3(sin(a)*radius,.83+cos(a)*radius,.46+.54*f)
            else:
                mote.position=Vector3(sin(a)*.78,-1.2+f*3.1,cos(a)*.78)
            mote.scale=Vector3(.038,.112,.038)*fade
            mote.rotation.z=a
    _frame(eye,aim)

func skip() -> void:
    if not active:return
    active=false
    set_process(false)
    set_process_input(false)
    _reset_face()
    _stop_audio()
    cue.stop()
    AudioDirector.end_cinema(self)
    layer.hide()
    if is_instance_valid(glen):glen.queue_free()
    glen=null
    if is_instance_valid(dust):dust.queue_free()
    dust=null
    if is_instance_valid(old_camera):old_camera.make_current()
    camera.queue_free()
    for item in hidden:
        if is_instance_valid(item):item.show()
    hidden.clear()
    lead.global_transform=old_pose
    lead.visible=not hide_hero
    if not before_clip.is_empty() and is_instance_valid(g.player.anim):
        g.player.anim.play(before_clip,.16)
    npc.global_transform=npc_pose
    var ap:=Models.animation_player(npc)
    Models.play_preferred(ap,["quest_wait","idle","rest"],false)
    for state in paused_nodes:
        if not is_instance_valid(state[0]):continue
        state[0].set_process(state[1])
        state[0].set_physics_process(state[2])
        state[0].set_process_unhandled_input(state[3])
    paused_nodes.clear()
    if is_instance_valid(g.mobile_controls):
        g.mobile_controls.clear_all()
        g.mobile_controls.set_process_input(true)
    Input.mouse_mode=old_mouse
    actor=null
    var callback:=on_end
    on_end=Callable()
    if callback.is_valid():callback.call()

