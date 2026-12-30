# 阶段：M5 ABP_Xun 深度诊断与 5 段运行期探针
import unreal
import asyncio
import json
import os
import traceback

from toolset_registry import execute_tool

ROOT = "D:/XunProject"
REPORT_DIR = ROOT + "/Saved/Logs"
BEFORE = REPORT_DIR + "/m5_diag_before.json"
AFTER = REPORT_DIR + "/m5_diag_after.json"
OUT_PATH = AFTER if os.path.exists(BEFORE) else BEFORE
MAP_PATH = "/Game/L_Test_M3_Enemies"
ABP_PATH = "/Game/Animations/ABP_Xun"
NAMES = ["Idle", "Walking", "Running", "Blocking", "Hit_Reaction", "Stand_To_Roll", "Sword_And_Shield_Attack", "Dying"]
IA_MOVE = "/Game/Input/IA_Move"
IA_BLOCK = "/Game/Input/IA_Block"
OUT = {"static": {}, "timeline": [], "events": [], "errors": []}
ST = {"handle": None, "t": 0.0, "phase_idx": 0, "sample_acc": 0.0, "phase_t": 0.0, "world": None, "pc": None, "pawn": None, "anim": None, "movement": None, "mesh": None, "sub": None, "ia_move": None, "ia_block": None, "prev_state": "Idle", "state_t": 0.0, "done": False, "mode": "init", "init_started": False}
PHASES = [("idle", 1.0), ("forward", 1.2), ("stop", 1.5), ("block", 2.5), ("unblock", 1.5)]


def vec_delta(a, b):
    return round(((a.translation.x - b.translation.x) ** 2 + (a.translation.y - b.translation.y) ** 2 + (a.translation.z - b.translation.z) ** 2) ** 0.5, 3)


def make_value(kind, value):
    if kind == "bool":
        return unreal.InputActionValue(1.0 if value else 0.0, 0.0, 0.0, unreal.InputActionValueType.BOOLEAN)
    return unreal.InputActionValue(value[0], value[1], 0.0, unreal.InputActionValueType.AXIS2D)


def collect_static():
    dsl = asyncio.run(execute_tool("AnimBlueprintToolset.AnimBlueprintDslToolset", "Read", {"assetPath": ABP_PATH, "scope": "", "bIncludePositions": False}))
    OUT["static"]["abp_dsl"] = dsl.get("returnValue", {}).get("dsl")
    bs = unreal.load_asset("/Game/Animations/BS_XunLocomotion")
    OUT["static"]["blendspace"] = {
        "axis": str(bs.get_axis_parameter(0)),
        "num_samples": bs.get_num_samples(),
        "samples": [str(bs.get_sample(i)) for i in range(bs.get_num_samples())],
        "target_weight_interpolation_speed_per_sec": str(bs.get_editor_property("target_weight_interpolation_speed_per_sec")) if hasattr(bs, "get_editor_property") else "NA",
    }
    OUT["static"]["sequences"] = []
    for name in NAMES:
        seq = unreal.load_asset("/Game/Animations/MixamoAssets/Retargeted/AM_" + name)
        length = seq.get_play_length()
        root0 = unreal.AnimationLibrary.get_bone_pose_for_time(seq, "root", 0.0, False)
        rootm = unreal.AnimationLibrary.get_bone_pose_for_time(seq, "root", length * 0.5, False)
        root1 = unreal.AnimationLibrary.get_bone_pose_for_time(seq, "root", length * 0.98, False)
        hips0 = unreal.AnimationLibrary.get_bone_pose_for_time(seq, "Hips", 0.0, False)
        hipsm = unreal.AnimationLibrary.get_bone_pose_for_time(seq, "Hips", length * 0.5, False)
        hips1 = unreal.AnimationLibrary.get_bone_pose_for_time(seq, "Hips", length * 0.98, False)
        OUT["static"]["sequences"].append({
            "name": name,
            "bForceRootLock": seq.get_editor_property("bForceRootLock"),
            "is_root_motion_lock_forced": unreal.AnimationLibrary.is_root_motion_lock_forced(seq),
            "bEnableRootMotion": seq.get_editor_property("bEnableRootMotion"),
            "RateScale": seq.get_editor_property("rate_scale"),
            "length": round(length, 4),
            "frames": unreal.AnimationLibrary.get_num_frames(seq),
            "root_delta_mid_cm": vec_delta(root0, rootm),
            "root_delta_end_cm": vec_delta(root0, root1),
            "hips_delta_mid_cm": vec_delta(hips0, hipsm),
            "hips_delta_end_cm": vec_delta(hips0, hips1),
            "hips_translation_0": [round(hips0.translation.x, 2), round(hips0.translation.y, 2), round(hips0.translation.z, 2)],
            "hips_translation_mid": [round(hipsm.translation.x, 2), round(hipsm.translation.y, 2), round(hipsm.translation.z, 2)],
            "hips_translation_end": [round(hips1.translation.x, 2), round(hips1.translation.y, 2), round(hips1.translation.z, 2)],
        })
    bp = unreal.load_asset("/Game/Blueprints/BP_PlayerCharacter")
    subsys = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem)
    lib = unreal.SubobjectDataBlueprintFunctionLibrary
    OUT["static"]["bp_anim_class"] = []
    for h in subsys.k2_gather_subobject_data_for_blueprint(bp):
        comp = lib.get_object(lib.get_data(h))
        if comp and isinstance(comp, unreal.SkeletalMeshComponent):
            OUT["static"]["bp_anim_class"].append({"comp": comp.get_path_name(), "anim_class": str(comp.get_editor_property("anim_class"))})
    cpp = open(ROOT + "/Source/XunGame/Character/XunAnimInstance.cpp", encoding="utf-8").read()
    hdr = open(ROOT + "/Source/XunGame/Character/XunAnimInstance.h", encoding="utf-8").read()
    OUT["static"]["anim_instance_cpp"] = cpp
    OUT["static"]["anim_instance_h"] = hdr
    OUT["static"]["iav_export"] = unreal.InputActionValue().export_text()
    unreal.log("M5_DIAG_STATIC_DONE out=" + OUT_PATH)


def state_from(speed, blocking, prev):
    if blocking:
        return "Blocking"
    if prev == "Blocking":
        return "Idle" if speed <= 10.0 else "Move"
    if prev == "Move":
        return "Idle" if speed <= 10.0 else "Move"
    return "Move" if speed > 25.0 else "Idle"


def active_asset(speed, state):
    if state == "Blocking":
        return "AM_Blocking"
    if state == "Idle":
        return "AM_Idle"
    if speed >= 370.0:
        return "BS_XunLocomotion(AM_Running)"
    if speed >= 110.0:
        return "BS_XunLocomotion(AM_Walking)"
    return "BS_XunLocomotion(AM_Idle)"


def finish():
    if ST["handle"] is not None:
        unreal.unregister_slate_post_tick_callback(ST["handle"])
    try:
        if ST["sub"] and ST["ia_move"]:
            ST["sub"].stop_continuous_input_injection_for_action(ST["ia_move"])
        if ST["sub"] and ST["ia_block"]:
            ST["sub"].stop_continuous_input_injection_for_action(ST["ia_block"])
    except Exception:
        pass
    with open(OUT_PATH, "w", encoding="utf-8") as fh:
        json.dump(OUT, fh, ensure_ascii=False, indent=1, default=str)
    unreal.log("M5_DIAG_TIMELINE_DONE samples=" + str(len(OUT["timeline"])) + " errors=" + str(len(OUT["errors"])))
    unreal.SystemLibrary.execute_console_command(None, "QUIT")


def set_phase(idx):
    if idx >= len(PHASES):
        ST["done"] = True
        finish()
        return
    ST["phase_idx"] = idx
    ST["phase_t"] = 0.0
    ST["sample_acc"] = 0.0
    name, _ = PHASES[idx]
    ST["inject_ok"] = False
    OUT["events"].append({"t": round(ST["t"], 2), "phase": name, "event": "input_drive", "mode": "add_movement_input_fallback"})
    OUT["events"].append({"t": round(ST["t"], 2), "phase": name, "event": "phase_start"})


def tick(dt):
    if ST["done"]:
        return
    ST["t"] += dt
    ST["phase_t"] += dt
    ST["sample_acc"] += dt
    if ST["t"] > 30.0:
        OUT["errors"].append("timeout")
        ST["done"] = True
        finish()
        return
    if ST["mode"] == "init":
        if not ST["init_started"]:
            ST["init_started"] = True
            try:
                unreal.EditorLoadingAndSavingUtils.load_map(MAP_PATH)
                unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).editor_request_begin_play()
            except Exception:
                OUT["errors"].append("begin_play: " + traceback.format_exc()[:600])
        world = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_game_world()
        if world:
            ST["world"] = world
            pc = unreal.GameplayStatics.get_player_controller(world, 0)
            pawn = unreal.GameplayStatics.get_player_pawn(world, 0)
            if pc and pawn:
                mesh = pawn.get_editor_property("mesh")
                anim = mesh.get_anim_instance() if mesh else None
                movement = pawn.get_editor_property("character_movement")
                sub = unreal.get_world_subsystem(world, unreal.EnhancedInputWorldSubsystem)
                if sub is None:
                    for outer in ["GameEngine_0", "UnrealEdEngine_0", "Engine_0"]:
                        for lp_name in ["LocalPlayer_0", "LocalPlayer_1", "LocalPlayer_2"]:
                            lp = unreal.find_object(None, "/Engine/Transient." + outer + ":" + lp_name)
                            if lp:
                                sub = unreal.get_local_player_subsystem(lp, unreal.EnhancedInputLocalPlayerSubsystem)
                                if sub:
                                    break
                        if sub:
                            break
                if ST["t"] > 1.0 and not ST.get("init_logged", False):
                    ST["init_logged"] = True
                    OUT["events"].append({"t": round(ST["t"], 2), "event": "init_probe", "world": str(world), "pc": str(pc), "pawn": str(pawn), "anim": str(anim), "movement": str(movement), "sub": str(sub)})
                if anim and movement:
                    ST.update({"pc": pc, "pawn": pawn, "mesh": mesh, "anim": anim, "movement": movement, "sub": sub, "ia_move": unreal.load_asset(IA_MOVE), "ia_block": unreal.load_asset(IA_BLOCK)})
                    OUT["events"].append({"t": round(ST["t"], 2), "phase": "init", "event": "pie_ready", "pawn": pawn.get_class().get_name(), "anim": anim.get_class().get_name()})
                    ST["mode"] = "run"
                    set_phase(0)
        return

    name, duration = PHASES[ST["phase_idx"]]
    if name == "forward" and not ST.get("inject_ok", False):
        ST["pawn"].add_movement_input(unreal.Vector(1.0, 0.0, 0.0), 1.0)
    elif name in ("idle", "stop", "unblock"):
        ST["movement"].set_editor_property("velocity", unreal.Vector(0.0, 0.0, 0.0))
    try:
        vel = pawn_vel = ST["pawn"].get_velocity()
        actor_speed = float((vel.x ** 2 + vel.y ** 2) ** 0.5)
        anim_speed = float(ST["anim"].get_editor_property("speed"))
        try:
            blocking = bool(ST["anim"].get_editor_property("blocking"))
        except Exception:
            blocking = bool(ST["anim"].get_editor_property("bBlocking"))
    except Exception:
        OUT["errors"].append("sample: " + traceback.format_exc()[:600])
        ST["done"] = True
        finish()
        return

    state = state_from(anim_speed, blocking, ST["prev_state"])
    if state != ST["prev_state"]:
        OUT["events"].append({"t": round(ST["t"], 2), "phase": name, "from": ST["prev_state"], "to": state, "AnimSpeed": round(anim_speed, 2), "bBlocking": blocking})
        ST["prev_state"] = state
        ST["state_t"] = 0.0
    else:
        ST["state_t"] += dt

    if ST["sample_acc"] >= 0.1:
        ST["sample_acc"] = 0.0
        hips_delta = 0.0
        try:
            pose = ST["mesh"].get_bone_pose(ST["mesh"].get_bone_index("Hips"))
            hips_delta = round((pose.translation.x ** 2 + pose.translation.y ** 2 + pose.translation.z ** 2) ** 0.5, 2)
        except Exception:
            hips_delta = -1.0
        play_len = 8.333 if state == "Idle" else (1.2 if state == "Blocking" else 1.033)
        OUT["timeline"].append({
            "t": round(ST["t"], 2),
            "phase": name,
            "ActorSpeed2D": round(actor_speed, 2),
            "AnimSpeed": round(anim_speed, 2),
            "bBlocking": blocking,
            "StateName": state,
            "ActiveAsset": active_asset(anim_speed, state),
            "PlayPos": round(min(ST["state_t"], play_len), 2),
            "PlayLength": play_len,
            "HipsDeltaCm": hips_delta,
        })

    if ST["phase_t"] >= duration:
        set_phase(ST["phase_idx"] + 1)


collect_static()
ST["handle"] = unreal.register_slate_post_tick_callback(tick)
unreal.log("M5_DIAG_STARTED out=" + OUT_PATH)
