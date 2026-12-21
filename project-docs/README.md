# Project-01 工程文档体系（`project-docs/`）

> 遵循 **文档治理协议（2026-11-03-v3.6）** 建设与维护；机器可读全量索引见 [`_meta/doc-catalog.yaml`](_meta/doc-catalog.yaml)。

## 存盘决策树（新增 L1 / 运维文档前必查）

```text
1 真炸过？(有现象+根因+规避+真实来源)        → fix-issue
2 是"为什么选 X 不选 Y"的取舍？              → decisions
3 是"可复用技巧/模式/方法/排查思路"？         → learnings
4 是"构建/导出/环境/发版/运维"操作？         → deploy
5 是游戏业务概念/战斗规则（不依赖引擎）？     → domain
```

## 目录总览与生命周期分层

| 目录 | 层级 | 生命周期与合并规则 | 命名规范 | 说明 |
|---|---|---|---|---|
| [`product/`](product/README.md) | **L0 长生命单例** | 终态覆写，永远 `active`，不留演进史 | 无日期前缀 | 产品与战斗契约单一事实源（需求、排期、数据字典、状态机流程、美术分镜） |
| [`domain/`](domain/README.md) | **L1 持久知识** | 同主题跨时间合并，正文终态化 | `YYYY-MM-DD-主题.md` | 跨主题稳定的高速 ACT 战斗规则（输入缓冲、取消、滞空衰减、韧性） |
| [`decisions/`](decisions/README.md) | **L1 持久知识** | 同主题跨时间合并，保留取舍背景；推翻走 G2 退役 | `YYYY-MM-DD-主题.md` | “选 A 不选 B”的 Godot 架构、帧率与工程选型决策 |
| [`fix-issue/`](fix-issue/README.md) | **L1 持久知识** | 严守四条件准入门槛；同主题复发追加或 G2 退役 | `YYYY-MM-DD-主题.md` | 真实故障现象、根因与长期规避准则 |
| [`learnings/`](learnings/README.md) | **L1 持久知识** | 同主题跨时间合并；推翻走 G2 退役 | `YYYY-MM-DD-主题.md` | 可复用 Godot 2D 实现技巧、调试模式与手感调校方法 |
| [`iterations/`](iterations/README.md) | **L2 主题过程** | 物理隔离冻结，禁止跨主题合并；完成不搬归档 | 目录免日期，内部文件必带 `YYYY-MM-DD-` | 按研发主题存放设计方案、详细实施计划与验收报告 |
| [`deploy/`](deploy/README.md) | **运维操作** | 同主题检索合并 | `YYYY-MM-DD-主题.md` | Godot 导出预设、打包脚本、本地运行与发布流程 |
| [`reports/`](reports/README.md) | **L3 时间序列** | Append-only，永不合并 | `YYYY-MM-DD-主题.md` | 手感压测、帧率基准、阶段审阅与验收报告 |
| [`handoff/`](handoff/README.md) | **L3 时间序列** | Append-only，永不合并 | `YYYY-MM-DD-主题.md` | 阶段暂停现场与接力交接说明 |
| [`archive/`](archive/README.md) | **归档区** | 承接 G1 彻底归档与 G2 退役归档文件 | 保留原名 | 历史归档与退役文档对照 |

## 高频单一事实源入口（L0 · `product/`）

- [总体需求](product/总体需求.md)
- [整体实施计划](product/整体实施计划.md)
- 数据字典：[战斗核心数据结构](product/数据字典/战斗核心数据结构.md)
- 核心流程：[战斗主循环与状态机](product/流程图/战斗主循环与状态机.md)
- 美术与分镜：[战斗表现与分镜规范](product/美术与分镜/战斗表现与分镜规范.md)

## 领域规则、架构决策、工程经验、活跃主题与报告

- 领域规则：[高速滞空连段战斗规则](domain/2026-12-21-高速滞空连段战斗规则.md)
- 架构决策：[Godot 2D 战斗架构与数据驱动选型](decisions/2026-12-21-Godot2D战斗架构与数据驱动选型.md)
- 工程经验：[Godot 4 2D 高速动作原型工程实战经验](learnings/2026-12-21-Godot4-2D高速动作原型工程实战经验.md)
- 活跃主题（首期原型已落地）：[战斗系统与场景架构设计](iterations/战斗系统与测试场方案/2026-12-21-战斗系统与场景架构设计.md)
- 活跃规划（阶段 4–7 演进蓝图）：[后续场景美术关卡与 AI 演进规划](iterations/场景关卡与高阶敌人规划/2026-12-21-后续场景美术关卡与AI演进规划.md)
- 调研报告：[2D 高速 ACT 战斗机制与 Godot 4 技术生态调研](reports/2026-12-21-2D高速ACT战斗机制与Godot4技术生态调研.md) · [高阶 2D 动作游戏关卡场景与敌人 AI 机制调研](reports/2026-12-21-高阶2D动作游戏关卡场景与敌人AI机制调研.md)
- 验收报告：[战斗最小原型与高速破韧验收报告](reports/2026-12-21-战斗最小原型与高速破韧验收报告.md)
- 本地环境：[Godot 4.8 本地开发与测试环境配置](deploy/2026-12-21-Godot4本地开发与测试环境配置.md)

## 整理口径（2026-12-21）

- L0 `product/` 为现行契约入口；`iterations/` 与 `reports/` 为过程与验收记录，不得反向覆盖 L0。
- 状态词 `draft / approved / active / completed / superseded` 以 `_meta/doc-catalog.yaml` 为准。
- 当前已完成最小战斗原型及高阶交互预研（Godot 4.8.stable，20 招 `.tres`、5 路快速破韧、刀尖光带与纯剪影残影、双侧单向高台、可破灯笼石木柱、跳跃追击轻兵、闪避反击影武精英、攻击令牌与击杀慢放，44/44 无头回归测试通过）。
