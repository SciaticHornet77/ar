#!/bin/sh
# Two fake devices sharing a fake Atuin key-value store. Touches nothing real.
set -eu
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
TOOL="$(cd "$(dirname "$0")" && pwd)/agent-config"
mkdir -p "$T/bin" "$T/kv"
cat > "$T/bin/atuin" <<'EOF'
#!/usr/bin/env python3
import os, sys, urllib.parse as u
d = os.environ["FAKE_KV"]; a = sys.argv[1:]
if a[0] == "sync": sys.exit(0)
cmd = a[1]; rest = [x for x in a[2:] if x not in ("-n", "agent-config", "-k")]
f = lambda k: os.path.join(d, u.quote(k, safe=""))
if cmd == "list": print("\n".join(sorted(u.unquote(n) for n in os.listdir(d))))
elif cmd == "get": print(open(f(rest[0])).read())
elif cmd == "set": open(f(rest[0]), "w").write(sys.stdin.read())
elif cmd == "delete": os.remove(f(rest[0]))
EOF
chmod +x "$T/bin/atuin"
export PATH="$T/bin:$PATH" FAKE_KV="$T/kv"
dev() { HOME="$T/$1" python3 "$TOOL" "$2" ${3:-} ${4:-} >/dev/null; }
for m in mac srv; do mkdir -p "$T/$m/.config/agent-config" "$T/$m/.claude/skills/s1" "$T/$m/.pi/agent/extensions"; echo $m > "$T/$m/.config/agent-config/machine"; echo device-footer.ts > "$T/$m/.config/agent-config/own-files"; done
echo "mac rules" > "$T/mac/.claude/CLAUDE.md"
echo "srv rules" > "$T/srv/.claude/CLAUDE.md"
echo "skill" > "$T/mac/.claude/skills/s1/SKILL.md"
echo "srv only skill" > "$T/srv/.claude/skills/s1/extra.md"
echo "mac footer" > "$T/mac/.pi/agent/extensions/device-footer.ts"
echo '{"effortLevel":"high","hooks":{"Stop":"mac-hook.sh"}}' > "$T/mac/.claude/settings.json"
echo '{"effortLevel":"low","theme":"dark","hooks":{"Stop":"srv-hook.sh"}}' > "$T/srv/.claude/settings.json"
echo '{"theme":"x","subagents":{"agentOverrides":{"a":{"model":"openai/m","thinking":"high"}}}}' > "$T/mac/.pi/agent/settings.json"
echo '{"theme":"y","subagents":{"agentOverrides":{"a":{"model":"openai-codex/m","thinking":"low"}}}}' > "$T/srv/.pi/agent/settings.json"

dev mac sync; dev srv sync; dev mac sync
j() { python3 -c "import json,sys;d=json.load(open(sys.argv[1]));print(eval(sys.argv[2]))" "$@"; }
check() { [ "$1" = "$2" ] || { echo "FAIL: $3: got '$1' want '$2'"; exit 1; }; }
check "$(cat "$T/srv/.claude/CLAUDE.md")" "mac rules" "first sync: mac wins"
check "$(cat "$T/mac/.claude/skills/s1/extra.md")" "srv only skill" "file only on the server reaches mac"
check "$(j "$T/srv/.claude/settings.json" 'd["effortLevel"]')" "high" "shared key from mac"
check "$(j "$T/srv/.claude/settings.json" 'd["hooks"]["Stop"]')" "srv-hook.sh" "hooks stay per device"
check "$(j "$T/srv/.claude/settings.json" '"theme" in d')" "False" "mac wins whole shared part"
check "$(j "$T/srv/.pi/agent/settings.json" 'd["subagents"]["agentOverrides"]["a"]["model"]')" "openai-codex/m" "pi model stays"
check "$(j "$T/srv/.pi/agent/settings.json" 'd["subagents"]["agentOverrides"]["a"]["thinking"]')" "high" "pi thinking shared"
[ ! -e "$T/srv/.pi/agent/extensions/device-footer.ts" ] || { echo "FAIL: own file copied"; exit 1; }
ls "$T/kv" | grep -q 'mac%2Fpi%2Fextensions%2Fdevice-footer.ts' || { echo "FAIL: own file not backed up"; exit 1; }

# Edit on the server flows to mac; delete flows too
echo "edited on srv" > "$T/srv/.claude/CLAUDE.md"; rm "$T/srv/.claude/skills/s1/extra.md"
dev srv sync; dev mac sync
check "$(cat "$T/mac/.claude/CLAUDE.md")" "edited on srv" "edit flows"
[ ! -e "$T/mac/.claude/skills/s1/extra.md" ] || { echo "FAIL: delete did not flow"; exit 1; }
check "$(cat "$T/mac/.local/state/agent-config/prev/claude/skills/s1/extra.md")" "srv only skill" "deleted file kept in prev"

# Settings edited in the app on mac, per-device key untouched on the server
echo '{"effortLevel":"max","hooks":{"Stop":"mac-hook.sh"}}' > "$T/mac/.claude/settings.json"
dev mac sync; dev srv sync
check "$(j "$T/srv/.claude/settings.json" 'd["effortLevel"]')" "max" "setting change flows"
check "$(j "$T/srv/.claude/settings.json" 'd["hooks"]["Stop"]')" "srv-hook.sh" "hooks still per device"

# Both edit the same file: conflict, nothing overwritten, then resolve
echo "mac v2" > "$T/mac/.claude/CLAUDE.md"; echo "srv v2" > "$T/srv/.claude/CLAUDE.md"
dev mac sync; HOME="$T/srv" python3 "$TOOL" sync >/dev/null && { echo "FAIL: conflict not reported"; exit 1; } || true
check "$(cat "$T/srv/.claude/CLAUDE.md")" "srv v2" "conflict leaves file alone"
dev srv resolve claude/CLAUDE.md theirs
check "$(cat "$T/srv/.claude/CLAUDE.md")" "mac v2" "resolve theirs"
# A new skill and a new folder type, created later on one device, appear on the other
mkdir -p "$T/srv/.claude/skills/new-skill" "$T/srv/.codex/prompts" "$T/srv/.codex/skills/.system"
echo "fresh" > "$T/srv/.claude/skills/new-skill/SKILL.md"
echo "prompt" > "$T/srv/.codex/prompts/p.md"
echo "built in" > "$T/srv/.codex/skills/.system/x.md"
dev srv sync; dev mac sync
check "$(cat "$T/mac/.claude/skills/new-skill/SKILL.md")" "fresh" "new skill auto-detected"
check "$(cat "$T/mac/.codex/prompts/p.md")" "prompt" "new folder type auto-detected"
[ ! -e "$T/mac/.codex/skills/.system" ] || { echo "FAIL: app-managed dot folder synced"; exit 1; }
echo "all checks passed"
