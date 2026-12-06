#!/usr/bin/env bash
set -euo pipefail

# Dev-only helper for maintainers of this repo. Not a supported installer.
#
# Links every skill in this repository into the local skill directories used by
# each agent harness:
#   - ~/.claude/skills         — Claude Code
#   - ~/.agents/skills         — Codex and other Agent Skills-compatible harnesses
#   - ~/.gemini/config/skills  — Antigravity / Gemini CLI
#
# Safety:
#   - Existing non-symlink directories/files are NEVER deleted.
#   - Default behavior skips conflicts with a warning and exits with code 2.
#   - Pass --backup to rename existing non-symlink targets to <target>.bak.<ts>.
#   - Pass --dry-run to preview actions without changing the filesystem.

BACKUP=0
DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
    --backup) BACKUP=1 ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      echo "Usage: $0 [--backup] [--dry-run]"
      exit 0
      ;;
    *)
      echo "error: unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

REPO="$(cd "$(dirname "$0")/.." && pwd)"
DESTS=("$HOME/.claude/skills" "$HOME/.agents/skills" "$HOME/.gemini/config/skills")

unique_backup_path() {
  local base_target="$1"
  local stamp
  stamp="$(date +%Y%m%d%H%M%S)"
  local base_bak="${base_target}.bak.${stamp}"
  if [ ! -e "$base_bak" ] && [ ! -L "$base_bak" ]; then
    printf '%s\n' "$base_bak"
    return
  fi
  local i=1
  while [ -e "${base_bak}.${i}" ] || [ -L "${base_bak}.${i}" ]; do
    i=$((i + 1))
  done
  printf '%s\n' "${base_bak}.${i}"
}

names=()
srcs=()
while IFS= read -r -d '' skill_md; do
  src="$(dirname "$skill_md")"
  names+=("$(basename "$src")")
  srcs+=("$src")
done < <(find "$REPO/skills" -name SKILL.md -not -path '*/node_modules/*' -not -path '*/deprecated/*' -print0)

conflicts=0

for DEST in "${DESTS[@]}"; do
  # If $DEST itself is a symlink into this repo, the per-skill links below would
  # be written back into the repo's own skills/ tree. Bail out instead.
  if [ -L "$DEST" ]; then
    resolved="$(readlink "$DEST")"
    case "$resolved" in
      "$REPO"|"$REPO"/*)
        echo "error: $DEST is a symlink into this repo ($resolved)." >&2
        echo "Remove it (rm \"$DEST\") and re-run; it will be recreated as a real dir." >&2
        exit 1
        ;;
    esac
  fi

  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$DEST"
  fi

  for i in "${!names[@]}"; do
    name="${names[$i]}"
    src="${srcs[$i]}"
    target="$DEST/$name"

    if [ -L "$target" ]; then
      if [ ! -e "$target" ]; then
        echo "dangling symlink detected: $target"
      fi
      if [ "$DRY_RUN" -eq 1 ]; then
        echo "[dry-run] relink $target -> $src"
      else
        ln -sfn "$src" "$target"
        echo "linked $name -> $src ($DEST)"
      fi
    elif [ -e "$target" ]; then
      if [ "$BACKUP" -eq 1 ]; then
        bak="$(unique_backup_path "$target")"
        if [ "$DRY_RUN" -eq 1 ]; then
          echo "[dry-run] backup $target -> $bak && link $target -> $src"
        else
          mv "$target" "$bak"
          ln -sfn "$src" "$target"
          echo "backed up $target -> $bak; linked $name -> $src"
        fi
      else
        echo "CONFLICT (skipped): $target is an existing non-symlink path. Re-run with --backup to preserve and replace." >&2
        conflicts=$((conflicts + 1))
      fi
    else
      if [ "$DRY_RUN" -eq 1 ]; then
        echo "[dry-run] link $target -> $src"
      else
        ln -sfn "$src" "$target"
        echo "linked $name -> $src ($DEST)"
      fi
    fi
  done
done

if [ "$conflicts" -gt 0 ]; then
  echo "completed with $conflicts conflict(s) skipped (no user files deleted)." >&2
  exit 2
fi
