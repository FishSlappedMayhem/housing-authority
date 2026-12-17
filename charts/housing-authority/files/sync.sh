#!/usr/bin/env bash
# Copy Quartermaster's home/ onto the shared volume. Quartermaster wins for the
# files it issues. Only the items named here are written, so logins, history
# and plugins are never touched. Files deleted upstream are not deleted here.
set -euo pipefail
set -f # names in lists are literal
umask 077

SRC="${SRC:-/opt/quartermaster/home}"
DST="${DST:-/shared}"
OWNER="${OWNER:-1000}"
DOTFILES="${DOTFILES:-}"
CLAUDE_ITEMS="CLAUDE.md skills agents commands rules"

[ -d "$SRC" ] || { echo "sync: $SRC not found in this image" >&2; exit 1; }
mkdir -p "$DST/claude" "$DST/dotfiles"

for item in $CLAUDE_ITEMS; do
    if [ -e "$SRC/.claude/$item" ]; then
        cp -R "$SRC/.claude/$item" "$DST/claude/"
    fi
done

# Claude Code writes to settings.json too, so merge: keys set upstream win and
# the rest are kept. An unreadable file stops the sync rather than being lost.
if [ -f "$SRC/.claude/settings.json" ]; then
    node -e '
        const fs = require("fs");
        const [up, live] = process.argv.slice(1);
        const read = (f) => JSON.parse(fs.readFileSync(f, "utf8"));
        const isObj = (v) => v && typeof v === "object" && !Array.isArray(v);
        const merge = (a, b) => {
            if (!isObj(a) || !isObj(b)) return b;
            const out = { ...a };
            for (const k of Object.keys(b)) out[k] = k in a ? merge(a[k], b[k]) : b[k];
            return out;
        };
        const merged = merge(fs.existsSync(live) ? read(live) : {}, read(up));
        fs.writeFileSync(live + ".tmp", JSON.stringify(merged, null, 2) + "\n");
        fs.renameSync(live + ".tmp", live);
    ' "$SRC/.claude/settings.json" "$DST/claude/settings.json"
fi

# Skips first-run setup. Claude Code owns this file from then on.
[ -e "$DST/claude/.claude.json" ] || echo '{"hasCompletedOnboarding":true}' > "$DST/claude/.claude.json"

# Workspaces mount these one by one, so overwrite in place: replacing the file
# would leave running workspaces on the old copy.
for file in $DOTFILES; do
    mkdir -p "$DST/dotfiles/$(dirname "$file")"
    # A workspace started before the file existed leaves an empty folder here.
    if [ -d "$DST/dotfiles/$file" ]; then rmdir "$DST/dotfiles/$file"; fi
    cp "$SRC/$file" "$DST/dotfiles/$file"
done

# Change only what is not already right, because storage that assigns ownership
# itself tends to refuse chown.
give() { find "$@" ! -user "$OWNER" -exec chown -h "$OWNER:$OWNER" {} +; }
give "$DST/dotfiles"
give "$DST/claude" -maxdepth 0
for item in $CLAUDE_ITEMS settings.json .claude.json; do
    if [ -e "$DST/claude/$item" ]; then give "$DST/claude/$item"; fi
done
echo "sync: done"
