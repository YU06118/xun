# 阶段：M1 数据资产导入，批量导入 CSV 并校验行数与 RowStruct。
import os
import unreal

DATA_PATH = "/Game/Data"
CSV_DIR = "D:/XunProject/Docs/CSV"
MODULE_PATH = "/Script/XunGame"

IMPORT_ENTRIES = [
    ("monsters_ch1.csv", "DT_Monsters", "MonsterRow"),
    ("bosses_ch1.csv", "DT_Bosses", "BossRow"),
    ("rules_ch1.csv", "DT_Rules", "RuleRow"),
    ("ghosts_ch1.csv", "DT_Ghosts", "GhostRow"),
    ("height_bands.csv", "DT_HeightBands", "HeightBandRow"),
    ("realms_ch1.csv", "DT_Realms", "RealmRow"),
    ("interact_points_prologue.csv", "DT_InteractPoints", "XunInteractPointRow"),
    ("prologue_config.csv", "DT_PrologueConfig", "XunPrologueConfigRow"),
    ("visual_palette.csv", "DT_VisualPalette", "VisualPaletteRow"),
    ("ui_style_tokens.csv", "DT_UIStyleTokens", "UIStyleTokenRow"),
]


def ensure_data_directory():
    if unreal.EditorAssetLibrary.does_directory_exist(DATA_PATH):
        return True
    created = unreal.EditorAssetLibrary.make_directory(DATA_PATH)
    if created:
        unreal.log(f"[XunImport] Directory ready: {DATA_PATH}")
    else:
        unreal.log_error(f"[XunImport] Failed to create directory: {DATA_PATH}")
    return bool(created)


def load_row_struct(struct_name):
    struct_path = f"{MODULE_PATH}.{struct_name}"
    row_struct = unreal.load_object(None, struct_path)
    if row_struct is None:
        unreal.log_error(f"[XunImport] Row struct not found: {struct_path}")
    return row_struct, struct_path


def ensure_data_table_asset(asset_name, row_struct):
    asset_path = f"{DATA_PATH}/{asset_name}"
    if unreal.EditorAssetLibrary.does_asset_exist(asset_path):
        return asset_path
    data_table_factory = unreal.DataTableFactory()
    data_table_factory.set_editor_property("struct", row_struct)
    asset_tools = unreal.AssetToolsHelpers.get_asset_tools()
    created = asset_tools.create_asset(asset_name, DATA_PATH, unreal.DataTable, data_table_factory)
    if created:
        unreal.log(f"[XunImport] Pre-created DataTable asset: {asset_path}")
    else:
        unreal.log_warning(f"[XunImport] Pre-create skipped for {asset_path}; CSV import will create it")
    return asset_path


def build_import_task(csv_path, asset_name, row_struct):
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
    return task


def unwrap_single_result(result):
    if isinstance(result, tuple):
        return result[0] if result else None
    return result


def count_table_rows(data_table):
    getter = getattr(data_table, "get_row_names", None)
    if callable(getter):
        try:
            row_names = unwrap_single_result(getter())
            if row_names is not None:
                return len(row_names)
        except Exception:
            pass
    try:
        row_names = unwrap_single_result(unreal.DataTableFunctionLibrary.get_data_table_row_names(data_table))
        if row_names is not None:
            return len(row_names)
    except Exception:
        pass
    return 0


def get_actual_struct_path(data_table):
    getter = getattr(data_table, "get_row_struct", None)
    if callable(getter):
        try:
            actual_struct = getter()
            if actual_struct is not None:
                return actual_struct.get_path_name()
        except Exception:
            pass
    try:
        actual_struct = unreal.DataTableFunctionLibrary.get_data_table_row_struct(data_table)
        if actual_struct is not None:
            return actual_struct.get_path_name()
    except Exception:
        pass
    return ""


def import_single_entry(csv_name, asset_name, struct_name):
    csv_path = f"{CSV_DIR}/{csv_name}"
    asset_path = f"{DATA_PATH}/{asset_name}"
    if not os.path.isfile(csv_path):
        unreal.log_error(f"[XunImport] {csv_name} -> {asset_path} | FAILED: CSV not found: {csv_path}")
        return False, f"{csv_name}: CSV not found"
    row_struct, struct_path = load_row_struct(struct_name)
    if row_struct is None:
        return False, f"{csv_name}: row struct not found ({struct_path})"
    ensure_data_table_asset(asset_name, row_struct)
    task = build_import_task(csv_path, asset_name, row_struct)
    asset_tools = unreal.AssetToolsHelpers.get_asset_tools()
    asset_tools.import_asset_tasks([task])
    data_table = None
    imported_objects = unwrap_single_result(task.get_objects())
    if imported_objects:
        data_table = imported_objects[0]
    if data_table is None:
        data_table = unreal.EditorAssetLibrary.load_asset(asset_path)
    if data_table is None:
        unreal.log_error(f"[XunImport] {csv_name} -> {asset_path} | FAILED: import returned no DataTable")
        return False, f"{csv_name}: import returned no DataTable"
    actual_struct_path = get_actual_struct_path(data_table)
    if actual_struct_path and actual_struct_path != struct_path:
        unreal.log_error(f"[XunImport] {csv_name} -> {asset_path} | FAILED: row struct mismatch expected {struct_path} actual {actual_struct_path}")
        return False, f"{csv_name}: row struct mismatch ({actual_struct_path})"
    row_count = count_table_rows(data_table)
    if row_count <= 0:
        unreal.log_error(f"[XunImport] {csv_name} -> {asset_path} | struct={struct_path} | rows={row_count} | FAILED: no rows imported")
        return False, f"{csv_name}: 0 rows imported"
    saved = unreal.EditorAssetLibrary.save_asset(asset_path, False)
    unreal.log(f"[XunImport] {csv_name} -> {asset_path} | struct={struct_path} | rows={row_count} | saved={saved} | OK")
    return True, ""


def main():
    ensure_data_directory()
    success_count = 0
    failure_list = []
    for csv_name, asset_name, struct_name in IMPORT_ENTRIES:
        ok, failure_reason = import_single_entry(csv_name, asset_name, struct_name)
        if ok:
            success_count += 1
        else:
            failure_list.append(failure_reason)
    total_count = len(IMPORT_ENTRIES)
    unreal.log(f"[XunImport] Summary: success={success_count}/{total_count}, failed={len(failure_list)}")
    if failure_list:
        for failure_reason in failure_list:
            unreal.log_error(f"[XunImport] Failure: {failure_reason}")
    else:
        unreal.log("[XunImport] All DataTables imported successfully.")


main()
