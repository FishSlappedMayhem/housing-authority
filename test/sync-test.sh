#!/usr/bin/env bash
# Runs files/sync.sh against temporary folders. Needs bash and node.
set -euo pipefail
sync="$(cd "$(dirname "$0")/.." && pwd)/charts/housing-authority/files/sync.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/sync-test.XXXXXX")"; trap 'rm -rf "$tmp"' EXIT
export SRC="$tmp/src" DST="$tmp/dst" OWNER="$(id -u)" DOTFILES=".zshrc .config/starship.toml"
fail() { echo "FAIL: $1" >&2; exit 1; }
inode() { ls -i "$1" | awk '{print $1}'; }

mkdir -p "$SRC/.claude/skills/a" "$SRC/.config"
echo v1 > "$SRC/.zshrc"; echo s > "$SRC/.config/starship.toml"
echo v1 > "$SRC/.claude/CLAUDE.md"; echo v1 > "$SRC/.claude/skills/a/SKILL.md"
echo '{"theme":"dark","sandbox":{"enabled":true}}' > "$SRC/.claude/settings.json"
echo upstream > "$SRC/.claude/.credentials.json" # must never be copied

bash "$sync" > /dev/null
[ ! -e "$DST/claude/.credentials.json" ] || fail "copied an upstream credentials file"
[ "$(cat "$DST/dotfiles/.config/starship.toml")" = s ] || fail "nested dotfile missing"

# A workspace logs in, changes settings and adds a skill; then upstream changes.
echo login > "$DST/claude/.credentials.json"; echo state > "$DST/claude/.claude.json"
echo '{"theme":"light","model":"x","sandbox":{"enabled":false,"extra":1}}' > "$DST/claude/settings.json"
mkdir "$DST/claude/skills/local"; echo v2 > "$SRC/.zshrc"; echo v2 > "$SRC/.claude/skills/a/SKILL.md"
rm "$DST/dotfiles/.config/starship.toml"; mkdir "$DST/dotfiles/.config/starship.toml" # as left by an early mount
before="$(inode "$DST/dotfiles/.zshrc")"
bash "$sync" > /dev/null

[ "$(cat "$DST/claude/.credentials.json")" = login ] || fail "login changed"
[ "$(cat "$DST/claude/.claude.json")" = state ] || fail ".claude.json changed"
[ -d "$DST/claude/skills/local" ] || fail "local skill removed"
[ "$(cat "$DST/claude/skills/a/SKILL.md")" = v2 ] || fail "skill not updated"
[ "$(cat "$DST/dotfiles/.zshrc")" = v2 ] || fail "dotfile not updated"
[ "$(cat "$DST/dotfiles/.config/starship.toml")" = s ] || fail "folder left in place of a dotfile"
[ "$(inode "$DST/dotfiles/.zshrc")" = "$before" ] || fail "dotfile replaced, not overwritten"
node -e 'require("assert").deepStrictEqual(JSON.parse(require("fs").readFileSync(process.argv[1])),
  {theme:"dark",model:"x",sandbox:{enabled:true,extra:1}})' "$DST/claude/settings.json" || fail "settings merge"

echo '{broken' > "$DST/claude/settings.json"
if bash "$sync" > /dev/null 2>&1; then fail "accepted unreadable settings"; fi
[ "$(cat "$DST/claude/settings.json")" = '{broken' ] || fail "overwrote unreadable settings"
echo "sync-test: ok"
