# Project-01

基于 Godot 4 的 2D 横板高速动作游戏（ACT），主打轻重派生连段（`X -> Y` 挑空起手）、5 路快速破韧、短促滞空小连段、空中瞬影追击、高速闪避取消与极限一闪反击。

当前仓库已完成**阶段 4 全模块（M1–M5）与首章《月湖残亭》6 房可玩垂直切片**：`project-docs/` 沉淀了遵循文档治理协议（`2026-11-03-v3.6`）的战斗契约、多轮行业/学术/技术/美术/关卡深度调研、实战经验、验收报告与实施计划；`game/` 包含可直接运行的月夜水墨演武主菜单、自由演武（波次 `1–8`）与首章《月湖残亭》6 房线性锁战闯关（按 `9` 或菜单选择「月湖残亭」），集成 20 招 `.tres`、6 类敌种（含空战妖鸦与高台弓手）、5 类战术机关（灯笼柱、火油灼烧盆、障子门、翠竹跳垫、茶龛回血）、3 类 60Hz 画像平衡 Bot 与 **96 项无头回归测试**（`CombatTestRunner` 65/65 + `SessionTestRunner` 31/31）及 GitHub Actions CI 门禁。本地启动与测试命令见 [Godot 4.8 本地开发与测试环境配置](project-docs/deploy/2026-12-21-Godot4本地开发与测试环境配置.md)。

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
- **2D 高速 ACT 战斗机制与 Godot 4 技术生态调研（L3 调研）**：[project-docs/reports/2026-12-21-2D高速ACT战斗机制与Godot4技术生态调研.md](project-docs/reports/2026-12-21-2D高速ACT战斗机制与Godot4技术生态调研.md)
- **高阶 2D 动作游戏关卡场景与敌人 AI 机制调研（L3 调研）**：[project-docs/reports/2026-12-21-高阶2D动作游戏关卡场景与敌人AI机制调研.md](project-docs/reports/2026-12-21-高阶2D动作游戏关卡场景与敌人AI机制调研.md)
- **动作游戏学术论文与专业设计师方法论深度调研（L3 调研）**：[project-docs/reports/2026-12-21-动作游戏学术论文与专业设计师方法论深度调研.md](project-docs/reports/2026-12-21-动作游戏学术论文与专业设计师方法论深度调研.md)
- **Godot 4.8 适用技术栈与工程化选型调研报告（L3 调研）**：[project-docs/reports/2026-12-21-Godot4适用技术栈与工程化选型调研.md](project-docs/reports/2026-12-21-Godot4适用技术栈与工程化选型调研.md)
- **2D 动作游戏免费合规素材与开发资源获取渠道清单（L3 资源）**：[project-docs/reports/2026-12-21-2D动作游戏免费合规素材与开发资源获取渠道清单.md](project-docs/reports/2026-12-21-2D动作游戏免费合规素材与开发资源获取渠道清单.md)
- **2D 动作游戏美术资产设计统一与视觉管线深度调研报告（L3 美术）**：[project-docs/reports/2026-12-21-2D动作游戏美术资产设计统一与视觉管线深度调研.md](project-docs/reports/2026-12-21-2D动作游戏美术资产设计统一与视觉管线深度调研.md)
- **2D 高速动作游戏（ACT）关卡设计方法论深度调研报告（L3 关卡）**：[project-docs/reports/2026-12-21-2D高速动作游戏关卡设计方法论深度调研.md](project-docs/reports/2026-12-21-2D高速动作游戏关卡设计方法论深度调研.md)
- **战斗最小原型与高速破韧验收报告（L3 验收）**：[project-docs/reports/2026-12-21-战斗最小原型与高速破韧验收报告.md](project-docs/reports/2026-12-21-战斗最小原型与高速破韧验收报告.md)
- **阶段 4 与首章《月湖残亭》关卡美术集成验收报告（L3 验收）**：[project-docs/reports/2026-12-21-阶段4与首章月湖残亭关卡集成验收报告.md](project-docs/reports/2026-12-21-阶段4与首章月湖残亭关卡集成验收报告.md)
