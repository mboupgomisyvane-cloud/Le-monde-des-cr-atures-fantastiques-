extends RefCounted
## Runtime, additive-to-the-asset animation library. Does not change the original GLB.
const LIB := &"zz_hero_motion"
const ATTACKS := ["punch_right", "punch_left", "hook_right", "hook_left", "kick_right", "kick_left"]
const IDLES := ["scan_left", "scan_right", "inspect_hand", "check_ground", "relax_shoulders", "idle_weight"]
const BONES := ["Root","Hips","Spine","Chest","Neck","Head","UpperLeg_L","UpperLeg_R","LowerLeg_L","LowerLeg_R","Foot_L","Foot_R","UpperArm_L","UpperArm_R","ForeArm_L","ForeArm_R","Hand_L","Hand_R","Clavicle_L","Clavicle_R","Toe_L","Toe_R"]
var rig: Skeleton3D
var ap: AnimationPlayer
var indices: Dictionary = {}
var base_rot: Dictionary = {}
var base_pos: Dictionary = {}
var all_base: Dictionary = {}
var base_floor:=0.0
var library: AnimationLibrary
var track_prefix := ""
var unit := 1.0
var rng := RandomNumberGenerator.new()
var attack_bag: Array[String] = []
var idle_bag: Array[String] = []
var last_attack := ""
var last_idle := ""

func setup(player: AnimationPlayer, skeleton: Skeleton3D) -> bool:
    if player == null or skeleton == null: return false
    ap=player
    rig=skeleton
    var animation_root:=ap.get_node_or_null(ap.root_node)
    if animation_root==null: return false
    track_prefix=String(animation_root.get_path_to(rig))+":"
    rng.randomize()
    # Read the original idle tracks directly: no mixer advance during scene construction.
    # This avoids reentrant animation cache/skeleton updates in older Godot versions.
    ap.stop()
    if ap.has_animation("idle_breath"):
        var neutral:=ap.get_animation("idle_breath")
        for t in range(neutral.get_track_count()):
            var path:=neutral.track_get_path(t)
            if path.get_subname_count()!=1 or not String(path).begins_with(track_prefix):continue
            var b:=rig.find_bone(String(path.get_subname(0)))
            if b<0 or neutral.track_get_key_count(t)==0:continue
            if neutral.track_get_type(t)==Animation.TYPE_ROTATION_3D:
                rig.set_bone_pose_rotation(b,neutral.rotation_track_interpolate(t,.08))
            elif neutral.track_get_type(t)==Animation.TYPE_POSITION_3D:
                rig.set_bone_pose_position(b,neutral.position_track_interpolate(t,.08))
            elif neutral.track_get_type(t)==Animation.TYPE_SCALE_3D:
                rig.set_bone_pose_scale(b,neutral.scale_track_interpolate(t,.08))
    var names:=BONES.duplicate()
    for side in ["L","R"]:
        for finger in ["Thumb","Index","Middle","Ring","Little"]:
            for joint in range(1,4): names.append(finger+str(joint)+"_"+side)
    for i in range(rig.get_bone_count()): all_base[i]=rig.get_bone_pose(i)
    for name in names:
        var index:=rig.find_bone(name)
        if index<0: continue
        indices[name]=index
        base_rot[name]=rig.get_bone_pose_rotation(index)
        base_pos[name]=rig.get_bone_pose_position(index)
    if not (indices.has("UpperArm_L") and indices.has("UpperArm_R") and indices.has("UpperLeg_L") and indices.has("UpperLeg_R")): return false
    unit=1.0/maxf(.001,rig.global_basis.get_scale().y)
    base_floor=_lowest_foot({},Vector3.ZERO,"")
    if ap.has_animation_library(LIB):
        ap.remove_animation_library(LIB)
    library=AnimationLibrary.new()
    for s in ["left","right"]:
        _make_attack(s,false,false)
        _make_attack(s,true,false)
        _make_attack(s,false,true)
        _make_pickup(s,false)
        _make_pickup(s,true)
        _make_mount(s)
    _make_idle()
    _make_seated()
    _make_landing()
    _make_gait("walk_cycle",.90,.57,false,false)
    _make_gait("run_cycle",.60,.91,true,false)
    _make_gait("sprint_cycle",.49,1.10,true,false)
    _make_gait("crouch_cycle",1.02,.37,false,true)
    ap.add_animation_library(LIB,library)
    ap.clear_caches()
    return true

func path(name: String) -> String:
    var key:=String(LIB)+"/"+name
    return key if ap!=null and ap.has_animation(key) else ""

func _pick(bag: Array[String], pool: Array, previous: String) -> String:
    if bag.is_empty():
        for variant in pool: bag.append(variant)
        for i in range(bag.size()-1,0,-1):
            var j:=rng.randi_range(0,i)
            var tmp:=bag[i]
            bag[i]=bag[j]
            bag[j]=tmp
    if bag.size()==1 and bag.back()==previous:
        var alternatives:=pool.duplicate()
        alternatives.erase(previous)
        return String(alternatives[rng.randi_range(0,alternatives.size()-1)])
    if bag.size()>1 and bag.back()==previous:
        var tmp:=bag[0]
        bag[0]=bag.back()
        bag[bag.size()-1]=tmp
    return bag.pop_back()

func choose_attack(grounded: bool, low: bool) -> String:
    if not grounded or low:
        var pool:Array[String]=["punch_left","punch_right","hook_left","hook_right"]
        pool.erase(last_attack)
        last_attack=pool[rng.randi_range(0,pool.size()-1)]
    else:
        last_attack=_pick(attack_bag,ATTACKS,last_attack)
    return last_attack

func choose_idle() -> String:
    last_idle=_pick(idle_bag,IDLES,last_idle)
    return last_idle

func duration(name: String) -> float:
    return ap.get_animation(path(name)).length if not path(name).is_empty() else .5

# Solve the actual rest hierarchy before baking. Preserve the standing foot joint height
# through crouching/kicking/contact frames, avoiding feet sinking below the ground.
func _pose_global(index: int, offsets: Dictionary, hip_offset: Vector3, memo: Dictionary) -> Transform3D:
    if memo.has(index): return memo[index]
    var t:Transform3D=all_base[index]
    var name:=rig.get_bone_name(index)
    if offsets.has(name):
        var angles:Vector3=offsets[name]
        t.basis=t.basis*Basis(Quaternion.from_euler(angles))
    if name=="Hips": t.origin+=hip_offset*unit
    var parent:=rig.get_bone_parent(index)
    if parent>=0: t=_pose_global(parent,offsets,hip_offset,memo)*t
    memo[index]=t
    return t

func _lowest_foot(offsets: Dictionary, hips: Vector3, support: String) -> float:
    var height:=INF
    var memo:Dictionary={}
    for side in ["L","R"]:
        if not support.is_empty() and support!=side: continue
        var name:String="Foot_"+side
        if indices.has(name):
            var t:=_pose_global(indices[name],offsets,hips,memo)
            height=minf(height,t.origin.y)
    return height if is_finite(height) else 0.0

func _finger_pose(offsets: Dictionary, side: String, strength: float) -> void:
    for finger in ["Index","Middle","Ring","Little"]:
        for joint in range(1,4):
            offsets[finger+str(joint)+"_"+side]=Vector3(-strength*(.80 if joint==1 else (.95 if joint==2 else .65)),0,0)
    offsets["Thumb1_"+side]=Vector3(-strength*.35,0,0)
    offsets["Thumb2_"+side]=Vector3(-strength*.50,0,0)

# Each key includes the coupled trunk, support leg, arms and head; offsets are relative
# to the sampled idle pose and preserve the original rig proportions/skin.
func _clip(name: String, length: float, keys: Array, loop: bool=false) -> void:
    var a:=Animation.new()
    a.length=length
    a.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
    for bone in indices:
        var track:=a.add_track(Animation.TYPE_ROTATION_3D)
        a.track_set_path(track,NodePath(track_prefix+bone))
        a.track_set_interpolation_type(track,Animation.INTERPOLATION_LINEAR)
        var neutral:Quaternion=base_rot[bone]
        for key in keys:
            var offsets:Dictionary=key[1]
            var angles:Vector3=offsets.get(bone,Vector3.ZERO)
            var q:Quaternion=(neutral*Quaternion.from_euler(angles)).normalized()
            a.rotation_track_insert_key(track,float(key[0]),q)
    if indices.has("Root"):
        var root_track:=a.add_track(Animation.TYPE_POSITION_3D)
        a.track_set_path(root_track,NodePath(track_prefix+"Root"))
        for key in keys: a.position_track_insert_key(root_track,float(key[0]),base_pos["Root"])
    if indices.has("Hips"):
        var track:=a.add_track(Animation.TYPE_POSITION_3D)
        a.track_set_path(track,NodePath(track_prefix+"Hips"))
        var origin:Vector3=base_pos["Hips"]
        var seated:=name.begins_with("drive_") or name.begins_with("ride_") or name.begins_with("mount_") or name.begins_with("board_") or name.begins_with("dismount_")
        for key in keys:
            var pos:Vector3=key[2] if key.size()>2 else Vector3.ZERO
            if not seated:
                var support: String="R" if name=="kick_left" else ("L" if name=="kick_right" else "")
                # Flight keyframes in run/sprint intentionally allow a small airborne phase.
                var air:float=key[3] if key.size()>3 else 0.0
                var lowest:=_lowest_foot(key[1],pos,support)
                pos.y+=clampf((base_floor-lowest)/unit,-.27,.27)+air
            a.position_track_insert_key(track,float(key[0]),origin+pos*unit)
    library.add_animation(name,a)

func _make_attack(side: String, hook: bool, kick: bool) -> void:
    var s:="R" if side=="right" else "L"
    var o:="L" if s=="R" else "R"
    var sign_side:=1.0 if s=="R" else -1.0
    var name:=("kick_" if kick else ("hook_" if hook else "punch_"))+side
    var prep:Dictionary={"Hips":Vector3(.04,-.18*sign_side,.04*sign_side),"Spine":Vector3(.08,-.24*sign_side,0),"Chest":Vector3(0,-.25*sign_side,0),"Head":Vector3(0,.15*sign_side,0)}
    var hit:Dictionary={"Hips":Vector3(-.05,.12*sign_side,-.05*sign_side),"Spine":Vector3(.10,(.23 if hook else .14)*sign_side,-.04*sign_side),"Chest":Vector3(0,(.23 if hook else .13)*sign_side,0),"Head":Vector3(-.05,-.10*sign_side,0)}
    var guard:Dictionary={"UpperArm_"+o:Vector3(-.55,0,.13*sign_side),"ForeArm_"+o:Vector3(-1.05,0,0),"UpperLeg_"+o:Vector3(-.13,0,0),"LowerLeg_"+o:Vector3(.25,0,0),"Foot_"+o:Vector3(-.12,0,0)}
    prep.merge(guard,true)
    hit.merge(guard,true)
    if kick:
        prep["UpperLeg_"+s]=Vector3(-.88,-.08*sign_side,.10*sign_side)
        prep["LowerLeg_"+s]=Vector3(1.38,0,0)
        prep["UpperArm_"+s]=Vector3(-.35,0,-.35*sign_side)
        prep["ForeArm_"+s]=Vector3(-.75,0,0)
        hit["UpperLeg_"+s]=Vector3(-1.32,.08*sign_side,-.08*sign_side)
        hit["LowerLeg_"+s]=Vector3(.18,0,0)
        hit["Foot_"+s]=Vector3(-.20,0,0)
        hit["Spine"]=Vector3(-.27,.20*sign_side,.10*sign_side)
        hit["UpperArm_"+s]=Vector3(.30,0,-.38*sign_side)
        hit["ForeArm_"+s]=Vector3(-.60,0,0)
    else:
        prep["UpperArm_"+s]=Vector3(.28,-.20*sign_side,-.20*sign_side)
        prep["ForeArm_"+s]=Vector3(-1.35,0,0)
        prep["UpperLeg_"+s]=Vector3(.17,0,0)
        prep["LowerLeg_"+s]=Vector3(.26,0,0)
        hit["UpperArm_"+s]=Vector3(-1.42,.15*sign_side,-.60*sign_side if hook else -.07*sign_side)
        hit["ForeArm_"+s]=Vector3(-1.14 if hook else -.12,0,0)
        hit["UpperLeg_"+s]=Vector3(-.23,0,0)
        hit["LowerLeg_"+s]=Vector3(.35,0,0)
        hit["Foot_"+s]=Vector3(-.12,0,0)
    for hand in ["L","R"]:
        _finger_pose(prep,hand,.85)
        _finger_pose(hit,hand,1.0)
    hit["Clavicle_"+s]=Vector3(0,.06*sign_side,-.05*sign_side)
    _clip(name,.52,[[0.0,{}],[.085,prep,Vector3(-sign_side*.025,-.035,0)],[.22,hit,Vector3(sign_side*.035,-.035, .035)],[.30,hit,Vector3(sign_side*.025,-.025,.025)],[.40,prep,Vector3(0,-.025,0)],[.52,{}]])

func _make_pickup(side: String, high: bool) -> void:
    var s:="R" if side=="right" else "L"
    var o:="L" if s=="R" else "R"
    var d:=1.0 if s=="R" else -1.0
    var reach:Dictionary={"Hips":Vector3(.10,0,.03*d),"Spine":Vector3(.57 if not high else .12,0,.07*d),"Chest":Vector3(.18 if not high else .13,.12*d,0),"Head":Vector3(.35 if not high else .08,0,0),
        "UpperLeg_L":Vector3(-1.17 if not high else -.10,0,0),"UpperLeg_R":Vector3(-1.08 if not high else -.08,0,0),"LowerLeg_L":Vector3(1.84 if not high else .20,0,0),"LowerLeg_R":Vector3(1.72 if not high else .18,0,0),
        "Foot_L":Vector3(-.68 if not high else -.08,0,0),"Foot_R":Vector3(-.64 if not high else -.08,0,0),
        "UpperArm_"+s:Vector3(-.40 if not high else -1.30,0,-.13*d),"ForeArm_"+s:Vector3(-.11,0,0),"Hand_"+s:Vector3(.12,0,0),
        "UpperArm_"+o:Vector3(.20,0,.20*d),"ForeArm_"+o:Vector3(-.30,0,0)}
    var hold:Dictionary={"Spine":Vector3(.07,0,0),"Head":Vector3(.12,.12*d,0),"UpperArm_"+s:Vector3(-.59,0,0),"ForeArm_"+s:Vector3(-1.03,0,0),"UpperArm_"+o:Vector3(-.18,0,0),"ForeArm_"+o:Vector3(-.30,0,0)}
    _finger_pose(hold,s,.65)
    _clip(("reach_" if high else "pickup_")+side,.74,[[0.0,{}],[.22,reach,Vector3(.035*d,-.24 if not high else -.025,.025)],[.40,reach,Vector3(.035*d,-.25 if not high else -.025,.025)],[.59,hold],[.74,{}]])

func _make_idle() -> void:
    for s in [-1.0,1.0]:
        var turn:Dictionary={"Head":Vector3(-.06,.56*s,.03*s),"Neck":Vector3(0,.16*s,0),"Chest":Vector3(.03,.13*s,0),"Spine":Vector3(0,.08*s,0),"UpperArm_L":Vector3(.07,0,0),"UpperArm_R":Vector3(-.08,0,0)}
        _clip("scan_left" if s<0 else "scan_right",2.5,[[0.0,{}],[.63,turn],[1.55,turn],[2.5,{}]])
    var hand:Dictionary={"Head":Vector3(.21,-.19,0),"Neck":Vector3(.07,0,0),"Spine":Vector3(.06,0,0),"UpperArm_L":Vector3(-.62,0,.04),"ForeArm_L":Vector3(-1.18,0,0),"Hand_L":Vector3(.25,.25,0),"UpperArm_R":Vector3(-.11,0,0)}
    _clip("inspect_hand",2.4,[[0.0,{}],[.66,hand],[1.65,hand],[2.4,{}]])
    var ground:Dictionary={"Head":Vector3(.37,0,0),"Neck":Vector3(.12,0,0),"Spine":Vector3(.22,0,0),"Chest":Vector3(.10,0,0),"UpperLeg_L":Vector3(-.23,0,0),"UpperLeg_R":Vector3(-.28,0,0),"LowerLeg_L":Vector3(.44,0,0),"LowerLeg_R":Vector3(.46,0,0),"Foot_L":Vector3(-.21,0,0),"Foot_R":Vector3(-.20,0,0),"UpperArm_L":Vector3(-.14,0,0),"UpperArm_R":Vector3(-.18,0,0)}
    _clip("check_ground",2.3,[[0.0,{}],[.65,ground,Vector3(0,-.09,.035)],[1.55,ground,Vector3(0,-.09,.035)],[2.3,{}]])
    var relax:Dictionary={"Chest":Vector3(-.09,0,0),"Spine":Vector3(-.06,0,0),"Head":Vector3(-.13,0,0),"Clavicle_L":Vector3(0,0,.12),"Clavicle_R":Vector3(0,0,-.12),"UpperArm_L":Vector3(.12,0,.13),"UpperArm_R":Vector3(.12,0,-.13),"ForeArm_L":Vector3(-.15,0,0),"ForeArm_R":Vector3(-.15,0,0)}
    _clip("relax_shoulders",2.2,[[0.0,{}],[.70,relax],[1.22,relax],[2.2,{}]])
    var weight:Dictionary={"Hips":Vector3(0,0,.08),"Spine":Vector3(.03,0,-.06),"Head":Vector3(0,.14,0),"UpperLeg_R":Vector3(-.07,0,.06),"LowerLeg_R":Vector3(.18,0,0),"UpperArm_L":Vector3(-.14,0,0),"ForeArm_L":Vector3(-.28,0,0)}
    _clip("idle_weight",2.5,[[0.0,{}],[.7,weight,Vector3(.055,-.02,0)],[1.65,weight,Vector3(.055,-.02,0)],[2.5,{}]])

func _seat_pose(steer: float, horse: bool) -> Dictionary:
    return {"Hips":Vector3(0,0,-steer*.035),"Spine":Vector3(.12 if horse else .04,steer*.095,-steer*.08),"Chest":Vector3(.05,steer*.16,-steer*.07),
        "Head":Vector3(-.04,steer*.18,0),"Neck":Vector3(0,steer*.08,0),
        "UpperLeg_L":Vector3(-.64 if horse else -1.35,0,-.40 if horse else .06),"UpperLeg_R":Vector3(-.64 if horse else -1.35,0,.40 if horse else -.06),
        "LowerLeg_L":Vector3(.78 if horse else 1.38,0,0),"LowerLeg_R":Vector3(.78 if horse else 1.38,0,0),"Foot_L":Vector3(-.11,0,0),"Foot_R":Vector3(-.11,0,0),
        "UpperArm_L":Vector3(-.67-steer*.17,0,.18),"UpperArm_R":Vector3(-.67+steer*.17,0,-.18),
        "ForeArm_L":Vector3(-.80+steer*.18,0,0),"ForeArm_R":Vector3(-.80-steer*.18,0,0),"Hand_L":Vector3(.08,0,-steer*.18),"Hand_R":Vector3(.08,0,-steer*.18)}

func _make_seated() -> void:
    for turn in [-1.0,0.0,1.0]:
        var p:=_seat_pose(turn,false)
        _finger_pose(p,"L",.60)
        _finger_pose(p,"R",.60)
        var breathe:=p.duplicate()
        breathe["Chest"]=p["Chest"]+Vector3(.025,0,0)
        _clip("drive_left" if turn<0 else ("drive_right" if turn>0 else "drive_center"),1.8,[[0.0,p],[.9,breathe],[1.8,p]],true)
    # Distinct controlled horse pose with reins and body follow-through.
    for turn in [-1.0,0.0,1.0]:
        var p:=_seat_pose(turn,true)
        _finger_pose(p,"L",.65)
        _finger_pose(p,"R",.65)
        var rise:=p.duplicate()
        rise["Spine"]=p["Spine"]+Vector3(.09,0,0)
        rise["ForeArm_L"]=p["ForeArm_L"]+Vector3(.12,0,0)
        rise["ForeArm_R"]=p["ForeArm_R"]+Vector3(.12,0,0)
        _clip("ride_left" if turn<0 else ("ride_right" if turn>0 else "ride_center"),.68,[[0.0,p],[.34,rise,Vector3(0,.025,0)],[.68,p]],true)

    var seated:=_seat_pose(0.0,true)
    _finger_pose(seated,"L",.65)
    _finger_pose(seated,"R",.65)
    # One gait cycle maps to the horse's actual animation phase. The hips are
    # supported by the moving saddle, not by walking/root-motion clips.
    for gait_data in [["idle",1.9,.018,.02],["walk",1.12,.04,.055],["trot",.72,.085,.12],["gallop",.58,.15,.23]]:
        var gait_name:String=gait_data[0]
        var period:float=gait_data[1]
        var sway:float=gait_data[2]
        var lean:float=gait_data[3]
        var keys:Array=[]
        for i in range(5):
            var a:float=TAU*float(i)/4.0
            var pose:=seated.duplicate()
            pose["Hips"]=Vector3(.025*sin(a),0,.05*sway*sin(a))
            pose["Spine"]=Vector3(lean+.04*cos(a*2.0),.035*sin(a),sway*sin(a))
            pose["Chest"]=Vector3(lean*.5+.03*cos(a*2.0),-.025*sin(a),-sway*.55*sin(a))
            pose["Head"]=Vector3(-lean*.70-.03*cos(a*2.0),0,-sway*.30*sin(a))
            for side in ["L","R"]:
                var d:float=-1.0 if side=="L" else 1.0
                pose["UpperLeg_"+side]=seated["UpperLeg_"+side]+Vector3(sway*.27*sin(a)*d,0,0)
                pose["LowerLeg_"+side]=seated["LowerLeg_"+side]+Vector3(sway*.40*cos(a),0,0)
                pose["ForeArm_"+side]=seated["ForeArm_"+side]+Vector3(sway*.44*cos(a),0,0)
            keys.append([period*float(i)/4.0,pose])
        _clip("ride_"+gait_name,period,keys,true)
    var rise:=seated.duplicate()
    rise["Spine"]=Vector3(.40,0,0)
    rise["Chest"]=Vector3(.18,0,0)
    rise["Head"]=Vector3(-.20,0,0)
    for side in ["L","R"]:
        rise["UpperLeg_"+side]=seated["UpperLeg_"+side]+Vector3(-.17,0,0)
        rise["LowerLeg_"+side]=seated["LowerLeg_"+side]+Vector3(.19,0,0)
        rise["ForeArm_"+side]=seated["ForeArm_"+side]+Vector3(.18,0,0)
    var land:=seated.duplicate()
    land["Spine"]=Vector3(.22,0,0)
    land["Chest"]=Vector3(.13,0,0)
    _clip("ride_jump",1.12,[[0.0,seated],[.19,rise],[.64,rise],[.96,land],[1.12,seated]])

func _make_mount(side: String) -> void:
    var s:="L" if side=="left" else "R"
    var o:="R" if s=="L" else "L"
    var d:=-1.0 if s=="L" else 1.0
    var lift:Dictionary={"Spine":Vector3(.22,0,.10*d),"Head":Vector3(.16,.18*d,0),"UpperArm_L":Vector3(-.9,0,.18),"UpperArm_R":Vector3(-.9,0,-.18),"ForeArm_L":Vector3(-.65,0,0),"ForeArm_R":Vector3(-.65,0,0),"UpperLeg_"+s:Vector3(-1.05,0,.52*d),"LowerLeg_"+s:Vector3(1.45,0,0),"UpperLeg_"+o:Vector3(-.22,0,0),"LowerLeg_"+o:Vector3(.36,0,0)}
    var swing:=lift.duplicate()
    # Near foot finds the stirrup, then the opposite leg swings over the back.
    swing["UpperLeg_"+o]=Vector3(-1.22,0,-.90*d)
    swing["LowerLeg_"+o]=Vector3(.91,0,0)
    swing["UpperLeg_"+s]=Vector3(-.45,0,.24*d)
    swing["LowerLeg_"+s]=Vector3(.64,0,0)
    swing["Spine"]=Vector3(.32,.08*d,.12*d)
    var seated:=_seat_pose(0,true)
    _clip("mount_"+side,.94,[[0.0,{}],[.22,lift],[.55,swing],[.78,seated],[.94,seated]])
    var board:Dictionary={"Hips":Vector3(.07,.10*d,0),"Spine":Vector3(.27,.12*d,0),"Head":Vector3(.20,0,0),"UpperLeg_"+s:Vector3(-.95,0,.13*d),"LowerLeg_"+s:Vector3(1.30,0,0),"UpperLeg_"+o:Vector3(-.42,0,0),"LowerLeg_"+o:Vector3(.58,0,0),"UpperArm_"+s:Vector3(-.8,0,.10*d),"ForeArm_"+s:Vector3(-.65,0,0),"UpperArm_"+o:Vector3(-.42,0,0),"ForeArm_"+o:Vector3(-.40,0,0)}
    _clip("board_"+side,.54,[[0.0,{}],[.21,board],[.38,board],[.54,_seat_pose(0,false)]])
    _clip("exit_car_"+side,.42,[[0.0,board],[.19,{"Spine":Vector3(.22,0,0),"UpperLeg_L":Vector3(-.40,0,0),"UpperLeg_R":Vector3(-.42,0,0),"LowerLeg_L":Vector3(.65,0,0),"LowerLeg_R":Vector3(.65,0,0)}],[.42,{}]])
    var landed:Dictionary={"UpperLeg_L":Vector3(-.30,0,0),"UpperLeg_R":Vector3(-.30,0,0),"LowerLeg_L":Vector3(.56,0,0),"LowerLeg_R":Vector3(.56,0,0),"Spine":Vector3(.19,0,0),"UpperArm_L":Vector3(-.26,0,0),"UpperArm_R":Vector3(-.26,0,0)}
    _clip("dismount_"+side,.78,[[0.0,seated],[.27,swing],[.52,lift],[.67,landed],[.78,{}]])

func _make_landing() -> void:
    var land:Dictionary={"Spine":Vector3(.24,0,0),"Head":Vector3(-.08,0,0),"UpperLeg_L":Vector3(-.38,0,0),"UpperLeg_R":Vector3(-.36,0,0),"LowerLeg_L":Vector3(.72,0,0),"LowerLeg_R":Vector3(.69,0,0),"Foot_L":Vector3(-.30,0,0),"Foot_R":Vector3(-.30,0,0),"UpperArm_L":Vector3(-.28,0,.15),"UpperArm_R":Vector3(-.28,0,-.15)}
    _clip("land",.28,[[0.0,land,Vector3(0,-.12,0)],[.09,land,Vector3(0,-.12,0)],[.28,{}]])

# Full-body gait, alternating planted and swing legs. The character controller remains
# authoritative for translation; the playback rate follows measured movement speed.
func _make_gait(name: String, length: float, stride: float, running: bool, low: bool) -> void:
    var keys:Array=[]
    for i in range(9):
        var phase:=TAU*float(i%8)/8.0
        var wave:=cos(phase)
        var p:Dictionary={}
        p["Hips"]=Vector3(.06 if running else .03,.10*wave,.035*sin(phase))
        p["Spine"]=Vector3(.19 if running else (.21 if low else .05),-.13*wave,-.025*sin(phase))
        p["Chest"]=Vector3(.06 if running else 0.0,-.08*wave,0)
        p["Head"]=Vector3(-.07 if running else -.025,.06*wave,0)
        for side in ["L","R"]:
            var sign_side:=1.0 if side=="L" else -1.0
            var ph:=phase if side=="L" else phase+PI
            var stride_wave:=cos(ph)
            var swing:=maxf(0.0,-sin(ph))
            var stance:=maxf(0.0,sin(ph))
            var thigh:float=-stride*stride_wave-(.62 if low else .03)
            var knee:float=(1.03 if low else .15)+(1.16 if running else .68)*swing+.13*stance
            p["UpperLeg_"+side]=Vector3(thigh,0,.035*sign_side)
            p["LowerLeg_"+side]=Vector3(knee,0,0)
            p["Foot_"+side]=Vector3(-.45*knee+.22*stride_wave,0,0)
            p["Toe_"+side]=Vector3(.23*stance,0,0)
            p["UpperArm_"+side]=Vector3((.60 if running else .32)*stride_wave-(.20 if running or low else .02),0,.05*sign_side)
            p["ForeArm_"+side]=Vector3(-.92 if running else (-.38 if low else -.20-.15*swing),0,0)
            p["Clavicle_"+side]=Vector3(0,.045*stride_wave,0)
            if running: _finger_pose(p,side,.35)
        var rise:=.035 if running and i%4==2 else 0.0
        keys.append([length*float(i)/8.0,p,Vector3(.018*sin(phase),-.14 if low else 0.0,0),rise])
    _clip(name,length,keys,true)
