# 阶段：M4 第 3 轮酒与醉意系统，导入数据表并配置快捷栏输入。
import csv
import hashlib
import os
import re
import unreal

ROOT = "D:/XunProject"
CSV_DIR = ROOT + "/Docs/CSV"
DATA_PATH = "/Game/Data"
MODULE_PATH = "/Script/XunGame"
INPUT_PATH = "/Game/Input"
IMC_COMBAT_PATH = INPUT_PATH + "/IMC_Combat"
IMC_PROLOGUE_PATH = INPUT_PATH + "/IMC_Prologue"
PLAYER_BP_PATH = "/Game/Blueprints/BP_PlayerCharacter"
SUCCESS_ITEMS = []
FAILURE_ITEMS = []
TIER_HEADER = ["---", "DisplayName", "MinDrunkenness", "MaxDrunkenness", "AttackBonus", "MoveSpeedBonus", "CritBonus", "SuperArmorSeconds", "bCanSeeHidden", "DrinkCastSeconds", "NaturalDecayPerSecond", "DefaultQuickSlotStock", "Notes"]
WINE_HEADER = ["---", "DisplayName", "Category", "EffectValue", "EffectDesc", "DrunkennessDelta", "Price", "RecipeSource", "Notes"]
NUMERIC_TIER_COLUMNS = ["MinDrunkenness", "MaxDrunkenness", "AttackBonus", "MoveSpeedBonus", "CritBonus", "SuperArmorSeconds", "DrinkCastSeconds", "NaturalDecayPerSecond", "DefaultQuickSlotStock"]
EXPECTED_TIERS = [
    ["Tier_Sober", "清醒", 0.0, 19.0, 0.0, 0.0, 0.0, 0.0, False, 0.6, 1.0, 1],
    ["Tier_Tipsy", "微醺", 20.0, 39.0, 0.08, 0.05, 0.0, 0.0, False, 0.6, 1.0, 1],
    ["Tier_HalfDrunk", "半醉", 40.0, 59.0, 0.18, 0.0, 0.10, 0.0, False, 0.6, 1.0, 1],
    ["Tier_Drunk", "大醉", 60.0, 84.0, 0.30, 0.0, 0.0, 3.0, False, 0.6, 1.0, 1],
    ["Tier_DrunkenDream", "醉生", 85.0, 100.0, 0.50, 0.0, 0.20, 0.0, True, 0.6, 1.0, 1],
]
QUICK_SLOTS = [("IA_QuickSlot1", "One", "quick_slot1_action"), ("IA_QuickSlot2", "Two", "quick_slot2_action"), ("IA_QuickSlot3", "Three", "quick_slot3_action"), ("IA_QuickSlot4", "Four", "quick_slot4_action")]


def record_ok(message):
    SUCCESS_ITEMS.append(str(message))
    unreal.log("WINE_SETUP SUCCESS: " + str(message))


def record_fail(message, error):
    text = "WINE_SETUP FAILED: " + str(message) + " | " + str(error)
    FAILURE_ITEMS.append(str(message) + " | " + str(error))
    unreal.log_error(text)


def read_rows(path):
    with open(path, "r", encoding="utf-8", newline="") as handle:
        return list(csv.reader(handle))


def is_number(value):
    return re.fullmatch(r"[+-]?(?:\d+(?:\.\d*)?|\.\d+)", value.strip()) is not None


def validate_tier_csv():
    rows = read_rows(CSV_DIR + "/drunkenness_tiers.csv")
    if not rows or rows[0] != TIER_HEADER:
        raise RuntimeError("drunkenness_tiers header mismatch")
    if len(rows) != 6:
        raise RuntimeError("drunkenness_tiers must contain five rows")
    for values in rows[1:]:
        row = dict(zip(TIER_HEADER, values))
        for column in NUMERIC_TIER_COLUMNS:
            if not is_number(row[column]):
                raise RuntimeError("non numeric tier value " + row["---"] + " " + column + "=" + row[column])
        if "【默认测试值】" not in row["Notes"]:
            raise RuntimeError("missing default test note " + row["---"])
    for index, expected in enumerate(EXPECTED_TIERS):
        row = rows[index + 1]
        actual = [row[0], row[1]] + [float(row[TIER_HEADER.index(name)]) for name in NUMERIC_TIER_COLUMNS[:6]] + [row[8] == "True", float(row[9]), float(row[10]), int(row[11])]
        wanted = expected[:2] + expected[2:8] + [expected[8]] + expected[9:]
        if actual != wanted:
            raise RuntimeError("tier content mismatch " + str(actual) + " expected=" + str(wanted))


def validate_wine_csv():
    rows = read_rows(CSV_DIR + "/wines.csv")
    if not rows or rows[0] != WINE_HEADER or len(rows) != 11:
        raise RuntimeError("wines shape mismatch")
    for values in rows[1:]:
        row = dict(zip(WINE_HEADER, values))
        for column in ["EffectValue", "DrunkennessDelta", "Price"]:
            if not is_number(row[column]):
                raise RuntimeError("non numeric wine value " + row["---"] + " " + column)
        if row["---"] == "Wine_Zhuojiu":
            if float(row["EffectValue"]) != 20.0 or int(row["DrunkennessDelta"]) != 25 or "【默认测试值】" not in row["Notes"]:
                raise RuntimeError("Zhuojiu test values or Notes mismatch")
        elif row["Notes"].strip() != "":
            raise RuntimeError("unexpected Notes on non demo wine " + row["---"])


def load_row_struct(name):
    row_struct = unreal.load_object(None, MODULE_PATH + "." + name)
    if row_struct is None:
        raise RuntimeError("row struct missing " + name)
    return row_struct


def row_struct_path(table):
    try:
        value = unreal.DataTableFunctionLibrary.get_data_table_row_struct(table)
        return value.get_path_name() if value is not None else ""
    except Exception:
        return ""


def import_table(csv_name, asset_name, struct_name, expected_rows):
    validate_tier_csv() if asset_name == "DT_DrunkennessTiers" else validate_wine_csv()
    row_struct = load_row_struct(struct_name)
    asset_path = DATA_PATH + "/" + asset_name
    if unreal.EditorAssetLibrary.does_asset_exist(asset_path):
        existing = unreal.EditorAssetLibrary.load_asset(asset_path)
        if existing is None:
            raise RuntimeError("existing table cannot load " + asset_path)
        actual = row_struct_path(existing)
        expected = row_struct.get_path_name()
        if actual and actual != expected:
            raise RuntimeError("row struct conflict " + asset_name + " " + actual)
    else:
        factory = unreal.DataTableFactory()
        factory.set_editor_property("struct", row_struct)
        created = unreal.AssetToolsHelpers.get_asset_tools().create_asset(asset_name, DATA_PATH, unreal.DataTable, factory)
        if created is None:
            raise RuntimeError("cannot create table " + asset_path)
    factory = unreal.CSVImportFactory()
    settings = factory.automated_import_settings
    settings.import_row_struct = row_struct
    factory.automated_import_settings = settings
    task = unreal.AssetImportTask()
    task.filename = CSV_DIR + "/" + csv_name
    task.destination_path = DATA_PATH
    task.destination_name = asset_name
    task.replace_existing = True
    task.replace_existing_settings = True
    task.automated = True
    task.save = True
    task.factory = factory
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    table = unreal.EditorAssetLibrary.load_asset(asset_path)
    if table is None or row_struct_path(table) != row_struct.get_path_name():
        raise RuntimeError("imported row struct mismatch " + asset_path)
    names = sorted(str(x) for x in unreal.DataTableFunctionLibrary.get_data_table_row_names(table))
    if len(names) != expected_rows:
        raise RuntimeError("row count mismatch " + asset_path + " " + str(len(names)))
    if not unreal.EditorAssetLibrary.save_asset(asset_path, False):
        raise RuntimeError("save failed " + asset_path)
    record_ok("IMPORT " + asset_name + " rows=" + str(len(names)) + " names=" + ",".join(names))


def save_loaded(asset):
    if not unreal.EditorAssetLibrary.save_loaded_asset(asset, False):
        raise RuntimeError("save loaded asset failed " + asset.get_path_name())


def ensure_actions():
    actions = {}
    for action_name, key_name, property_name in QUICK_SLOTS:
        asset_path = INPUT_PATH + "/" + action_name
        action = unreal.EditorAssetLibrary.load_asset(asset_path) if unreal.EditorAssetLibrary.does_asset_exist(asset_path) else None
        if action is None:
            action = unreal.AssetToolsHelpers.get_asset_tools().create_asset(action_name, INPUT_PATH, unreal.InputAction, None)
        if action is None:
            raise RuntimeError("cannot create " + asset_path)
        action.set_editor_property("value_type", unreal.InputActionValueType.BOOLEAN)
        save_loaded(action)
        actions[action_name] = action
    record_ok("INPUT four quick slot actions ready")
    return actions


def mapping_action_name(mapping):
    action = mapping.get_editor_property("action")
    return action.get_name() if action is not None else "None"


def mapping_key_name(mapping):
    key = mapping.get_editor_property("key")
    return str(key.get_editor_property("key_name"))


def make_mapping(action, key_name):
    mapping = unreal.EnhancedActionKeyMapping()
    key = unreal.Key()
    key.set_editor_property("key_name", key_name)
    mapping.set_editor_property("action", action)
    mapping.set_editor_property("key", key)
    mapping.set_editor_property("modifiers", [])
    mapping.set_editor_property("triggers", [])
    return mapping


def setup_imc(actions):
    imc = unreal.EditorAssetLibrary.load_asset(IMC_COMBAT_PATH)
    if imc is None:
        raise RuntimeError("IMC_Combat missing")
    data = imc.get_editor_property("default_key_mappings")
    existing = list(data.get_editor_property("mappings"))
    kept = [m for m in existing if mapping_action_name(m) not in [name for name, key, prop in QUICK_SLOTS]]
    for action_name, key_name, property_name in QUICK_SLOTS:
        kept.append(make_mapping(actions[action_name], key_name))
    data.set_editor_property("mappings", kept)
    imc.set_editor_property("default_key_mappings", data)
    save_loaded(imc)
    record_ok("IMC_Combat quick slots 1-4 appended count=" + str(len(kept)))


def setup_blueprint():
    blueprint = unreal.EditorAssetLibrary.load_asset(PLAYER_BP_PATH)
    if blueprint is None:
        raise RuntimeError("BP_PlayerCharacter missing")
    cdo = unreal.get_default_object(blueprint.generated_class())
    for action_name, key_name, property_name in QUICK_SLOTS:
        action = unreal.EditorAssetLibrary.load_asset(INPUT_PATH + "/" + action_name)
        cdo.set_editor_property(property_name, action)
    if not unreal.BlueprintEditorLibrary.compile_blueprint(blueprint):
        raise RuntimeError("BP_PlayerCharacter compile failed")
    save_loaded(blueprint)
    record_ok("BP_PlayerCharacter quick slot properties bound")


def file_sha(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1048576), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main():
    prologue_file = ROOT + "/Content/Input/IMC_Prologue.uasset"
    prologue_before = file_sha(prologue_file)
    try:
        import_table("drunkenness_tiers.csv", "DT_DrunkennessTiers", "DrunkennessTierRow", 5)
        import_table("wines.csv", "DT_Wines", "WineRow", 10)
        actions = ensure_actions()
        setup_imc(actions)
        setup_blueprint()
        if file_sha(prologue_file) != prologue_before:
            raise RuntimeError("IMC_Prologue changed")
        record_ok("IMC_Prologue hash unchanged")
    except Exception as error:
        record_fail("wine setup", error)
    unreal.log("WINE_SETUP SUMMARY success=" + str(len(SUCCESS_ITEMS)) + " failed=" + str(len(FAILURE_ITEMS)))
    if FAILURE_ITEMS:
        raise RuntimeError("wine setup failed")


main()
