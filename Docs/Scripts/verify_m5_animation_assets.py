# 阶段：M5 第 1 轮动画资产校验，检查动画序列、蒙太奇与 ABP 引用。
import unreal
import json
import asyncio

from toolset_registry import execute_tool

ROOT = "/Game/Animations"
NAMES = ["Idle", "Walking", "Running", "Blocking", "Hit_Reaction", "Stand_To_Roll", "Sword_And_Shield_Attack", "Dying"]
MONTAGES = ["AM_Xun_Blocking", "AM_Xun_Hit_Reaction", "AM_Xun_Stand_To_Roll", "AM_Xun_Sword_And_Shield_Attack"]
out = {}
out["raw"] = []
out["retargeted"] = []
for name in NAMES:
    for bucket, folder in [("raw", "Raw"), ("retargeted", "Retargeted")]:
        path = ROOT + "/MixamoAssets/" + folder + "/AM_" + name
        seq = unreal.load_asset(path)
        row = {
            "asset": path,
            "loaded": seq is not None,
            "length": seq.get_play_length() if seq else None,
            "frames": unreal.AnimationLibrary.get_num_frames(seq) if seq else None,
            "skeleton": str(seq.get_skeleton()) if seq else None,
            "root_motion": unreal.AnimationLibrary.is_root_motion_enabled(seq) if seq else None,
        }
        out[bucket].append(row)

bs = unreal.load_asset(ROOT + "/BS_XunLocomotion")
out["blendspace"] = {
    "loaded": bs is not None,
    "class": str(bs.get_class()) if bs else None,
    "skeleton": str(bs.get_skeleton()) if bs else None,
    "axis": str(bs.get_axis_parameter(0)) if bs else None,
    "num_samples": bs.get_num_samples() if bs else None,
    "samples": [str(bs.get_sample(i)) for i in range(bs.get_num_samples())] if bs else [],
    "saved": unreal.EditorAssetLibrary.save_asset(ROOT + "/BS_XunLocomotion", only_if_is_dirty=False) if bs else None,
}
out["montages"] = []
for name in MONTAGES:
    path = ROOT + "/Montages/" + name
    mont = unreal.load_asset(path)
    out["montages"].append({
        "asset": path,
        "loaded": mont is not None,
        "skeleton": str(mont.get_skeleton()) if mont else None,
        "length": mont.get_play_length() if mont else None,
        "tracks": str(mont.get_editor_property("slot_anim_tracks"))[:400] if mont else None,
    })

abp = unreal.load_asset(ROOT + "/ABP_Xun")
out["abp"] = {
    "loaded": abp is not None,
    "generated_class": str(abp.generated_class()) if abp else None,
    "skeleton": str(abp.get_editor_property("target_skeleton")) if abp else None,
}
out["abp_dsl"] = asyncio.run(execute_tool("AnimBlueprintToolset.AnimBlueprintDslToolset", "Read", {"assetPath": ROOT + "/ABP_Xun", "scope": "", "bIncludePositions": False}))
bp = unreal.load_asset("/Game/Blueprints/BP_PlayerCharacter")
subsys = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem)
lib = unreal.SubobjectDataBlueprintFunctionLibrary
out["bp_anim_class"] = []
for h in subsys.k2_gather_subobject_data_for_blueprint(bp):
    comp = lib.get_object(lib.get_data(h))
    if comp and isinstance(comp, unreal.SkeletalMeshComponent):
        out["bp_anim_class"].append({"comp": comp.get_path_name(), "anim_class": str(comp.get_editor_property("anim_class"))})
out["errors"] = []
for bucket in ["raw", "retargeted"]:
    for row in out[bucket]:
        if not row["loaded"] or row["frames"] == 0:
            out["errors"].append(row["asset"])
for row in out["montages"]:
    if not row["loaded"] or row["length"] <= 0.0:
        out["errors"].append(row["asset"])
if not out["blendspace"]["loaded"] or out["blendspace"]["num_samples"] != 3:
    out["errors"].append(ROOT + "/BS_XunLocomotion")
if not out["abp"]["loaded"] or "ABP_Xun_C" not in out["abp"]["generated_class"]:
    out["errors"].append(ROOT + "/ABP_Xun")
if not any("ABP_Xun_C" in x["anim_class"] for x in out["bp_anim_class"]):
    out["errors"].append("/Game/Blueprints/BP_PlayerCharacter")
with open("D:/XunProject/Saved/Logs/m5_hy_verify_report.json", "w", encoding="utf-8") as fh:
    json.dump(out, fh, ensure_ascii=False, indent=1, default=str)
unreal.log("M5HY_VERIFY_DONE errors=" + str(len(out["errors"])))
