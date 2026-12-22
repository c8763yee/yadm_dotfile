#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
bash -n "$root/.config/yadm/bootstrap.d/34-antigravity" \
    "$root/.config/yadm/bootstrap.d/35-mcp" \
    "$root/.config/yadm/lib/install-pensieve.sh" \
    "$root/.config/yadm/lib/sync-antigravity-mcp.sh" \
    "$root/.gemini/antigravity-cli/statusline.sh"
[[ -x "$root/.gemini/antigravity-cli/statusline.sh" ]]
jq -e '.toolPermission == "request-review" and .statusLine.type == "command" and .statusLine.command == "~/.gemini/antigravity-cli/statusline.sh"' \
    "$root/.config/yadm/templates/antigravity-cli-settings.json" >/dev/null
grep -q 'pensieve-init --project' "$root/.config/agents/AGENTS.md"

tmp=$(mktemp -d /var/tmp/agy-scope.XXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$HOME/.local/bin" "$XDG_CONFIG_HOME/agents" "$XDG_CONFIG_HOME/yadm/templates"
cp "$root/.config/agents/mcp.json" "$XDG_CONFIG_HOME/agents/mcp.json"
cp "$root/.config/yadm/templates/antigravity-cli-settings.json" \
    "$XDG_CONFIG_HOME/yadm/templates/antigravity-cli-settings.json"
printf '#!/bin/sh\nexit 0\n' >"$HOME/.local/bin/agy"
chmod +x "$HOME/.local/bin/agy"
bash "$root/.config/yadm/bootstrap.d/34-antigravity"
jq -e '.toolPermission == "request-review" and .statusLine.type == "command" and .statusLine.command == "~/.gemini/antigravity-cli/statusline.sh"' "$HOME/.gemini/antigravity-cli/settings.json" >/dev/null

# Re-running bootstrap preserves native application settings.
printf '{"toolPermission":"strict","keep":true}\n' >"$HOME/.gemini/antigravity-cli/settings.json"
bash "$root/.config/yadm/bootstrap.d/34-antigravity"
jq -e '.keep == true and .toolPermission == "strict"' "$HOME/.gemini/antigravity-cli/settings.json" >/dev/null

printf '#!/bin/sh\nexit 0\n' >"$HOME/.local/bin/zhtw-mcp"
chmod +x "$HOME/.local/bin/zhtw-mcp"
mkdir -p "$HOME/.gemini/config"
printf '{"mcpServers":{"zhtw-mcp":{"command":"/custom/tool"},"other":{"command":"/bin/true"}}}\n' >"$HOME/.gemini/config/mcp_config.json"
bash "$root/.config/yadm/lib/sync-antigravity-mcp.sh"
jq -e '.mcpServers["zhtw-mcp"].command == "/custom/tool" and .mcpServers.other.command == "/bin/true"' \
    "$HOME/.gemini/config/mcp_config.json" >/dev/null
# Exercise the missing-binary branch with a stubbed official installer.
rm "$HOME/.local/bin/agy"
mkdir -p "$tmp/mockbin"
cat >"$tmp/mockbin/curl" <<'MOCK_CURL'
#!/usr/bin/env bash
set -euo pipefail
out=""
has_official_url=0
while (($#)); do
    case "$1" in
        -o) out=$2; shift 2 ;;
        https://antigravity.google/cli/install.sh) has_official_url=1; shift ;;
        *) shift ;;
    esac
done
[[ "$has_official_url" == 1 && -n "$out" ]]
cat >"$out" <<'INSTALLER'
#!/usr/bin/env bash
set -euo pipefail
mkdir -p "$HOME/.local/bin"
printf '#!/bin/sh\\nexit 0\\n' >"$HOME/.local/bin/agy"
chmod +x "$HOME/.local/bin/agy"
INSTALLER
MOCK_CURL
chmod +x "$tmp/mockbin/curl"
# Exclude the caller's PATH: a real agy there would hide the missing-binary case.
PATH="$tmp/mockbin:/usr/bin:/bin" bash "$root/.config/yadm/bootstrap.d/34-antigravity"
[[ -x "$HOME/.local/bin/agy" ]]

test ! -e "$HOME/.pensieve"

# Functional checks for ccstatusline-formatted statusline script.
gemini_out=$(
    "$root/.gemini/antigravity-cli/statusline.sh" <<'EOF'
{"workspace":{"current_dir":"/tmp/my-project"},"vcs":{"branch":"main"},"model":{"display_name":"Gemini 4 Argon (Medium)","effort":"medium"},"context_window":{"total_input_tokens":1200,"total_output_tokens":300,"remaining_percentage":85.76},"quota":{"gemini-5h":{"remaining_fraction":0.81},"gemini-weekly":{"remaining_fraction":0.46}},"cost":{"total_usd":0.4213}}
EOF
)
expected_gemini=$(printf '📁 my-project | 🌿 main | 🤖 Gemini 4 Argon (Medium)\n🔢 1500 tokens | 🧠 85%% context left | ⏱ 5h: 19%% | 📅 week: 54%%\n💰 $0.4213 | ⬆ in: 1200 | ⬇ out: 300')
[[ "$gemini_out" == "$expected_gemini" ]]

claude_out=$(
    "$root/.gemini/antigravity-cli/statusline.sh" <<'EOF'
{"workspace":{"current_dir":"/tmp/claude-proj"},"vcs":{"branch":"feat"},"model":{"display_name":"Claude Opus 5.5","effort":"high"},"context_window":{"total_input_tokens":100,"total_output_tokens":50,"used_percentage":20},"quota":{"gemini-5h":{"remaining_fraction":0.10},"gemini-weekly":{"remaining_fraction":0.20},"3p-5h":{"remaining_fraction":0.75},"3p-weekly":{"remaining_fraction":0.90}},"cost":{"total_usd":1.25}}
EOF
)
grep -qF '🤖 Claude Opus 5.5 (high)' <<<"$claude_out"
grep -qF '⏱ 5h: 25% | 📅 week: 10%' <<<"$claude_out"
grep -qF '🧠 80% context left' <<<"$claude_out"

empty_out=$(printf '{}' | "$root/.gemini/antigravity-cli/statusline.sh")
grep -qF '🔢 0 tokens | 🧠 0% context left | ⏱ 5h: 0% | 📅 week: 0%' <<<"$empty_out"
grep -qF '💰 $0.0000 | ⬆ in: 0 | ⬇ out: 0' <<<"$empty_out"

echo 'Antigravity scope checks passed'
