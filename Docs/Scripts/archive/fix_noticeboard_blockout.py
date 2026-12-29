# 阶段：M1 告示牌白盒修正，对齐告示牌与交互点位置和朝向。
import unreal

PREFIX = "Xun_"

TARGETS = {
    "Xun_S2_NoticeBoardPanel": {
        "location": (6250.0, 520.0, 150.0),
        "rotation": (0.0, 10.0, 0.0),
        "size": (18.0, 180.0, 130.0)
    },
    "Xun_S2_NoticeBoardPost_01": {
        "location": (6266.67, 425.46, 110.0),
        "rotation": (0.0, 10.0, 0.0),
        "size": (12.0, 12.0, 220.0)
    },
    "Xun_S2_NoticeBoardPost_02": {
        "location": (6233.33, 614.54, 110.0),
        "rotation": (0.0, 10.0, 0.0),
        "size": (12.0, 12.0, 220.0)
    },
    "Xun_S2_NoticePaperTorn": {
        "location": (6240.35, 518.30, 155.0),
        "rotation": (90.0, 190.0, 0.0),
        "size": (80.0, 50.0, 1.0)
    }
}


def save_current_level():
    try:
        subsystem = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
        return subsystem.save_current_level()
    except Exception:
        return unreal.EditorLevelLibrary.save_current_level()


def apply_local_fix():
    subsystem = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    found = set()
    for actor in subsystem.get_all_level_actors():
        label = actor.get_actor_label()
        if label not in TARGETS or not label.startswith(PREFIX):
            continue
        data = TARGETS[label]
        location = data["location"]
        rotation = data["rotation"]
        size = data["size"]
        actor.set_actor_location(unreal.Vector(location[0], location[1], location[2]), False, True)
        actor.set_actor_rotation(unreal.Rotator(roll=rotation[2], pitch=rotation[0], yaw=rotation[1]), False)
        actor.set_actor_scale3d(unreal.Vector(size[0] / 100.0, size[1] / 100.0, size[2] / 100.0))
        found.add(label)
    missing = sorted(set(TARGETS.keys()) - found)
    saved = False
    if not missing:
        saved = bool(save_current_level())
    unreal.log("Xun NoticeBoard local fix applied: %d, missing: %s, saved: %s" % (len(found), ",".join(missing), saved))
    return saved


apply_local_fix()
