# 阶段：M4 第 2 轮数据表批量导入，导入并校验 11 张核心 DataTable。
import csv
import os
import unreal

DATA_PATH = "/Game/Data"
CSV_DIR = "D:/XunProject/Docs/CSV"
MODULE_PATH = "/Script/XunGame"

MOVEMENT_HEADER = [
    "Name",
    "PrologueMoveSpeed",
    "ChapterMoveSpeed",
    "SprintMultiplier",
    "JumpZVelocity",
    "MaxJumpCount",
    "DodgeSpeed",
    "DodgeDuration",
    "DodgeCooldown",
    "AirDodgeSpeed",
    "AirDodgeDuration",
    "AirDodgeCooldown",
    "DodgeIFrameStart",
    "DodgeIFrameEnd",
    "AirDodgeIFrameStart",
    "AirDodgeIFrameEnd",
    "StaminaMax",
    "StaminaJumpCost",
    "StaminaDoubleJumpCost",
    "StaminaDodgeCost",
    "StaminaAirDodgeCost",
    "StaminaSprintPerSecond",
    "StaminaRecoveryDelay",
    "StaminaRegenInCombat",
    "StaminaRegenOutOfCombat",
    "HeavyAttackHoldSeconds",
]

IMPORT_ENTRIES = [
    (
        "movement_combat_config.csv",
        "DT_MovementCombat",
        "MovementCombatRow",
        1,
        MOVEMENT_HEADER,
    ),
    (
        "wines.csv",
        "DT_Wines",
        "WineRow",
        10,
        ["---", "DisplayName", "Category", "EffectValue", "EffectDesc", "DrunkennessDelta", "Price", "RecipeSource"],
    ),
    (
        "classes.csv",
        "DT_Classes",
        "ClassRow",
        8,
        ["---", "DisplayName", "Category", "RoleDesc", "ResourceName", "UnlockChapter", "UnlockCondition", "PassiveSummary", "Notes"],
    ),
    (
        "skills.csv",
        "DT_Skills",
        "SkillRow",
        2,
        ["---", "DisplayName", "OwnerId", "Kind", "DamageMultiplier", "SpiritCost", "CooldownSeconds", "HeightBandTag", "bAirCast", "UnlockChapter"],
    ),
    (
        "explores.csv",
        "DT_Explores",
        "ExploreRow",
        32,
        ["---", "EntryKind", "DisplayName", "SubArea", "InteractType", "RelatedDesc"],
    ),
    (
        "quests.csv",
        "DT_Quests",
        "QuestRow",
        5,
        ["---", "DisplayName", "TriggerNpc", "NpcRole", "StepSummary", "RewardSummary", "StateFlow", "BranchFlags", "bStateMachineImplemented"],
    ),
    (
        "achievements.csv",
        "DT_Achievements",
        "AchievementRow",
        47,
        ["---", "Index", "DisplayName", "Category", "UnlockCondition", "bHidden", "Notes"],
    ),
    (
        "faces.csv",
        "DT_Faces",
        "FaceRow",
        1,
        ["---", "EnemyId", "BaseSkillId", "TrickPool", "performable", "Notes"],
    ),
    (
        "fire_aspects.csv",
        "DT_FireAspects",
        "FireAspectRow",
        1,
        ["---", "DisplayName", "BaseSkillId", "KillMovePool", "burnable", "Notes"],
    ),
    (
        "sanity.csv",
        "DT_Sanity",
        "SanityRow",
        1,
        ["---", "BaseQingmingMax", "BaixikeQingmingMax", "SoulLossDurationSeconds", "FaceChangeCost", "RecoverySources", "Notes"],
    ),
    (
        "dialogues.csv",
        "DT_Dialogues",
        "DialogueRow",
        3,
        ["---", "Key", "Text_ZH_Hans", "Text_ZH_Hant", "Text_EN", "Speaker", "Notes"],
    ),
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


def load_row_struct(struct_name):
    struct_path = MODULE_PATH + "." + struct_name
    row_struct = unreal.load_object(None, struct_path)
    if row_struct is None:
        raise RuntimeError("row struct not found: " + struct_path)
    return row_struct, struct_path


def read_csv_header(csv_path):
    with open(csv_path, "r", encoding="utf-8", newline="") as handle:
        rows = list(csv.reader(handle))
    if not rows:
        raise RuntimeError("CSV empty: " + csv_path)
    return rows[0]


def get_row_struct_path(table):
    try:
        row_struct = table.get_row_struct()
        if row_struct is not None:
            return row_struct.get_path_name()
    except Exception:
        pass
    try:
        row_struct = unreal.DataTableFunctionLibrary.get_data_table_row_struct(table)
        if row_struct is not None:
            return row_struct.get_path_name()
    except Exception:
        pass
    try:
        row_struct = table.get_editor_property("row_struct")
        if row_struct is not None:
            return row_struct.get_path_name()
    except Exception:
        pass
    return ""


def get_row_names(table):
    rows = unreal.DataTableFunctionLibrary.get_data_table_row_names(table)
    return sorted([str(item) for item in rows])


def import_single_entry(csv_name, asset_name, struct_name, expected_rows, expected_header):
    csv_path = CSV_DIR + "/" + csv_name
    asset_path = DATA_PATH + "/" + asset_name
    if not os.path.isfile(csv_path):
        raise RuntimeError("CSV not found: " + csv_path)
    header = read_csv_header(csv_path)
    if header != expected_header:
        raise RuntimeError(
            "CSV header mismatch for "
            + csv_name
            + " expected="
            + ",".join(expected_header)
            + " actual="
            + ",".join(header)
        )
    row_struct, struct_path = load_row_struct(struct_name)
    actual_struct_path = row_struct.get_path_name()
    if actual_struct_path != struct_path:
        raise RuntimeError("reflected struct path mismatch expected=" + struct_path + " actual=" + actual_struct_path)
    if unreal.EditorAssetLibrary.does_asset_exist(asset_path):
        existing_table = unreal.EditorAssetLibrary.load_asset(asset_path)
        if existing_table is None:
            raise RuntimeError("existing DataTable failed to load: " + asset_path)
        existing_struct_path = get_row_struct_path(existing_table)
        if existing_struct_path and existing_struct_path != actual_struct_path:
            raise RuntimeError(
                "existing DataTable row struct conflict: "
                + asset_name
                + " expected="
                + actual_struct_path
                + " existing="
                + existing_struct_path
            )
    else:
        factory = unreal.DataTableFactory()
        factory.set_editor_property("struct", row_struct)
        created = unreal.AssetToolsHelpers.get_asset_tools().create_asset(
            asset_name, DATA_PATH, unreal.DataTable, factory
        )
        if created is None:
            raise RuntimeError("failed to create DataTable asset: " + asset_path)
    import_factory = unreal.CSVImportFactory()
    settings = import_factory.automated_import_settings
    settings.import_row_struct = row_struct
    import_factory.automated_import_settings = settings
    task = unreal.AssetImportTask()
    task.filename = csv_path
    task.destination_path = DATA_PATH
    task.destination_name = asset_name
    task.replace_existing = True
    task.replace_existing_settings = True
    task.automated = True
    task.save = True
    task.factory = import_factory
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    table = unreal.EditorAssetLibrary.load_asset(asset_path)
    if table is None:
        raise RuntimeError("DataTable missing after import: " + asset_path)
    imported_struct_path = get_row_struct_path(table)
    if imported_struct_path != actual_struct_path:
        raise RuntimeError(
            "imported row struct mismatch expected="
            + actual_struct_path
            + " actual="
            + imported_struct_path
        )
    row_names = get_row_names(table)
    if len(row_names) != expected_rows:
        raise RuntimeError(
            "row count mismatch expected=" + str(expected_rows) + " actual=" + str(len(row_names))
        )
    saved = bool(unreal.EditorAssetLibrary.save_asset(asset_path, False))
    if not saved:
        raise RuntimeError("save_asset returned False: " + asset_path)
    detail = (
        "csv=" + csv_path
        + " asset=" + asset_path
        + " struct=" + actual_struct_path
        + " rows=" + str(len(row_names))
        + " saved=" + str(saved)
        + " names=" + ",".join(row_names)
    )
    unreal.log("IMPORT " + asset_name + " " + detail)
    return detail


def main():
    if not unreal.EditorAssetLibrary.does_directory_exist(DATA_PATH):
        if not unreal.EditorAssetLibrary.make_directory(DATA_PATH):
            record_fail("ensure data directory", DATA_PATH)
    for csv_name, asset_name, struct_name, expected_rows, expected_header in IMPORT_ENTRIES:
        try:
            detail = import_single_entry(csv_name, asset_name, struct_name, expected_rows, expected_header)
            record_ok(asset_name + " " + detail)
        except Exception as error:
            record_fail(asset_name, error)
    unreal.log(
        "SETUP SUMMARY: success=" + str(len(SUCCESS_ITEMS)) + " failed=" + str(len(FAILURE_ITEMS))
    )
    for item in SUCCESS_ITEMS:
        unreal.log("SETUP SUMMARY OK: " + item)
    for item in FAILURE_ITEMS:
        unreal.log("SETUP SUMMARY FAILED: " + item)
    if FAILURE_ITEMS:
        raise RuntimeError(
            "setup_m4_batch_datatables finished with " + str(len(FAILURE_ITEMS)) + " failed item(s)"
        )


main()
