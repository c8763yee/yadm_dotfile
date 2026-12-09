#!/usr/bin/env bash

input=$(cat)

JQ_FILTER='
def clamp_pct:
  if . < 0 then 0 elif . > 100 then 100 else . end | floor;
def valid_bucket:
  select(type == "object" and ((.disabled // false) | not) and ((.remaining_fraction | type) == "number"));
def quota_used($q; $prefix; $suffix):
  if ($q | type) == "object" then
    ([ $q["\($prefix)-\($suffix)"] | valid_bucket ]
      + [ $q | to_entries[] | select(.key | endswith("-\($suffix)")) | .value | valid_bucket ])[0]
    | if type == "object" then ((1 - .remaining_fraction) * 100) | round | clamp_pct else null end
  else
    null
  end;
if type != "object" then error("expected object") else . end |
((.model.display_name // .model.id // "") | ascii_downcase | if test("claude|sonnet|opus|haiku|gpt|openai") then "3p" else "gemini" end) as $qprefix |
((.workspace.current_dir // .workspace.project_dir // .cwd // "") | tostring | gsub("[\r\n]+"; " ")),
((.vcs.branch // "") | tostring | gsub("[\r\n]+"; " ")),
((.model.display_name // .model.id // "") | tostring | gsub("[\r\n]+"; " ")),
((.model.effort // .effort.level // "") | tostring | gsub("[\r\n]+"; " ")),
(if (.context_window.total_input_tokens | type) == "number" then (.context_window.total_input_tokens | floor) else 0 end),
(if (.context_window.total_output_tokens | type) == "number" then (.context_window.total_output_tokens | floor) else 0 end),
(if (.context_window.remaining_percentage | type) == "number" then (.context_window.remaining_percentage | clamp_pct)
 elif (.context_window.used_percentage | type) == "number" then ((100 - .context_window.used_percentage) | clamp_pct)
 else 0 end),
(quota_used(.quota; $qprefix; "5h") // (if (.rate_limits.five_hour.used_percentage | type) == "number" then (.rate_limits.five_hour.used_percentage | clamp_pct) else 0 end)),
(quota_used(.quota; $qprefix; "weekly") // (if (.rate_limits.seven_day.used_percentage | type) == "number" then (.rate_limits.seven_day.used_percentage | clamp_pct) else 0 end)),
(if (.cost.total_usd | type) == "number" then .cost.total_usd
 elif (.cost.total_cost_usd | type) == "number" then .cost.total_cost_usd
 else 0 end)
'

parsed=""
if [ -n "$input" ]; then
  parsed=$(printf '%s' "$input" | jq -r "$JQ_FILTER" 2>/dev/null) || parsed=""
fi
if [ -z "$parsed" ]; then
  parsed=$(printf '\n\n\n\n0\n0\n0\n0\n0\n0\n')
fi

{
  IFS= read -r DIR
  IFS= read -r VCS_BRANCH
  IFS= read -r MODEL
  IFS= read -r EFFORT
  IFS= read -r IN_TOK
  IFS= read -r OUT_TOK
  IFS= read -r CTX_REMAIN
  IFS= read -r FIVE_HR
  IFS= read -r WEEKLY
  IFS= read -r COST
} <<< "$parsed"

IN_TOK=${IN_TOK:-0}
OUT_TOK=${OUT_TOK:-0}
CTX_REMAIN=${CTX_REMAIN:-0}
FIVE_HR=${FIVE_HR:-0}
WEEKLY=${WEEKLY:-0}
COST=${COST:-0}

if [ "$DIR" = "/" ]; then
  DIR_NAME="/"
else
  DIR_CLEAN="${DIR%/}"
  DIR_NAME="${DIR_CLEAN##*/}"
fi

BRANCH="$VCS_BRANCH"
if [ -z "$BRANCH" ] && [ -n "$DIR" ] && [ -d "$DIR" ]; then
  BRANCH=$(git -C "$DIR" branch --show-current 2>/dev/null || true)
fi

LINE1="📁 ${DIR_NAME}"
[ -n "$BRANCH" ] && LINE1="${LINE1} | 🌿 ${BRANCH}"
if [ -n "$MODEL" ]; then
  if [ -n "$EFFORT" ] && [[ "${MODEL,,}" != *"(${EFFORT,,})" ]]; then
    LINE1="${LINE1} | 🤖 ${MODEL} (${EFFORT})"
  else
    LINE1="${LINE1} | 🤖 ${MODEL}"
  fi
fi

LINE2="🔢 $((IN_TOK + OUT_TOK)) tokens | 🧠 ${CTX_REMAIN}% context left | ⏱ 5h: ${FIVE_HR}% | 📅 week: ${WEEKLY}%"

COST_FMT=$(LC_NUMERIC=C printf "%.4f" "$COST" 2>/dev/null || printf "0.0000")
LINE3="💰 \$${COST_FMT} | ⬆ in: ${IN_TOK} | ⬇ out: ${OUT_TOK}"

case "${1:-}" in
  1) printf '%s\n' "$LINE1" ;;
  2) printf '%s\n' "$LINE2" ;;
  3) printf '%s\n' "$LINE3" ;;
  *) printf '%s\n%s\n%s\n' "$LINE1" "$LINE2" "$LINE3" ;;
esac
