# QA 报告索引

> 建立：2026-12-22。本目录共 **41 份** QA 报告（`logs/` 与 `screenshots*/` 为证据目录，不计报告数）。此前无索引、报告互链为 0、18 份无日期；本索引按模块分组并标注基线/状态/取代关系。单份报告均为其写作时点的快照，**不得把旧报告的数字/结论引作当前状态**。

## 引用规矩（先读）

- **回归数字唯一引用源**：`m8_release.md` 的 **3026**（有分项明细、可逐项复算）。其余报告中的回归数（1153 / 1223 / 1101 等并行分支数、本地化 pass 857→1749）无脚本版本记录、不可横比，只作历史记录，引用时必须带报告名与时点。
- **v1.15 覆盖缺口**：本目录最新报告停在 v1.14；v1.15（体力 / 高度分层 / 淮定稿 / 雅咪猫等）在 QA 内**零覆盖**【待补 v1.15 QA 报告】。在补齐前，不得宣称 v1.15 已过 QA。
- **取代关系**：带 `_recheck` 的 crosscheck 取代其首轮（首轮结论以 recheck 为准）；`crosscheck_m3c.md`、`crosscheck_m4_4.md` 两份首轮原件缺失，只有 recheck 存续。M4-5 之后无 crosscheck，原因未记录【待说明】。
- **已修复问题未回标**：旧报告中的 QA-01~07、VQ-01~05、本地化 fail、动作未注册、成就 44 等待办多已修复，但报告正文未回标；读旧报告时以当前代码/状态页为准，不要按旧待办排期。
- **证据存续**：34/41 份报告引用 `logs/` 或 `screenshots*/` 证据；其中 `m7_audio.md` 明说截图仅本地不入 git、部分探针脚本已删，相关证据**不可复现**，引用时须注明。证据目录现存：`logs/`、`screenshots/` 及 `screenshots_m3b/m3c/m4_1…m4_7/v13_baseline/v2/v3/xc_*/ya_mimi` 等（2026-12-22 清单实测）。截图移出主仓方案见反馈目录 README 的指针（定版：移出、文档只留链接；执行前证据以仓内为准）。
- 日期/基线未在报告内标注者，本索引标【待回填】，不推测。

## 按模块分组（41 份）

### M3 酒意 / 酿酒
| 报告 | 基线 | 状态 |
|---|---|---|
| `m3_01_wine_effects.md` | 【待回填】 | 历史快照 |
| `m3_02_drink_action.md` | 【待回填】 | 历史快照 |
| `m3_03_intox_tiers_filter.md` | 【待回填】 | 历史快照 |
| `m3b_revive_frenzy.md` | 【待回填】 | 历史快照；crosscheck 见下 |
| `m3c_brewing.md` | 【待回填】 | 历史快照；crosscheck 首轮原件缺失 |

### M4 境界 / 属性 / 天赋 / 突破 / 技能 / 装备 / 战斗公式
| 报告 | 基线 | 状态 |
|---|---|---|
| `m4_1_realm.md` | 【待回填】 | 历史快照 |
| `m4_2_stats.md` | 【待回填】 | 历史快照 |
| `m4_3_talent.md` | 【待回填】 | 历史快照 |
| `m4_4_breakthrough.md` | 【待回填】 | 历史快照 |
| `m4_5_skills.md` | 【待回填】 | 历史快照（此后无 crosscheck） |
| `m4_6_equipment.md` | 【待回填】 | 历史快照 |
| `m4_7_combat_formula.md` | 【待回填】 | 历史快照 |

### M5 内容 / 副玩法 · M6 剧情 · M7 音频 · M8 发布
| 报告 | 基线 | 状态 |
|---|---|---|
| `m5_content.md` | 【待回填】 | 历史快照 |
| `m5_minigames.md` | 【待回填】 | 历史快照 |
| `m6_story.md` | 【待回填】 | 历史快照（剧情稿已至第二章全量，本文不覆盖） |
| `m7_audio.md` | 【待回填】 | 历史快照；截图证据仅本地、不可复现；音频现行口径见 `../audio/licenses.md` |
| `m8_release.md` | v1.14 | **回归 3026 唯一引用源**；本地化「全绿」结论已不成立（见 `../localization/STATUS.md`） |
| `qa_matrix_m8.md` | M8 | **模板，未回填**（「待测」104 处无一回填，不得当作测试结果引用） |

### Boss 机制
| 报告 | 基线 | 状态 |
|---|---|---|
| `b7_boss_mechanics.md` | 【待回填】 | 历史快照；分项和 118≠115 已知不一致；淮已定稿（第 7 章章末 Boss），本文「淮占位」表述作废 |
| `b8_boss_mechanics.md` | 【待回填】 | 历史快照 |

### Crosscheck（独立交叉验证）
| 报告 | 取代关系 / 状态 |
|---|---|
| `crosscheck_m3b.md` | 历史快照 |
| `crosscheck_m3c_recheck.md` | 取代 `crosscheck_m3c.md`（原件缺失） |
| `crosscheck_m4_1.md` | 历史快照 |
| `crosscheck_m4_2_recheck.md` | 取代首轮（以 recheck 为准） |
| `crosscheck_m4_3_recheck.md` | 取代首轮 |
| `crosscheck_m4_4_recheck.md` | 取代 `crosscheck_m4_4.md`（原件缺失） |
| `crosscheck_v13_baseline.md` | 被下行 recheck 取代 |
| `crosscheck_v13_baseline_recheck.md` | 取代 `crosscheck_v13_baseline.md` |
| `crosscheck_ext_02_l10n.md` | 85 键时代快照，已加历史横幅；与当前 346 键/`feat/ext02-l10n-22keys` 区分（见 `../localization/STATUS.md`） |
| `crosscheck_ext_03_rework.md` | 历史快照 |
| `crosscheck_ya_mimi.md` | 历史快照 |

### 基线 / 规则 / 综合
| 报告 | 基线 | 状态 |
|---|---|---|
| `v13_rules_baseline.md` | v1.3 谱系 | 历史基线，与 v1.15 多处反向，不得作现行依据 |
| `v114_combat_rules.md` | v1.14 | 历史快照；本地化 pass 结论已不成立 |
| `qa_report.md` | 【待回填】 | 综合报告，历史快照 |
| `integration_report.md` | 【待回填】 | 历史快照（文内两个「## 1.」为已知格式问题） |
| `acceptance_round3_report.md` | 【待回填】 | 历史快照 |
| `e1_e6_trial.md` | 【待回填】 | 历史快照 |

### 专项（视觉 / 魂损 / 池面 / 雅咪）
| 报告 | 基线 | 状态 |
|---|---|---|
| `visual_review.md` | 【待回填】 | 历史快照 |
| `pool_shader_report.md` | 【待回填】 | 历史快照 |
| `soul_loss_report.md` | 【待回填】 | 历史快照 |
| `ya_mimi.md` | 【待回填】 | 历史快照；成就触发实测见 `../release/achievements_copy.md` |

## 维护约定

- 新报告入目录时同步登记本索引（模块、基线版本/commit、日期、证据位置、取代谁）。
- 报告被取代时在本索引标注，不改正文（历史横幅除外）。
- v1.15 QA 补齐后更新「覆盖缺口」一节；回归数字更新时注明是否取代 3026 引用源。
