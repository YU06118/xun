# 阶段：M2 第 1 轮基础移动，配置移动输入、动画与测试关卡。
import os
import unreal

INPUT_PATH = "/Game/Input"
BLUEPRINT_PATH = "/Game/Blueprints"
DATA_PATH = "/Game/Data"
CSV_PATH = "D:/XunProject/Docs/CSV/movement_combat_config.csv"
LEVEL_PATH = "/Game/L_Test_M2_Movement"
ANIM_BP_PATH = "/Game/Characters/Mannequins/Anims/Unarmed/ABP_Unarmed"
MODULE_PATH = "/Script/XunGame"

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


def build_mappings(outer, actions, include_movement_extras):
    mappings = [
        make_mapping(actions["move"], "W", [make_swizzle_yxz(outer)], []),
        make_mapping(actions["move"], "S", [make_swizzle_yxz(outer), make_negate_all(outer)], []),
        make_mapping(actions["move"], "A", [make_negate_all(outer)], []),
        make_mapping(actions["move"], "D", [], []),
        make_mapping(actions["look"], "Mouse2D", [make_negate_y_only(outer)], []),
        make_mapping(actions["zoom"], "MouseWheelAxis", [], []),
        make_mapping(actions["interact"], "F", [], [unreal.new_object(unreal.InputTriggerDown, outer)]),
        make_mapping(actions["pause"], "Escape", [], [unreal.new_object(unreal.InputTriggerDown, outer)]),
    ]
    if include_movement_extras:
        mappings.append(make_mapping(actions["jump"], "SpaceBar", [], []))
        mappings.append(make_mapping(actions["dodge"], "LeftShift", [], []))
        mappings.append(make_mapping(actions["sprint"], "LeftControl", [], []))
        mappings.append(make_mapping(actions["retry"], "R", [], [unreal.new_object(unreal.InputTriggerDown, outer)]))
    return mappings


def ensure_input_action(asset_name, value_type):
    action = ensure_asset(asset_name, INPUT_PATH, unreal.InputAction)
    action.set_editor_property("value_type", value_type)
    save_asset_checked(action)
    return action


def step_input():
    try:
        ensure_directory(INPUT_PATH)
        actions = {
            "move": ensure_input_action("IA_Move", unreal.InputActionValueType.AXIS2D),
            "look": ensure_input_action("IA_Look", unreal.InputActionValueType.AXIS2D),
            "zoom": ensure_input_action("IA_Zoom", unreal.InputActionValueType.AXIS1D),
            "interact": ensure_input_action("IA_Interact", unreal.InputActionValueType.BOOLEAN),
            "pause": ensure_input_action("IA_Pause", unreal.InputActionValueType.BOOLEAN),
            "jump": ensure_input_action("IA_Jump", unreal.InputActionValueType.BOOLEAN),
            "dodge": ensure_input_action("IA_Dodge", unreal.InputActionValueType.BOOLEAN),
            "sprint": ensure_input_action("IA_Sprint", unreal.InputActionValueType.BOOLEAN),
            "retry": ensure_input_action("IA_Retry", unreal.InputActionValueType.BOOLEAN),
        }
        for imc_name, with_extras in (("IMC_Prologue", False), ("IMC_Default", False), ("IMC_Combat", True)):
            imc = ensure_asset(imc_name, INPUT_PATH, unreal.InputMappingContext)
            data = imc.get_editor_property("default_key_mappings")
            data.set_editor_property("mappings", build_mappings(imc, actions, with_extras))
            imc.set_editor_property("default_key_mappings", data)
            save_asset_checked(imc)
        record_ok("input actions and mapping contexts including IMC_Combat")
        return actions
    except Exception as error:
        record_fail("input actions and mapping contexts", error)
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


def apply_placeholder_mesh(cdo):
    try:
        mesh = cdo.get_editor_property("mesh")
    except Exception:
        return False
    if mesh is None:
        return False
    sk = None
    for candidate in (
        "/Game/Characters/Mannequins/Meshes/SKM_Manny_Simple",
        "/Game/Characters/Mannequins/Meshes/SKM_Quinn_Simple",
    ):
        sk = unreal.EditorAssetLibrary.load_asset(candidate)
        if sk is not None:
            break
    if sk is None:
        return False
    mesh.set_editor_property("skeletal_mesh_asset", sk)
    mesh.set_editor_property("relative_location", unreal.Vector(0.0, 0.0, -89.0))
    mesh.set_editor_property("relative_rotation", unreal.Rotator(roll=0.0, pitch=0.0, yaw=-90.0))
    return True


def apply_anim_class(cdo, anim_bp_path):
    try:
        mesh = cdo.get_editor_property("mesh")
    except Exception:
        return False
    if mesh is None:
        return False
    anim_bp = unreal.EditorAssetLibrary.load_asset(anim_bp_path)
    if anim_bp is None:
        return False
    mesh.set_editor_property("anim_class", anim_bp.generated_class())
    return True


def step_blueprints(actions):
    try:
        ensure_directory(BLUEPRINT_PATH)
        bp_char = ensure_blueprint(
            BLUEPRINT_PATH + "/BP_PlayerCharacter",
            load_parent_class(MODULE_PATH + ".XunPlayerCharacter"),
        )
        bp_ctrl = ensure_blueprint(
            BLUEPRINT_PATH + "/BP_PlayerController",
            load_parent_class(MODULE_PATH + ".XunPlayerController"),
        )
        bp_test_gm = ensure_blueprint(
            BLUEPRINT_PATH + "/BP_TestGameMode",
            load_parent_class(MODULE_PATH + ".XunMovementTestGameMode"),
        )
        imc_combat = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IMC_Combat")
        if imc_combat is None:
            raise RuntimeError("IMC_Combat missing")
        cdo_char = unreal.get_default_object(bp_char.generated_class())
        cdo_char.set_editor_property("jump_action", actions["jump"])
        cdo_char.set_editor_property("dodge_action", actions["dodge"])
        cdo_char.set_editor_property("sprint_action", actions["sprint"])
        cdo_char.set_editor_property("retry_action", actions["retry"])
        mesh_ok = apply_placeholder_mesh(cdo_char)
        anim_ok = apply_anim_class(cdo_char, ANIM_BP_PATH)
        cdo_ctrl = unreal.get_default_object(bp_ctrl.generated_class())
        cdo_ctrl.set_editor_property("combat_mapping_context", imc_combat)
        cdo_test_gm = unreal.get_default_object(bp_test_gm.generated_class())
        cdo_test_gm.set_editor_property("default_pawn_class", bp_char.generated_class())
        cdo_test_gm.set_editor_property("player_controller_class", bp_ctrl.generated_class())
        for bp in (bp_char, bp_ctrl, bp_test_gm):
            save_asset_checked(bp)
        record_ok("blueprints with movement actions and combat mapping")
        if mesh_ok:
            record_ok("placeholder mannequin mesh")
        if anim_ok:
            record_ok("animation blueprint " + ANIM_BP_PATH)
        else:
            record_fail("animation blueprint", "load or assign failed")
        return bp_test_gm
    except Exception as error:
        record_fail("blueprints", error)
        return None


def import_movement_datatable():
    try:
        ensure_directory(DATA_PATH)
        if not os.path.isfile(CSV_PATH):
            raise RuntimeError("CSV not found: " + CSV_PATH)
        row_struct = unreal.load_object(None, MODULE_PATH + ".MovementCombatRow")
        if row_struct is None:
            raise RuntimeError("row struct not found: MovementCombatRow")
        asset_path = DATA_PATH + "/DT_MovementCombat"
        if not unreal.EditorAssetLibrary.does_asset_exist(asset_path):
            factory = unreal.DataTableFactory()
            factory.set_editor_property("struct", row_struct)
            unreal.AssetToolsHelpers.get_asset_tools().create_asset(
                "DT_MovementCombat", DATA_PATH, unreal.DataTable, factory
            )
        factory = unreal.CSVImportFactory()
        settings = factory.automated_import_settings
        settings.import_row_struct = row_struct
        factory.automated_import_settings = settings
        task = unreal.AssetImportTask()
        task.filename = CSV_PATH
        task.destination_path = DATA_PATH
        task.destination_name = "DT_MovementCombat"
        task.replace_existing = True
        task.replace_existing_settings = True
        task.automated = True
        task.save = True
        task.factory = factory
        unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
        table = unreal.EditorAssetLibrary.load_asset(asset_path)
        if table is None:
            raise RuntimeError("DT_MovementCombat missing after import")
        rows = unreal.DataTableFunctionLibrary.get_data_table_row_names(table)
        unreal.EditorAssetLibrary.save_asset(asset_path, False)
        unreal.log("PROBE DT_MovementCombat rows=" + str(len(rows)) + " names=" + str([str(item) for item in rows]))
        if len(rows) <= 0:
            raise RuntimeError("DT_MovementCombat imported with 0 rows")
        record_ok("DT_MovementCombat imported rows=" + str(len(rows)))
    except Exception as error:
        record_fail("DT_MovementCombat import", error)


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
    if unreal.EditorAssetLibrary.does_asset_exist(LEVEL_PATH):
        loaded = False
        try:
            loaded = bool(level_editor.load_level(LEVEL_PATH, unreal.LevelEditorUnsavedChangesPolicy.DISCARD))
        except Exception as error:
            unreal.log_warning("SETUP WARNING: load_level failed: " + str(error))
        if not loaded:
            raise RuntimeError("load_level returned False for " + LEVEL_PATH)
    else:
        if not level_editor.new_level(LEVEL_PATH):
            raise RuntimeError("new_level returned False for " + LEVEL_PATH)
    world = get_editor_world()
    if world is None or "L_Test_M2_Movement" not in world.get_path_name():
        raise RuntimeError("expected test level not loaded")
    return world


def find_actor_by_label(eas, label):
    for actor in list(eas.get_all_level_actors()):
        if str(actor.get_actor_label()) == label:
            return actor
    return None


def upsert_cube(eas, cube_mesh, label, location, scale):
    actor = find_actor_by_label(eas, label)
    if actor is None:
        actor = eas.spawn_actor_from_class(unreal.StaticMeshActor, location, unreal.Rotator(0.0, 0.0, 0.0))
        if actor is None:
            raise RuntimeError("spawn_actor_from_class returned None: " + label)
        actor.set_actor_label(label)
    actor.set_folder_path("M2Movement")
    actor.set_actor_location(location, False, False)
    actor.set_actor_scale3d(unreal.Vector(scale[0], scale[1], scale[2]))
    component = actor.get_component_by_class(unreal.StaticMeshComponent)
    if component is not None and cube_mesh is not None:
        component.set_editor_property("static_mesh", cube_mesh)
        component.set_editor_property("mobility", unreal.ComponentMobility.STATIC)
    unreal.log("PROBE CUBE " + label + " loc=" + str(actor.get_actor_location()) + " scale=" + str(actor.get_actor_scale3d()))
    return actor


def upsert_player_start(eas, location):
    actor = find_actor_by_label(eas, "PlayerStart_M2")
    if actor is None:
        actor = eas.spawn_actor_from_class(unreal.PlayerStart, location, unreal.Rotator(0.0, 0.0, 0.0))
        if actor is None:
            raise RuntimeError("PlayerStart spawn failed")
        actor.set_actor_label("PlayerStart_M2")
    actor.set_folder_path("M2Movement")
    actor.set_actor_location(location, False, False)
    return actor


def upsert_light(eas, light_class, label, location, rotation):
    actor = find_actor_by_label(eas, label)
    if actor is None:
        actor = eas.spawn_actor_from_class(light_class, location, rotation)
        if actor is None:
            raise RuntimeError("light spawn failed: " + label)
        actor.set_actor_label(label)
    actor.set_folder_path("M2Movement")
    actor.set_actor_location(location, False, False)
    actor.set_actor_rotation(rotation, False)
    return actor


def step_test_level(bp_test_gm):
    try:
        world = ensure_test_level()
        eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        if eas is None:
            raise RuntimeError("EditorActorSubsystem unavailable")
        cube_mesh = unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Cube")
        if cube_mesh is None:
            raise RuntimeError("Engine cube mesh missing")
        upsert_cube(eas, cube_mesh, "M2_Floor", unreal.Vector(0.0, 0.0, -10.0), (40.0, 40.0, 0.2))
        upsert_cube(eas, cube_mesh, "M2_Step_56", unreal.Vector(600.0, 0.0, 28.0), (4.0, 4.0, 0.56))
        upsert_cube(eas, cube_mesh, "M2_Platform_112", unreal.Vector(1000.0, 0.0, 56.0), (4.0, 4.0, 1.12))
        upsert_cube(eas, cube_mesh, "M2_Runway_Lane", unreal.Vector(0.0, 900.0, -9.0), (10.0, 2.0, 0.2))
        upsert_player_start(eas, unreal.Vector(-600.0, 0.0, 120.0))
        upsert_light(eas, unreal.DirectionalLight, "M2_DirectionalLight", unreal.Vector(0.0, 0.0, 1500.0), unreal.Rotator(0.0, -48.0, -35.0))
        upsert_light(eas, unreal.SkyAtmosphere, "M2_SkyAtmosphere", unreal.Vector(0.0, 0.0, 0.0), unreal.Rotator(0.0, 0.0, 0.0))
        skylight = upsert_light(eas, unreal.SkyLight, "M2_SkyLight", unreal.Vector(0.0, 0.0, 600.0), unreal.Rotator(0.0, 0.0, 0.0))
        try:
            skylight.root_component.set_mobility(unreal.ComponentMobility.MOVABLE)
            skylight_component = skylight.get_component_by_class(unreal.SkyLightComponent)
            if skylight_component is not None:
                skylight_component.set_editor_property("real_time_capture", True)
        except Exception as error:
            unreal.log_warning("SETUP WARNING: skylight tuning skipped: " + str(error))
        if bp_test_gm is not None:
            world_settings = unreal.GameplayStatics.get_actor_of_class(world, unreal.WorldSettings)
            if world_settings is None:
                raise RuntimeError("WorldSettings actor not found")
            world_settings.set_editor_property("default_game_mode", bp_test_gm.generated_class())
        save_current_level_checked()
        labels = []
        for actor in list(eas.get_all_level_actors()):
            labels.append(str(actor.get_actor_label()))
        unreal.log("PROBE LEVEL " + LEVEL_PATH + " actors=" + str(len(labels)) + " labels=" + str(sorted(labels)))
        record_ok("test level built and saved: " + LEVEL_PATH)
    except Exception as error:
        record_fail("test level build", error)


def probe_assets():
    try:
        for imc_name in ("IMC_Prologue", "IMC_Default"):
            base_imc = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/" + imc_name)
            if base_imc is None:
                raise RuntimeError(imc_name + " missing")
            base_data = base_imc.get_editor_property("default_key_mappings")
            base_count = len(base_data.get_editor_property("mappings"))
            unreal.log("PROBE " + imc_name + " mappings=" + str(base_count))
            if base_count != 8:
                raise RuntimeError(imc_name + " mapping count unexpected: " + str(base_count))
        record_ok("probe prologue and default mapping contexts untouched")
    except Exception as error:
        record_fail("probe base mapping contexts", error)
    try:
        imc = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IMC_Combat")
        if imc is None:
            raise RuntimeError("IMC_Combat missing")
        data = imc.get_editor_property("default_key_mappings")
        count = 0
        for mapping in data.get_editor_property("mappings"):
            action = mapping.get_editor_property("action")
            action_name = action.get_name() if action is not None else "None"
            key = mapping.get_editor_property("key")
            key_name = str(key.get_editor_property("key_name"))
            unreal.log("PROBE IMC_COMBAT " + action_name + " key=" + key_name)
            count += 1
        if count < 12:
            raise RuntimeError("IMC_Combat mapping count too low: " + str(count))
        record_ok("probe IMC_Combat mappings=" + str(count))
    except Exception as error:
        record_fail("probe IMC_Combat", error)
    try:
        bp_char = unreal.EditorAssetLibrary.load_asset(BLUEPRINT_PATH + "/BP_PlayerCharacter")
        cdo = unreal.get_default_object(bp_char.generated_class())
        mesh = cdo.get_editor_property("mesh")
        anim_class = mesh.get_editor_property("anim_class")
        anim_path = anim_class.get_path_name() if anim_class is not None else "None"
        unreal.log("PROBE ANIMCLASS " + anim_path)
        if "ABP_Unarmed" not in anim_path:
            raise RuntimeError("anim class not applied: " + anim_path)
        jump_action = cdo.get_editor_property("jump_action")
        dodge_action = cdo.get_editor_property("dodge_action")
        unreal.log("PROBE ACTIONS jump=" + str(jump_action.get_name() if jump_action else None) + " dodge=" + str(dodge_action.get_name() if dodge_action else None))
        record_ok("probe anim class and movement actions")
    except Exception as error:
        record_fail("probe anim class", error)
    try:
        bp_ctrl = unreal.EditorAssetLibrary.load_asset(BLUEPRINT_PATH + "/BP_PlayerController")
        cdo = unreal.get_default_object(bp_ctrl.generated_class())
        imc = cdo.get_editor_property("combat_mapping_context")
        unreal.log("PROBE CTRL combat_context=" + str(imc.get_path_name() if imc else None))
        record_ok("probe controller combat mapping")
    except Exception as error:
        record_fail("probe controller combat mapping", error)
    try:
        world = get_editor_world()
        if world is not None and "L_Test_M2_Movement" in world.get_path_name():
            world_settings = unreal.GameplayStatics.get_actor_of_class(world, unreal.WorldSettings)
            game_mode_class = world_settings.get_editor_property("default_game_mode")
            unreal.log("PROBE LEVEL GM=" + str(game_mode_class.get_path_name() if game_mode_class else None))
            record_ok("probe test level default game mode")
    except Exception as error:
        record_fail("probe test level game mode", error)


def finalize():
    unreal.log("SETUP SUMMARY: success=" + str(len(SUCCESS_ITEMS)) + " failed=" + str(len(FAILURE_ITEMS)))
    for item in SUCCESS_ITEMS:
        unreal.log("SETUP SUMMARY OK: " + item)
    for item in FAILURE_ITEMS:
        unreal.log_error("SETUP SUMMARY FAILED: " + item)
    if FAILURE_ITEMS:
        raise RuntimeError("setup_m2_movement finished with " + str(len(FAILURE_ITEMS)) + " failed item(s)")


def main():
    try:
        actions = step_input()
        bp_test_gm = None
        if actions:
            bp_test_gm = step_blueprints(actions)
        import_movement_datatable()
        step_test_level(bp_test_gm)
        probe_assets()
    except Exception as error:
        record_fail("unexpected top level error", error)
    finalize()


main()
