---
paths:
  - "project-docs/product/数据字典/**"
  - "game/data/**/*.tres"
  - "game/scripts/data/*.gd"
  - "game/scripts/core/SaveFile.gd"
  - "game/project.godot"
---
## 数据与存档相关文件编辑提醒（本项目无关系型数据库，数据层为 .tres 资源 + user:// JSON 存档）

编辑战斗数据结构、招式资源或存档落盘相关文件前，必须先读取：
1. project-docs/fix-issue/ 中与存档/数据结构相关的文档
2. project-docs/product/数据字典/（设计时单一事实源，含 DepthPlane 常量与 SaveFile 原子写/损坏隔离口径）
3. 当前主题 project-docs/iterations/<主题>/ 中涉及数据契约的设计文档

招式数值（.tres）、运行时默认值（如 SettingsManager 预设）与 product/数据字典/ 出现偏离时，触发治理协议阶段⑥ 防御性补漏，把当前生效字段同步回数据字典；存档格式变更必须走 SaveFile 原子写 + `.corrupt` 隔离口径，不得直写覆盖。
