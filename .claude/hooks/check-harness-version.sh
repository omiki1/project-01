#!/usr/bin/env bash
# SessionStart hook：对比 ~/.sentra/HARNESS-VERSION 与项目 harness-install.yaml.installed_version
# 不一致时输出升级提示。
# 输入：无（SessionStart hook 不喂 stdin）
# 退出码：恒为 0（不打断 Claude 流程）
#
# 环境变量（仅测试用，生产无需设置）：
#   SENTRA_HOME    全局 sentra 目录（默认 $HOME/.sentra）
#   PROJECT_ROOT   项目根（默认 $PWD）

set -uo pipefail

SENTRA_HOME="${SENTRA_HOME:-$HOME/.sentra}"
PROJECT_ROOT="${PROJECT_ROOT:-$PWD}"

GLOBAL_VER_FILE="$SENTRA_HOME/HARNESS-VERSION"
LOCAL_YAML="$PROJECT_ROOT/project-docs/_meta/harness-install.yaml"

[ -f "$GLOBAL_VER_FILE" ] || exit 0
[ -f "$LOCAL_YAML" ] || exit 0

current=$(head -n1 "$GLOBAL_VER_FILE" | tr -d '[:space:]')
installed=$(awk '/^installed_version:/ {print $2; exit}' "$LOCAL_YAML" | tr -d '[:space:]"')

[ -z "$current" ] && exit 0
[ -z "$installed" ] && exit 0

# 方向判定（2026-05-28 教训）：仅 global > installed 才提示升级。
# global < installed 说明全局运行时落后（疑发版后 deploy 漏跑），不能喊"升级"误导降级。
if [ "$current" = "$installed" ]; then
    exit 0
fi

newer=$(printf '%s\n%s\n' "$current" "$installed" | sort -V | tail -n1)
if [ "$newer" = "$current" ]; then
    # global > installed：全局更新，正常升级
    echo "[check-harness-version] Harness 已升级到 ${current}（当前项目仍是 ${installed}）"
    echo "建议运行 /init-sentra-memory 升级；变更详情见 ${SENTRA_HOME}/CHANGELOG.md"
else
    # global < installed：全局落后于本项目，疑 deploy 漏跑
    echo "[check-harness-version] ⚠ 全局运行时落后于本项目（global ${current} < installed ${installed}）"
    echo "疑发版后 deploy 漏跑。请在 sentra 源仓 main 分支执行 bash scripts/deploy.sh 刷新全局后再开会话。"
    echo "（此时勿跑 /init-sentra-memory，否则会把项目降级到 ${current}）"
fi

exit 0
