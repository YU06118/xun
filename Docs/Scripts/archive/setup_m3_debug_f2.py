# 阶段：M3 第 3 轮调试扣血键，追加 F2 输入动作与绑定。
import unreal

INPUT_PATH = "/Game/Input"
BLUEPRINT_PATH = "/Game/Blueprints"
DEBUG_ACTION_NAME = "IA_DebugDamageBoss"
DEBUG_ACTION_PATH = INPUT_PATH + "/" + DEBUG_ACTION_NAME
IMC_COMBAT_PATH = INPUT_PATH + "/IMC_Combat"
IMC_PROLOGUE_PATH = INPUT_PATH + "/IMC_Prologue"
PLAYER_BP_PATH = BLUEPRINT_PATH + "/BP_PlayerCharacter"

SUCCESS_ITEMS = []
FAILURE_ITEMS = []


def record_ok(message):
    SUCCESS_ITEMS.append(str(message))
    unreal.log("SETUP SUCCESS: " + str(message))


def record_fail(message, error):
    text = "SETUP FAILED: " + str(message) + " | " + str(error)
    FAILURE_ITEMS.append(str(message) + " | " + str(error))
    unreal.log(text)
    unreal.log_error(text)


def ensure_asset(asset_name, package_path, asset_class):
    asset_path = package_path + "/" + asset_name
    asset = None
    if unreal.EditorAssetLibrary.does_asset_exist(asset_path):
        asset = unreal.EditorAssetLibrary.load_asset(asset_path)
    if asset is None:
        asset = unreal.AssetToolsHelpers.get_asset_tools().create_asset(asset_name, package_path, asset_class, None)
    if asset is None:
        raise RuntimeError("asset is None: " + asset_path)
    return asset


def save_asset_checked(asset):
    saved = False
    try:
        saved = bool(unreal.EditorAssetLibrary.save_loaded_asset(asset, False))
    except Exception:
        saved = False
    if not saved:
        asset_path = asset.get_path_name().split(".")[0]
        saved = bool(unreal.EditorAssetLibrary.save_asset(asset_path, False))
    if not saved:
        raise RuntimeError("save failed for " + asset.get_path_name())


def action_name_of(mapping):
    action = mapping.get_editor_property("action")
    return action.get_name() if action is not None else "None"


def key_name_of(mapping):
    key = mapping.get_editor_property("key")
    return str(key.get_editor_property("key_name"))


def make_debug_mapping(imc, debug_action):
    mapping = unreal.EnhancedActionKeyMapping()
    key = unreal.Key()
    key.set_editor_property("key_name", "F2")
    mapping.set_editor_property("action", debug_action)
    mapping.set_editor_property("key", key)
    mapping.set_editor_property("modifiers", [])
    mapping.set_editor_property("triggers", [unreal.new_object(unreal.InputTriggerDown, imc)])
    return mapping


def step_input():
    debug_action = ensure_asset(DEBUG_ACTION_NAME, INPUT_PATH, unreal.InputAction)
    debug_action.set_editor_property("value_type", unreal.InputActionValueType.BOOLEAN)
    save_asset_checked(debug_action)
    imc = unreal.EditorAssetLibrary.load_asset(IMC_COMBAT_PATH)
    if imc is None:
        raise RuntimeError("IMC_Combat missing")
    data = imc.get_editor_property("default_key_mappings")
    existing = list(data.get_editor_property("mappings"))
    kept = []
    for mapping in existing:
        if action_name_of(mapping) == DEBUG_ACTION_NAME:
            continue
        kept.append(mapping)
    kept.append(make_debug_mapping(imc, debug_action))
    data.set_editor_property("mappings", kept)
    imc.set_editor_property("default_key_mappings", data)
    save_asset_checked(imc)
    record_ok("IA_DebugDamageBoss created and IMC_Combat F2 mapping saved")
    return debug_action


def step_blueprint(debug_action):
    bp_char = unreal.EditorAssetLibrary.load_asset(PLAYER_BP_PATH)
    if bp_char is None:
        raise RuntimeError("BP_PlayerCharacter missing")
    cdo_char = unreal.get_default_object(bp_char.generated_class())
    cdo_char.set_editor_property("debug_damage_boss_action", debug_action)
    if not unreal.BlueprintEditorLibrary.compile_blueprint(bp_char):
        raise RuntimeError("BP_PlayerCharacter compile failed")
    save_asset_checked(bp_char)
    record_ok("BP_PlayerCharacter debug_damage_boss_action saved")


def probe_assets():
    try:
        imc = unreal.EditorAssetLibrary.load_asset(IMC_COMBAT_PATH)
        if imc is None:
            raise RuntimeError("IMC_Combat missing")
        data = imc.get_editor_property("default_key_mappings")
        mappings = list(data.get_editor_property("mappings"))
        debug_hits = []
        has_toggle = False
        for mapping in mappings:
            name = action_name_of(mapping)
            key = key_name_of(mapping)
            unreal.log("PROBE IMC_COMBAT " + name + " key=" + key)
            if name == DEBUG_ACTION_NAME:
                debug_hits.append(key)
            if name == "IA_DebugToggle":
                has_toggle = True
        if debug_hits != ["F2"]:
            raise RuntimeError("IMC_Combat F2 binding mismatch: " + str(debug_hits))
        if not has_toggle:
            raise RuntimeError("IMC_Combat lost IA_DebugToggle")
        if len(mappings) < 16:
            raise RuntimeError("IMC_Combat mapping count too low: " + str(len(mappings)))
        record_ok("probe IMC_Combat mappings=" + str(len(mappings)) + " " + DEBUG_ACTION_NAME + "=F2")
    except Exception as error:
        record_fail("probe IMC_Combat", error)
    try:
        prologue = unreal.EditorAssetLibrary.load_asset(IMC_PROLOGUE_PATH)
        if prologue is None:
            raise RuntimeError("IMC_Prologue missing")
        data = prologue.get_editor_property("default_key_mappings")
        for mapping in list(data.get_editor_property("mappings")):
            if action_name_of(mapping) == DEBUG_ACTION_NAME:
                raise RuntimeError("IMC_Prologue unexpectedly contains " + DEBUG_ACTION_NAME)
        unreal.log("PROBE IMC_PROLOGUE " + DEBUG_ACTION_NAME + " absent=1")
        record_ok("probe IMC_Prologue untouched")
    except Exception as error:
        record_fail("probe IMC_Prologue", error)
    try:
        bp_char = unreal.EditorAssetLibrary.load_asset(PLAYER_BP_PATH)
        if bp_char is None:
            raise RuntimeError("BP_PlayerCharacter missing")
        cdo = unreal.get_default_object(bp_char.generated_class())
        action = cdo.get_editor_property("debug_damage_boss_action")
        action_name = action.get_name() if action is not None else "None"
        toggle = cdo.get_editor_property("debug_toggle_action")
        toggle_name = toggle.get_name() if toggle is not None else "None"
        unreal.log("PROBE BP_PLAYER_CHARACTER debug_damage_boss_action=" + action_name + " debug_toggle_action=" + toggle_name)
        if action_name != DEBUG_ACTION_NAME:
            raise RuntimeError("BP CDO debug_damage_boss_action mismatch: " + action_name)
        if toggle is None:
            raise RuntimeError("BP CDO debug_toggle_action missing")
        record_ok("probe BP_PlayerCharacter debug action binding")
    except Exception as error:
        record_fail("probe BP_PlayerCharacter", error)
    try:
        debug_action = unreal.EditorAssetLibrary.load_asset(DEBUG_ACTION_PATH)
        if debug_action is None:
            raise RuntimeError("IA_DebugDamageBoss missing")
        value_type = str(debug_action.get_editor_property("value_type"))
        unreal.log("PROBE IA_DEBUG_DAMAGE_BOSS value_type=" + value_type)
        record_ok("probe IA_DebugDamageBoss asset")
    except Exception as error:
        record_fail("probe IA_DebugDamageBoss", error)


def finalize():
    unreal.log("SETUP SUMMARY: success=" + str(len(SUCCESS_ITEMS)) + " failed=" + str(len(FAILURE_ITEMS)))
    for item in SUCCESS_ITEMS:
        unreal.log("SETUP SUMMARY OK: " + item)
    for item in FAILURE_ITEMS:
        unreal.log_error("SETUP SUMMARY FAILED: " + item)
    if FAILURE_ITEMS:
        raise RuntimeError("setup_m3_debug_f2 finished with " + str(len(FAILURE_ITEMS)) + " failed item(s)")


def main():
    try:
        debug_action = step_input()
    except Exception as error:
        record_fail("input assets", error)
        debug_action = None
    if debug_action is not None:
        try:
            step_blueprint(debug_action)
        except Exception as error:
            record_fail("BP_PlayerCharacter", error)
    probe_assets()
    finalize()


main()
