# 阶段：M5 第 1 轮动画资产，导入 Mixamo FBX、重定向并构建 ABP_Xun。
import unreal
import json
import asyncio
import traceback

from toolset_registry import execute_tool

ROOT = "D:/XunProject"
FBX_DIR = ROOT + "/Content/Animations/mixamo/"
MIXAMO_ASSETS = "/Game/Animations/MixamoAssets"
RAW_PATH = MIXAMO_ASSETS + "/Raw"
RETARGET_PATH = MIXAMO_ASSETS + "/Retargeted"
MONTAGE_PATH = "/Game/Animations/Montages"
ABP_PATH = "/Game/Animations/ABP_Xun"
BP_PATH = "/Game/Blueprints/BP_PlayerCharacter"
TOOLSET = "AnimBlueprintToolset.AnimBlueprintDslToolset"
NAMES = ["Idle", "Walking", "Running", "Blocking", "Hit_Reaction", "Stand_To_Roll", "Sword_And_Shield_Attack", "Dying"]
MONTAGES = [
    ("AM_Xun_Blocking", "AM_Blocking"),
    ("AM_Xun_Hit_Reaction", "AM_Hit_Reaction"),
    ("AM_Xun_Stand_To_Roll", "AM_Stand_To_Roll"),
    ("AM_Xun_Sword_And_Shield_Attack", "AM_Sword_And_Shield_Attack"),
]
DSL = """(animgraph `AnimGraph`
  (bind StateMachine_0 (`StateMachine` :`Machine` `Locomotion`))
  (bind Slot_0 (`Slot` :`Source` StateMachine_0))
  (bind Root_0 (`Root` :`Result` Slot_0)))

(statemachine `Locomotion`
  (entry `Idle`)
  (state `Idle`
    (bind SequencePlayer_0 (`SequencePlayer` :`Sequence` /Game/Animations/MixamoAssets/Retargeted/AM_Idle.AM_Idle))
    (bind StateResult_0 (`StateResult` :`Result` SequencePlayer_0)))
  (state `Move`
    (bind BlendSpacePlayer_0 (`BlendSpacePlayer` :`X` (`self.Speed`) :`BlendSpace` /Game/Animations/BS_XunLocomotion.BS_XunLocomotion))
    (bind StateResult_0 (`StateResult` :`Result` BlendSpacePlayer_0)))
  (state `Blocking`
    (bind SequencePlayer_1 (`SequencePlayer` :`Sequence` /Game/Animations/MixamoAssets/Retargeted/AM_Blocking.AM_Blocking))
    (bind StateResult_0 (`StateResult` :`Result` SequencePlayer_1)))
  (transition `Idle` `Move` :`CrossfadeDuration` 0.2 (rule (> (`self.Speed`) 10.0)))
  (transition `Move` `Idle` :`CrossfadeDuration` 0.25 (rule (< (`self.Speed`) 10.0)))
  (transition `Idle` `Blocking` :`CrossfadeDuration` 0.15 (rule (`self.bBlocking`)))
  (transition `Move` `Blocking` :`CrossfadeDuration` 0.15 (rule (`self.bBlocking`)))
  (transition `Blocking` `Idle` :`CrossfadeDuration` 0.2 (rule (and (not (`self.bBlocking`)) (< (`self.Speed`) 10.0))))
  (transition `Blocking` `Move` :`CrossfadeDuration` 0.2 (rule (and (not (`self.bBlocking`)) (> (`self.Speed`) 10.0)))))
"""
out = {}
tools = unreal.AssetToolsHelpers.get_asset_tools()
ar = unreal.AssetRegistryHelpers.get_asset_registry()


def list_assets(path):
    return [str(a.package_name) for a in ar.get_assets_by_path(path, recursive=True)]


async def write_abp():
    return await execute_tool(TOOLSET, "Write", {"assetPath": ABP_PATH, "dsl": DSL, "scope": ""})


async def read_abp():
    return await execute_tool(TOOLSET, "Read", {"assetPath": ABP_PATH, "scope": "", "bIncludePositions": False})


unreal.SystemLibrary.execute_console_command(None, "Interchange.FeatureFlags.Import.FBX 1")
skin_path = MIXAMO_ASSETS + "/SK_Mixamo_YBot"
if not unreal.EditorAssetLibrary.does_asset_exist(skin_path):
    skin_task = unreal.AssetImportTask()
    skin_task.filename = FBX_DIR + "Y_Bot_TPose_WithSkin.fbx"
    skin_task.destination_path = MIXAMO_ASSETS
    skin_task.destination_name = "SK_Mixamo_YBot"
    skin_task.automated = True
    skin_task.replace_existing = True
    skin_task.save = True
    tools.import_asset_tasks([skin_task])

skel = unreal.load_asset(MIXAMO_ASSETS + "/SK_Mixamo_YBot_Skeleton")
out["skeleton"] = str(skel)
out["skeleton_bones"] = len(skel.get_reference_pose().get_bone_names())

unreal.SystemLibrary.execute_console_command(None, "Interchange.FeatureFlags.Import.FBX 0")
imported = []
for name in NAMES:
    asset_name = "AM_" + name
    path = RAW_PATH + "/" + asset_name
    if unreal.EditorAssetLibrary.does_asset_exist(path):
        imported.append(path)
        continue
    task = unreal.AssetImportTask()
    task.filename = FBX_DIR + name + ".fbx"
    task.destination_path = RAW_PATH
    task.destination_name = asset_name
    task.automated = True
    task.replace_existing = True
    task.save = True
    options = unreal.FbxImportUI()
    options.import_mesh = False
    options.import_as_skeletal = True
    options.import_animations = True
    options.import_materials = False
    options.import_textures = False
    options.mesh_type_to_import = unreal.FBXImportType.FBXIT_ANIMATION
    options.automated_import_should_detect_type = False
    options.skeleton = skel
    task.options = options
    tools.import_asset_tasks([task])
    imported.append(path)
out["raw"] = imported

inputs = unreal.IKRetargetBatchOperationInputs()
inputs.assets_to_retarget = [ar.get_asset_by_object_path(p + "." + p.split("/")[-1]) for p in imported]
inputs.source_mesh = unreal.load_asset(MIXAMO_ASSETS + "/SK_Mixamo_YBot")
inputs.target_mesh = unreal.load_asset("/Game/Characters/Mannequins/Meshes/SKM_Manny_Simple")
inputs.ik_retarget_asset = unreal.load_asset("/Game/Animations/IK/IKRT_MixamoToManny")
inputs.target_path = RETARGET_PATH
inputs.use_source_path = False
inputs.overwrite_existing_files = True
results = unreal.IKRetargetBatchOperation.run_batch_retarget_with_results(inputs)
out["retarget"] = []
for result in results:
    pkg = str(result.retargeted_asset.package_name)
    saved = unreal.EditorAssetLibrary.save_asset(pkg, only_if_is_dirty=False)
    seq = unreal.load_asset(pkg)
    out["retarget"].append({
        "asset": pkg,
        "status": str(result.status),
        "length": seq.get_play_length(),
        "frames": unreal.AnimationLibrary.get_num_frames(seq),
        "skeleton": str(seq.get_skeleton()),
        "root_motion": unreal.AnimationLibrary.is_root_motion_enabled(seq),
        "saved": saved,
    })

bs = unreal.load_asset("/Game/Animations/BS_XunLocomotion")
donor = unreal.load_asset("/Game/Characters/Mannequins/Anims/Unarmed/BS_Idle_Walk_Run")
template = list(donor.get_editor_property("sample_data"))[0]
param = unreal.BlendParameter()
param.set_editor_property("display_name", "Speed")
param.set_editor_property("min", 0.0)
param.set_editor_property("max", 600.0)
param.set_editor_property("grid_num", 4)
samples = []
for name, value in [("AM_Idle", 0.0), ("AM_Walking", 220.0), ("AM_Running", 520.0)]:
    sample = template.copy()
    sample.set_editor_property("animation", unreal.load_asset(RETARGET_PATH + "/" + name))
    sample.set_editor_property("sample_value", unreal.Vector(value, 0.0, 0.0))
    samples.append(sample)
out["blendspace_setup"] = unreal.BlendSpaceScriptingLibrary.setup(bs, [param], samples)
out["blendspace_samples"] = [str(bs.get_sample(i)) for i in range(bs.get_num_samples())]
out["blendspace_saved"] = unreal.EditorAssetLibrary.save_loaded_asset(bs, only_if_is_dirty=False)

manny_skel = unreal.load_asset("/Game/Characters/Mannequins/Meshes/SK_Mannequin")
out["montages"] = []
for mont_name, seq_name in MONTAGES:
    full_path = MONTAGE_PATH + "/" + mont_name
    if unreal.EditorAssetLibrary.does_asset_exist(full_path):
        unreal.EditorAssetLibrary.delete_asset(full_path)
    fac = unreal.AnimMontageFactory()
    fac.set_editor_property("source_animation", unreal.load_asset(RETARGET_PATH + "/" + seq_name))
    fac.set_editor_property("target_skeleton", manny_skel)
    mont = tools.create_asset(mont_name, MONTAGE_PATH, unreal.AnimMontage, fac)
    out["montages"].append({
        "asset": mont.get_path_name(),
        "length": mont.get_play_length(),
        "saved": unreal.EditorAssetLibrary.save_loaded_asset(mont, only_if_is_dirty=False),
    })

out["abp_write"] = asyncio.run(write_abp())
out["abp_read"] = asyncio.run(read_abp())
out["abp_saved"] = unreal.EditorAssetLibrary.save_asset(ABP_PATH, only_if_is_dirty=False)

bp = unreal.load_asset(BP_PATH)
subsys = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem)
lib = unreal.SubobjectDataBlueprintFunctionLibrary
handles = subsys.k2_gather_subobject_data_for_blueprint(bp)
abp_class = unreal.load_asset(ABP_PATH).generated_class()
out["bp_anim_class"] = []
for handle in handles:
    data = lib.get_data(handle)
    comp = lib.get_object(data)
    if comp and isinstance(comp, unreal.SkeletalMeshComponent):
        before = str(comp.get_editor_property("anim_class"))
        comp.set_editor_property("anim_class", abp_class)
        out["bp_anim_class"].append({"comp": comp.get_path_name(), "before": before, "after": str(comp.get_editor_property("anim_class"))})
out["bp_saved"] = unreal.EditorAssetLibrary.save_loaded_asset(bp, only_if_is_dirty=False)
out["final_assets"] = list_assets("/Game/Animations")

with open(ROOT + "/Saved/Logs/m5_hy_import_build_report.json", "w", encoding="utf-8") as fh:
    json.dump(out, fh, ensure_ascii=False, indent=1, default=str)
unreal.log("M5HY_IMPORT_BUILD_DONE")
