# 阶段：M5 ABP_Xun 状态切换探针
import unreal
import json
import traceback

IMC_BLOCK = "/Game/Input/IA_Block"
OUT_PATH = "D:/XunProject/Saved/Logs/m5_fix_state_probe.json"
OUT = {"samples": [], "events": [], "errors": [], "config": {}}
ST = {"frame": 0, "phase": "init", "phase_frame": 0, "handle": None, "world": None, "pc": None, "pawn": None, "anim": None, "movement": None, "prev_state": "Idle", "done": False, "block_sent": False, "unblock_sent": False, "subsystem": None, "ia_block": None}


def state_from(speed, blocking, prev):
    if blocking:
        return "Blocking"
    if prev == "Blocking":
        return "Idle" if speed < 5.0 else "Move"
    if prev == "Move":
        return "Idle" if speed < 5.0 else "Move"
    return "Move" if speed > 25.0 else "Idle"


def inject_block(value):
    try:
        if ST["subsystem"] is None or ST["ia_block"] is None:
            local_player = ST["pc"].get_local_player()
            ST["subsystem"] = local_player.get_subsystem(unreal.EnhancedInputLocalPlayerSubsystem)
            ST["ia_block"] = unreal.load_asset(IMC_BLOCK)
        av = unreal.InputActionValue()
        try:
            av.set_editor_property("value_type", unreal.InputActionValueType.BOOLEAN)
            av.set_editor_property("bool_value", value)
        except Exception:
            av = unreal.InputActionValue(value)
        ST["subsystem"].inject_input_for_action(ST["ia_block"], av, [], [])
        OUT["events"].append({"frame": ST["frame"], "event": "inject_block_" + str(value)})
        return True
    except Exception:
        OUT["errors"].append("inject_block: " + traceback.format_exc()[:800])
        return False


def finish():
    if ST["handle"] is not None:
        unreal.unregister_slate_post_tick_callback(ST["handle"])
    if ST["world"]:
        try:
            unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).editor_request_end_play()
        except Exception:
            pass
    with open(OUT_PATH, "w", encoding="utf-8") as fh:
        json.dump(OUT, fh, ensure_ascii=False, indent=1, default=str)
    unreal.log("M5_FIX_STATE_PROBE_DONE samples=" + str(len(OUT["samples"])) + " errors=" + str(len(OUT["errors"])))
    unreal.SystemLibrary.execute_console_command(None, "QUIT")


def tick(delta_seconds):
    if ST["done"]:
        return
    ST["frame"] += 1
    ST["phase_frame"] += 1
    if ST["frame"] > 1400:
        OUT["errors"].append("timeout")
        ST["done"] = True
        finish()
        return

    if ST["phase"] == "init":
        if ST["world"] is None:
            try:
                unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).editor_request_begin_play()
            except Exception:
                OUT["errors"].append("begin_play: " + traceback.format_exc()[:600])
        world = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_game_world()
        if world:
            ST["world"] = world
            pc = unreal.GameplayStatics.get_player_controller(world, 0)
            if pc:
                ST["pc"] = pc
                pawn = unreal.GameplayStatics.get_player_pawn(world, 0)
                if pawn and hasattr(pawn, "get_editor_property"):
                    mesh = pawn.get_editor_property("mesh")
                    anim = mesh.get_anim_instance() if mesh else None
                    movement = pawn.get_editor_property("character_movement")
                    if anim and movement:
                        ST["pawn"] = pawn
                        ST["anim"] = anim
                        ST["movement"] = movement
                        OUT["config"] = {
                            "pawn_class": pawn.get_class().get_name(),
                            "anim_class": anim.get_class().get_name(),
                            "speed_smoothing": anim.get_editor_property("speed_smoothing"),
                            "speed_dead_zone": anim.get_editor_property("speed_dead_zone"),
                        }
                        OUT["events"].append({"frame": ST["frame"], "event": "pie_ready"})
                        set_phase("idle0")
        return

    if ST["phase"] == "move":
        ST["movement"].set_editor_property("velocity", unreal.Vector(520.0, 0.0, 0.0))
    else:
        if ST["phase"] != "block":
            ST["movement"].set_editor_property("velocity", unreal.Vector(0.0, 0.0, 0.0))

    if ST["phase"] == "block" and not ST["block_sent"] and ST["phase_frame"] >= 3:
        ST["block_sent"] = inject_block(True)
    if ST["phase"] == "unblock" and not ST["unblock_sent"] and ST["phase_frame"] >= 3:
        ST["unblock_sent"] = inject_block(False)

    try:
        speed = float(ST["anim"].get_editor_property("speed"))
        blocking = bool(ST["anim"].get_editor_property("b_blocking"))
    except Exception:
        OUT["errors"].append("read_anim: " + traceback.format_exc()[:600])
        ST["done"] = True
        finish()
        return

    state = state_from(speed, blocking, ST["prev_state"])
    if state != ST["prev_state"]:
        OUT["events"].append({"frame": ST["frame"], "phase": ST["phase"], "from": ST["prev_state"], "to": state, "speed": round(speed, 2), "bBlocking": blocking})
        ST["prev_state"] = state

    if ST["phase_frame"] % 5 == 0 or state != ST["prev_state"]:
        OUT["samples"].append({"frame": ST["frame"], "phase": ST["phase"], "speed": round(speed, 2), "bBlocking": blocking, "state": state})

    limits = {"idle0": 20, "move": 45, "stop": 100, "block": 45, "unblock": 60}
    if ST["phase_frame"] >= limits.get(ST["phase"], 20):
        order = ["idle0", "move", "stop", "block", "unblock"]
        idx = order.index(ST["phase"])
        if idx + 1 < len(order):
            set_phase(order[idx + 1])
        else:
            ST["done"] = True
            finish()


def set_phase(name):
    ST["phase"] = name
    ST["phase_frame"] = 0
    OUT["events"].append({"frame": ST["frame"], "phase": name})


ST["handle"] = unreal.register_slate_post_tick_callback(tick)
unreal.log("M5_FIX_STATE_PROBE_STARTED")
