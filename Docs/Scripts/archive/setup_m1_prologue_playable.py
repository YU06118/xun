# 阶段：M1 序章可玩化，创建输入、蓝图、交互点与关卡配置。
import unreal

LEVEL_PATH = "/Game/L_Ch01_Prologue"
INPUT_PATH = "/Game/Input"
BLUEPRINT_PATH = "/Game/Blueprints"
INTERACT_FOLDER = "PrologueBlockout/04_InteractPoints"

INTERACT_POINTS = [
    ("IP_NoticeBoard", 6250.0, 520.0, 0.0, "None"),
    ("IP_OldTree", 5500.0, -320.0, 0.0, "None"),
    ("IP_FieldDummyA", 8400.0, -1500.0, 28.0, "Monster_Ch1_FieldDummyA"),
    ("IP_ZaojiPool", 9600.0, -540.0, 0.0, "None"),
    ("IP_ShrineApproach", 10950.0, 0.0, 112.0, "None"),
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


def build_shared_mappings(outer, ia_move, ia_look, ia_zoom, ia_interact, ia_pause):
    mappings = []
    mappings.append(make_mapping(ia_move, "W", [make_swizzle_yxz(outer)], []))
    mappings.append(make_mapping(ia_move, "S", [make_swizzle_yxz(outer), make_negate_all(outer)], []))
    mappings.append(make_mapping(ia_move, "A", [make_negate_all(outer)], []))
    mappings.append(make_mapping(ia_move, "D", [], []))
    mappings.append(make_mapping(ia_look, "Mouse2D", [make_negate_y_only(outer)], []))
    mappings.append(make_mapping(ia_zoom, "MouseWheelAxis", [], []))
    mappings.append(make_mapping(ia_interact, "F", [], [unreal.new_object(unreal.InputTriggerDown, outer)]))
    mappings.append(make_mapping(ia_pause, "Escape", [], [unreal.new_object(unreal.InputTriggerDown, outer)]))
    return mappings


def step_input():
    try:
        ensure_directory(INPUT_PATH)
        ia_move = ensure_asset("IA_Move", INPUT_PATH, unreal.InputAction)
        ia_move.set_editor_property("value_type", unreal.InputActionValueType.AXIS2D)
        ia_look = ensure_asset("IA_Look", INPUT_PATH, unreal.InputAction)
        ia_look.set_editor_property("value_type", unreal.InputActionValueType.AXIS2D)
        ia_zoom = ensure_asset("IA_Zoom", INPUT_PATH, unreal.InputAction)
        ia_zoom.set_editor_property("value_type", unreal.InputActionValueType.AXIS1D)
        ia_interact = ensure_asset("IA_Interact", INPUT_PATH, unreal.InputAction)
        ia_interact.set_editor_property("value_type", unreal.InputActionValueType.BOOLEAN)
        ia_pause = ensure_asset("IA_Pause", INPUT_PATH, unreal.InputAction)
        ia_pause.set_editor_property("value_type", unreal.InputActionValueType.BOOLEAN)
        for asset in (ia_move, ia_look, ia_zoom, ia_interact, ia_pause):
            save_asset_checked(asset)
        for imc_name in ("IMC_Prologue", "IMC_Default"):
            imc = ensure_asset(imc_name, INPUT_PATH, unreal.InputMappingContext)
            data = imc.get_editor_property("default_key_mappings")
            data.set_editor_property(
                "mappings",
                build_shared_mappings(imc, ia_move, ia_look, ia_zoom, ia_interact, ia_pause),
            )
            imc.set_editor_property("default_key_mappings", data)
            save_asset_checked(imc)
        record_ok("input actions and mapping contexts")
    except Exception as error:
        record_fail("input actions and mapping contexts", error)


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
    abp = unreal.EditorAssetLibrary.load_asset("/Game/Characters/Mannequins/Anims/Unarmed/ABP_Unarmed")
    if abp is not None:
        mesh.set_editor_property("anim_class", abp.generated_class())
    return True


def step_blueprints():
    try:
        ensure_directory(BLUEPRINT_PATH)
        bp_char = ensure_blueprint(
            BLUEPRINT_PATH + "/BP_PlayerCharacter",
            load_parent_class("/Script/XunGame.XunPlayerCharacter"),
        )
        bp_ctrl = ensure_blueprint(
            BLUEPRINT_PATH + "/BP_PlayerController",
            load_parent_class("/Script/XunGame.XunPlayerController"),
        )
        bp_gm = ensure_blueprint(
            BLUEPRINT_PATH + "/BP_GameMode",
            load_parent_class("/Script/XunGame.XunGameMode"),
        )
        ia_move = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Move")
        ia_look = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Look")
        ia_zoom = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Zoom")
        ia_interact = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IA_Interact")
        imc_prologue = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IMC_Prologue")
        imc_default = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IMC_Default")
        required = (ia_move, ia_look, ia_zoom, ia_interact, imc_prologue, imc_default)
        if any(item is None for item in required):
            raise RuntimeError("required input assets missing")
        cdo_char = unreal.get_default_object(bp_char.generated_class())
        cdo_char.set_editor_property("move_action", ia_move)
        cdo_char.set_editor_property("look_action", ia_look)
        cdo_char.set_editor_property("zoom_action", ia_zoom)
        cdo_char.set_editor_property("interact_action", ia_interact)
        cdo_char.set_editor_property("initial_realm_row_name", "Realm_Yizhuo")
        mesh_ok = apply_placeholder_mesh(cdo_char)
        cdo_ctrl = unreal.get_default_object(bp_ctrl.generated_class())
        cdo_ctrl.set_editor_property("prologue_mapping_context", imc_prologue)
        cdo_ctrl.set_editor_property("default_mapping_context", imc_default)
        cdo_gm = unreal.get_default_object(bp_gm.generated_class())
        cdo_gm.set_editor_property("default_pawn_class", bp_char.generated_class())
        cdo_gm.set_editor_property("player_controller_class", bp_ctrl.generated_class())
        for bp in (bp_char, bp_ctrl, bp_gm):
            save_asset_checked(bp)
        record_ok("blueprints with defaults")
        if mesh_ok:
            record_ok("placeholder mannequin mesh")
        else:
            unreal.log_warning("SETUP SKIPPED: placeholder mannequin mesh not available")
    except Exception as error:
        record_fail("blueprints with defaults", error)


def get_editor_world():
    editor = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    if editor is None:
        raise RuntimeError("UnrealEditorSubsystem unavailable")
    return editor.get_editor_world()


def save_current_level_checked():
    level_editor = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if level_editor is None or not level_editor.save_current_level():
        raise RuntimeError("save_current_level returned False")


def ensure_level_world():
    level_editor = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    loaded = False
    try:
        loaded = bool(level_editor.load_level(LEVEL_PATH, unreal.LevelEditorUnsavedChangesPolicy.SAVE))
    except Exception as error:
        unreal.log_warning(
            "SETUP WARNING: load_level with SAVE policy failed, retrying with DISCARD: " + str(error)
        )
    if not loaded:
        loaded = bool(level_editor.load_level(LEVEL_PATH, unreal.LevelEditorUnsavedChangesPolicy.DISCARD))
    if not loaded:
        raise RuntimeError("load_level returned False for " + LEVEL_PATH)
    world = get_editor_world()
    if world is None or LEVEL_PATH not in world.get_path_name():
        raise RuntimeError("expected level not loaded")
    return world


def step_level_game_mode():
    try:
        world = ensure_level_world()
        bp_gm = unreal.EditorAssetLibrary.load_asset(BLUEPRINT_PATH + "/BP_GameMode")
        if bp_gm is None:
            raise RuntimeError("BP_GameMode asset missing")
        world_settings = unreal.GameplayStatics.get_actor_of_class(world, unreal.WorldSettings)
        if world_settings is None:
            raise RuntimeError("WorldSettings actor not found")
        world_settings.set_editor_property("default_game_mode", bp_gm.generated_class())
        save_current_level_checked()
        record_ok("level default game mode set and saved")
    except Exception as error:
        record_fail("level default game mode", error)


def find_actors_by_label(eas, label):
    matches = []
    for actor in list(eas.get_all_level_actors()):
        if str(actor.get_actor_label()) == label and str(actor.get_folder_path()) == INTERACT_FOLDER:
            matches.append(actor)
    return matches


def upsert_interact_point(eas, comp_class, name, location, monster_row):
    matches = find_actors_by_label(eas, name)
    if matches:
        actor = matches[0]
        for extra in matches[1:]:
            eas.destroy_actor(extra)
        actor.set_actor_location(location, False, False)
    else:
        actor = eas.spawn_actor_from_class(unreal.StaticMeshActor, location, unreal.Rotator(0.0, 0.0, 0.0))
        if actor is None:
            raise RuntimeError("spawn_actor_from_class returned None")
        actor.set_actor_label(name)
    actor.set_folder_path(INTERACT_FOLDER)
    actor.set_actor_location(location, False, False)
    comps = actor.get_components_by_class(comp_class)
    if comps:
        comp = comps[0]
    else:
        sub = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem)
        handles = sub.k2_gather_subobject_data_for_instance(actor)
        if not handles:
            raise RuntimeError("no subobject handles available")
        params = unreal.AddNewSubobjectParams()
        params.set_editor_property("parent_handle", handles[0])
        params.set_editor_property("new_class", comp_class)
        sub.add_new_subobject(params)
        comps = actor.get_components_by_class(comp_class)
        if not comps:
            raise RuntimeError("interactable component missing after add")
        comp = comps[0]
    root = actor.root_component
    if root is not None:
        try:
            comp.attach_to_component(root, "", unreal.AttachmentRule.KEEP_WORLD, unreal.AttachmentRule.KEEP_WORLD, unreal.AttachmentRule.KEEP_WORLD, False)
        except Exception as error:
            unreal.log_warning("SETUP WARNING: attach failed for " + name + ": " + str(error))
    comp.set_editor_property("relative_location", unreal.Vector(0.0, 0.0, 0.0))
    comp.set_editor_property("interact_point_id", name)
    comp.set_editor_property("linked_monster_row_name", monster_row)
    unreal.log("PROBE POINT " + name + " actor=" + str(actor.get_actor_location()) + " comp=" + str(comp.get_world_location()))


def step_interact_points():
    try:
        world = get_editor_world()
        if world is None or LEVEL_PATH not in world.get_path_name():
            ensure_level_world()
        eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        comp_class = unreal.load_class(None, "/Script/XunGame.XunInteractableComponent")
        if comp_class is None:
            raise RuntimeError("XunInteractableComponent class not found")
        for name, x, y, z, monster_row in INTERACT_POINTS:
            try:
                upsert_interact_point(eas, comp_class, name, unreal.Vector(x, y, z), monster_row)
                record_ok("interact point " + name)
            except Exception as error:
                record_fail("interact point " + name, error)
        save_current_level_checked()
        record_ok("interact points level saved")
    except Exception as error:
        record_fail("interact points level save", error)


def probe_assets():
    try:
        dt = unreal.EditorAssetLibrary.load_asset("/Game/Data/DT_InteractPoints")
        if dt is None:
            raise RuntimeError("DT_InteractPoints missing")
        names = unreal.DataTableFunctionLibrary.get_data_table_row_names(dt)
        name_set = set(str(item) for item in names)
        unreal.log("PROBE DT rows=" + str(len(name_set)) + " names=" + str(sorted(name_set)))
        for name, _x, _y, _z, _monster in INTERACT_POINTS:
            exists = name in name_set
            unreal.log("PROBE ROW " + name + " exists=" + str(exists))
            if not exists:
                record_fail("probe row " + name, "row missing")
    except Exception as error:
        record_fail("probe interact rows", error)
    try:
        imc = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/IMC_Prologue")
        if imc is None:
            raise RuntimeError("IMC_Prologue missing")
        data = imc.get_editor_property("default_key_mappings")
        for mapping in data.get_editor_property("mappings"):
            action = mapping.get_editor_property("action")
            action_name = action.get_name() if action is not None else "None"
            key = mapping.get_editor_property("key")
            key_name = str(key.get_editor_property("key_name"))
            unreal.log("PROBE IMC " + action_name + " key=" + key_name)
        record_ok("probe interact rows and IMC")
    except Exception as error:
        record_fail("probe IMC", error)


def finalize():
    unreal.log("SETUP SUMMARY: success=" + str(len(SUCCESS_ITEMS)) + " failed=" + str(len(FAILURE_ITEMS)))
    for item in SUCCESS_ITEMS:
        unreal.log("SETUP SUMMARY OK: " + item)
    for item in FAILURE_ITEMS:
        unreal.log_error("SETUP SUMMARY FAILED: " + item)
    if FAILURE_ITEMS:
        raise RuntimeError("setup_m1_prologue_playable finished with " + str(len(FAILURE_ITEMS)) + " failed item(s)")


def main():
    try:
        step_input()
        step_blueprints()
        step_level_game_mode()
        step_interact_points()
        probe_assets()
    except Exception as error:
        record_fail("unexpected top level error", error)
    finalize()


main()
