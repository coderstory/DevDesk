#!/usr/bin/env bash
# scripts/poc/trim/eui/apply-trim.sh
# POC-1a 可重放删除器：把「任何平台都不参与 DevDesk 产品与测试」的 EUI-NEO 文件物理删除。
#
# 判据（三层，全部来自本机实测，非猜测）：
#   L1 EUI-NEO 自有：apps/ examples/ tests/ modules/（模块默认 OFF 且 DevDesk 零引用）
#      与 DevDesk 未引用的 components 头（component 闭包 = src/tests 直接 include 的传递闭包）。
#   L2 EUI-NEO/3rd 真未编译：miniaudio + core/audio（DevDesk 不引 eui::audio）、
#      vulkan 后端、sdl2 入口、linux_touch、glfw examples/tests/docs/deps、
#      libpng 各架构加速目录与测试/工具、freetype gxvalid/otvalid/tools 与
#      非本平台 builds 目录。全部在本机 ninja -t deps 的 5062 个实际读入文件中缺席。
#   L7 从未被任何编译单元 include 的公开头（含 eui_neo.h 伞头与 audio 门面）。
#
# 用法：bash scripts/poc/trim/eui/apply-trim.sh [--dry-run]
# 前置：在 DevDesk 仓库根执行；EUI-NEO/ 目录在位；工作区干净（默认拒绝脏工作区）。
# 产物：只改 EUI-NEO 工作区（不 commit），wiring 改动见 patches/eui-neo-wiring.patch。
# 注：need#561 B2 起 EUI-NEO 已是仓内 vendor 目录（裁剪态随主仓提交）；本脚本仅作历史重放用。
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
LISTS="$ROOT/scripts/poc/trim/eui/lists"
PATCH="$ROOT/scripts/poc/trim/eui/patches/eui-neo-wiring.patch"
EUI="$ROOT/EUI-NEO"
DRY=0
[ "${1:-}" = "--dry-run" ] && DRY=1

[ -d "$EUI" ] || { echo "EUI-NEO 目录缺失：$EUI" >&2; exit 2; }

if [ "$DRY" -eq 0 ] && [ -n "$(git -C "$EUI" status --porcelain)" ]; then
    echo "EUI-NEO 工作区不干净，拒绝执行（先 stash / 用 --dry-run 预演）" >&2
    exit 2
fi

removed=0
for list in "$LISTS"/*.list; do
    while IFS= read -r rel; do
        [ -z "$rel" ] && continue
        if [ -e "$EUI/$rel" ]; then
            if [ "$DRY" -eq 1 ]; then echo "rm $rel"; else rm -f "$EUI/$rel"; fi
            removed=$((removed + 1))
        fi
    done < "$list"
done
# 清理删空目录
find "$EUI" -type d -empty -not -path "$EUI/.git/*" -delete 2>/dev/null || true

if [ "$DRY" -eq 1 ]; then echo "[dry-run] 将删除 $removed 个文件"; exit 0; fi

echo "已删除 $removed 个文件；应用 wiring 补丁"
git -C "$EUI" apply --whitespace=nowarn "$PATCH" || {
    echo "补丁应用失败：CMakeLists.txt 可能已漂移，需手工重接（见 patch 内容）" >&2
    exit 1
}
echo "完成。验证：bash scripts/build-test-run.sh --dev --no-test --no-run"
