# 阶段：M5 ABP_Xun 根锁与状态机迟滞修复
import unreal
import asyncio
import json

from toolset_registry import execute_tool

ABP_PATH = "/Game/Animations/ABP_Xun"
RETARGET_PATH = "/Game/Animations/MixamoAssets/Retargeted"
NAMES = ["Idle", "Walking", "Running", "Blocking", "Hit_Reaction", "Stand_To_Roll", "Sword_And_Shield_Attack", "Dying"]
TOOLSET = "AnimBlueprintToolset.AnimBlueprintDslToolset"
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
    (bind SequencePlayer_1 (`SequencePlayer` :`Sequence` /Game/Animations/MixamoAssets/Retargeted/AM_Blocking.AM_Blocking :`bLoopAnimation` false))
    (bind StateResult_0 (`StateResult` :`Result` SequencePlayer_1)))
  (transition `Idle` `Move` :`CrossfadeDuration` 0.2 (rule (> (`self.Speed`) 25.0)))
  (transition `Move` `Idle` :`CrossfadeDuration` 0.25 (rule (<= (`self.Speed`) 10.0)))
  (transition `Idle` `Blocking` :`CrossfadeDuration` 0.15 (rule (`self.bBlocking`)))
  (transition `Move` `Blocking` :`CrossfadeDuration` 0.15 (rule (`self.bBlocking`)))
  (transition `Blocking` `Idle` :`CrossfadeDuration` 0.25 (rule (and (not (`self.bBlocking`)) (<= (`self.Speed`) 10.0))))
  (transition `Blocking` `Move` :`CrossfadeDuration` 0.25 (rule (and (not (`self.bBlocking`)) (> (`self.Speed`) 10.0)))))
"""
out = {"root_lock": [], "dsl": {}}


async def write_abp():
    return await execute_tool(TOOLSET, "Write", {"assetPath": ABP_PATH, "dsl": DSL, "scope": ""})


async def read_abp():
    return await execute_tool(TOOLSET, "Read", {"assetPath": ABP_PATH, "scope": "", "bIncludePositions": False})


for name in NAMES:
    path = RETARGET_PATH + "/AM_" + name
    seq = unreal.load_asset(path)
    before = seq.get_editor_property("bForceRootLock")
    seq.set_editor_property("bForceRootLock", True)
    after = seq.get_editor_property("bForceRootLock")
    saved = unreal.EditorAssetLibrary.save_loaded_asset(seq, only_if_is_dirty=False)
    out["root_lock"].append({"asset": path, "before": before, "after": after, "rate_scale": seq.get_editor_property("rate_scale"), "saved": saved})

write_res = asyncio.run(write_abp())
out["dsl"]["write"] = write_res.get("returnValue", write_res)
out["dsl"]["read"] = asyncio.run(read_abp()).get("returnValue", {})
out["dsl"]["saved"] = unreal.EditorAssetLibrary.save_asset(ABP_PATH, only_if_is_dirty=False)
with open("D:/XunProject/Saved/Logs/m5_fix_abp_locomotion_report.json", "w", encoding="utf-8") as fh:
    json.dump(out, fh, ensure_ascii=False, indent=1, default=str)
unreal.log("M5_FIX_ABP_LOCOMOTION_DONE")
