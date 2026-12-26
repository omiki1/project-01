---
paths:
  - "game/project.godot"
  - "game/export_presets.cfg"
  - ".claude/settings.json"
  - ".gitattributes"
  - ".gitignore"
  - ".github/workflows/*.yml"
---
## 配置相关文件编辑提醒

编辑工程配置/环境相关文件前，必须先读取：
1. project-docs/deploy/ 下相关部署/环境运维文档（如 Godot4本地开发与测试环境配置）
2. project-docs/fix-issue/ 中 tags 含 config/environment/deploy 的文档
3. project-docs/decisions/ 中涉及环境约束的决策（如目标环境版本限制）

注意：`game/project.godot` 的 InputMap 动作须与 `SettingsManager` 的 KEYBIND_ORDER/DEFAULT_KEYBINDS 同步（新增动作两处同改），键位有效键须过保留键黑名单与次级/纵深键冲突检测。
