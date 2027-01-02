extends RefCounted
## Explicit checkpoint, stored atomically in the existing campaign file.
## A normal autosave or portal transition does not retain an old manual snapshot.
const SECTION="manual_checkpoint"
static func capture(cfg:ConfigFile,player:CharacterBody3D,chapter:int,extra:Dictionary={}) -> void:
    if not is_instance_valid(player):return
    var mount:String=""
    if player.is_driving():
        mount="horse" if player.is_riding() else "car"
        cfg.set_value(SECTION,"mount_position",player.driving_vehicle.global_position)
        cfg.set_value(SECTION,"mount_yaw",player.driving_vehicle.rotation.y)
    cfg.set_value(SECTION,"version",1)
    cfg.set_value(SECTION,"chapter",chapter)
    cfg.set_value(SECTION,"position",player.global_position)
    cfg.set_value(SECTION,"yaw",player.yaw)
    cfg.set_value(SECTION,"pitch",player.pitch)
    cfg.set_value(SECTION,"visual_yaw",player.visual.rotation.y if is_instance_valid(player.visual) else 0.0)
    cfg.set_value(SECTION,"mount",mount)
    cfg.set_value(SECTION,"extra",extra)
static func atomic_save(cfg:ConfigFile,path:String)->Error:
    var temp:=path+".manual-tmp"
    var err:=cfg.save(temp)
    if err!=OK:return err
    var verified:=ConfigFile.new()
    if verified.load(temp)!=OK or not verified.has_section(SECTION):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
        return ERR_FILE_CORRUPT
    # POSIX rename on Android replaces the previous file as one operation.
    err=DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))
    if err!=OK:DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
    return err
static func restore(path:String,chapter:int,player:CharacterBody3D,car:CharacterBody3D=null,horse:CharacterBody3D=null)->Dictionary:
    var cfg:=ConfigFile.new()
    if cfg.load(path)!=OK or int(cfg.get_value(SECTION,"version",0))!=1 or int(cfg.get_value(SECTION,"chapter",-1))!=chapter:return {}
    var pos:Variant=cfg.get_value(SECTION,"position",Vector3.INF)
    var yaw:=float(cfg.get_value(SECTION,"yaw",0.0))
    var pitch:=float(cfg.get_value(SECTION,"pitch",-.24))
    var face:=float(cfg.get_value(SECTION,"visual_yaw",PI))
    if not pos is Vector3 or not pos.is_finite() or absf(pos.x)>160 or absf(pos.z)>350 or pos.y< -6 or pos.y>100 or not is_finite(yaw) or not is_finite(pitch) or not is_finite(face):return {}
    player.global_position=pos
    player.velocity=Vector3.ZERO
    var kind:String=cfg.get_value(SECTION,"mount","")
    var mount:CharacterBody3D=horse if kind=="horse" else (car if kind=="car" else null)
    if is_instance_valid(mount):
        var mp:Variant=cfg.get_value(SECTION,"mount_position",Vector3.INF)
        var my:=float(cfg.get_value(SECTION,"mount_yaw",0.0))
        if mp is Vector3 and mp.is_finite() and mp.distance_to(pos)<2. and is_finite(my):
            mount.global_position=mp
            mount.rotation.y=my
            mount.velocity=Vector3.ZERO
            player.enter_vehicle(mount)
            player.mount_remaining=0.
            player._vehicle_pose(0.,Vector2.ZERO)
    player.yaw=yaw
    player.pitch=clampf(pitch,-1.45,1.45)
    if is_instance_valid(player.camera_pivot):player.camera_pivot.rotation=Vector3(player.pitch,yaw,0)
    if is_instance_valid(player.visual) and not player.is_driving():player.visual.rotation.y=face
    var extra:Variant=cfg.get_value(SECTION,"extra",{})
    return extra if extra is Dictionary else {}
