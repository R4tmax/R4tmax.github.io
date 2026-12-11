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

pwd
echo $PUBLISH_DIR
echo $ATTACHMENTS_DIR
echo $CONTENT_DIR

rm -rf "$CONTENT_DIR"/*
mkdir -p "$CONTENT_DIR/$ATTACHMENTS_SUBDIR"

obsidian-export --start-at "$PUBLISH_DIR" "$VAULT_DIR" "$CONTENT_DIR"

mapfile -t refs < <(
  grep -rhoE "${ATTACHMENTS_SUBDIR}/[^)[:space:]\"']+" "$CONTENT_DIR" 2>/dev/null \
    | sed 's#.*/##' \
    | sort -u
)

for fname in "${refs[@]:-}"; do
  [ -z "$fname" ] && continue
  if [ -f "$ATTACHMENTS_DIR/$fname" ]; then
    cp -f "$ATTACHMENTS_DIR/$fname" "$CONTENT_DIR/$ATTACHMENTS_SUBDIR/$fname"
  fi
done

zola --root "$GARDEN_DIR" build