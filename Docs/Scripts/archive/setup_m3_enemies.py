# 阶段：M3 第 2 轮敌人与 Boss 白盒，导入招式并搭建测试关卡。
import os
import unreal

DATA_PATH = "/Game/Data"
CSV_DIR = "D:/XunProject/Docs/CSV"
LEVEL_PATH = "/Game/L_Test_M3_Enemies"
MODULE_PATH = "/Script/XunGame"
BP_GAMEMODE_PATH = "/Game/Blueprints/BP_TestGameMode"

IMPORT_ENTRIES = [
    ("combat_moves_config.csv", "DT_CombatMoves", "CombatMoveRow"),
]

ENEMY_ENTRIES = [
    ("M3_Enemy_FieldDummy", "/Script/XunGame.XunEnemyBase", 400.0, -700.0, 90.0, "Monster_Ch1_FieldDummyA", "Enemy_Melee", 25.0, 170.0, 36.0, 160.0, True, False),
    ("M3_Enemy_LotusGhost", "/Script/XunGame.XunEnemyBase", -400.0, -700.0, 90.0, "Monster_Ch1_LotusRootGhost", "Enemy_LowSweep", 30.0, 150.0, 40.0, 110.0, False, True),
]

BOSS_ENTRY = ("M3_Boss_ThousandFace", "/Script/XunGame.XunBossBase", 0.0, 1200.0, 150.0, "Boss_Ch1_ThousandFaceDummy", "Boss_Slam")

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


def load_row_struct(struct_name):
    struct_path = MODULE_PATH + "." + struct_name
    row_struct = unreal.load_object(None, struct_path)
    if row_struct is None:
        raise RuntimeError("row struct not found: " + struct_path)
    return row_struct


def import_single_entry(csv_name, asset_name, struct_name):
    ensure_directory(DATA_PATH)
    csv_path = CSV_DIR + "/" + csv_name
    asset_path = DATA_PATH + "/" + asset_name
    if not os.path.isfile(csv_path):
        raise RuntimeError("CSV not found: " + csv_path)
    row_struct = load_row_struct(struct_name)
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
        imported = {}
        for csv_name, asset_name, struct_name in IMPORT_ENTRIES:
            imported[asset_name] = import_single_entry(csv_name, asset_name, struct_name)
            record_ok(asset_name + " imported rows=" + str(len(imported[asset_name])))
        rows = imported.get("DT_CombatMoves", [])
        for required in ("Enemy_Melee", "Enemy_LowSweep", "Boss_Slam"):
            if required not in rows:
                raise RuntimeError("DT_CombatMoves missing enemy row: " + required)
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


def ensure_new_level():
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
    if world is None or "L_Test_M3_Enemies" not in world.get_path_name():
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
    actor.set_folder_path("M3Blockout")
    actor.set_actor_location(location, False, False)
    actor.set_actor_scale3d(unreal.Vector(scale[0], scale[1], scale[2]))
    component = actor.get_component_by_class(unreal.StaticMeshComponent)
    if component is not None and cube_mesh is not None:
        component.set_editor_property("static_mesh", cube_mesh)
    return actor


def upsert_light(eas, light_class, label, location, rotation):
    actor = find_actor_by_label(eas, label)
    if actor is None:
        actor = eas.spawn_actor_from_class(light_class, location, rotation)
        if actor is None:
            raise RuntimeError("light spawn failed: " + label)
        actor.set_actor_label(label)
    actor.set_folder_path("M3Blockout")
    actor.set_actor_location(location, False, False)
    actor.set_actor_rotation(rotation, False)
    return actor


def upsert_player_start(eas, location):
    actor = find_actor_by_label(eas, "PlayerStart_M3")
    if actor is None:
        actor = eas.spawn_actor_from_class(unreal.PlayerStart, location, unreal.Rotator(0.0, 0.0, 0.0))
        if actor is None:
            raise RuntimeError("PlayerStart spawn failed")
        actor.set_actor_label("PlayerStart_M3")
    actor.set_folder_path("M3Blockout")
    actor.set_actor_location(location, False, False)
    return actor


def spawn_enemy(eas, label, class_path, location, monster_row, attack_row, radius, height, head, arm, hat, sunk):
    actor_class = unreal.load_class(None, class_path)
    if actor_class is None:
        raise RuntimeError("enemy class not found: " + class_path)
    actor = find_actor_by_label(eas, label)
    if actor is None:
        actor = eas.spawn_actor_from_class(actor_class, location, unreal.Rotator(0.0, 0.0, 0.0))
        if actor is None:
            raise RuntimeError("enemy spawn failed: " + label)
        actor.set_actor_label(label)
    actor.set_folder_path("M3Enemies")
    actor.set_actor_location(location, False, False)
    actor.set_editor_property("monster_row_name", monster_row)
    actor.set_editor_property("attack_row_name", attack_row)
    actor.set_editor_property("body_radius_cm", radius)
    actor.set_editor_property("body_height_cm", height)
    actor.set_editor_property("head_size_cm", head)
    actor.set_editor_property("arm_length_cm", arm)
    actor.set_editor_property("has_hat", bool(hat))
    actor.set_editor_property("sunk_base", bool(sunk))
    unreal.log("PROBE ENEMY " + label + " class=" + actor.get_class().get_path_name() + " monster=" + str(actor.get_editor_property("monster_row_name")) + " attack=" + str(actor.get_editor_property("attack_row_name")))
    return actor


def spawn_boss(eas, entry):
    label, class_path, x, y, z, boss_row, attack_row = entry
    actor_class = unreal.load_class(None, class_path)
    if actor_class is None:
        raise RuntimeError("boss class not found: " + class_path)
    actor = find_actor_by_label(eas, label)
    if actor is None:
        actor = eas.spawn_actor_from_class(actor_class, unreal.Vector(x, y, z), unreal.Rotator(0.0, 0.0, 0.0))
        if actor is None:
            raise RuntimeError("boss spawn failed: " + label)
        actor.set_actor_label(label)
    actor.set_folder_path("M3Enemies")
    actor.set_actor_location(unreal.Vector(x, y, z), False, False)
    actor.set_editor_property("boss_row_name", boss_row)
    actor.set_editor_property("attack_row_name", attack_row)
    unreal.log("PROBE BOSS " + label + " class=" + actor.get_class().get_path_name() + " bossRow=" + str(actor.get_editor_property("boss_row_name")) + " attack=" + str(actor.get_editor_property("attack_row_name")))
    return actor


def step_level():
    try:
        world = ensure_new_level()
        eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        if eas is None:
            raise RuntimeError("EditorActorSubsystem unavailable")
        cube_mesh = unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Cube")
        if cube_mesh is None:
            raise RuntimeError("Engine cube mesh missing")
        upsert_cube(eas, cube_mesh, "M3_Floor", unreal.Vector(0.0, 0.0, -10.0), (50.0, 50.0, 0.2))
        upsert_cube(eas, cube_mesh, "M3_Step_56", unreal.Vector(700.0, 0.0, 28.0), (4.0, 4.0, 0.56))
        upsert_cube(eas, cube_mesh, "M3_Platform_112", unreal.Vector(1100.0, 0.0, 56.0), (4.0, 4.0, 1.12))
        upsert_cube(eas, cube_mesh, "M3_BossArena", unreal.Vector(0.0, 1200.0, -9.0), (20.0, 12.0, 0.2))
        upsert_player_start(eas, unreal.Vector(-700.0, 0.0, 120.0))
        upsert_light(eas, unreal.DirectionalLight, "M3_DirectionalLight", unreal.Vector(0.0, 0.0, 1500.0), unreal.Rotator(0.0, -48.0, -35.0))
        upsert_light(eas, unreal.SkyAtmosphere, "M3_SkyAtmosphere", unreal.Vector(0.0, 0.0, 0.0), unreal.Rotator(0.0, 0.0, 0.0))
        skylight = upsert_light(eas, unreal.SkyLight, "M3_SkyLight", unreal.Vector(0.0, 0.0, 600.0), unreal.Rotator(0.0, 0.0, 0.0))
        try:
            skylight.root_component.set_mobility(unreal.ComponentMobility.MOVABLE)
            skylight_component = skylight.get_component_by_class(unreal.SkyLightComponent)
            if skylight_component is not None:
                skylight_component.set_editor_property("real_time_capture", True)
        except Exception as error:
            unreal.log_warning("SETUP WARNING: skylight tuning skipped: " + str(error))
        for entry in ENEMY_ENTRIES:
            spawn_enemy(eas, entry[0], entry[1], unreal.Vector(entry[2], entry[3], entry[4]), entry[5], entry[6], entry[7], entry[8], entry[9], entry[10], entry[11], entry[12])
        spawn_boss(eas, BOSS_ENTRY)
        bp_gamemode = unreal.EditorAssetLibrary.load_asset(BP_GAMEMODE_PATH)
        if bp_gamemode is None:
            raise RuntimeError("BP_TestGameMode missing")
        world_settings = unreal.GameplayStatics.get_actor_of_class(world, unreal.WorldSettings)
        if world_settings is None:
            raise RuntimeError("WorldSettings actor not found")
        world_settings.set_editor_property("default_game_mode", bp_gamemode.generated_class())
        save_current_level_checked()
        labels = []
        for actor in list(eas.get_all_level_actors()):
            labels.append(str(actor.get_actor_label()))
        unreal.log("PROBE LEVEL " + LEVEL_PATH + " actors=" + str(len(labels)) + " labels=" + str(sorted(labels)))
        record_ok("test level built and saved: " + LEVEL_PATH)
    except Exception as error:
        record_fail("test level build", error)


def probe_level():
    try:
        world = get_editor_world()
        if world is None or "L_Test_M3_Enemies" not in world.get_path_name():
            raise RuntimeError("test level not loaded for probe")
        world_settings = unreal.GameplayStatics.get_actor_of_class(world, unreal.WorldSettings)
        game_mode = world_settings.get_editor_property("default_game_mode")
        game_mode_path = game_mode.get_path_name() if game_mode else "None"
        unreal.log("PROBE LEVEL GAMEMODE=" + game_mode_path)
        if "BP_TestGameMode" not in game_mode_path:
            raise RuntimeError("unexpected game mode: " + game_mode_path)
        eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        for label, _class_path, _x, _y, _z, _monster, _attack, _radius, _height, _head, _arm, _hat, _sunk in ENEMY_ENTRIES:
            actor = find_actor_by_label(eas, label)
            if actor is None:
                raise RuntimeError("enemy missing: " + label)
            unreal.log("PROBE ENEMY " + label + " monster=" + str(actor.get_editor_property("monster_row_name")) + " attack=" + str(actor.get_editor_property("attack_row_name")))
        boss = find_actor_by_label(eas, BOSS_ENTRY[0])
        if boss is None:
            raise RuntimeError("boss missing: " + BOSS_ENTRY[0])
        unreal.log("PROBE BOSS " + BOSS_ENTRY[0] + " bossRow=" + str(boss.get_editor_property("boss_row_name")) + " attack=" + str(boss.get_editor_property("attack_row_name")))
        record_ok("probe level enemies and boss")
    except Exception as error:
        record_fail("probe level", error)


def finalize():
    unreal.log("SETUP SUMMARY: success=" + str(len(SUCCESS_ITEMS)) + " failed=" + str(len(FAILURE_ITEMS)))
    for item in SUCCESS_ITEMS:
        unreal.log("SETUP SUMMARY OK: " + item)
    for item in FAILURE_ITEMS:
        unreal.log_error("SETUP SUMMARY FAILED: " + item)
    if FAILURE_ITEMS:
        raise RuntimeError("setup_m3_enemies finished with " + str(len(FAILURE_ITEMS)) + " failed item(s)")


def main():
    try:
        step_datatables()
        step_level()
        probe_level()
    except Exception as error:
        record_fail("unexpected top level error", error)
    finalize()


main()
