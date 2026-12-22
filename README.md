# Project-01

基于 Godot 4 的 2D 横板高速动作游戏（ACT），主打轻重派生连段、五路快速破韧、滞空追击、拼刀弹矢、极限闪避与首领处决。当前版本包含 **42 招**（含 4 个可替换 `O` 必杀）、**12 节点零数值招式树**、**10 件道具/首领遗物**、6 类常规敌人、3 名强化首领、首章《月湖残亭》**三幕 15 关**，以及灯笼柱、火油盆、障子门、翠竹跳垫和茶龛五类互动机关。

### 主菜单与模式

- **三连实战**：三波递进演武。
- **自由演武**：木桩、轻兵、重甲、混编、影武精英、空战妖鸦、高台弓手单项练习。
- **月湖残亭**：按 `9` 或主菜单进入 15 关闯关，第 5/10/15 关分别迎战铁岳、归羽、绯月；局内升级只给招式点，不膨胀数值。
- **三圣连战 · 首领再战**：主菜单第 4 项。可直接单挑任一强化首领，或连续挑战「铁岳 → 归羽 → 绯月」。三连战每胜一场回复 **35 生命**并补满常备道具，中途败北可从当前首领重试；单挑击破即可结算。再战不影响首章进度，并同样永久解锁对应首领必杀与遗物。
- **招式卷轴 / 武学构筑**：`Tab` 或 `H` 查看出招表；`C` 打开武学树、物品行囊与自创连段工坊；`I/O` 使用战术道具与可替换必杀，`Q` 切换道具，`V` 切换动作包。
- **墨卷留痕**：每次结算把本局真实操作封成一幅水墨卷轴。轻击生竹、重击生山石、挑空与空战生风纹、极限闪避生月、拼刀生梅、弹箭生羽、处决盖「斩」印、受伤落墨渍。卷分由招式覆盖、最高连段、守势、终式与墨损保全组成，分墨痕、能品、妙品、神品；胜利卷按模式或首领分桶保留前三幅。RESULT 页按 `P` 导出 1600×800 透明 PNG，失败或练习卷仍会展示但不入藏。

首领现采用专属再战规格：体型放大至玩家的约 1.3–1.4 倍并同步扩大受击框，生命、韧性、伤害、移速与出手节奏全面提升。半血后铁岳进入狂怒交替连段、归羽强化为五羽与三连俯冲、绯月进入血月二阶段并施展三连居合、三连坠斩与全屏断潮。详见 [三圣连战与强化首领再战设计](project-docs/iterations/三圣连战与首领再战方案/2026-12-22-三圣连战与强化首领设计.md)。

项目提供 3 类 60Hz 战斗机器人和两套自动化测试（`CombatTestRunner`、`SessionTestRunner`），通过 GitHub Actions 执行回归检查。本地启动与测试命令见 [Godot 4.8 本地开发与测试环境配置](project-docs/deploy/2026-12-21-Godot4本地开发与测试环境配置.md)。

## 文档入口

- 协作与文档治理说明：[AGENT.md](AGENT.md)
- 工程文档总览：[project-docs/README.md](project-docs/README.md)
- 机器可读文档索引：[project-docs/_meta/doc-catalog.yaml](project-docs/_meta/doc-catalog.yaml)

## 核心方案速览

- **总体需求（L0）**：[project-docs/product/总体需求.md](project-docs/product/总体需求.md)
- **整体实施计划（L0）**：[project-docs/product/整体实施计划.md](project-docs/product/整体实施计划.md)
- **战斗核心数据结构（L0）**：[project-docs/product/数据字典/战斗核心数据结构.md](project-docs/product/数据字典/战斗核心数据结构.md)
- **战斗主循环与状态机（L0）**：[project-docs/product/流程图/战斗主循环与状态机.md](project-docs/product/流程图/战斗主循环与状态机.md)
- **战斗表现与分镜规范（L0）**：[project-docs/product/美术与分镜/战斗表现与分镜规范.md](project-docs/product/美术与分镜/战斗表现与分镜规范.md)
- **高速滞空连段战斗规则（L1 领域）**：[project-docs/domain/2026-12-21-高速滞空连段战斗规则.md](project-docs/domain/2026-12-21-高速滞空连段战斗规则.md)
- **Godot 2D 战斗架构与数据驱动选型（L1 决策）**：[project-docs/decisions/2026-12-21-Godot2D战斗架构与数据驱动选型.md](project-docs/decisions/2026-12-21-Godot2D战斗架构与数据驱动选型.md)
- **Godot 4 2D 高速动作原型实战经验（L1 经验）**：[project-docs/learnings/2026-12-21-Godot4-2D高速动作原型工程实战经验.md](project-docs/learnings/2026-12-21-Godot4-2D高速动作原型工程实战经验.md)
- **战斗系统与场景架构设计（L2 活跃方案）**：[project-docs/iterations/战斗系统与测试场方案/2026-12-21-战斗系统与场景架构设计.md](project-docs/iterations/战斗系统与测试场方案/2026-12-21-战斗系统与场景架构设计.md)
- **后续场景、美术、关卡与高阶 AI 演进规划（L2 活跃蓝图）**：[project-docs/iterations/场景关卡与高阶敌人规划/2026-12-21-后续场景美术关卡与AI演进规划.md](project-docs/iterations/场景关卡与高阶敌人规划/2026-12-21-后续场景美术关卡与AI演进规划.md)
- **阶段 4 集中开发模块设计与支撑材料（L2 活跃冲刺）**：[project-docs/iterations/阶段4集中开发模块方案/2026-12-21-阶段4集中开发模块设计与支撑材料.md](project-docs/iterations/阶段4集中开发模块方案/2026-12-21-阶段4集中开发模块设计与支撑材料.md)
- **首章《月湖残亭》关卡设计与美术资产统一方案（L2 活跃方案）**：[project-docs/iterations/首章关卡与美术资产方案/2026-12-21-首章关卡设计与美术资产统一方案.md](project-docs/iterations/首章关卡与美术资产方案/2026-12-21-首章关卡设计与美术资产统一方案.md)
- **零数值招式树、I/O 道具必杀与首章 15 关构筑（L2 活跃方案）**：[project-docs/iterations/构筑系统与首章15关方案/2026-12-22-零数值招式树与首领必杀构筑设计.md](project-docs/iterations/构筑系统与首章15关方案/2026-12-22-零数值招式树与首领必杀构筑设计.md)
- **三圣连战与强化首领再战（L2 活跃方案）**：[project-docs/iterations/三圣连战与首领再战方案/2026-12-22-三圣连战与强化首领设计.md](project-docs/iterations/三圣连战与首领再战方案/2026-12-22-三圣连战与强化首领设计.md)
- **墨卷留痕架构与多阶段 Playbook（L2）**：[project-docs/iterations/墨卷留痕方案/2026-12-22-墨卷留痕架构草图与类型草图.md](project-docs/iterations/墨卷留痕方案/2026-12-22-墨卷留痕架构草图与类型草图.md) · [多阶段开发 Playbook](project-docs/iterations/墨卷留痕方案/2026-12-22-墨卷留痕实施计划与多阶段Playbook.md)
- **2D 高速 ACT 战斗机制与 Godot 4 技术生态调研（L3 调研）**：[project-docs/reports/2026-12-21-2D高速ACT战斗机制与Godot4技术生态调研.md](project-docs/reports/2026-12-21-2D高速ACT战斗机制与Godot4技术生态调研.md)
- **高阶 2D 动作游戏关卡场景与敌人 AI 机制调研（L3 调研）**：[project-docs/reports/2026-12-21-高阶2D动作游戏关卡场景与敌人AI机制调研.md](project-docs/reports/2026-12-21-高阶2D动作游戏关卡场景与敌人AI机制调研.md)
- **动作游戏学术论文与专业设计师方法论深度调研（L3 调研）**：[project-docs/reports/2026-12-21-动作游戏学术论文与专业设计师方法论深度调研.md](project-docs/reports/2026-12-21-动作游戏学术论文与专业设计师方法论深度调研.md)
- **Godot 4.8 适用技术栈与工程化选型调研报告（L3 调研）**：[project-docs/reports/2026-12-21-Godot4适用技术栈与工程化选型调研.md](project-docs/reports/2026-12-21-Godot4适用技术栈与工程化选型调研.md)
- **2D 动作游戏免费合规素材与开发资源获取渠道清单（L3 资源）**：[project-docs/reports/2026-12-21-2D动作游戏免费合规素材与开发资源获取渠道清单.md](project-docs/reports/2026-12-21-2D动作游戏免费合规素材与开发资源获取渠道清单.md)
- **2D 动作游戏美术资产设计统一与视觉管线深度调研报告（L3 美术）**：[project-docs/reports/2026-12-21-2D动作游戏美术资产设计统一与视觉管线深度调研.md](project-docs/reports/2026-12-21-2D动作游戏美术资产设计统一与视觉管线深度调研.md)
- **2D 高速动作游戏（ACT）关卡设计方法论深度调研报告（L3 关卡）**：[project-docs/reports/2026-12-21-2D高速动作游戏关卡设计方法论深度调研.md](project-docs/reports/2026-12-21-2D高速动作游戏关卡设计方法论深度调研.md)
- **战斗最小原型与高速破韧验收报告（L3 验收）**：[project-docs/reports/2026-12-21-战斗最小原型与高速破韧验收报告.md](project-docs/reports/2026-12-21-战斗最小原型与高速破韧验收报告.md)
- **阶段 4 与首章《月湖残亭》关卡美术集成验收报告（L3 验收）**：[project-docs/reports/2026-12-21-阶段4与首章月湖残亭关卡集成验收报告.md](project-docs/reports/2026-12-21-阶段4与首章月湖残亭关卡集成验收报告.md)
