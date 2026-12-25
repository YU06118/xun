# 《醺》3D 白盒微验证 · 项目长期约定

- 项目：《醺》3D白盒微验证，引擎 Godot 4.8，GDScript，Windows PC，纯程序化白盒，禁用外部 .glb/.png/.wav。
- 视角：第三人称可旋转动作视角，对标只狼/黑神话跟拍感；鼠标直接移动旋转（无需右键）+滚轮缩放+SpringArm防穿模；边界墙不顶镜头。
- 输入：鼠标左键唯一攻击；Shift 闪避（含无敌帧/冷却/明显反馈）；Space 跳跃/二段跳；F 靠近提示+按F才触发；R 重玩；Esc 对话中只关闭不推进；H 隐藏键位；彻底禁止 J 攻击、K 闪避。
- 判定：攻击方向必须跟随相机；角色朝向、攻击白盒指示、伤害判定三者同向且位于角色前方；禁止指示在背后。
- 流程门禁：禁止 body_entered 自动弹框/自动开战；Boss/假人必须在指定交互后激活；激活前完全休眠无伤害。
- 迁移约定：Godot 白盒阶段需支持只读导出 `layout.json`（以及容错的可选 `whiteslice.glb`），包含实体布局、颜色、尺寸、交互半径、GameConfig 参数、流程枚举与 Godot→UE 单位/坐标换算说明；导出不得影响游戏运行。
- 禁止范围：Boss三阶段、完整第一章、行当/复苏/报应/探索度/选角/四语/存档/开放大世界、旧 autoload、Godot3 节点、磁吸/瞬移/自动锁定死镜头。
- 工作方式：遵守自动停工边界；完成指定切片与验收后立即停工汇报，不得自行发散追加功能。
- 入口约定：VSlice-3D-0 封版目录（`第一章3D化\VSlice-3D-0`）只读保留；VSlice-3D-1 工程（`第一章3D化\VSlice-3D-1`）只读保留，其默认主场景 `scenes/vslice3d_boss_entry.tscn` 与完整继承流程 `scenes/vslice3d_main.tscn` 供历史回归/切换；当前推进的 VSlice-3D-2 工程（`第一章3D化\VSlice-3D-2`，仓库镜像 `3d/`）默认主场景 `scenes/vslice3d_dual_boss.tscn`，启动直达 24m×16m 双 Boss 白盒场地旧戏台界碑与两只休眠 Boss，初始目标「靠近旧戏台，按 F 开始」；禁止用 3D-0/3D-1 的结束卡或流程冒充 3D-2。
- VSlice-3D-2 双 Boss 闭环约定：仅做顺序双 Boss/二阶段（禁三阶段）；开局 Boss A/B 均 `DORMANT`、无碰撞/无伤害；界碑按 F 两次确认（第一次只开短句，Esc 只关闭不推进）才激活 Boss A；Boss A HP 120、0.85s 前摇重砸（2.6m 圆盘/圆环、正面大扇形、25 伤、后摇 0.9s、冷却 1.6s）；A 死亡清理判定/碰撞/指示后进入 1.2s 白盒转场（Toast「阶段转换：第二阵即将开始」，不黑屏、不锁玩家），转场结束自动激活 Boss B，此时目标「当前目标：击败双Boss白盒 2/2」；Boss B HP 150、突进 0.55s/5m/0.34s/命中 1.7m/20 伤，接 0.45s 前摇连击横扫 2.4m/15 伤，后摇 0.9s + 冷却 1.5s，不无限连发，Shift 0.3s 无敌帧可规避；全杀进入 `FINISHED` 弹结束卡「VSlice-3D-2 结束…」，同屏隐藏顶部 Toast 与 Boss 血条；玩家死亡显示「试玩结束，按 R 重试」；R 调 `reload_current_scene()` 彻底重置双 Boss 血量/状态/位置/转场计时/玩家血量/UI 锁定；1280×720 真窗口所有 HUD 不重叠不截断。
- UE 只读导出约定（当前版本 VSlice-3D-2）：F10 或 `Main.export_ue_snapshot()` 触发，启动不自动导出、导出不得修改任何白盒/玩法状态；主路径 `res://export/layout.json` + 可选容错 `res://export/whiteslice.glb`，失败回退 `user://export/` 并打印实际路径，双失败只提示不崩；`layout.json` 含 `meta`（米/Y-up/角度/version=VSlice-3D-2/flow_type=dual_boss_sequential/read_only_snapshot）、`GameConfig` 全参数、10 个 `entities`（场地/墙/界碑交互点/Boss A/B/玩家，含颜色/尺寸/交互半径/collision_layer 与激活字段）、6 阶段 `flow` 与 `ue_notes`（UE 厘米/Z-up：坐标×100 与轴向映射说明）；Boss A/B 状态枚举、前摇/范围参数、受击/死亡信号、血条数据作为 Hy 表现接口只读暴露，不写死复杂视觉。
- Agent 入口：干活前先读根目录 `AGENTS.md` 与 `skills/README.md` 索引，按任务类型读对应 `skills/<name>/SKILL.md` 再动手。
