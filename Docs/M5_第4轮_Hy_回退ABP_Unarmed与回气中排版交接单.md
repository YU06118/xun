# 《醺》M5 第 4 轮 · Hy · 回退 ABP_Unarmed 与「回气中」排版交接单

日期：2026-12-31
角色：Hy（仅 UE5 表现层：动画引用与 HUD 排版）
分支：`fix/hy-unarmed-and-hud-label`（从 `main@009c28e` 切出；未合并 `main`、未 push）
状态：**待作者 PIE 实机复核**（未标「已验收」）

## 1. 结论与改动范围

1. `BP_PlayerCharacter.CharacterMesh0.AnimClass` 由 `ABP_Xun_C` 切回 `ABP_Unarmed_C`，编译保存并经新开只读进程复核落盘值；`Content/Animations/` 全部 Mixamo 与 `ABP_Xun` 存档完整保留。
2. `XunCombatHUD.cpp` 仅调整「回气中 / 精力不足 / 破防」小签的坐标，上移至 HP 条上方独立一行、右对齐条右缘，与右侧血量数字错行；色板 `PaperBase` / `InkText` 与 `GEngine->GetMediumFont()` 均保留，未改其他 HUD 元素，未加回「饮用中」进度条。

| 文件 | 行号 | 改动 |
| --- | --- | --- |
| `Content/Blueprints/BP_PlayerCharacter.uasset` | 二进制 | `CharacterMesh0.AnimClass`：`ABP_Xun_C` → `ABP_Unarmed_C`；40355 → 40388 bytes |
| `Source/XunGame/UI/XunCombatHUD.cpp` | 245–248 | `TagX` 改为 `OffsetX + BarWidth - TextWidth`；新增 `TagY = OffsetY - TextHeight - 8.0f * DpiScale`；纸底与文字沿 `TagY` 绘制 |

## 2. 顶部余量核对

`DpiScale = Clamp(ClipY / 1080.0f, 0.5f, 2.5f)`，`OffsetY = 43.0f * DpiScale`（`DT_UIStyleTokens: HUD_VitalsOffsetY = 43`），`TagScale = (18.0f * DpiScale) / 14.0f`。

只读探针 `Saved/Logs/m5_r4_hy_canvas_probe.json` 用 `UCanvas::clipped_text_size` 实测默认中文字体（Roboto，`legacy_font_size = 10`）在 `Scale = 18/14` 下 `"回气中"` 为 **宽 50、高 19**，即 `TextWidth = 50D`、`TextHeight = 19D`。

| DpiScale | OffsetY | TagY | 纸底顶缘 `TagY - 6D` | 纸底底缘 | HP 数字 Y `OffsetY - 1D` | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| 0.5（最小） | 21.5 | 8.0 | 5.0 | 18.0 | 21.0 | 不越顶、不压字 |
| 1.0（1080p） | 43.0 | 16.0 | 10.0 | 35.0 | 42.0 | 不越顶、不压字 |
| 2.5（最大） | 107.5 | 40.0 | 25.0 | 87.5 | 105.0 | 不越顶、不压字 |

解析式：`TagY = (43 - 19 - 8)D = 16D > 0`，纸底顶缘 `= 10D > 0`，纸底底缘 `= OffsetY - 8D`，与 HP 数字纵向间隔 `≥ 7D`；纸底右缘 `= OffsetX + BarWidth + 6D`，与数字起点 `OffsetX + BarWidth + 10D` 横向间隔 `4D`。`TagY < 0` 触发停工的条件未出现，无需硬裁。

## 3. 编译证据

命令：`"D:/UE5/UE_5.9/Engine/Build/BatchFiles/Build.bat" XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE -Abslog="D:\XunProject\Saved\Logs\build_m5_r4_hy.log"`

日志路径：`D:\XunProject\Saved\Logs\build_m5_r4_hy_stdout.log`（UBT Abslog：`D:\XunProject\Saved\Logs\build_m5_r4_hy.log`）

```text
[1/5] Compile [x64] Module.XunGame.cpp
[2/5] Compile [x64] XunCombatHUD.cpp
[3/5] Link [x64] UnrealEditor-XunGame.lib
[4/5] Link [x64] UnrealEditor-XunGame.dll
[5/5] WriteMetadata XunProjectEditor.target [NoUba]

Total time in Unreal Build Accelerator local executor: 17.46 seconds
Result: Succeeded
```

## 4. 重开进程只读 AnimClass 探针

写入进程：`UnrealEditor-Cmd.exe` `-ExecutePythonScript="D:\XunProject\Saved\Temp\m5_r4_hy\set_abp_unarmed.py"`，日志 `D:\XunProject\Saved\Logs\m5_r4_hy_set_abp.log`，报告 `m5_r4_hy_set_abp_report.json`；`compile_ok = true`、`saved = true`。

复核进程（另起一次，重新加载磁盘资产，只读）：`UnrealEditor-Cmd.exe` `-ExecutePythonScript="D:\XunProject\Saved\Temp\m5_r4_hy\verify_abp_unarmed.py"`，日志 `D:\XunProject\Saved\Logs\m5_r4_hy_verify_abp.log`，报告 `D:\XunProject\Saved\Logs\m5_r4_hy_verify_abp_report.json`：

```json
{
 "bp_loaded": true,
 "anim_classes": [
  {
   "component": "/Game/Blueprints/BP_PlayerCharacter.Default__BP_PlayerCharacter_C:CharacterMesh0",
   "anim_class": "/Game/Characters/Mannequins/Anims/Unarmed/ABP_Unarmed.ABP_Unarmed_C",
   "mesh": "/Game/Characters/Mannequins/Meshes/SKM_Manny_Simple.SKM_Manny_Simple",
   "mesh_skeleton": "/Game/Characters/Mannequins/Meshes/SK_Mannequin.SK_Mannequin"
  }
 ],
 "errors": [],
 "abp_target_skeleton": "/Game/Characters/Mannequins/Meshes/SK_Mannequin.SK_Mannequin",
 "abp_generated_class": "/Game/Characters/Mannequins/Anims/Unarmed/ABP_Unarmed.ABP_Unarmed_C"
}
```

骨架兼容判定：`ABP_Unarmed.TargetSkeleton` 与 `SKM_Manny_Simple.Skeleton` 均为 `SK_Mannequin`，`errors = []`。

## 5. 注释与 docstring 检查

`XunCombatHUD.cpp` 与 `XunCombatHUD.h`：`// = 0`、`/* = 0`、`*/ = 0`、三引号 docstring `= 0`。本轮 0 新增注释，符合「每文件/大阶段最多 1 行简短职责注释」上限。

## 6. 受保护文件 SHA-256 对比

开工前基线与完工后逐项一致（前 16 位 / 全值）：

| 文件 | SHA-256（前 16 位） | 对比 |
| --- | --- | --- |
| `Source/XunGame/Character/XunPlayerCharacter.h` | `7b97d411b0b75a20` | 一致 |
| `Source/XunGame/Character/XunPlayerCharacter.cpp` | `50793c868f4c7188` | 一致 |
| `Source/XunGame/UI/XunCombatHUD.h` | `cddbed62f56b6208` | 一致 |
| `Content/Input/IMC_Prologue.uasset` | `b0bb2d251de0c15b` | 一致 |
| `Content/Input/IMC_Combat.uasset` | `38ce41d0b52f5847` | 一致 |
| `Content/L_Ch01_Prologue.umap` | `8f5941b4a8b67b47` | 一致 |
| `Content/L_Test_M2_Movement.umap` | `582f327b6c149335` | 一致 |
| `Content/L_Test_M3_Enemies.umap` | `b8ae7e2262551ba2` | 一致 |

`XunWineSubsystem.h/.cpp`、`XunRuleSubsystem.h/.cpp` 及 `Content/Animations/` 全部资产在 `git status --short` 中无条目，工作区内容与 `HEAD` 一致，未改动、未删除。

## 7. Git 状态

```text
$ git diff --stat
 Content/Blueprints/BP_PlayerCharacter.uasset | Bin 40355 -> 40388 bytes
 Source/XunGame/UI/XunCombatHUD.cpp           |   7 ++++---
 2 files changed, 4 insertions(+), 3 deletions(-)

$ git status --short
 M Content/Blueprints/BP_PlayerCharacter.uasset
 M Source/XunGame/UI/XunCombatHUD.cpp
```

本交接单为新建文件，写入后 `git status --short` 将另含 `?? Docs/M5_第4轮_Hy_回退ABP_Unarmed与回气中排版交接单.md`。未提交、未合并 `main`、未 push。

## 8. 待作者 PIE 实机复核

1. 默认 PIE 进 `L_Test_M3_Enemies`：角色埋地与摆锤问题消失，移动/格挡/闪避表现与 `ABP_Unarmed_C` 基线一致。
2. 触发体力恢复延迟（闪避或格挡后 0.8 s 内）：左上「回气中」小签位于 HP 条上方独立一行，与 `84/300` 等右侧血量数字零重叠、不越出视口顶部；「精力不足」「破防」同样不压字。
3. 纸底 `#E8DEC8`、墨字 `#1F1C18` 与既有中文字体清晰无方块，其他 HUD 元素（灵力条、左下复苏/酒葫芦/快捷槽、右上任务简栏、Boss/敌方血条）无回退。

风险提示：本轮仅完成编译与静态/资产探针验证，未启动 PIE 做像素级实机确认；保持「待作者 PIE 实机复核」直至作者实机通过。

---

## 9. 追加轮次：ABP_Xun 埋地/摆锤根因修复 + HUD 清晰度修正

日期：2026-12-31
角色：Hy（仅表现层：动画资产、AnimBP 引用、HUD 绘制缩放）
状态：**待作者 PIE 实机复核**（未标「已验收」；本节结论取代 §1–§8 的 `ABP_Unarmed` 回退状态）
开工核对：已读本交接单与 `Docs/M5_第1轮_Hy_Mixamo动画与ABP_Xun交接单.md`；无 UnrealEditor 进程占用工作区；`游戏素材/` 为作者 04:07 放入的美术素材包，未触碰。

### 9.1 逐项排查与根因

| 排查项 | 实读证据 | 判定 |
| --- | --- | --- |
| 骨骼重定向 | `IKRT_MixamoToManny` op 栈 5 项；`op3 = Root Motion`（`COPY_FROM_SOURCE_ROOT` + `COPY_HEIGHT_FROM_SOURCE`，启用）、`op0 = Pelvis Motion`（`translation_alpha=1`、`rotation_alpha=1`、`scale_horizontal=1`、`affect_ik_horizontal=1`、`floor_constraint_weight=0`）；源 `Hips` → 目标 `root`（脚底原点） | **主因**：源 Hips 的根位移/旋转被完整拷到脚底 `root` 骨 |
| 根骨骼位移 | 原 8 条重定向序列 `root_motion=False`，却含绝对位移：`AM_Walking` Y 1.5→178.6 cm、`AM_Running` Y 1.0→295.0 cm、`AM_Stand_To_Roll` Y 0.9→435.7 cm / Z 97→24.3 cm、`AM_Sword_And_Shield_Attack` Y 1.3→259.9 cm、`AM_Dying` Z 101.2→15.3 cm；`root` 旋转 `AM_Stand_To_Roll` roll -8.6°→+57.5°→-131.0°、`AM_Sword_And_Shield_Attack` yaw +11.6°→+169.3°→-20.5° | **主因**：Root Motion 关闭后 UE 不把位移转成胶囊体移动，网格相对静止胶囊体漂移/绕脚底旋转（摆锤），翻滚/死亡时骨盆 Z 跌到 15–24 cm（埋地） |
| 混合空间速度阈值 | `BS_XunLocomotion` 轴 `Speed 0..600`，3 采样 `AM_Idle@0`、`AM_Walking@220`、`AM_Running@520`；ABP 转换 `Speed > 10` / `< 10` | 非根因；问题在于采样动画非 in-place。修正后阈值与章节移动速度 520 匹配，未改 |
| 蒙太奇槽位 | 4 个蒙太奇均 `DefaultSlot`，`ABP_Xun` `Slot_0` 串在 `StateMachine(Locomotion)` 后，长度 1.2/0.433/2.367/1.3 s | 非根因；槽位与状态机结构正确，未改 |
| HUD 低分辨率/字体 | `Config/` 无 `r.ScreenPercentage` 覆盖（引擎默认 TSR 100%）；`GEngine->GetMediumFont()` = `Roboto`（`FontCacheType=RUNTIME`、`legacy_font_size=10`、中文回退 `DroidSansFallback`）。原 `TextScale=(18*D)/14=1.2857` 将小字号字形图集放大 ~29%，1080p 下发虚 | **主因**：字体放大糊化，非低分辨率渲染 |

### 9.2 本轮改动

| 文件 | 改动 |
| --- | --- |
| `Content/Animations/IK/IKRT_MixamoToManny.uasset` | `op3 Root Motion` 置 disabled；`op0 Pelvis Motion` 的 `translation_alpha=0`、`rotation_alpha=0`、`scale_horizontal=0`、`affect_ik_horizontal=0` |
| `Content/Animations/MixamoAssets/Retargeted/AM_*.uasset`（8 条） | 用修正后的 IKRT 批量重重定向并保存；`root` 恒为 `(0,0,0)` / 恒等旋转，`pelvis` 恒为参考站姿 `(0,2.3,95.9)`，仅四肢/躯干链保留动画；`root_motion=False` |
| `Content/Blueprints/BP_PlayerCharacter.uasset` | `CharacterMesh0.AnimClass`：`ABP_Unarmed_C` → `ABP_Xun_C`（与 `HEAD@009c28e` 一致，故 `git diff` 无条目）；编译保存 |
| `Source/XunGame/UI/XunCombatHUD.cpp` | 新增 `HUDTextScale(FontSize, DpiScale)`：以 18 px 为基准并在 `±0.25` 内吸附到 `1.0`，消除 1080p 下 1.2857× 字形放大；全部字号缩放改走该 helper；`DrawBar` 与「回气中」纸底/文字坐标做整数像素对齐 |

保留：`Content/Animations/MixamoAssets/Raw/`、`SK_Mixamo_*`、`IKRig_*`、`BS_XunLocomotion`、4 个蒙太奇、`ABP_Xun`、`XunAnimInstance.*`、所有 CSV / IMC_* / `.umap` 与规则子系统均未改动。

### 9.3 编译证据

命令：`"D:/UE5/UE_5.9/Engine/Build/BatchFiles/Build.bat" XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE -Abslog="D:\XunProject\Saved\Logs\build_m5_r5_hy.log"`

日志：`D:\XunProject\Saved\Logs\build_m5_r5_hy_stdout.log`（Abslog：`D:\XunProject\Saved\Logs\build_m5_r5_hy.log`）

```text
[1/4] Compile [x64] XunCombatHUD.cpp
[2/4] Link [x64] UnrealEditor-XunGame.lib
[3/4] Link [x64] UnrealEditor-XunGame.dll
[4/4] WriteMetadata XunProjectEditor.target [NoUba]

Total time in Unreal Build Accelerator local executor: 11.99 seconds
Result: Succeeded
```

### 9.4 落盘探针（新开只读进程）

`D:\XunProject\Saved\Logs\m5_r5_hy_final_verify.json`（日志 `m5_r5_hy_final_verify.log`）：`errors = []`

```json
{"anim_classes": [{"component": "/Game/Blueprints/BP_PlayerCharacter.Default__BP_PlayerCharacter_C:CharacterMesh0",
  "anim_class": "/Game/Animations/ABP_Xun.ABP_Xun_C",
  "mesh_skeleton": "/Game/Characters/Mannequins/Meshes/SK_Mannequin.SK_Mannequin"}],
 "abp": {"class": "/Game/Animations/ABP_Xun.ABP_Xun_C", "skeleton": "/Game/Characters/Mannequins/Meshes/SK_Mannequin.SK_Mannequin"},
 "ikrt": {"op0_translation_alpha": 0.0, "op0_rotation_alpha": 0.0, "op3_name": "Root Motion", "op3_enabled": false}}
```

8 条重定序列实读：`root_motion=False`、`distinct_root_pos=1`、`distinct_root_rot=1`、`distinct_pelvis_pos=1`（恒 `(0,2.3,95.9)`）、`distinct_thigh_rot=4..5`（四肢动画正常）；ABP_Xun DSL 回读为 `StateMachine(Locomotion)` → `Slot_0` → `Root_0`，3 状态 6 转换不变。

### 9.5 HUD 清晰度与「回气中」余量

1080p（D=1）下 16/18/20/22 px 字号经 `HUDTextScale` 吸附为 `1.0`，使用原生字形图集零放大；纸底/条形整数像素对齐消除半像素边。实测 `Roboto` Scale=1.0 下 `"回气中"` 为 `39×15`：`TagY = 43 - 15 - 8 = 20 > 0`，纸底顶缘 `14 > 0`、底缘 `35`，HP 数字 Y=`42`（纵向间隔 7 px）；纸底右缘 `424`，HP 数字 X=`428`（横向间隔 4 px）。小视口 D=0.5 时 `TagY = 10 > 0`、纸底顶缘 `7 > 0`。无重叠、无越顶。

### 9.6 静态与保护核验

- 注释：`XunCombatHUD.cpp` / `.h` 的 `//`、`/*`、`*/` 与三引号 docstring 命中均为 **0**。
- 受保护文件 SHA-256（前 16 位）与开工基线一致：`XunPlayerCharacter.h 7b97d411b0b75a20`、`XunPlayerCharacter.cpp 50793c868f4c7188`、`XunCombatHUD.h cddbed62f56b6208`、`XunWineSubsystem.h de6354f3fda531b`、`XunWineSubsystem.cpp 87785901fe856389`、`XunRuleSubsystem.h dad8cf6c12c43bf1`、`XunRuleSubsystem.cpp ca6f0c490c016788b`、`IMC_Prologue b0bb2d251de0c15b`、`IMC_Combat 38ce41d0b52f5847`、`L_Ch01_Prologue 8f5941b4a8b67b47`、`L_Test_M2_Movement 582f327b6c149335`、`L_Test_M3_Enemies b8ae7e2262551ba2`。所有 CSV / DataTable / `.umap` / 规则子系统 `git status` 无条目。
- `git diff --stat`：
```text
 Content/Animations/IK/IKRT_MixamoToManny.uasset    | Bin 30379 -> 30379 bytes
 .../MixamoAssets/Retargeted/AM_Blocking.uasset     | Bin 221815 -> 212258 bytes
 .../MixamoAssets/Retargeted/AM_Dying.uasset        | Bin 5074418 -> 4581026 bytes
 .../MixamoAssets/Retargeted/AM_Hit_Reaction.uasset | Bin 1358250 -> 1282755 bytes
 .../MixamoAssets/Retargeted/AM_Idle.uasset         | Bin 756055 -> 684973 bytes
 .../MixamoAssets/Retargeted/AM_Running.uasset      | Bin 260472 -> 255159 bytes
 .../Retargeted/AM_Stand_To_Roll.uasset             | Bin 502577 -> 482898 bytes
 .../Retargeted/AM_Sword_And_Shield_Attack.uasset   | Bin 10916930 -> 10198931 bytes
 .../MixamoAssets/Retargeted/AM_Walking.uasset      | Bin 289355 -> 281154 bytes
 Source/XunGame/UI/XunCombatHUD.cpp                 |  59 ++++++++++++---------
 10 files changed, 35 insertions(+), 24 deletions(-)
```
- `git status --short`（`BP_PlayerCharacter.uasset` 恢复 ABP_Xun 后与 `HEAD` 一致，无差异）：
```text
 M Content/Animations/IK/IKRT_MixamoToManny.uasset
 M Content/Animations/MixamoAssets/Retargeted/AM_Blocking.uasset
 M Content/Animations/MixamoAssets/Retargeted/AM_Dying.uasset
 M Content/Animations/MixamoAssets/Retargeted/AM_Hit_Reaction.uasset
 M Content/Animations/MixamoAssets/Retargeted/AM_Idle.uasset
 M Content/Animations/MixamoAssets/Retargeted/AM_Running.uasset
 M Content/Animations/MixamoAssets/Retargeted/AM_Stand_To_Roll.uasset
 M Content/Animations/MixamoAssets/Retargeted/AM_Sword_And_Shield_Attack.uasset
 M Content/Animations/MixamoAssets/Retargeted/AM_Walking.uasset
 M Source/XunGame/UI/XunCombatHUD.cpp
?? Docs/M5_第4轮_Hy_回退ABP_Unarmed与回气中排版交接单.md
?? 游戏素材/
```
未提交、未合并 `main`、未 push。

### 9.7 待作者 PIE 实机复核

1. `L_Test_M3_Enemies` 默认 PIE：8 条 Mixamo 动作（待机/走/跑/翻滚/攻击/格挡/受击/死亡）均可播放，不埋地、不摆锤、无根漂移；翻滚位移由 C++ `LaunchCharacter` 驱动，表现与手感一致。
2. 1080p 下 HUD 中文字与数值锐利可读，纸底与条形边缘清晰；「回气中」小签与右侧血量数字零重叠、不越顶。
3. 格挡/受击/攻击蒙太奇通过 `DefaultSlot` 正常触发并退回 `Idle`/`Move`，无锁死。

风险提示：静态探针确认根骨/骨盆恒定为参考站姿且四肢链有动画，但翻滚的躯干整体翻转已被移除（改为原地翻滚 + C++ 位移）；请作者实机判断该表现是否可接受，未实机通过前保持「待作者 PIE 实机复核」。
