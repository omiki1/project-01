#!/usr/bin/env bash
# 检测 iterations/ 写入是否引入同 base 多版本文档，输出提示供 Claude 提示用户。
# 输入：stdin JSON（Claude Code PostToolUse hook payload）
# 输出：命中时打印提示文本；否则静默
# 退出码：恒为 0（不打断 Claude 流程）
#
# 兼容性：要求 macOS 10.13+ 或 GNU sed（用到 s///I 大小写不敏感标志）
# 注意：故意不使用 set -e — 路径过滤 / base 提取的 sed 链允许中间步骤无匹配
#       通过显式 [ -z ... ] && exit 0 控制早返

set -uo pipefail

PAYLOAD=$(cat 2>/dev/null || true)
[ -z "$PAYLOAD" ] && exit 0

FILE_PATH=$(echo "$PAYLOAD" | python3 -c "
import json, sys
try:
    d = json.loads(sys.stdin.read())
    print(d.get('tool_input', {}).get('file_path', ''))
except Exception:
    pass
" 2>/dev/null)

[ -z "$FILE_PATH" ] && exit 0

# 路径过滤：必须在 project-docs/iterations/<主题>/ 下，且是 .md
if [[ ! "$FILE_PATH" =~ /project-docs/iterations/[^/]+/[^/]+\.md$ ]]; then
    exit 0
fi

ITER_DIR=$(dirname "$FILE_PATH")
[ ! -d "$ITER_DIR" ] && exit 0

extract_base() {
    local fn="$1"
    fn=$(basename "$fn" .md)
    fn=$(echo "$fn" | sed -E 's/^[0-9]{4}-[0-9]{2}-[0-9]{2}-//')
    # 按协议 § 12.2.1 优先级依次剥离后缀：先剥语义标签 (final/终稿/定稿)，
    # 再剥版本号 (V/v/rev/修订/纯数字)。复合后缀如 "-V2-final" 会被先后剥成 base。
    fn=$(echo "$fn" | sed -E 's/-(final|终稿|定稿)$//I')
    fn=$(echo "$fn" | sed -E 's/-(V|v)[0-9]+$//I')
    fn=$(echo "$fn" | sed -E 's/-rev[0-9]+$//I')
    fn=$(echo "$fn" | sed -E 's/-修订[0-9]+$//')
    fn=$(echo "$fn" | sed -E 's/-[0-9]+$//')
    echo "$fn"
}

TARGET_BASE=$(extract_base "$FILE_PATH")

HITS=()
shopt -s nullglob
for f in "$ITER_DIR"/*.md; do
    [ "$f" = "$FILE_PATH" ] && continue
    [ ! -f "$f" ] && continue
    b=$(extract_base "$f")
    if [ "$b" = "$TARGET_BASE" ]; then
        HITS+=("$f")
    fi
done

if [ ${#HITS[@]} -gt 0 ]; then
    echo "[detect-stale-iteration] 检测到同 base 多版本文件（base='$TARGET_BASE'）:"
    echo "  本次写入: $FILE_PATH"
    for h in "${HITS[@]}"; do
        echo "  同 base : $h"
    done
    iter_name=$(basename "$ITER_DIR")
    echo "建议运行: /archive-stale-iterations $iter_name"
fi

exit 0
