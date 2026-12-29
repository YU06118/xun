# 阶段：M4 规则触发配置，校验并更新 DT_Rules 规则触发数据。
import csv
import unreal

CSV_PATH = "D:/XunProject/Docs/CSV/rules_ch1.csv"
ASSET_PATH = "/Game/Data/DT_Rules"
EXPECTED_HEADER = ["---", "RuleText", "TruthType", "bHiddenRule", "bEnforceable", "TriggerDesc", "RetributionDelaySeconds", "RetributionDesc", "CounterplayDesc"]
EXPECTED_ROWS = ["R1-01", "R1-02", "R1-03", "R1-04", "G1-H"]


def main():
    with open(CSV_PATH, "r", encoding="utf-8", newline="") as handle:
        rows = list(csv.reader(handle))
    if rows[0] != EXPECTED_HEADER or [row[0] for row in rows[1:]] != EXPECTED_ROWS:
        raise RuntimeError("rules csv shape mismatch")
    hidden = rows[-1]
    if hidden[2] != "Genuine" or hidden[3] != "True" or hidden[4] != "False" or float(hidden[6]) != 0.0 or "E17祠堂香炉底" not in hidden[5]:
        raise RuntimeError("G1-H enforceability or carrier mismatch")
    row_struct = unreal.load_object(None, "/Script/XunGame.RuleRow")
    if row_struct is None:
        raise RuntimeError("RuleRow missing")
    existing = unreal.EditorAssetLibrary.load_asset(ASSET_PATH)
    if existing is None:
        raise RuntimeError("DT_Rules missing")
    actual_struct = unreal.DataTableFunctionLibrary.get_data_table_row_struct(existing)
    if actual_struct is None or actual_struct.get_path_name() != row_struct.get_path_name():
        raise RuntimeError("DT_Rules row struct conflict")
    factory = unreal.CSVImportFactory()
    settings = factory.automated_import_settings
    settings.import_row_struct = row_struct
    factory.automated_import_settings = settings
    task = unreal.AssetImportTask()
    task.filename = CSV_PATH
    task.destination_path = "/Game/Data"
    task.destination_name = "DT_Rules"
    task.replace_existing = True
    task.replace_existing_settings = True
    task.automated = True
    task.save = True
    task.factory = factory
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    table = unreal.EditorAssetLibrary.load_asset(ASSET_PATH)
    names = sorted(str(x) for x in unreal.DataTableFunctionLibrary.get_data_table_row_names(table))
    if names != sorted(EXPECTED_ROWS) or not unreal.EditorAssetLibrary.save_asset(ASSET_PATH, False):
        raise RuntimeError("DT_Rules import or save failed")
    exported = table.export_to_csv_string()
    if isinstance(exported, tuple):
        exported = exported[0]
    if "E17祠堂香炉底" not in exported:
        raise RuntimeError("DT_Rules E17 text not found after import")
    unreal.log("RULE_SETUP SUCCESS rows=5 G1-H enforceable=False carrier=E17祠堂香炉底")


main()
