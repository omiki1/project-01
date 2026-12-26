# Project-01 Agent 协作与文档治理说明

## 1. 项目定位与当前阶段

Project-01 是一个基于 Godot 4 的 2.5D 深度横板高速动作游戏（ACT）：横板帧判定之上带单浮点纵深轴（绕道/登台/错位落空，见 [2.5D 深度战斗设计](project-docs/iterations/2.5D深度战斗方案/2026-12-26-2.5D深度战斗与首领体型设计.md)）。战斗体验以短促锐利的滞空小连段、高频攻防转换与高可读性打击反馈为核心，玩法机制参考《造梦西游》《艾希（ICEY）》与《忍者龙剑传》。首领为 1:1 同高（非旧版放大规格）。

当前工作区已完成阶段 4 基础系统、首章《月湖残亭》15 关三幕构筑切片（2026-12-24 打磨版）、三场强化首领战、三圣连战再战模式与「临帖」六帖试炼：

- `game/` 基于 Godot 4.8.stable，包含 42 个招式资源（含 4 个 `O` 可替换必杀）、16 节点零数值招式树（4 枝 × 4 阶含 4 个机械基石）、10 件战术道具与首领遗物、自创连段工坊、6 类常规敌人（含待命近战游走占位环）、3 名强化首领（铁岳/归羽/绯月，含绯月 42 帧破柱外扩转场）、首章 15 关（确定性名册、同屏 ≤4、三源火焰、落矢预警区、掌矢弓手、可破脆墙暗格、14 枚纯外观关印）与二章《霜烬古驿》5 关可玩骨架、主菜单「三圣连战」独立首领再战模式与「临帖」六帖单房试炼（独立墨卷收藏、三印与 `ChallengeLedger` 账本、临时隔离构筑）、4 张可自选动态舆图（默认「月湖残亭」+ 新增「雾涧竹影」「绯枫古社」「雷雨塔顶」），以及按真实战斗表现封成水墨卷轴并可收藏/导出的「墨卷留痕」结算系统；主菜单第 10 项「墨卷回廊」按 12 桶浏览入藏墨卷并以 `MX1-` 分享码互传摘要，三圣首领各有「借势」（引锤 / 踏羽 / 描月），三圣连战页可切换只作用于连战的月令（无月令 / 长夜令 / 血月令 / 残灯令 / 静湖令与每日种子）。2026-12-26 Wave 9 / 11 / 13 另落地：读线三件套（纵深侧步收窄 + 水墨影环、对齐带单目标亮带与设置 Tab1 第 10 行开关、空振破绽 45 帧背击窗）、三圣连战页「拆招谱」逐招练习（三圣 14 招、3 页已悟）与三圣最佳记录（`ChallengeLedger` v2）、自由演武 `wave == 1` 的「演武工坊」（木桩四模式 / 三档站位 / 练习慢放 / HUD 统计）、首领战双残血的胜负手「黑白一闪」、临帖第六帖「无常帖」、42 招可读化出招表（灰显/派生/攻防数据）、技能 Lv5/10/15 门控与平衡调整、无障碍设置（闪屏 0% 档、闪电闪门控、摇杆死区三档、减弱动态）、游走占位（`CirclingRing`）、可破脆墙与壁咚砸穿暗格（`BRITTLE_WALL`）、绯月 42 帧破柱外扩转场（`CrimsonBeat`）与章节 2《霜烬古驿》5 关骨架（`ChapterLibrary`）。
- 四套无头测试共 **773/773 通过**（`CombatTestRunner` 289 + `SessionTestRunner` 240 + `MapTestRunner` 120 + `TrialTestRunner` 124，2026-12-26 Wave 13 与 Wave 9 合入后终态，见 [Wave 13 战斗与关卡路线图验收报告](project-docs/reports/2026-12-26-Wave13战斗与关卡路线图验收报告.md) 与 [Wave 11 路线图九功能落地与测试补强验收报告](project-docs/reports/2026-12-26-Wave11路线图九功能与测试补强验收报告.md)），并配有 GitHub Actions CI 门禁。地图选图系统仅改变绘景/地表配色/动态天候，不改判定、数值、波次、掉落与进度；默认地图仍走原版渲染路径。验收与改动边界见 [`关卡打磨与临帖试炼验收报告`](project-docs/reports/2026-12-24-关卡打磨与临帖试炼验收报告.md)。方案见 [`多地图天候与战场舆图设计`](project-docs/iterations/动态舆图与战场选图方案/2026-12-24-多地图天候与战场舆图设计.md)。墨卷留痕的架构契约见 [`墨卷留痕架构草图与类型草图`](project-docs/iterations/墨卷留痕方案/2026-12-22-墨卷留痕架构草图与类型草图.md)，实施顺序见 [`墨卷留痕多阶段开发 Playbook`](project-docs/iterations/墨卷留痕方案/2026-12-22-墨卷留痕实施计划与多阶段Playbook.md)。
- 2026-12-22 的再战规则与首领强化规格见 [`三圣连战与强化首领再战设计`](project-docs/iterations/三圣连战与首领再战方案/2026-12-22-三圣连战与强化首领设计.md)，构筑与 15 关规格见 [`零数值招式树与首领必杀构筑设计`](project-docs/iterations/构筑系统与首章15关方案/2026-12-22-零数值招式树与首领必杀构筑设计.md)。
- 早期方案与 L0 总体需求中的旧规模描述仅作历史依据；涉及当前可玩规格时，以当前源码、最新迭代设计和主 README 为准。

## 2. 文档治理协议（2026-12-02-v3.7）

本仓库文档体系参考 `medical_agentic_rag` 工程，遵循**文档治理协议（2026-12-02-v3.7）**建设与维护（全局单一事实源 `~/.sentra/document-governance-protocol.md`；v3.7 要点含待决策略缺省 `auto`、同名原型覆盖例外与 §12.6 定时清扫 G3）。全部工程文档统一存放在 `project-docs/` 下，机器可读全量索引位于 [`project-docs/_meta/doc-catalog.yaml`](project-docs/_meta/doc-catalog.yaml)，人类阅读入口位于 [`project-docs/README.md`](project-docs/README.md)。

### 2.1 存盘决策树（新增 L1 或运维文档前必查）

```text
1 真炸过？(有现象 + 根因 + 规避 + 真实来源)      -> project-docs/fix-issue/
2 是“为什么选 X 不选 Y”的取舍？                 -> project-docs/decisions/
3 是“可复用技巧/模式/方法/排查思路”？            -> project-docs/learnings/
4 是“构建/导出/环境/发版/运维”操作？             -> project-docs/deploy/
5 是游戏业务概念或战斗规则（不依赖引擎实现）？    -> project-docs/domain/
```

### 2.2 目录层级与生命周期规则

| 目录 | 层级 | 生命周期与合并规则 | 命名规范 | 索引与状态规则 |
|---|---|---|---|---|
| `project-docs/product/` | **L0 长生命单例** | 终态覆写，不留演进史；变更决策归 `decisions/`，过程归 `iterations/` | 无日期前缀 | 永远 `active`；全部写入 `doc-catalog.yaml` |
| `project-docs/domain/` | **L1 持久知识** | 同主题跨时间合并，正文终态化 | `YYYY-MM-DD-中文主题.md` | 写入 `doc-catalog.yaml` |
| `project-docs/decisions/` | **L1 持久知识** | 保留取舍背景；同主题合并，推翻仅走 G2 退役 | `YYYY-MM-DD-中文主题.md` | 写入 `doc-catalog.yaml` |
| `project-docs/fix-issue/` | **L1 持久知识** | 严守四条件准入门槛；复发追加，推翻仅走 G2 退役 | `YYYY-MM-DD-中文主题.md` | 写入 `doc-catalog.yaml` |
| `project-docs/learnings/` | **L1 持久知识** | 同主题跨时间合并；推翻仅走 G2 退役 | `YYYY-MM-DD-中文主题.md` | 写入 `doc-catalog.yaml` |
| `project-docs/iterations/` | **L2 主题过程** | 按主题物理隔离冻结，禁止跨主题合并；完成不搬归档 | 主题目录免日期，内部文件必带 `YYYY-MM-DD-` | 按协议 §12.1 仅 `iteration-design` 入 catalog；实施计划（规则 A）与验收（规则 A2）跳过索引 |
| `project-docs/deploy/` | **运维操作** | 同主题检索合并 | `YYYY-MM-DD-中文主题.md` | 写入 `doc-catalog.yaml` |
| `project-docs/reports/` | **L3 时间序列** | Append-only，永不合并；同名碰撞追加 `-01`、`-02` | `YYYY-MM-DD-中文主题.md` | 写入 `doc-catalog.yaml` |
| `project-docs/handoff/` | **L3 时间序列** | Append-only，永不合并；同名碰撞追加 `-01`、`-02` | `YYYY-MM-DD-中文主题.md` | 写入 `doc-catalog.yaml` |
| `project-docs/archive/` | **归档区** | 承接 G1 彻底归档与 G2 退役归档 | 保留原名，保持源目录镜像路径 | G1 从 catalog 删除；G2 保留条目并置 `status: superseded`、`canonical: false` |

### 2.3 状态枚举与准入 / 归档口径

- **合法状态枚举**：`draft`、`approved`、`active`、`completed`、`superseded`。文档状态以 `project-docs/_meta/doc-catalog.yaml` 为准。
- **`fix-issue/` 四条件准入门槛**：必须同时具备明确问题现象、明确根因分析、明确修复或规避准则、以及真实故障或失败测试来源。禁止编造假设性故障入库。
- **G1 彻底归档**：仅限 `iterations/<主题>/` 同目录同 base 多版本过时稿。迁移至 `archive/iterations/<主题>/<文件名>` 并从 `doc-catalog.yaml` 删除条目。
- **G2 退役归档**：适用于被后续文档正式取代或事实已下线的 `decisions/`、`fix-issue/`、`learnings/`、`iterations/<主题>/` 文档。迁移至 `archive/<源目录>/<文件名>`，保留 `doc-catalog.yaml` 条目并将 `status` 改为 `superseded`、`canonical` 改为 `false`、`path` 更新为归档路径，同时在旧新文档双向写入 `superseded_by` 与 `supersedes`。
- **G3 定时清扫**（v3.7 §12.6）：七目录（iterations/reports/handoff/decisions/fix-issue/learnings/deploy）按价值证据双票判定，无价值者迁移 `archive/` 并删除索引条目；永不碰 `product/`、`domain/`、README。运行报告写 `_meta/sweep-last-run.md`（不登记索引）。

## 3. Agent 在本仓库的工作约束

1. **先读单一事实源**：新增设计、评审方案或未来编写代码前，先读取 `project-docs/_meta/doc-catalog.yaml` 与对应 `project-docs/product/` L0 文档，禁止凭记忆改写已有契约。
2. **一处事实、多处引用**：同一数值表、招式帧数据、数据结构或状态规则只在一个权威文档中定义，其他文档通过相对路径链接引用，不在多处复制粘贴导致漂移。
3. **落盘同步索引**：新增、修订或退役任何受索引文档时，在同一批次内同步更新 `project-docs/_meta/doc-catalog.yaml`、`project-docs/README.md` 及对应子目录 `README.md`（若子目录维护索引清单）。
4. **区分已定需求与默认提案**：凡用户明确指定的机制（如 `X -> Y` 挑空、滞空小连段、战斗测试场优先）记录为正式需求；Agent 补充的帧数、数值与技术默认项必须显式标明为“默认提案”，便于审阅调整。
5. **写作口径**：文档使用明确数字、帧数（60Hz）、节点类名与状态名表达机制，不使用空泛修饰语。

## 4. 当前核心文档导航

- 文档体系总入口：[`project-docs/README.md`](project-docs/README.md)
- 机器可读文档索引：[`project-docs/_meta/doc-catalog.yaml`](project-docs/_meta/doc-catalog.yaml)
- 产品总体需求（L0）：[`project-docs/product/总体需求.md`](project-docs/product/总体需求.md)
- 整体实施计划（L0）：[`project-docs/product/整体实施计划.md`](project-docs/product/整体实施计划.md)
- 战斗核心数据结构（L0）：[`project-docs/product/数据字典/战斗核心数据结构.md`](project-docs/product/数据字典/战斗核心数据结构.md)
- 战斗主循环与状态机（L0）：[`project-docs/product/流程图/战斗主循环与状态机.md`](project-docs/product/流程图/战斗主循环与状态机.md)
- 战斗表现与分镜规范（L0）：[`project-docs/product/美术与分镜/战斗表现与分镜规范.md`](project-docs/product/美术与分镜/战斗表现与分镜规范.md)
- 高速滞空连段战斗规则（L1 领域）：[`project-docs/domain/2026-12-21-高速滞空连段战斗规则.md`](project-docs/domain/2026-12-21-高速滞空连段战斗规则.md)
- Godot 2D 战斗架构选型（L1 决策）：[`project-docs/decisions/2026-12-21-Godot2D战斗架构与数据驱动选型.md`](project-docs/decisions/2026-12-21-Godot2D战斗架构与数据驱动选型.md)
- Godot 4 2D 高速动作原型实战经验（L1 经验）：[`project-docs/learnings/2026-12-21-Godot4-2D高速动作原型工程实战经验.md`](project-docs/learnings/2026-12-21-Godot4-2D高速动作原型工程实战经验.md)
- 战斗系统与测试场方案设计（L2 迭代）：[`project-docs/iterations/战斗系统与测试场方案/2026-12-21-战斗系统与场景架构设计.md`](project-docs/iterations/战斗系统与测试场方案/2026-12-21-战斗系统与场景架构设计.md)
- 后续场景、美术、关卡与高阶 AI 演进规划（L2 迭代）：[`project-docs/iterations/场景关卡与高阶敌人规划/2026-12-21-后续场景美术关卡与AI演进规划.md`](project-docs/iterations/场景关卡与高阶敌人规划/2026-12-21-后续场景美术关卡与AI演进规划.md)
- 阶段 4 集中开发模块设计与支撑材料（L2 迭代）：[`project-docs/iterations/阶段4集中开发模块方案/2026-12-21-阶段4集中开发模块设计与支撑材料.md`](project-docs/iterations/阶段4集中开发模块方案/2026-12-21-阶段4集中开发模块设计与支撑材料.md)
- 首章《月湖残亭》关卡设计与美术资产统一方案（L2 迭代）：[`project-docs/iterations/首章关卡与美术资产方案/2026-12-21-首章关卡设计与美术资产统一方案.md`](project-docs/iterations/首章关卡与美术资产方案/2026-12-21-首章关卡设计与美术资产统一方案.md)
- 零数值招式树、I/O 道具必杀与首章 15 关构筑设计（L2 迭代）：[`project-docs/iterations/构筑系统与首章15关方案/2026-12-22-零数值招式树与首领必杀构筑设计.md`](project-docs/iterations/构筑系统与首章15关方案/2026-12-22-零数值招式树与首领必杀构筑设计.md)
- 三圣连战与强化首领再战设计（L2 迭代）：[`project-docs/iterations/三圣连战与首领再战方案/2026-12-22-三圣连战与强化首领设计.md`](project-docs/iterations/三圣连战与首领再战方案/2026-12-22-三圣连战与强化首领设计.md)
- 动态舆图与战场选图方案（L2 迭代）：[`project-docs/iterations/动态舆图与战场选图方案/2026-12-24-多地图天候与战场舆图设计.md`](project-docs/iterations/动态舆图与战场选图方案/2026-12-24-多地图天候与战场舆图设计.md)
- 关卡打磨与「临帖」试炼验收报告（L3 报告）：[`project-docs/reports/2026-12-24-关卡打磨与临帖试炼验收报告.md`](project-docs/reports/2026-12-24-关卡打磨与临帖试炼验收报告.md)
- 动态舆图与战场选图验收报告（L3 报告）：[`project-docs/reports/2026-12-24-动态舆图与战场选图验收报告.md`](project-docs/reports/2026-12-24-动态舆图与战场选图验收报告.md)
- 战斗机制与 Godot 4 生态调研（L3 报告）：[`project-docs/reports/2026-12-21-2D高速ACT战斗机制与Godot4技术生态调研.md`](project-docs/reports/2026-12-21-2D高速ACT战斗机制与Godot4技术生态调研.md)
- 高阶 2D 动作游戏关卡场景与敌人 AI 调研（L3 报告）：[`project-docs/reports/2026-12-21-高阶2D动作游戏关卡场景与敌人AI机制调研.md`](project-docs/reports/2026-12-21-高阶2D动作游戏关卡场景与敌人AI机制调研.md)
- 动作游戏学术论文与专业设计师方法论调研（L3 报告）：[`project-docs/reports/2026-12-21-动作游戏学术论文与专业设计师方法论深度调研.md`](project-docs/reports/2026-12-21-动作游戏学术论文与专业设计师方法论深度调研.md)
- Godot 4.8 适用技术栈与工程化选型调研（L3 报告）：[`project-docs/reports/2026-12-21-Godot4适用技术栈与工程化选型调研.md`](project-docs/reports/2026-12-21-Godot4适用技术栈与工程化选型调研.md)
- 2D 动作游戏免费合规素材与开发资源获取渠道清单（L3 报告）：[`project-docs/reports/2026-12-21-2D动作游戏免费合规素材与开发资源获取渠道清单.md`](project-docs/reports/2026-12-21-2D动作游戏免费合规素材与开发资源获取渠道清单.md)
- 2D 动作游戏美术资产设计统一与视觉管线深度调研（L3 报告）：[`project-docs/reports/2026-12-21-2D动作游戏美术资产设计统一与视觉管线深度调研.md`](project-docs/reports/2026-12-21-2D动作游戏美术资产设计统一与视觉管线深度调研.md)
- 2D 高速动作游戏（ACT）关卡设计方法论深度调研（L3 报告）：[`project-docs/reports/2026-12-21-2D高速动作游戏关卡设计方法论深度调研.md`](project-docs/reports/2026-12-21-2D高速动作游戏关卡设计方法论深度调研.md)
- 战斗最小原型与高速破韧验收报告（L3 报告）：[`project-docs/reports/2026-12-21-战斗最小原型与高速破韧验收报告.md`](project-docs/reports/2026-12-21-战斗最小原型与高速破韧验收报告.md)
- 阶段 4 与首章《月湖残亭》关卡美术集成验收报告（L3 报告）：[`project-docs/reports/2026-12-21-阶段4与首章月湖残亭关卡集成验收报告.md`](project-docs/reports/2026-12-21-阶段4与首章月湖残亭关卡集成验收报告.md)
- Godot 4.8 本地开发与测试环境配置（运维）：[`project-docs/deploy/2026-12-21-Godot4本地开发与测试环境配置.md`](project-docs/deploy/2026-12-21-Godot4本地开发与测试环境配置.md)
- 2.5D 深度战斗与首领体型设计（L2 迭代）：[`project-docs/iterations/2.5D深度战斗方案/2026-12-26-2.5D深度战斗与首领体型设计.md`](project-docs/iterations/2.5D深度战斗方案/2026-12-26-2.5D深度战斗与首领体型设计.md)
- 2.5D 深度轴单浮点与 Z 带判定选型（L1 决策）：[`project-docs/decisions/2026-12-26-2.5D深度轴单浮点与Z带判定选型.md`](project-docs/decisions/2026-12-26-2.5D深度轴单浮点与Z带判定选型.md)
- 2.5D 深度战斗与慢动作通道统一验收报告（L3 报告）：[`project-docs/reports/2026-12-26-2.5D深度战斗与慢动作通道统一验收报告.md`](project-docs/reports/2026-12-26-2.5D深度战斗与慢动作通道统一验收报告.md)
- 全项目多代理审计与修复验收报告（L3 报告）：[`project-docs/reports/2026-12-26-全项目多代理审计与修复验收报告.md`](project-docs/reports/2026-12-26-全项目多代理审计与修复验收报告.md)
- 墨卷回廊、分享码、三圣借势与月相试炼验收报告（L3 报告）：[`project-docs/reports/2026-12-26-墨卷回廊分享码三圣借势与月相试炼验收报告.md`](project-docs/reports/2026-12-26-墨卷回廊分享码三圣借势与月相试炼验收报告.md)
