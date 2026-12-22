# 《醺》第三方参考许可审计（汇总）

> **更正注记（2026-12-22）**：本文「当前 `xun/` 工程不含任何第三方代码/素材」「无第三方」结论**作废**。该结论仅在 2026-12-20 调研时点、且仅就两份 GitHub 参考调研（思路借鉴、未复制代码）成立；此后工程已引入第三方项：piper 配音占位样本（MIT，`voice_placeholder_01.wav`）、发行字体霞鹜文楷（SIL OFL 1.1，许可文本 `assets/fonts/OFL-1.1-LXGWWenKai.txt`），引擎 Godot 为 MIT【发行登记待核实】。现行第三方登记以 `xun/docs/audio/licenses.md`（2026-12-22 修订）为准；下文 §5 登记表「当前为空」同样不再成立，保留原文仅作历史记录。两份参考调研「只借鉴思路、未复制代码」的部分结论不受影响。

> 审计日期：2026-12-20。范围：本目录两份只读调研——`github_reference_code.md`（动作玩法/存档/相机）与 `github_reference_systems.md`（规则/叙事/数据/UI）。
> 结论只针对"是否借鉴思路 / 是否可复制代码片段"，不构成法律意见。**本步骤未向 `xun/` 工程引入任何第三方代码、素材、插件或依赖。**

## 1. 总体结论

| 类别 | 内容 |
| --- | --- |
| **只可借鉴思路**（默认处置） | 本文列出的全部 MIT 仓库：设计模式、数据结构、状态机、目录组织、测试方式均可学习，**按《醺》契约用 GDScript 重写**，不逐字复制。 |
| **可复制代码，但需署名** | 仅限 MIT 仓库中确认未被第三方权利覆盖的纯代码片段。复制时必须在源文件头保留原作者版权行与 MIT 许可声明，并在许可登记表（§5）登记"仓库 URL + 文件路径 + 版权行 + 许可文本位置"；随包在制作名单/第三方声明中展示。**目前没有任何片段被复制**，登记表为空。 |
| **不能用** | 无 LICENSE 的仓库（默认保留所有权利，代码/资源/文档均不可复制）；GPL-3.0 / AGPL-3.0 仓库（copyleft，与闭源 Steam 发行目标冲突）；任何仓库内未声明许可的第三方素材/插件（如模板自带的整套第三方工具）、带 .NET 依赖的插件（标准版引擎无法运行，且本工程禁装插件）。 |
| **不适用** | Godot 编辑器主题仓库（`godot-minimal-theme`、`catppuccin/godot` 等）与游戏内 UI 无关；CSV 导入类编辑器插件会改写资源导入管线，与现有 `DataTables` 冲突，不引入。 |

**红线重申**：本工程 `project.godot` 禁止加插件/autoload 之外的依赖；不安装任何东西；不引入外部图片/音频/font 素材。所有 UI 用默认字体 + 程序化绘制；所有视觉效果按计划书 10.1 色板在工程内实现。

## 2. 许可逐项清单

### 2.1 系统/规则/叙事/数据/UI 方向（见 `github_reference_systems.md`）

| 仓库 | URL | Stars | 协议 | 用途/结论 |
| --- | --- | --- | --- | --- |
| nathanhoad/godot_dialogue_manager | https://github.com/nathanhoad/godot_dialogue_manager | 4057 | MIT | 仅借鉴：行对象 + 游标、条件/变量与显示分离、CSV 翻译导出思路；不引入插件 |
| shomykohai/quest-system | https://github.com/shomykohai/quest-system | 484 | MIT | 仅借鉴：可用/进行中/已完成三池、生命周期钩子；不引入 Resource 化任务 |
| ClarkWain/godot-arpg-kit | https://github.com/ClarkWain/godot-arpg-kit | 25 | MIT | 仅借鉴：事件总线事件名与载荷约定、计数目标/奖励拆分、测试组织 |
| timothyqiu/godot-csv-data-importer | https://github.com/timothyqiu/godot-csv-data-importer | 129 | MIT | 仅借鉴：表头→字典、数字/布尔识别、导入选项设计；不引入导入插件 |
| LiGameAcademy/GDDataForge | https://github.com/LiGameAcademy/GDDataForge | 33 | MIT | 仅借鉴：表名→加载器注册、缓存/异步加载的思路；M1 不需要 |
| rvbatt/rule-based-godot | https://github.com/rvbatt/rule-based-godot | 7 | MIT | 仅借鉴：条件→动作规则结构、迭代时机、单条仲裁 |
| Inspiaaa/ThemeGen | https://github.com/Inspiaaa/ThemeGen | 272 | MIT | 仅借鉴：语义色常量、样式继承/合并、样式工厂 |
| yaotao3000/godot-4-rpg-hud-theme-free | https://github.com/yaotao3000/godot-4-rpg-hud-theme-free | 0 | MIT | 仅借鉴：Theme 类型变体、逻辑与主题分离、无头验收脚本 |
| godothub/konado | https://github.com/godothub/konado | 150 | MIT | 仅作广度参考；200MB+、编辑器强绑定，不引入 |
| paulloz/godot-ink | https://github.com/paulloz/godot-ink | 798 | MIT | **不适用**：需 C#/.NET，本项目为标准版 GDScript |
| ephread/inkgd | https://github.com/ephread/inkgd | 402 | MIT | 仅作叙事脚本分层参考；未取全文，不引入 |

### 2.2 动作玩法/存档/相机方向（见 `github_reference_code.md`，结论照录）

| 仓库 | URL | Stars | 协议 | 用途/结论 |
| --- | --- | --- | --- | --- |
| EeroLai/abyssal-walker | https://github.com/EeroLai/abyssal-walker | 97 | MIT | 仅借鉴：锥形判定、敌人追击计时、原子存档 |
| stesproject/godot-2d-topdown-template | https://github.com/stesproject/godot-2d-topdown-template | 201 | MIT（含第三方 TileBitTools 版权） | 仅借鉴：相机切换、信号解耦；**注意其内含第三方素材/工具，不在 MIT 覆盖范围，不可复制** |
| jamesdileva/OVERSIZED | https://github.com/jamesdileva/OVERSIZED | 0 | MIT | 仅借鉴：纯逻辑挥砍状态机、输入缓冲、震屏 |
| Warmoder/Gunpowder-Grimoires | https://github.com/Warmoder/Gunpowder-Grimoires | 1 | MIT | 仅借鉴：相机前瞻、暂停/转场恢复输入 |
| noidexe/top-down-action-rpg-template | https://github.com/noidexe/top-down-action-rpg-template | 169 | MIT | 仅借鉴：玩家状态枚举、翻滚方向锁定 |
| MikaSwissRoll/GodotGameDemo | https://github.com/MikaSwissRoll/GodotGameDemo | 1 | **无 LICENSE** | 仅可观察思路，**代码/资源/文档不得复制** |
| qweR1041/MagicMaze | https://github.com/qweR1041/MagicMaze | 1 | **无 LICENSE** | 仅可观察思路，**代码/资源不得复制** |
| AlvaroFalcon/arpg_game | https://github.com/AlvaroFalcon/arpg_game | 3 | **无 LICENSE** | 排除：无许可 + C# |
| Cold-Mint/Traveller | — | 46 | GPL-3.0 | 排除：copyleft 与闭源发行冲突 |
| db0/hypnagonia | — | 114 | AGPL-3.0 | 排除：copyleft 与闭源发行冲突 |
| Tunacanman2EZ/Elusion_RPG | https://github.com/Tunacanman2EZ/Elusion_RPG | 8 | MIT | 仅广度参考，体量大/耦合高，不建议细读 |

### 2.3 规则驱动调查/恐怖/解谜游戏（补充检索，见 `github_reference_systems.md` §2.2）

| 样本 | 协议/状态 | 结论 |
| --- | --- | --- |
| amy-ev/8-Bit-Forensics、vladoskolkoff/godot-detective-game、OtterKun/InvestigationGameGodot、itathiyoutchiha-jpg/TheHollowHouse 等 | 0–2 stars；多数**无 LICENSE** 或无正式发布；部分为 3D/Android/教育向 | **不借鉴代码**，仅作为"小体量调查游戏以线索收集 + 日记式 UI 为主"的观察；规则系统以内置计划书 3.5 / 附录 G 为准 |

## 3. MIT 复制义务（若未来复制片段）

MIT 的正文义务只有两条（各仓库 LICENSE 文本略有年份/署名差异，以仓库内全文为准）：
1. 在软件的所有副本或实质性部分中保留**版权声明与许可声明**；
2. 在随附的许可文本中保留同一条款。

实务上若真要复制某个 MIT 片段：
- 在该文件头部加注释块写明：`// 来源：<仓库 URL> / <文件路径> / Copyright (c) <年份> <作者> / SPDX-License-Identifier: MIT`；
- 把该仓库 LICENSE 全文存到 `docs/research/licenses/<仓库名>-LICENSE.txt`（本步骤未存放，因未复制）；
- 在 `docs/research/license_audit.md` §5 登记；
- 若将来做 Steam 发行，在制作名单/第三方声明中展示（计划书 10.2 已要求"所有 CC-BY 素材署名"）。

注意：MIT 只覆盖"该仓库作者拥有版权的部分"。模板类仓库自带的第三方插件/素材（例如 `godot-2d-topdown-template` 的 TileBitTools、`quest-system` 内的 gdUnit4 测试框架、`godot_dialogue_manager` 的图标等）各有其作者与协议，复制前须单独核对，不能想当然地视为 MIT。

## 4. 无许可与 copyleft 处置

- **无 LICENSE**：按伯尔尼公约/各国著作权法默认"保留所有权利"。公开可读 ≠ 可使用、改写、分发。本工程只能吸收抽象设计思想（例如"翻滚无敌窗口按时间区间判定"），不得抄写具体代码行、变量命名结构、注释、素材或文档原文；调研文中只记录"设计模式"而非代码片段即为此意。
- **GPL-3.0 / AGPL-3.0**：与闭源商业发行不兼容；整仓不纳入，即使只读代码也可能造成"衍生作品"争议（尤其 AGPL 的网络条款对后续在线服务不友好）。已排除。
- **许可不明/无仓库根 LICENSE 文件的样本**：视同无许可，不复制。
- **Stars 与协议快照**：以上 stars、协议、push 时间取自调研当日 GitHub API；仓库后续可能改协议，复制前应复核。

## 5. 许可登记表（当前为空）

| 序号 | 仓库 URL | 文件路径 | 版权行 | 许可全文位置 | 使用位置（工程内） | 登记日期 |
| --- | --- | --- | --- | --- | --- | --- |
| — | — | — | — | — | — | — |

> 结论：**当前 `xun/` 工程不含任何第三方代码/素材；两份调研均为思路级借鉴，所有实现建议均由对应 owner 按 `docs/architecture/contracts.md` 自行重写。** 若后续有人提出"直接粘贴某段 MIT 代码"，须先补齐本表登记、附 LICENSE 副本并在文件头保留版权行，经 lead 确认后再合入。
