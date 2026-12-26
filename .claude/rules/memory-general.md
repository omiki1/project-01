## 项目记忆检索优先级

多个 project-docs 子目录有相关文档时，按此顺序读取：
1. product/（产品契约最高事实源：总体需求/权限矩阵/api-设计/数据字典/流程图）
2. iterations/<最新主题>/（当前/最近主题二次设计、详细实施计划、验收）
3. fix-issue/（踩坑记录，避免重蹈覆辙）
4. learnings/（可复用技巧/排查思路，加速问题解决）
5. decisions/（设计决策与外部技术栈约束，避免推翻已有决定）
6. domain/（业务领域知识，补充背景理解）

每次任务最多注入 3-7 条最相关文档。某目录超 10 篇时用 tags/scope 筛选。
当 product/ 与 iterations/ 出现冲突时，以 product/ 为准；偏离应触发治理协议阶段⑥ 防御性补漏。

## 阶段化检索集（实现实际行为，消除规则 over-promise）

上方优先级表是「通用召回排序」。skill 实际检索按阶段分配：
- **设计期**（grill-with-docs 检索）：product + decisions + fix-issue + domain + 同主题既往二次设计。decisions/domain 走紧凑摘要（决策点 / 结论 + ≤300 字摘录），澄清前跳过已决策项，避免重复澄清。
- **设计期**（design-from-conclusions 现状核查）：以源码为主。文档只读 domain 命中段与本主题目录；问需求确认前，decisions、product 由主会话按查到的对象名定向检索（最多 5 条）；fix-issue、learnings 经开工知识挑选（至多 5 篇）；archive、reports、handoff 与其他主题目录不读。
- **复核期**（design-from-conclusions 核查定稿）：用设计期读到的 domain 命中段与定向检索到的 decisions 做一致性查（设计 vs 既有决策/领域矛盾），不另扩读。
- **实施期**（multiagent-deliver / deliver-feature 开工检索）：learnings + fix-issue（实现技巧/外部知识/踩坑，含全局经验库索引）+ iterations 其余。
