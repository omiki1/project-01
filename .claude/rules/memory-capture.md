## 沉淀触发规则

以下可观测信号出现时，必须提醒用户是否需要沉淀（遵守治理协议落盘步骤）：

- AI 同一会话内对同一问题给出不同答案 → 建议 /save-fix-issue（须满足 4 条准入）
- 用户说"之前修过这个""又来了""上次也是" → 建议 /save-fix-issue
- 发现外部技术栈版本限制（如 MySQL 8.0 不支持某 SQL 语法） → 写入 project-docs/decisions/
- 用户纠正 AI 错误业务假设 → 不问人，会话收尾时调用 1 次 save-domain（每会话最多 1 次；本会话 sync 已调过就不再调）；不得绕过技能直接手写 domain 文件
- 本项目 .tres 招式/数值资源或存档结构变更（如 MoveData/HitEffectData 字段、SaveFile 落盘口径）→ 同步回写 product/数据字典/（设计时单一事实源）
- 做出"为什么用 A 不用 B"的设计选择 → 写入 project-docs/decisions/，主题级架构决策同时落 iterations/<主题>/二次设计.md
- 解决了需要多步排查的问题，提炼出可复用排查思路/方法 → 写入 project-docs/learnings/
- 本会话产出或确认了一份二次设计 / 场景设计 → 判断该设计是否涵盖业务调整（三类信号：领域定义变化 / 流程改变 / 功能变更）；命中任一信号时不问人，并入会话收尾时那 1 次 save-domain 调用（每会话最多 1 次）

### 沉淀质量标准
这条经验在未来会话中能否节省 5 分钟以上？YES → 沉淀，NO → 不沉淀。
所有沉淀遵守文档治理协议落盘步骤（语义分类 → 仓库映射 → 准入校验 → 命名校验 → 目录合并豁免校验 → product/ 写入约束（若命中） → 落盘 → 索引维护）。

### 无对应 skill 的沉淀类型处理
写入 decisions/、learnings/、deploy/、handoff/ 时，当前无专用 /save-* 命令。AI 应按对应 README 中的模板创建文件，
遵守治理协议命名规则：新增文档用 `YYYY-MM-DD-中文主题.md`；命名豁免为 `project-docs/product/**` 下所有文件（长生命单例免日期前缀）、`project-docs/iterations/<迭代主题>/` 目录本身（主题为业务名、免日期前缀），而迭代目录内部文件**必须**带 `YYYY-MM-DD-` 前缀；`README.md`、`_meta/doc-catalog.yaml` 亦豁免。创建后告知用户文件路径。

### product/ 写入特别提醒
任何涉及总体需求、权限矩阵、整体实施计划、api-设计、数据字典、流程图的修改，必须按治理协议第 11 条三层约束执行，
并在当前主题的 iterations/<主题>/二次设计.md 中留下同步段。
