# 阶段：M2 第 2 轮战斗闭环，配置战斗输入、数据表与木桩。
import os
import unreal

INPUT_PATH = "/Game/Input"
BLUEPRINT_PATH = "/Game/Blueprints"
DATA_PATH = "/Game/Data"
CSV_DIR = "D:/XunProject/Docs/CSV"
LEVEL_PATH = "/Game/L_Test_M2_Movement"
MODULE_PATH = "/Script/XunGame"
DUMMY_CLASS_PATH = "/Script/XunGame.XunTrainingDummy"

IMPORT_ENTRIES = [
    ("combat_moves_config.csv", "DT_CombatMoves", "CombatMoveRow"),
    ("monsters_ch1.csv", "DT_Monsters", "MonsterRow"),
]

DUMMY_ENTRIES = [
    ("M2_Dummy_Pure", -300.0, -600.0, 55.0, False),
    ("M2_Dummy_Block", 300.0, -600.0, 55.0, True),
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
    ]


def ensure_input_action(asset_name, value_type):
    action = ensure_asset(asset_name, INPUT_PATH, unreal.InputAction)
    action.set_editor_property("value_type", value_type)
    save_asset_checked(action)
    return action


def step_input():
    try:
        ensure_directory(INPUT_PATH)
        actions = {
            "move": unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Move"),
            "look": unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Look"),
            "zoom": unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Zoom"),
            "interact": unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Interact"),
            "pause": unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Pause"),
            "jump": unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Jump"),
            "dodge": unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Dodge"),
            "sprint": unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Sprint"),
            "retry": unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Retry"),
        }
        actions["light_attack"] = ensure_input_action("IA_LightAttack", unreal.InputActionValueType.BOOLEAN)
        actions["heavy_attack"] = ensure_input_action("IA_HeavyAttack", unreal.InputActionValueType.BOOLEAN)
        actions["block"] = ensure_input_action("IA_Block", unreal.InputActionValueType.BOOLEAN)
        missing = [name for name, asset in actions.items() if asset is None]
        if missing:
            raise RuntimeError("missing input actions: " + str(missing))
        imc = ensure_asset("IMC_Combat", INPUT_PATH, unreal.InputMappingContext)
        data = imc.get_editor_property("default_key_mappings")
        data.set_editor_property("mappings", build_combat_mappings(imc, actions))
        imc.set_editor_property("default_key_mappings", data)
        save_asset_checked(imc)
        record_ok("IMC_Combat rebuilt with light/heavy/block")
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
        bp_char = ensure_blueprint(
            BLUEPRINT_PATH + "/BP_PlayerCharacter",
            load_parent_class(MODULE_PATH + ".XunPlayerCharacter"),
        )
        cdo_char = unreal.get_default_object(bp_char.generated_class())
        cdo_char.set_editor_property("light_attack_action", actions["light_attack"])
        cdo_char.set_editor_property("heavy_attack_action", actions["heavy_attack"])
        cdo_char.set_editor_property("block_action", actions["block"])
        unreal.BlueprintEditorLibrary.compile_blueprint(bp_char)
        save_asset_checked(bp_char)
        record_ok("BP_PlayerCharacter combat actions bound")
    except Exception as error:
        record_fail("BP_PlayerCharacter combat actions", error)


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
    unreal.log("PROBE " + asset_name + " rows=" + str(len(names)) + " names=" + str(names))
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
        combat_rows = imported.get("DT_CombatMoves", [])
        for required in ("Light1", "Light2", "Light3", "Heavy", "Block", "DummyTelegraph", "DummyProfile"):
            if required not in combat_rows:
                raise RuntimeError("DT_CombatMoves missing row: " + required)
    except Exception as error:
        record_fail("datatable import", error)


def get_editor_world():
    editor = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    if editor is None:
        raise RuntimeError("UnrealEditorSubsystem unavailable")
    return editor.get_editor_world()


def save_current_level_checked():
    level_editor = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if level_editor is None or not level_editor.save_current_level():
        raise RuntimeError("save_current_level returned False")


def ensure_test_level():
    level_editor = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if level_editor is None:
        raise RuntimeError("LevelEditorSubsystem unavailable")
    if not unreal.EditorAssetLibrary.does_asset_exist(LEVEL_PATH):
        raise RuntimeError("test level missing: " + LEVEL_PATH)
    loaded = False
    try:
        loaded = bool(level_editor.load_level(LEVEL_PATH, unreal.LevelEditorUnsavedChangesPolicy.DISCARD))
    except Exception as error:
        unreal.log_warning("SETUP WARNING: load_level failed: " + str(error))
    if not loaded:
        raise RuntimeError("load_level returned False for " + LEVEL_PATH)
    world = get_editor_world()
    if world is None or "L_Test_M2_Movement" not in world.get_path_name():
        raise RuntimeError("expected test level not loaded")
    return world


def find_actor_by_label(eas, label):
    for actor in list(eas.get_all_level_actors()):
        if str(actor.get_actor_label()) == label:
            return actor
    return None


def upsert_dummy(eas, dummy_class, label, location, periodic_attack):
    actor = find_actor_by_label(eas, label)
    if actor is None:
        actor = eas.spawn_actor_from_class(dummy_class, location, unreal.Rotator(0.0, 0.0, 0.0))
        if actor is None:
            raise RuntimeError("dummy spawn failed: " + label)
        actor.set_actor_label(label)
    actor.set_folder_path("M2Combat")
    actor.set_actor_location(location, False, False)
    actor.set_editor_property("monster_row_name", "Monster_Default")
    actor.set_editor_property("telegraph_row_name", "DummyTelegraph")
    actor.set_editor_property("dummy_profile_row_name", "DummyProfile")
    actor.set_editor_property("enable_periodic_attack", bool(periodic_attack))
    unreal.log("PROBE DUMMY " + label + " loc=" + str(actor.get_actor_location()) + " periodic=" + str(periodic_attack))
    return actor


def step_level_dummies():
    try:
        ensure_test_level()
        eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        if eas is None:
            raise RuntimeError("EditorActorSubsystem unavailable")
        dummy_class = load_parent_class(DUMMY_CLASS_PATH)
        for label, x, y, z, periodic in DUMMY_ENTRIES:
            upsert_dummy(eas, dummy_class, label, unreal.Vector(x, y, z), periodic)
        save_current_level_checked()
        record_ok("training dummies placed and level saved")
    except Exception as error:
        record_fail("training dummies", error)


def probe_assets():
    try:
        imc = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IMC_Combat")
        if imc is None:
            raise RuntimeError("IMC_Combat missing")
        data = imc.get_editor_property("default_key_mappings")
        count = 0
        action_names = []
        for mapping in data.get_editor_property("mappings"):
            action = mapping.get_editor_property("action")
            action_name = action.get_name() if action is not None else "None"
            key = mapping.get_editor_property("key")
            key_name = str(key.get_editor_property("key_name"))
            action_names.append(action_name)
            unreal.log("PROBE IMC_COMBAT " + action_name + " key=" + key_name)
            count += 1
        if count < 15:
            raise RuntimeError("IMC_Combat mapping count too low: " + str(count))
        for required in ("IA_LightAttack", "IA_HeavyAttack", "IA_Block"):
            if required not in action_names:
                raise RuntimeError("IMC_Combat missing action: " + required)
        record_ok("probe IMC_Combat mappings=" + str(count))
    except Exception as error:
        record_fail("probe IMC_Combat", error)
    try:
        bp_char = unreal.EditorAssetLibrary.load_asset(BLUEPRINT_PATH + "/BP_PlayerCharacter")
        cdo = unreal.get_default_object(bp_char.generated_class())
        light_action = cdo.get_editor_property("light_attack_action")
        block_action = cdo.get_editor_property("block_action")
        unreal.log("PROBE ACTIONS light=" + str(light_action.get_name() if light_action else None) + " block=" + str(block_action.get_name() if block_action else None))
        if light_action is None or block_action is None:
            raise RuntimeError("combat actions missing on BP CDO")
        record_ok("probe player combat actions")
    except Exception as error:
        record_fail("probe player combat actions", error)
    try:
        world = get_editor_world()
        eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        labels = []
        for actor in list(eas.get_all_level_actors()):
            labels.append(str(actor.get_actor_label()))
        unreal.log("PROBE LEVEL " + LEVEL_PATH + " actors=" + str(len(labels)) + " labels=" + str(sorted(labels)))
        for label, _x, _y, _z, _periodic in DUMMY_ENTRIES:
            if label not in labels:
                raise RuntimeError("dummy missing in level: " + label)
        record_ok("probe test level dummies")
    except Exception as error:
        record_fail("probe test level dummies", error)


def finalize():
    unreal.log("SETUP SUMMARY: success=" + str(len(SUCCESS_ITEMS)) + " failed=" + str(len(FAILURE_ITEMS)))
    for item in SUCCESS_ITEMS:
        unreal.log("SETUP SUMMARY OK: " + item)
    for item in FAILURE_ITEMS:
        unreal.log_error("SETUP SUMMARY FAILED: " + item)
    if FAILURE_ITEMS:
        raise RuntimeError("setup_m2_combat finished with " + str(len(FAILURE_ITEMS)) + " failed item(s)")


def main():
    try:
        actions = step_input()
        if actions:
            step_blueprints(actions)
        step_datatables()
        step_level_dummies()
        probe_assets()
    except Exception as error:
        record_fail("unexpected top level error", error)
    finalize()


main()
