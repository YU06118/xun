# 阶段：M3 第 1 轮 HUD 与调试输入，挂载 HUD 并导入界面样式表。
import os
import unreal

INPUT_PATH = "/Game/Input"
BLUEPRINT_PATH = "/Game/Blueprints"
UI_PATH = "/Game/UI"
DATA_PATH = "/Game/Data"
CSV_DIR = "D:/XunProject/Docs/CSV"
TEST_LEVEL = "/Game/L_Test_M2_Movement"
PROLOGUE_LEVEL = "/Game/L_Ch01_Prologue"
MODULE_PATH = "/Script/XunGame"

IMPORT_ENTRIES = [
    ("ui_style_tokens.csv", "DT_UIStyleTokens", "UIStyleTokenRow"),
]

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


def ensure_directory(directory_path):
    if unreal.EditorAssetLibrary.does_directory_exist(directory_path):
        return
    if not unreal.EditorAssetLibrary.make_directory(directory_path):
        raise RuntimeError("failed to create directory: " + directory_path)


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


def make_key(key_name):
    key = unreal.Key()
    key.set_editor_property("key_name", key_name)
    return key


def make_swizzle_yxz(outer):
    modifier = unreal.new_object(unreal.InputModifierSwizzleAxis, outer)
    modifier.set_editor_property("order", unreal.InputAxisSwizzle.YXZ)
    return modifier


def make_negate_all(outer):
    return unreal.new_object(unreal.InputModifierNegate, outer)


def make_negate_y_only(outer):
    modifier = unreal.new_object(unreal.InputModifierNegate, outer)
    modifier.set_editor_property("x", False)
    modifier.set_editor_property("z", False)
    return modifier


def make_mapping(action, key_name, modifiers, triggers):
    mapping = unreal.EnhancedActionKeyMapping()
    mapping.set_editor_property("action", action)
    mapping.set_editor_property("key", make_key(key_name))
    mapping.set_editor_property("modifiers", modifiers)
    mapping.set_editor_property("triggers", triggers)
    return mapping


def build_combat_mappings(outer, actions):
    return [
        make_mapping(actions["move"], "W", [make_swizzle_yxz(outer)], []),
        make_mapping(actions["move"], "S", [make_swizzle_yxz(outer), make_negate_all(outer)], []),
        make_mapping(actions["move"], "A", [make_negate_all(outer)], []),
        make_mapping(actions["move"], "D", [], []),
        make_mapping(actions["look"], "Mouse2D", [make_negate_y_only(outer)], []),
        make_mapping(actions["zoom"], "MouseWheelAxis", [], []),
        make_mapping(actions["interact"], "F", [], [unreal.new_object(unreal.InputTriggerDown, outer)]),
        make_mapping(actions["pause"], "Escape", [], [unreal.new_object(unreal.InputTriggerDown, outer)]),
        make_mapping(actions["jump"], "SpaceBar", [], []),
        make_mapping(actions["dodge"], "LeftShift", [], []),
        make_mapping(actions["sprint"], "LeftControl", [], []),
        make_mapping(actions["retry"], "R", [], [unreal.new_object(unreal.InputTriggerDown, outer)]),
        make_mapping(actions["light_attack"], "LeftMouseButton", [], []),
        make_mapping(actions["heavy_attack"], "RightMouseButton", [], []),
        make_mapping(actions["block"], "Q", [], []),
        make_mapping(actions["debug_toggle"], "F1", [], [unreal.new_object(unreal.InputTriggerDown, outer)]),
    ]


def step_input():
    try:
        ensure_directory(INPUT_PATH)
        names = {
            "move": "IA_Move",
            "look": "IA_Look",
            "zoom": "IA_Zoom",
            "interact": "IA_Interact",
            "pause": "IA_Pause",
            "jump": "IA_Jump",
            "dodge": "IA_Dodge",
            "sprint": "IA_Sprint",
            "retry": "IA_Retry",
            "light_attack": "IA_LightAttack",
            "heavy_attack": "IA_HeavyAttack",
            "block": "IA_Block",
        }
        actions = {}
        for action_key, asset_name in names.items():
            asset = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/" + asset_name)
            if asset is None:
                raise RuntimeError("missing input action: " + asset_name)
            actions[action_key] = asset
        debug_action = ensure_asset("IA_DebugToggle", INPUT_PATH, unreal.InputAction)
        debug_action.set_editor_property("value_type", unreal.InputActionValueType.BOOLEAN)
        save_asset_checked(debug_action)
        actions["debug_toggle"] = debug_action
        imc = ensure_asset("IMC_Combat", INPUT_PATH, unreal.InputMappingContext)
        data = imc.get_editor_property("default_key_mappings")
        data.set_editor_property("mappings", build_combat_mappings(imc, actions))
        imc.set_editor_property("default_key_mappings", data)
        save_asset_checked(imc)
        record_ok("IMC_Combat rebuilt with debug toggle F1")
        return actions
    except Exception as error:
        record_fail("input actions and IMC_Combat", error)
        return {}


def load_parent_class(script_path):
    parent_class = unreal.load_class(None, script_path)
    if parent_class is None:
        raise RuntimeError("parent class not found: " + script_path)
    return parent_class


def ensure_blueprint(asset_path, parent_class):
    bp = None
    if unreal.EditorAssetLibrary.does_asset_exist(asset_path):
        bp = unreal.EditorAssetLibrary.load_asset(asset_path)
    if bp is None:
        bp = unreal.BlueprintEditorLibrary.create_blueprint_asset_with_parent(asset_path, parent_class)
        if bp is None:
            raise RuntimeError("create blueprint returned None: " + asset_path)
    else:
        existing_parent = unreal.BlueprintEditorLibrary.get_blueprint_parent_class(bp)
        if existing_parent is None or existing_parent.get_path_name() != parent_class.get_path_name():
            unreal.BlueprintEditorLibrary.reparent_blueprint(bp, parent_class)
    if not unreal.BlueprintEditorLibrary.compile_blueprint(bp):
        raise RuntimeError("compile_blueprint returned False: " + asset_path)
    return bp


def step_blueprints(actions):
    try:
        ensure_directory(BLUEPRINT_PATH)
        ensure_directory(UI_PATH)
        bp_char = ensure_blueprint(
            BLUEPRINT_PATH + "/BP_PlayerCharacter",
            load_parent_class(MODULE_PATH + ".XunPlayerCharacter"),
        )
        cdo_char = unreal.get_default_object(bp_char.generated_class())
        if "debug_toggle" in actions:
            cdo_char.set_editor_property("debug_toggle_action", actions["debug_toggle"])
        unreal.BlueprintEditorLibrary.compile_blueprint(bp_char)
        save_asset_checked(bp_char)
        record_ok("BP_PlayerCharacter debug toggle action bound")
        bp_hud = ensure_blueprint(UI_PATH + "/BP_XunHUD", load_parent_class(MODULE_PATH + ".XunCombatHUD"))
        save_asset_checked(bp_hud)
        bp_gm = ensure_blueprint(
            BLUEPRINT_PATH + "/BP_TestGameMode",
            load_parent_class(MODULE_PATH + ".XunMovementTestGameMode"),
        )
        cdo_gm = unreal.get_default_object(bp_gm.generated_class())
        cdo_gm.set_editor_property("hud_class", bp_hud.generated_class())
        unreal.BlueprintEditorLibrary.compile_blueprint(bp_gm)
        save_asset_checked(bp_gm)
        record_ok("BP_XunHUD created and wired to BP_TestGameMode")
    except Exception as error:
        record_fail("hud blueprint wiring", error)


def load_row_struct(struct_name):
    struct_path = MODULE_PATH + "." + struct_name
    row_struct = unreal.load_object(None, struct_path)
    if row_struct is None:
        raise RuntimeError("row struct not found: " + struct_path)
    return row_struct, struct_path


def import_single_entry(csv_name, asset_name, struct_name):
    csv_path = CSV_DIR + "/" + csv_name
    asset_path = DATA_PATH + "/" + asset_name
    if not os.path.isfile(csv_path):
        raise RuntimeError("CSV not found: " + csv_path)
    row_struct, struct_path = load_row_struct(struct_name)
    if not unreal.EditorAssetLibrary.does_asset_exist(asset_path):
        factory = unreal.DataTableFactory()
        factory.set_editor_property("struct", row_struct)
        unreal.AssetToolsHelpers.get_asset_tools().create_asset(asset_name, DATA_PATH, unreal.DataTable, factory)
    factory = unreal.CSVImportFactory()
    settings = factory.automated_import_settings
    settings.import_row_struct = row_struct
    factory.automated_import_settings = settings
    task = unreal.AssetImportTask()
    task.filename = csv_path
    task.destination_path = DATA_PATH
    task.destination_name = asset_name
    task.replace_existing = True
    task.replace_existing_settings = True
    task.automated = True
    task.save = True
    task.factory = factory
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    table = unreal.EditorAssetLibrary.load_asset(asset_path)
    if table is None:
        raise RuntimeError("DataTable missing after import: " + asset_path)
    rows = unreal.DataTableFunctionLibrary.get_data_table_row_names(table)
    unreal.EditorAssetLibrary.save_asset(asset_path, False)
    names = sorted([str(item) for item in rows])
    unreal.log("PROBE " + asset_name + " rows=" + str(len(names)))
    if len(names) <= 0:
        raise RuntimeError(asset_name + " imported with 0 rows")
    return names


def step_datatables():
    try:
        ensure_directory(DATA_PATH)
        imported = {}
        for csv_name, asset_name, struct_name in IMPORT_ENTRIES:
            names = import_single_entry(csv_name, asset_name, struct_name)
            imported[asset_name] = names
            record_ok(asset_name + " imported rows=" + str(len(names)))
        token_rows = imported.get("DT_UIStyleTokens", [])
        for required in ("HUD_BarWidth", "HUD_EnemyBarWidth", "Float_MaxConcurrent", "HUD_LowHPFrameWidth", "HUD_EnemyDelayHold"):
            if required not in token_rows:
                raise RuntimeError("DT_UIStyleTokens missing row: " + required)
    except Exception as error:
        record_fail("datatable import", error)


def get_editor_world():
    editor = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    if editor is None:
        raise RuntimeError("UnrealEditorSubsystem unavailable")
    return editor.get_editor_world()


def load_level_checked(level_path):
    level_editor = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if level_editor is None:
        raise RuntimeError("LevelEditorSubsystem unavailable")
    if not unreal.EditorAssetLibrary.does_asset_exist(level_path):
        raise RuntimeError("level missing: " + level_path)
    loaded = False
    try:
        loaded = bool(level_editor.load_level(level_path, unreal.LevelEditorUnsavedChangesPolicy.DISCARD))
    except Exception as error:
        unreal.log_warning("SETUP WARNING: load_level failed: " + str(error))
    if not loaded:
        raise RuntimeError("load_level returned False for " + level_path)
    world = get_editor_world()
    if world is None or level_path.split("/")[-1] not in world.get_path_name():
        raise RuntimeError("expected level not loaded: " + level_path)
    return world


def probe_level(level_path, expected_gamemode_token):
    world = load_level_checked(level_path)
    world_settings = unreal.GameplayStatics.get_actor_of_class(world, unreal.WorldSettings)
    game_mode = world_settings.get_editor_property("default_game_mode")
    game_mode_path = game_mode.get_path_name() if game_mode else "None"
    eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    actor_count = len(list(eas.get_all_level_actors()))
    unreal.log("PROBE LEVEL " + level_path + " gamemode=" + game_mode_path + " actors=" + str(actor_count))
    if expected_gamemode_token not in game_mode_path:
        raise RuntimeError(level_path + " unexpected game mode: " + game_mode_path)


def step_level_probe():
    try:
        probe_level(TEST_LEVEL, "BP_TestGameMode")
        probe_level(PROLOGUE_LEVEL, "BP_GameMode")
        record_ok("level probes passed for test and prologue")
    except Exception as error:
        record_fail("level probes", error)


def probe_assets():
    try:
        imc = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IMC_Combat")
        if imc is None:
            raise RuntimeError("IMC_Combat missing")
        data = imc.get_editor_property("default_key_mappings")
        action_names = []
        for mapping in data.get_editor_property("mappings"):
            action = mapping.get_editor_property("action")
            key = mapping.get_editor_property("key")
            action_name = action.get_name() if action is not None else "None"
            key_name = str(key.get_editor_property("key_name"))
            action_names.append(action_name)
            unreal.log("PROBE IMC_COMBAT " + action_name + " key=" + key_name)
        if "IA_DebugToggle" not in action_names:
            raise RuntimeError("IMC_Combat missing IA_DebugToggle")
        record_ok("probe IMC_Combat mappings=" + str(len(action_names)))
    except Exception as error:
        record_fail("probe IMC_Combat", error)
    try:
        bp_hud = unreal.EditorAssetLibrary.load_asset(UI_PATH + "/BP_XunHUD")
        if bp_hud is None:
            raise RuntimeError("BP_XunHUD missing")
        hud_parent = unreal.BlueprintEditorLibrary.get_blueprint_parent_class(bp_hud)
        hud_parent_path = hud_parent.get_path_name() if hud_parent else "None"
        unreal.log("PROBE HUD parent=" + hud_parent_path)
        if "XunCombatHUD" not in hud_parent_path:
            raise RuntimeError("BP_XunHUD parent mismatch: " + hud_parent_path)
        bp_gm = unreal.EditorAssetLibrary.load_asset(BLUEPRINT_PATH + "/BP_TestGameMode")
        cdo_gm = unreal.get_default_object(bp_gm.generated_class())
        hud_class = cdo_gm.get_editor_property("hud_class")
        hud_class_path = hud_class.get_path_name() if hud_class else "None"
        unreal.log("PROBE GAMEMODE hud_class=" + hud_class_path)
        if "BP_XunHUD" not in hud_class_path:
            raise RuntimeError("BP_TestGameMode hud_class mismatch: " + hud_class_path)
        record_ok("probe HUD blueprint and game mode wiring")
    except Exception as error:
        record_fail("probe HUD blueprint", error)
    try:
        bp_char = unreal.EditorAssetLibrary.load_asset(BLUEPRINT_PATH + "/BP_PlayerCharacter")
        cdo = unreal.get_default_object(bp_char.generated_class())
        debug_action = cdo.get_editor_property("debug_toggle_action")
        unreal.log("PROBE ACTIONS debug=" + str(debug_action.get_name() if debug_action else None))
        if debug_action is None:
            raise RuntimeError("debug toggle action missing on BP CDO")
        record_ok("probe player debug toggle action")
    except Exception as error:
        record_fail("probe player debug toggle action", error)


def finalize():
    unreal.log("SETUP SUMMARY: success=" + str(len(SUCCESS_ITEMS)) + " failed=" + str(len(FAILURE_ITEMS)))
    for item in SUCCESS_ITEMS:
        unreal.log("SETUP SUMMARY OK: " + item)
    for item in FAILURE_ITEMS:
        unreal.log_error("SETUP SUMMARY FAILED: " + item)
    if FAILURE_ITEMS:
        raise RuntimeError("setup_m3_hud finished with " + str(len(FAILURE_ITEMS)) + " failed item(s)")


def main():
    try:
        actions = step_input()
        if actions:
            step_blueprints(actions)
        step_datatables()
        step_level_probe()
        probe_assets()
    except Exception as error:
        record_fail("unexpected top level error", error)
    finalize()


main()
