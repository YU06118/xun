# M4-6 装备法宝 QA 报告

- 模块：M4-6 装备与法宝（五格普通装备 / 五品阶词条 / 2·4 件套 / 法宝炼器·蕴养·器灵·强化，复用 M4-1 等级境界、M4-2 属性加点、M4-3 天赋乘区、M4-4 突破口径）
- 工作目录：`D:\文档\游戏文件\游戏骨架\_wt\m4-6-equipment\xun`（worktree `feat/m4-6-equipment`，起点 bfe28a4，已合入 M4-1~M4-4 与 v1.11 雅咪彩蛋）
- 探针存档：仅用槽 4，跑完 `SaveManager.clear_slot(4)` 清理；未触碰全局旧存档、未 kill 其他 Godot 进程；未执行任何 git 写操作（提交在本报告之后）。
- 首轮结论：通过，无 P0；复验整改轮处置 P1-1 及 3 条顺带项，复验后全绿。遗留 P2 见 §8。

## 1. 口径与依据

依据计划书 v1.11 §6.6（行 1324–1353），以原文口径为准：

| 项 | 依据（计划书 §6.6） | 落地位置 |
| --- | --- | --- |
| 五格：武器 / 衣服 / 头盔 / 鞋 / 饰品；武器通用不绑流派；普通装备只分品阶与词条，不强化 | 行 1326 | `equipment_system.SLOT_IDS`；`equipments.csv.slot`；普通装备无强化入口 |
| 五品阶：素 白 1–2 / 青 绿 2–3 / 湛 蓝 3–4 / 紫 紫 4–5 / 金 金 5–6 | 行 1328–1334 | `ranks.csv`（affix_min/affix_max、base_mult）；`affixes.csv` |
| 套装：2 件二件套、4 件四件套，五格自由混搭 | 行 1336 | `sets.csv`（two_attr/two_value、four_attr/four_value）；`set_summary()` |
| 法宝同时带 2–3 件，走「炼器 + 蕴养 + 器灵 + 少量词条」 | 行 1341 | `artifacts.csv`；`equipment_rules.csv`（artifact_slot_min/max） |
| 炼器：Boss 主材 + 普通副材；蕴养：浮生钱 + 灵材，词条小幅成长；器灵：少数法宝蕴养满级觉醒专属被动，不保证每件都有 | 行 1343–1345 | `refine_artifact()` / `nourish()` / 器灵觉醒分支 |
| 强化：只有法宝能强化；失败掉 1 级，不碎 | 行 1346 | `enhance()`；`artifact_enhance.csv`；失败 `max(0, enhance−1)`，法宝不消失 |
| 成功率：+1~+3 100% / +4~+6 80% / +7~+9 55% / +10 30%；失败掉 1 级 | 行 1348–1353 | `artifact_enhance.csv` 四阶段；`_enhance_rate()` 按目标等级查表 |

## 2. 改动文件清单

### 新增文件（M4-6 自有，手写）

| 文件 | 说明 |
| --- | --- |
| `data/numbers/ranks.csv` | 品阶表 5 行：素/青/湛/紫/金；词条区间、品阶基础倍率 base_mult |
| `data/numbers/affixes.csv` | 词条表 10 行：属性键、数值、适用品阶区间、名称 |
| `data/numbers/equipments.csv` | 普通装备 19 行：单件 9（木剑/铁剑/布衣/皮衣/布带/铁盔/草鞋/皮靴/假人面具）+ 松鳞套 5 + 烟霞套 5；含槽位、品阶、套装、词条、基础三围与暴击/闪避 |
| `data/numbers/sets.csv` | 套装表 2 行：松鳞（二件 攻击+12 / 四件 生命+300）、烟霞（二件 防御+10 / 四件 闪避+0.03） |
| `data/numbers/artifacts.csv` | 法宝表 6 行：听雾/泥丸/引路灯/醒酒石/断旗/天外铁；主材、蕴养上限、是否有器灵、器灵攻防加成 |
| `data/numbers/artifact_enhance.csv` | 强化阶段表 4 行：+1~3 / +4~6 / +7~9 / +10 成功率与失败结果 |
| `data/numbers/equipment_rules.csv` | 规则表 10 行：法宝槽位上下限、强化上限、强化每级百分比、蕴养成长/金钱基数/灵材、普通炼器副材 |
| `scripts/systems/equipment_system.gd` | `class_name EquipmentSystem`，RefCounted 模式；穿卸/替换、词条品阶加成汇总、套装判定、法宝入槽/卸下、炼器、蕴养、器灵觉醒、强化成功/失败降级、存档清洗容错、加成汇总接口 |
| `tests/test_m4_6_equipment.gd` | headless 测试，156 条断言（覆盖见 §5.1） |
| `tests/capture_m4_6_equipment.gd` | 真实窗口探针（opengl3，1920×1080） |
| `docs/qa/screenshots_m4_6/` | 3 张实拍截图（见 §6） |
| `docs/qa/m4_6_equipment.md` | 本报告 |

### 共享文件改动点（小而集中）

| 文件 | 改动 |
| --- | --- |
| `scripts/autoload/game_state.gd` | 新增 `equipment_system` 字段，`_ready` 建实例并 `sanitize()`；新增 `recalc_after_equipment_change()`；`to_dict/from_dict` 本就带 `equipment` 往返，读档后再 `sanitize()` 清洗坏值；`reset()` 清空装备字典并清洗；`equipment` 字典缺字段 / 类型错 / 越界均容错 |
| `scripts/systems/stats_system.gd` | `recalc` 在天赋乘区之后叠加装备扁平加区 `eq_flat`（hp/mp/atk/def/speed/crit/dodge）与器灵乘区 `eq_mult`（hp/atk/def）；空装备时加区全 0、乘区全 1，M4-2 既有断言不受影响 |
| `scripts/ui/system_panel.gd` | 新增第 7 个页签 `TAB_EQUIP=6`（TABS 末位「装备法宝」）；五格槽位行、目录装备卡片、套装激活摘要、已携法宝卡片（蕴养 Lv/强化 +N/器灵状态 + 蕴养/强化/卸下按钮）、未入手法宝炼器卡片（主材+副材消耗 + 炼器按钮）；反馈走既有 `_set_equip_status`；控件名 `GearBtn_<id>`、`EquipUnequip_<slot>`、`ArtifactNourish_<id>` / `ArtifactEnhance_<id>` / `ArtifactUnequip_<id>`、`RefineBtn_<id>` |
| `data/localization/zh_CN.csv` | 装备法宝页签 / 槽位 / 品阶词条 / 套装 / 法宝 / 炼器蕴养器灵强化 / 反馈与拒绝原因文案；数据行 186 → 187 |
| `data/localization/en_US.csv`、`ja_JP.csv`、`zh_TW.csv` | 同步补本切片新键；既有旧键缺失 backlog 沿用既有，未在本切片补 |
| `tools/validate_data.py` | 新增七表契约（表头 / 行数）、装备·套装·法宝·强化·规则引用校验；zh_CN 期望行数 186 → 187 |
| `tests/validate_data.gd` | 七表行数与引用抽查；zh_CN 行数 186 → 187 |
| `scripts/main.gd` | 复验 R-7：首开面板 toast「五页签」改为「七页签」（纯文案） |

### 自动生成产物（import 产物，非手写）

七张新表 `.csv.import`、`equipment_system.gd.uid`；其余既有 `.uid` / `.translation` 为 `--import` 刷新或既有未跟踪产物，不纳入本切片提交。

## 3. 逐条落地对照

### 3.1 五格普通装备

- 槽位固定 `weapon / armor / helmet / boots / accessory`，与 `equipments.csv.slot` 列一致。
- `equip(id)`：目录存在且未穿 → 同槽旧件回 `bag` 记录，新件入槽；`already_equipped` 拒绝重复穿。
- `unequip(slot)`：空槽拒绝 `empty_slot`；卸下件回 `bag`。
- 同槽替换：旧件自动入 bag，不丢失；目录件当前不校验背包持有（掉落 / 商店入库归后续背包模块，见 §8）。

### 3.2 品阶与词条

- 每件基础三围按品阶 `base_mult` 缩放（素 1.00 / 青 1.05 / 湛 1.10 / 紫 1.18 / 金 1.28）。
- 词条按 `affixes.csv.attr` 进对应扁平加区；暴击 / 闪避为追加值，不乘品阶倍率。
- 品阶词条区间写在 `ranks.csv`，规则数值不在脚本硬编码。

### 3.3 套装 2 / 4 件

- `set_summary()` 统计已穿同套装件数；≥2 触发二件套加成，≥4 触发四件套加成，两套可并存。
- 面板摘要行展示「套装名 · n/5 ｜ 二件套 ✓/— ｜ 四件套 ✓/—」。

### 3.4 法宝入槽

- 容量读 `artifact_slot_max`（3）；已满拒绝 `slots_full`。
- 新法宝实例初始：蕴养 Lv.1、强化 +0、器灵未觉醒。
- `artifact_slot_min=2` 目前仅作 UI 提示，代码不强制拒绝低于 2 件（见 §8 P2-1）。

### 3.5 炼器

- 消耗法宝行 `craft_material × craft_count` + 规则表普通副材 `refine_common_material × refine_common_count`；主材 / 副材任一不足拒绝 `no_material`，一件不扣。
- 满员（已携 `artifact_slot_max` 件）拒绝 `slots_full`，与入槽同口径，材料 / 金钱一件不扣。
- 炼器成功生成新法宝入槽；已携法宝不可重复炼器（`already_equipped`）。

### 3.6 蕴养与器灵

- 蕴养金钱 = `artifact_nourish_money_base × 当前等级`；灵材 = 规则表 `artifact_nourish_material × artifact_nourish_material_count`。
- 满级拒绝 `max_level`；钱不足 `no_money`；灵材不足 `no_material`；未携带 `not_found`。
- 满级且法宝行 `has_spirit=1` 时觉醒器灵，`spirit=true`；器灵给攻击 / 防御百分比乘区（`mult_bonuses`）。

### 3.7 强化（仅法宝，失败掉 1 级不碎）

- 普通装备无强化入口；强化只对已携法宝开放。
- 成功率按目标强化等级查 `artifact_enhance.csv`：+1~3 100%、+4~6 80%、+7~9 55%、+10 30%。
- 成功 `enhance+1`，封顶 `artifact_enhance_max=10`；失败 `max(0, enhance−1)`，法宝不碎、不消失、不清蕴养等级与器灵。
- `enhance(id, roll)` 支持注入 `roll ∈ [0,1)` 复现成功 / 失败两路；无注入走系统随机。

## 4. 公式与样例复算

### 4.1 属性接入（StatsSystem.recalc）

```
max_hp    = (基础 hp + 生命加点 × 每点生命) × hp天赋乘区 × 器灵 hp 乘区 + 装备 hp 扁平加区
max_mp    = 基础灵力 + 灵力加点 × 每点灵力 + 装备 mp 扁平加区
attack    = (基础 atk + 攻击加点 × 每点攻击) × atk天赋乘区 × 器灵 atk 乘区 + 装备 atk 扁平加区
defense  = (基础 def + 防御加点 × 每点防御) × def天赋乘区 × 器灵 def 乘区 + 装备 def 扁平加区
speed     = 基础速度 + 速度加点 × 每点速度 + 装备 speed 扁平加区
crit/dodge = 基础 + 加点 + 既有词条追加 + 装备扁平加区（夹取区间沿用 M4-2）
```

空装备：扁平加区全 0、器灵乘区全 1，属性与 M4-2 基线一致。

### 4.2 法宝成长缩放

- 法宝面板值 = 基础值 ×（1 + 蕴养成长 ×（Lv−1））×（1 + 强化百分比 × 强化等级）
- 默认参数（`equipment_rules.csv`，可调）：蕴养成长 0.10、强化每级 5%、金钱基数 50（×当前等级）。
- 探针实测：听雾 蕴养 Lv.2、强化 +1、器灵未觉醒，攻击 10（基础 atk 经 Lv.2 / +1 缩放）。

### 4.3 测试复算样例（headless 断言覆盖）

- 穿木剑（素，攻击 8，词条锋锐）：攻击加区相对空装增量 ≥8；同槽换件后旧件回 bag。
- 假人面具：闪避 = 词条 0.02 + 面具 0.02 = 0.04。
- 松鳞 2 件 → 二件套攻击 +12；4 件 → 再加生命 +300；烟霞 2 件 → 防御 +10；4 件 → 闪避 +0.03。
- 强化失败：+2 法宝失败后降到 +1，法宝仍在；0 级失败不出现负数等级。
- 存档往返：slots / artifacts / bag 字段一致；坏档类型错、越界等级、表外 id 经 `sanitize()` 剔除或夹取，不崩。

## 5. 门禁结果

| 门禁 | 本次结果 | 说明 |
| --- | --- | --- |
| `pwsh -File tests/run_regression.ps1` | **1223 pass / 0 fail / 0 script_error** | `test_m4_6_equipment.gd` 156 条断言；既有 `test_*.gd` 未改弱未删 |
| `python tools/validate_data.py` | **116 pass / 0 fail** | 七表契约、引用校验、zh_CN 行数同步 |
| `tests/validate_data.gd`（回归内） | **47 pass / 0 fail** | 七表行数与引用抽查、zh_CN 行数同步 |
| `tests/test_m4_6_equipment.gd`（headless） | **156 pass / 0 fail** | 单切片断言，见 §5.1 |

### 5.1 新增 headless 测试覆盖（test_m4_6_equipment.gd，156 断言）

- 表加载：七表可读、品阶 / 词条 / 套装 / 法宝 / 强化 / 规则行在位；烟霞佩闪避值在 `dodge_add`、暴击列为 0（复验 P2-4）。
- 五格穿卸：穿上入槽、卸下回 bag、同槽替换旧件回收、重复穿拒绝、空槽卸下拒绝。
- 拒绝分支：未知装备、已装备、空槽、法宝已满、法宝未携带、材料不足、金钱不足、满级、未知法宝。
- 品阶词条：基础值按品阶倍率、词条进对应加区、闪避 / 暴击追加。
- 套装：2 件触发二件套、4 件触发四件套、不足件数不激活。
- 法宝槽：容量上限 3、已满拒绝、重复携带拒绝。
- 炼器：主材 + 副材足量成功入槽、不足不扣材料；满 3 件后炼器第 4 件返回 `slots_full`，法宝数与材料 / 金钱均不变（复验 P1-1）。
- 蕴养与器灵：升级、金钱 / 灵材消耗、满级觉醒器灵、无器灵法宝不觉醒；低等级却带器灵标志的坏值经 `sanitize()` 清除（复验 P2-2）。
- 强化：注入 roll 成功 +1 / 失败 −1、0 级下限保护、封顶 +10 拒绝。
- 容错：旧档缺字段、类型错、等级 / 强化越界、表外 id 清洗后不崩。
- 存档往返：to_dict/from_dict 字段一致；坏档回落默认。
- 属性重算：穿卸后 `GameState.attack/defense/...` 增量正确；空装加区归零。
- 文案键：本切片 51 个本地化键在 zh_CN 表全部存在。

## 6. 实机探针与截图

- 运行参数：`--rendering-driver opengl3 --resolution 1920x1080`，RTX 3050 Laptop / OpenGL 3.3 / max_fps=60；探针进入大世界 → 开系统面板 → 切「装备法宝」页签。
- 探针结果：**9 项检查通过 / 0 失败**；**0 SCRIPT ERROR**。
- 空闲 FPS：**60.0 fps**（135 帧 / 2.25s，空闲段采样，前 15 帧热身不计）。

| 截图 | 内容 | 核对结论 |
| --- | --- | --- |
| `docs/qa/screenshots_m4_6/equip_tab_empty.png` | 初始态：标题「装备法宝（装备 0/5 · 法宝（0/3））」、五格空槽、木剑 / 铁剑目录卡片与装备按钮、规则提示 | 页签在位、空槽占位、目录卡片与按钮齐全；占位符已替换，无默认灰黑控件 |
| `docs/qa/screenshots_m4_6/equip_worn.png` | 穿上木剑后：金色反馈「已穿上『木剑』」、武器槽木剑 品阶·素 词条锋锐 攻击 8 + 卸下按钮、目录卡片金色选中点、标题 1/5 | 穿戴反馈、槽位行、卸下按钮、选中态齐全；无叠压 / 纯色块 |
| `docs/qa/screenshots_m4_6/artifact_panel.png` | 法宝区：听雾 蕴养 Lv.2 强化 +1、器灵未觉醒、攻击 10，蕴养 / 强化 / 卸下三按钮；上方可见烟霞套目录卡片 | 法宝卡片字段与三按钮齐全；器灵未觉醒文案在位；未入手法宝炼器卡片在目录下方滚动区 |

## 7. 待确认项默认取值

1. **法宝槽位下限**：`artifact_slot_min=2` 已入规则表与 UI 提示，代码暂不强制拒绝低于 2 件；是否要在 `equip_artifact` 加下限闸门，待哲确认（见 §8 P2-1）。
2. **成长数值**：蕴养成长 0.10、强化每级 5%、蕴养金钱基数 50×等级为默认设计值，全部在 `equipment_rules.csv` / `artifact_enhance.csv` 可调，后续按实机手感与经济曲线再调。
3. **目录持有校验**：当前装备目录件不校验背包持有，掉落 / 商店入库链路归后续背包模块；bag 字典已存档记录，暂无背包 UI。
4. **存档兼容**：`equipment` 入存档信封；旧档 / 坏档缺字段回落默认（空槽、空法宝、空 bag），等级 / 强化夹到合法区间，表外 id 剔除。
5. **缺失兜底**：数据表缺失或行缺列时，规则接口回落安全默认值并 `push_warning`，不崩。

## 8. 遗留与边界

- **P2-1 法宝槽下限未强制**：计划书口径「同时带 2–3 件」，当前只在上限 3 处做闸门，下限 2 仅提示；若要硬性拒绝卸下到 1 件以内，需在 `unequip_artifact` 补判定。
- **P2-2 长列表按钮鼠标落点**：法宝 / 炼器卡片在 ScrollContainer 裁切区时，真实鼠标点击可能命中不到被裁切的按钮；实机需先滚动到可视区再点。探针走面板处理器直调 `_on_artifact_action` 绕过鼠标几何问题，等价按钮回调。
- **P2-3 来源链路未接**：法宝来源按计划书有炼器 / 掉落 / 任务 / 商店四路，本切片只落地炼器入口；掉落、任务奖励、商店售卖接入待后续模块。
- **P2-4 背包 UI 未做**：卸下与替换产生的 bag 记录已存档，但无背包页面展示；归后续背包模块。
- **P2-5 旧语言键 backlog**：en_US / ja_JP 既有 talent / breakthrough / yami 等旧键缺失为既有 backlog，本切片未补；本切片新增键已在四语言表同步。
- 未做：装备 / 法宝图标与水墨风立绘、穿戴与炼器演出动画、套装 / 器灵被动在战斗内的实际触发表现（数值已进面板属性，战斗联动待战斗模块核对）。

## 9. 整改记录

| 编号 | 问题 | 处置 | 验证 |
| --- | --- | --- | --- |
| R-1 | 法宝分区标题复用了带 `{used}/{max}` 占位符的 `equip.section_artifact`，未替换导致占位符直出 | 拆出新键 `equip.artifact_owned`（纯「法宝」），概览标题仍用带占位符的键并在调用处替换；四语言表补键，测试键列表同步 | 截图 `artifact_panel.png` 标题显示「法宝」；概览标题 `法宝（0/3）` 占位符已替换；单测通过 |
| R-2 | GDScript 类型推断：`es` 为 Variant，`:= es.xxx()` 推断不出类型触发 Parse Error，连带拖垮面板实例化相关旧测试 | 面板 / 探针 / 测试内相关变量改显式 `Dictionary` / `Array` / `bool` / `String` / `int` / `VScrollBar` 类型 | 回归 0 script_error，m3b / m3c / m4-4 / yami 旧测试全部恢复 |
| R-3 | 探针点击长列表底部按钮不触发 pressed（按钮被 ScrollContainer 裁切） | 法宝动作改走面板处理器直调；穿戴阶段木剑按钮在可视区，保留真实点击 | 探针 9 项检查通过，0 SCRIPT ERROR |
| R-4（复验 P1-1） | 炼器 `refine_artifact()` 绕过法宝槽上限，满 3 件后可炼出第 4 件；原只查未知 / 已携 / 材料 | 入槽前补与 `equip_artifact()` 同口径容量判定，满员返回 `slots_full`；闸门在材料 / 金钱校验之前，失败一件不扣 | 单测：满 3 件炼器醒酒石返回 `slots_full`，法宝数仍 3、主材 / 副材未扣；回归 0 fail |
| R-5（复验 P2-4） | `equipments.csv` 烟霞佩 `0.02` 错落在 `crit_add` 列、`dodge_add=0` | 数值挪回 `dodge_add`，`crit_add=0` | 单测：烟霞佩闪避列 0.02、暴击列 0；数据校验通过 |
| R-6（复验 P2-2） | `sanitize()` 器灵标志只查 `has_spirit=1`，不校验 `level>=max`，低等级 `spirit=true` 坏值残留 | 器灵清洗追加 `lv >= max_lv` 条件；低等级坏值清除、等级保留 | 单测：断旗 Lv.1 带器灵标志的坏档清洗后 `spirit=false`、等级 1；听雾满级器灵保留 |
| R-7（复验 P2-6） | `main.gd` 首开面板 toast「底部五页签」过时，现 7 页签 | 文案改为「底部七页签」 | 回归 0 script_error；纯文案改动 |
