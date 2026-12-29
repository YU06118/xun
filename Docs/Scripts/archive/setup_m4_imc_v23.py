# 阶段：M4 第 1 轮 IMC 键位迁移，更新 IMC_Combat 与技能输入入口。
import unreal

INPUT_PATH = "/Game/Input"
BLUEPRINT_PATH = "/Game/Blueprints"
IMC_COMBAT_PATH = INPUT_PATH + "/IMC_Combat"
IMC_PROLOGUE_PATH = INPUT_PATH + "/IMC_Prologue"
PLAYER_BP_PATH = BLUEPRINT_PATH + "/BP_PlayerCharacter"

NEW_ACTION_BINDINGS = [
    ("IA_Skill1", "Q"),
    ("IA_Skill2", "E"),
    ("IA_Skill3", "LeftControl"),
    ("IA_PressLine", "C"),
    ("IA_Ultimate", "X"),
]

EXPECTED_COMBAT_KEYS = {
    "IA_Move": ["A", "D", "S", "W"],
    "IA_Look": ["Mouse2D"],
    "IA_Zoom": ["MouseWheelAxis"],
    "IA_Interact": ["F"],
    "IA_Pause": ["Escape"],
    "IA_Jump": ["SpaceBar"],
    "IA_Dodge": ["LeftShift"],
    "IA_Retry": ["R"],
    "IA_LightAttack": ["LeftMouseButton"],
    "IA_Block": ["RightMouseButton"],
    "IA_DebugToggle": ["F1"],
    "IA_DebugDamageBoss": ["F2"],
    "IA_Skill1": ["Q"],
    "IA_Skill2": ["E"],
    "IA_Skill3": ["LeftControl"],
    "IA_PressLine": ["C"],
    "IA_Ultimate": ["X"],
}

REMOVED_ACTIONS = ["IA_HeavyAttack", "IA_Sprint"]

EXPECTED_PROLOGUE_PAIRS = [
    ("IA_Move", "W"),
    ("IA_Move", "S"),
    ("IA_Move", "A"),
    ("IA_Move", "D"),
    ("IA_Look", "Mouse2D"),
    ("IA_Zoom", "MouseWheelAxis"),
    ("IA_Interact", "F"),
    ("IA_Pause", "Escape"),
]

BP_NEW_BINDINGS = {
    "skill1_action": "IA_Skill1",
    "skill2_action": "IA_Skill2",
    "skill3_action": "IA_Skill3",
    "press_line_action": "IA_PressLine",
    "ultimate_action": "IA_Ultimate",
}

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


def action_name_of(mapping):
    action = mapping.get_editor_property("action")
    return action.get_name() if action is not None else "None"


def key_name_of(mapping):
    key = mapping.get_editor_property("key")
    return str(key.get_editor_property("key_name"))


def modifier_names_of(mapping):
    names = []
    for modifier in list(mapping.get_editor_property("modifiers")):
        if modifier is not None:
            names.append(modifier.get_name())
    return ",".join(names) if names else "-"


def trigger_names_of(mapping):
    names = []
    for trigger in list(mapping.get_editor_property("triggers")):
        if trigger is not None:
            names.append(trigger.get_name())
    return ",".join(names) if names else "-"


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


def ensure_action(action_name):
    action_path = INPUT_PATH + "/" + action_name
    action = None
    if unreal.EditorAssetLibrary.does_asset_exist(action_path):
        action = unreal.EditorAssetLibrary.load_asset(action_path)
    if action is None:
        action = unreal.AssetToolsHelpers.get_asset_tools().create_asset(action_name, INPUT_PATH, unreal.InputAction, None)
    if action is None:
        raise RuntimeError("failed to create input action: " + action_path)
    action.set_editor_property("value_type", unreal.InputActionValueType.BOOLEAN)
    save_asset_checked(action)
    return action


def set_mapping_key(mapping, new_key_name):
    key = mapping.get_editor_property("key")
    key.set_editor_property("key_name", new_key_name)
    mapping.set_editor_property("key", key)
    return mapping


def make_mapping(action, key_name):
    mapping = unreal.EnhancedActionKeyMapping()
    key = unreal.Key()
    key.set_editor_property("key_name", key_name)
    mapping.set_editor_property("action", action)
    mapping.set_editor_property("key", key)
    mapping.set_editor_property("modifiers", [])
    mapping.set_editor_property("triggers", [])
    return mapping


def step_actions():
    actions = {}
    for action_name, key_name in NEW_ACTION_BINDINGS:
        actions[action_name] = ensure_action(action_name)
    record_ok("ensure 5 new boolean input actions")
    return actions


def step_imc_combat(actions):
    imc = unreal.EditorAssetLibrary.load_asset(IMC_COMBAT_PATH)
    if imc is None:
        raise RuntimeError("IMC_Combat missing")
    data = imc.get_editor_property("default_key_mappings")
    existing = list(data.get_editor_property("mappings"))
    new_mappings = []
    removed = []
    block_updated = False
    for mapping in existing:
        name = action_name_of(mapping)
        if name in REMOVED_ACTIONS:
            removed.append(name + ":" + key_name_of(mapping))
            continue
        if name == "IA_Block":
            set_mapping_key(mapping, "RightMouseButton")
            block_updated = True
        new_mappings.append(mapping)
    if not block_updated:
        raise RuntimeError("IA_Block mapping not found in IMC_Combat")
    for action_name, key_name in NEW_ACTION_BINDINGS:
        new_mappings.append(make_mapping(actions[action_name], key_name))
    data.set_editor_property("mappings", new_mappings)
    imc.set_editor_property("default_key_mappings", data)
    save_asset_checked(imc)
    record_ok("IMC_Combat updated removed=" + ",".join(removed) + " count=" + str(len(new_mappings)))


def step_blueprint():
    bp_char = unreal.EditorAssetLibrary.load_asset(PLAYER_BP_PATH)
    if bp_char is None:
        raise RuntimeError("BP_PlayerCharacter missing")
    cdo_char = unreal.get_default_object(bp_char.generated_class())
    for property_name, expected_name in BP_NEW_BINDINGS.items():
        action = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/" + expected_name)
        if action is None:
            raise RuntimeError("new input action asset missing: " + expected_name)
        cdo_char.set_editor_property(property_name, action)
    if not unreal.BlueprintEditorLibrary.compile_blueprint(bp_char):
        raise RuntimeError("BP_PlayerCharacter compile failed")
    save_asset_checked(bp_char)
    record_ok("BP_PlayerCharacter 5 new action bindings saved")


def collect_mapping_summary(imc):
    data = imc.get_editor_property("default_key_mappings")
    mappings = list(data.get_editor_property("mappings"))
    summary = {}
    pairs = []
    for mapping in mappings:
        name = action_name_of(mapping)
        key = key_name_of(mapping)
        pairs.append((name, key))
        if name not in summary:
            summary[name] = []
        summary[name].append(key)
    for keys in summary.values():
        keys.sort()
    return mappings, summary, pairs


def probe_imc_combat():
    try:
        imc = unreal.EditorAssetLibrary.load_asset(IMC_COMBAT_PATH)
        if imc is None:
            raise RuntimeError("IMC_Combat missing")
        mappings, summary, pairs = collect_mapping_summary(imc)
        for index, mapping in enumerate(mappings):
            unreal.log("PROBE IMC_COMBAT [" + str(index) + "] action=" + action_name_of(mapping) + " key=" + key_name_of(mapping) + " modifiers=" + modifier_names_of(mapping) + " triggers=" + trigger_names_of(mapping))
        for removed_name in REMOVED_ACTIONS:
            if removed_name in summary:
                raise RuntimeError("IMC_Combat still contains " + removed_name)
        if len(mappings) != 20:
            raise RuntimeError("IMC_Combat mapping count mismatch: " + str(len(mappings)))
        if summary != EXPECTED_COMBAT_KEYS:
            raise RuntimeError("IMC_Combat mapping mismatch: " + str(summary))
        record_ok("probe IMC_Combat mappings=" + str(len(mappings)) + " v2.3 bindings ok")
    except Exception as error:
        record_fail("probe IMC_Combat", error)


def probe_imc_prologue():
    try:
        prologue = unreal.EditorAssetLibrary.load_asset(IMC_PROLOGUE_PATH)
        if prologue is None:
            raise RuntimeError("IMC_Prologue missing")
        mappings, summary, pairs = collect_mapping_summary(prologue)
        for index, mapping in enumerate(mappings):
            unreal.log("PROBE IMC_PROLOGUE [" + str(index) + "] action=" + action_name_of(mapping) + " key=" + key_name_of(mapping))
        if pairs != EXPECTED_PROLOGUE_PAIRS:
            raise RuntimeError("IMC_Prologue mapping changed: " + str(pairs))
        record_ok("probe IMC_Prologue mappings=" + str(len(mappings)) + " untouched=1")
    except Exception as error:
        record_fail("probe IMC_Prologue", error)


def probe_blueprint():
    try:
        bp_char = unreal.EditorAssetLibrary.load_asset(PLAYER_BP_PATH)
        if bp_char is None:
            raise RuntimeError("BP_PlayerCharacter missing")
        cdo = unreal.get_default_object(bp_char.generated_class())
        for property_name, expected_name in BP_NEW_BINDINGS.items():
            value = cdo.get_editor_property(property_name)
            value_name = value.get_name() if value is not None else "None"
            unreal.log("PROBE BP_PLAYERCHARACTER " + property_name + "=" + value_name)
            if value_name != expected_name:
                raise RuntimeError("BP CDO " + property_name + " mismatch: " + value_name)
        existing_names = ["block_action", "heavy_attack_action", "sprint_action", "light_attack_action", "debug_toggle_action", "debug_damage_boss_action"]
        for property_name in existing_names:
            value = cdo.get_editor_property(property_name)
            value_name = value.get_name() if value is not None else "None"
            unreal.log("PROBE BP_PLAYERCHARACTER " + property_name + "=" + value_name)
            if value_name == "None":
                raise RuntimeError("BP CDO lost existing binding: " + property_name)
        record_ok("probe BP_PlayerCharacter 5 new actions bound and existing bindings kept")
    except Exception as error:
        record_fail("probe BP_PlayerCharacter", error)


def finalize():
    unreal.log("SETUP SUMMARY: success=" + str(len(SUCCESS_ITEMS)) + " failed=" + str(len(FAILURE_ITEMS)))
    for item in SUCCESS_ITEMS:
        unreal.log("SETUP SUMMARY OK: " + item)
    for item in FAILURE_ITEMS:
        unreal.log_error("SETUP SUMMARY FAILED: " + item)
    if FAILURE_ITEMS:
        raise RuntimeError("setup_m4_imc_v23 finished with " + str(len(FAILURE_ITEMS)) + " failed item(s)")


def main():
    actions = None
    try:
        actions = step_actions()
    except Exception as error:
        record_fail("new input actions", error)
    if actions is not None:
        try:
            step_imc_combat(actions)
        except Exception as error:
            record_fail("IMC_Combat", error)
        try:
            step_blueprint()
        except Exception as error:
            record_fail("BP_PlayerCharacter", error)
    probe_imc_combat()
    probe_imc_prologue()
    probe_blueprint()
    finalize()


main()
