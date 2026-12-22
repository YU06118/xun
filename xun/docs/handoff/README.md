# 《醺》外部 Agent 任务交接包

本目录用于把与主线代码不冲突的独立任务分给其他 Agent 并行完成。外部 Agent 只在自己的 `ext/*` 分支工作，完成后 push 到同一个私有仓库；**最终合并权与实机总审在主线总控这边**。

- 私有仓库：`git@github.com:YU06118/xun.git`（SSH）或 `https://github.com/YU06118/xun`（需有仓库权限）
- 游戏主线：`main`（当前基线提交 `4773486`，tag `v1.14`，后续由主线继续推进）
- 交接文档分支：`docs/ext-handoff`
- 对应外部任务分支（已预建）：
  - `ext/audio-pack` → EXT-01 音频素材包
  - `ext/l10n-en-ja` → EXT-02 英日本地化
  - `ext/minigames` → EXT-03 副玩法三件套独立逻辑
  - `ext/release-copy-qa` → EXT-04 商店文案与 M8 QA 矩阵
- 计划书与任务书原文已放进 `xun/docs/handoff/specs/`，当前权威版本为《醺·游戏计划书》v1.15，配套文档与各文件状态见 [specs/README.md](specs/README.md)；外部 Agent 直接读这里的版本，不要另找旧版 v1.10 口径。

## 任务总表

| 编号 | 分支 | 任务 | 主要交付路径 | 依赖 |
| --- | --- | --- | --- | --- |
| EXT-01 | `ext/audio-pack` | M7 音频素材包（BGM/环境音/战斗与 UI 音效 + manifest + 授权清单） | `xun/assets/audio/**`、`xun/docs/audio/**`、`xun/data/numbers/audio_manifest.csv` | 无，可与主线并行 |
| EXT-02 | `ext/l10n-en-ja` | 界面与短文本三语本地化（补 `en_US`、`ja_JP`） | `xun/data/localization/en_US.csv`、`ja_JP.csv`、`xun/docs/localization/**` | 无，可与主线并行 |
| EXT-03 | `ext/minigames` | 钓鱼 / 种田 / 酒令大话骰三套纯逻辑模块 + 数据 + headless 测试 | `xun/scripts/minigames/**`、`xun/data/numbers/minigames_*.csv`、`xun/tests/test_ext_minigames_*.gd`、`xun/docs/ext/minigames/**` | 无，不改主线脚本；接线由主线做 |
| EXT-04 | `ext/release-copy-qa` | Steam 商店文案、成就文案、制作名单模板、M8 QA 测试矩阵与发布检查表 | `xun/docs/release/**`、`xun/docs/qa/qa_matrix_m8.md` | 无，纯文档 |

## 外部 Agent 操作步骤

```bash
git clone git@github.com:YU06118/xun.git
cd xun
git fetch origin
git switch ext/<你的任务分支>
git pull --ff-only origin ext/<你的任务分支>
```

1. 先读对应任务卡（`EXT-01_audio_pack.md` 等）和 `xun/docs/handoff/SUBMISSION_TEMPLATE.md`。
2. 只改任务卡“允许路径”里的文件；**不要动** `main.gd`、`player.gd`、`battle_manager.gd`、`game_state.gd`、`world_area.gd`、`system_panel.gd` 等主线核心脚本，也不要改 `main` 分支。
3. 自测通过后，在任务分支本地 commit（可多次），最后用 `docs/handoff/SUBMISSION_TEMPLATE.md` 的格式写交付说明，push 到同一任务分支。
4. 不要新开 PR 直接合 `main`，不要 force push，不要改仓库可见性，不要删除别人的分支或文件。

```bash
git add <只 add 自己任务范围内的文件>
git commit -m "feat(ext-01): ..."
git push origin HEAD:ext/<你的任务分支>
```

## 硬性纪律

- **只在自己的 `ext/*` 分支提交**；`main` 由主线总控合入，外部 Agent 不得直接写 `main`。
- **不碰主线正在开发的模块**：M3b、M3c、M4-1～M4-7、E1～E6、M5 主线内容与 M6 正文由主线内部子代理做；外部只做本文件列出的任务。
- **不伪造证据**：文件没生成就不写完成；素材必须有合法来源和许可；测试失败要如实写失败项。
- **不付费、不对外发布、不把私有仓库改 public**；下载素材只用 CC0 / CC-BY / OFL 或明确允许再分发的来源，并在授权清单写明。
- **不提交密钥**；不提交 `.godot/` 缓存、导出产物、临时大文件。
- **中文文件名可保留**，脚本/数据路径使用任务卡规定路径；CSV 用 UTF-8（无 BOM 或与现有表一致），换行与仓库一致。
- 不修改 `xun/docs/handoff/specs/` 里的计划书原文；如认为任务卡与计划书冲突，按计划书原文执行并在交付说明里写明冲突点。

## 主线总审流程（由主线总控/主代理执行）

1. 检查外部分支只改了允许路径，`git diff --stat main...ext/<任务>` 无越界改动。
2. 新开独立只读子代理审 diff + 文档口径 + 测试；必要时在本地 Windows 实机 Godot 4.8 上跑自测和集成验证。
3. 发现 P0/P1 退回原任务分支整改，再由独立子代理复验。
4. 复验通过后由主线总控合入 `main`（一次一个任务），推送 `main` 与任务分支；不直接采信外部 Agent 的“已完成”声明。
5. 无法达到验收标准或与主线冲突的交付不合入，保留在 `ext/*` 分支并记录原因。

## 当前主线不要外部 Agent 改的文件

- `xun/scripts/autoload/*.gd`
- `xun/scripts/main.gd`、`xun/scripts/player/player.gd`
- `xun/scripts/battle/*.gd`、`xun/scripts/world/*.gd`
- `xun/scripts/ui/*.gd`、`xun/scripts/systems/*.gd`（包括 `wine_effects.gd`、`brewing.gd` 等）
- `xun/data/numbers/*.csv` 中已有表（`audio_manifest.csv`、`minigames_*.csv` 是外部新增表，可以用）
- `xun/tests/` 下已有测试（只能新增 `test_ext_*.gd`）

如果任务需要主线配合接线，写在 `INTEGRATION.md` 或任务交付说明里，由主线实现。