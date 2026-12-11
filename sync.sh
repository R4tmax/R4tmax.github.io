#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env"

if [ ! -f "$ENV_FILE" ]; then
  echo "Missing $ENV_FILE. Copy .env.example to .env and fill in your local paths." >&2
  exit 1
fi

set -a
# shellcheck source=/dev/null
source "$ENV_FILE"
set +a

PUBLISH_DIR="$VAULT_DIR/$PUBLISH_SUBDIR"
ATTACHMENTS_DIR="$VAULT_DIR/$ATTACHMENTS_SUBDIR"
CONTENT_DIR="$GARDEN_DIR/content"
DEST_DIR="$GARDEN_DIR/static/attachments"

rm -rf "$CONTENT_DIR"/*
mkdir -p "$DEST_DIR"

obsidian-export --start-at "$PUBLISH_DIR" "$VAULT_DIR" "$CONTENT_DIR"

export ATTACHMENTS_DIR CONTENT_DIR DEST_DIR ATTACHMENTS_SUBDIR
python3 - <<'PY'
import os, re, shutil, urllib.parse
from pathlib import Path

attachments_dir = Path(os.environ["ATTACHMENTS_DIR"])
content_dir = Path(os.environ["CONTENT_DIR"])
dest_dir = Path(os.environ["DEST_DIR"])
att_sub = os.environ["ATTACHMENTS_SUBDIR"]

link_re = re.compile(r'(!?\[[^\]]*\])\(([^)]+)\)')

for md_file in content_dir.rglob("*.md"):
    text = md_file.read_text(encoding="utf-8")

    def replace_link(match):
        prefix, target = match.group(1), match.group(2).strip()
        if target.startswith(("http://", "https://", "#", "@/", "/")):
            return match.group(0)

        decoded = urllib.parse.unquote(target)

        # 1. Copy attachment and point to /attachments/<filename>
        if att_sub in decoded:
            fname = Path(decoded).name
            src = attachments_dir / fname
            if src.is_file():
                shutil.copy2(src, dest_dir / fname)
            return f"{prefix}(/attachments/{urllib.parse.quote(fname)})"

        # 2. Convert relative .md note links to Zola's @/ internal path
        path_part, sep, anchor = decoded.partition("#")
        if path_part.endswith(".md"):
            resolved = (md_file.parent / path_part).resolve()
            try:
                rel_to_content = resolved.relative_to(content_dir.resolve()).as_posix()
                encoded_path = urllib.parse.quote(rel_to_content, safe="/")
                zola_target = f"@/{encoded_path}" + (f"#{anchor}" if sep else "")
                return f"{prefix}({zola_target})"
            except ValueError:
                pass

        return match.group(0)

    new_text = link_re.sub(replace_link, text)
    if new_text != text:
        md_file.write_text(new_text, encoding="utf-8")
PY

zola --root "$GARDEN_DIR" build