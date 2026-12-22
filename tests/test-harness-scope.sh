#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
install="$root/.config/yadm/lib/install-agent-harness.sh"
verify="$root/.config/yadm/verify/run.sh"

bash -n "$install" "$verify"
for name in harness-verify failure-to-eval; do
    grep -q "^name: $name$" "$root/.config/agents/skills/$name/SKILL.md"
done
grep -q 'harness-verify' "$root/.config/agents/AGENTS.md"
grep -q 'logic-adversary' "$root/.config/agents/AGENTS.md"
cmp -s "$root/.codex/AGENTS.md" "$root/.config/agents/AGENTS.md" || {
    echo 'Codex global AGENTS.md does not resolve to the shared source' >&2
    exit 1
}
for agent_def in .claude/agents/logic-adversary.md \
                 .codex/agents/logic-adversary.toml \
                 .gemini/config/agents/logic-adversary/agent.md; do
    grep -q '~/.config/agents/prompts/adversarial.md' "$root/$agent_def"
done

# Bootstrap-created User-scope links must not appear as untracked dotfiles.
# The live yadm worktree uses a bare Git directory instead of a .git folder.
check_ignored() {
    if git -C "$root" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        git -C "$root" check-ignore -q "$1"
    elif [[ "$root" == "$(cd "$HOME" && pwd -P)" ]] && command -v yadm >/dev/null 2>&1; then
        yadm check-ignore -q "$1"
    else
        echo 'NOT RUN ignore checks: no Git checkout or yadm available' >&2
        return 2
    fi
}
for path in .claude/skills/harness-verify .claude/skills/failure-to-eval \
            .agents/skills/harness-verify .agents/skills/failure-to-eval; do
    check_ignored "$path" || {
        echo "Missing ignore rule or failed check for generated Skill: $path" >&2
        exit 1
    }
done

tmp=$(mktemp -d "${HARNESS_TEST_TMPDIR:-/var/tmp}/harness-scope.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
real_home=$HOME
real_config=${XDG_CONFIG_HOME-}
export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$XDG_CONFIG_HOME/agents"
cp -a "$root/.config/agents/skills" "$XDG_CONFIG_HOME/agents/"

# No user Skill is replaced, and no project is initialized by installation.
bash "$install"
bash "$install"
for name in harness-verify failure-to-eval; do
    for skills in "$HOME/.claude/skills" "$HOME/.agents/skills" \
                  "$HOME/.gemini/antigravity-cli/skills"; do
        [[ -L "$skills/$name" ]]
        [[ "$(realpath -e -- "$skills/$name")" == "$(realpath -e -- "$XDG_CONFIG_HOME/agents/skills/$name")" ]]
    done
done
[[ ! -e "$HOME/.pensieve" ]]

# Preflight must fail safely when a target exists, without replacing it.
rm "$HOME/.agents/skills/failure-to-eval"
mkdir "$HOME/.agents/skills/failure-to-eval"
printf '%s\n' keep >"$HOME/.agents/skills/failure-to-eval/sentinel"
if bash "$install" >/dev/null 2>&1; then
    echo 'installer overwrote a conflicting skill' >&2
    exit 1
fi
[[ "$(cat "$HOME/.agents/skills/failure-to-eval/sentinel")" == keep ]]

# Verification is independent of installation and rejects unknown levels.
# Restore the caller's HOME: in the live yadm worktree it identifies the repo.
HOME="$real_home" XDG_CONFIG_HOME="$real_config" bash "$verify" --level quick
if bash "$verify" --level invalid >/dev/null 2>&1; then
    echo 'verification accepted an unknown level' >&2
    exit 1
fi
# Regression: yadm manages HOME through a bare repository, without a .git
# directory. The verification must still check both unstaged and staged diffs.
bare_home="$tmp/bare-home"
mkdir -p "$bare_home/.config/yadm/verify" "$bare_home/.config/agents" \
         "$bare_home/.config/yadm/templates" "$bare_home/.claude" \
         "$bare_home/.local/bin"
fixture="$bare_home/.config/yadm/verify/run.sh"
cp "$verify" "$fixture"
printf '#!/bin/sh\n' >"$bare_home/.config/yadm/bootstrap"
printf '{}\n' >"$bare_home/.config/agents/mcp.json"
printf '{}\n' >"$bare_home/.config/yadm/templates/antigravity-cli-settings.json"
printf '{}\n' >"$bare_home/.claude/settings.json"
printf '#!/usr/bin/env bash\n' >"$bare_home/.local/bin/pensieve-init"
bare_repo="$bare_home/.local/share/yadm/repo.git"
mkdir -p "$(dirname "$bare_repo")"
git init --bare -q "$bare_repo"
# Match the settings yadm gives its own repository.
git --git-dir="$bare_repo" config core.bare false
git --git-dir="$bare_repo" config core.worktree "$bare_home"
bare_git() { git --git-dir="$bare_repo" --work-tree="$bare_home" "$@"; }
bare_git add .config/yadm/verify/run.sh
bare_git -c user.name=Test -c user.email=test@example.invalid commit -qm 'baseline'

mkdir -p "$tmp/no-yadm"
printf '#!/bin/sh\nexit 1\n' >"$tmp/no-yadm/yadm"
chmod +x "$tmp/no-yadm/yadm"

# Every XDG path must point at the fixture, or yadm inspects the caller's repo.
run_fixture() {
    HOME="$bare_home" XDG_CONFIG_HOME="$bare_home/.config" \
        XDG_DATA_HOME="$bare_home/.local/share" PATH="$1" \
        bash "$fixture" --level quick 2>&1
}
check_diff_hygiene() {
    local path=$1 label=$2 state output
    output=$(run_fixture "$path")
    grep -qF "PASS diff hygiene ($label)" <<<"$output"
    printf 'bad whitespace \n' >>"$fixture"
    for state in unstaged staged; do
        [[ "$state" == unstaged ]] || bare_git add .config/yadm/verify/run.sh
        if output=$(run_fixture "$path"); then
            echo "diff hygiene missed a $state whitespace violation ($label)" >&2
            exit 1
        fi
        # Any other failure would also exit nonzero; require the actual finding.
        grep -qF 'trailing whitespace' <<<"$output"
    done
    bare_git reset -q --hard
}
check_diff_hygiene "$tmp/no-yadm:$PATH" 'yadm bare repository'
if command -v yadm >/dev/null 2>&1; then
    check_diff_hygiene "$PATH" yadm
else
    echo 'NOT RUN diff hygiene through yadm: yadm unavailable'
fi

echo 'PASS harness scope'
