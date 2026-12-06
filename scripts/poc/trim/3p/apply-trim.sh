#!/usr/bin/env bash
# POC-1b 闭包外第三方代码删除 — 可重放执行器（need561）
#
# 用法：bash scripts/poc/trim/3p/apply-trim.sh <L3|L4|L6|all> [--dry-run]
#
# 语义：对 manifests/<层>-dirs.txt 里每行前缀（相对仓根目录）执行 rm -rf；
#       对 patches/<层>-*.patch 逐个 git apply（在对应子模块目录内应用，patch 路径以子模块根为基准）。
# 只动工作区，绝不 commit / push（子模块内同样只留工作区改动）。
# manifests/*-files.txt 是删除前逐文件清单（审计用，不参与执行）。
set -uo pipefail
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SELF/../../../.." && pwd)"

LAYER="${1:-}"
DRY=0
[ "${2:-}" = "--dry-run" ] && DRY=1
case "$LAYER" in L3|L4|L6|L7|all) ;; *) echo "用法: $0 <L3|L4|L6|L7|all> [--dry-run]" >&2; exit 2 ;; esac

apply_layer() {
    local layer="$1"
    # L3/L4 以 *-dirs.txt 为准（*-files.txt 是审计用逐文件清单，含根 CMakeLists.txt，不可执行）；
    # L6/L7 无 dirs 清单，按 *-files.txt 逐文件删；base 为清单路径基准目录
    local base="$ROOT"
    case "$layer" in L3|L6) base="$ROOT/third_party/libgit2" ;; esac
    local dirs="$SELF/manifests/$layer-dirs.txt" files="$SELF/manifests/$layer-files.txt"
    if [ -f "$dirs" ]; then
    while IFS= read -r p; do
        [ -z "$p" ] && continue
        case "$p" in \#*) continue ;; esac
        [ -e "$ROOT/$p" ] || continue
        if [ "$DRY" = "1" ]; then echo "[$layer][dry] rm -rf $p"; else echo "[$layer] rm -rf $p"; rm -rf "${ROOT:?}/$p"; fi
    done < "$dirs"
    elif [ -f "$files" ]; then
    while IFS= read -r p; do
        [ -z "$p" ] && continue
        case "$p" in \#*) continue ;; esac
        p="${p%\"}"; p="${p#\"}"
        [ -e "$base/$p" ] || continue
        if [ "$DRY" = "1" ]; then echo "[$layer][dry] rm $p"; else echo "[$layer] rm $p"; rm -f "$base/$p"; fi
    done < "$files"
    else
        echo "[$layer] 无清单，跳过"; return 0
    fi
    for patch in "$SELF"/patches/"$layer"-*.patch; do
        [ -e "$patch" ] || continue
        # patch 的 a/ b/ 前缀以对应子树根为基准：路径里带 third_party/libgit2/ 的，去该子模块内应用
        local target="$ROOT"
        case "$(basename "$patch")" in
            *libgit2*) target="$ROOT/third_party/libgit2" ;;
            *libvterm*) target="$ROOT/third_party/libvterm" ;;
        esac
        if [ "$DRY" = "1" ]; then echo "[$layer][dry] git -C $target apply $patch"; else
            git -C "$target" apply "$patch" || { echo "❌ patch 应用失败：$patch（已应用过？）" >&2; return 1; }
            echo "[$layer] applied $(basename "$patch")"
        fi
    done
}

if [ "$LAYER" = "all" ]; then
    for l in L3 L4 L6 L7; do apply_layer "$l" || exit 1; done
else
    apply_layer "$LAYER" || exit 1
fi
echo "完成（仅工作区；未 commit / push）。"
