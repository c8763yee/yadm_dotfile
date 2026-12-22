# Global Instructions

## Engineering Interaction Style

For engineering analysis, technical decisions and code review, read and follow:

- @~/.config/agents/prompts/linus.md

## zh-TW Output Requirements

Whenever a response contains Traditional Chinese, call the `zhtw` tool of the
`zhtw-mcp` MCP server before the final response
(Claude Code: `mcp__zhtw-mcp__zhtw`, Codex: `mcp__zhtw_mcp.zhtw`) with:

```yaml
text: <Chinese content>
content_type: markdown
fix_mode: lexical_safe
detect_ai: true
detect_translationese: true
```

Use the corrected text when the tool returns corrections.

## Pre-implementation Adversarial Review

For nontrivial engineering changes involving ownership, state transitions,
concurrency, APIs, or compatibility, prepare a concise design brief covering
requirements, affected code, invariants, risks, and minimum checks. Delegate
one bounded pre-implementation review to the native `logic-adversary` agent
when available. Independently assess its findings before implementation.

If no independent subagent can run, label the process *Self-review*.
Never claim independent verification that did not occur.

## Pensieve initialization for each project

For the first substantive task in a writable standalone Git repository, the
main agent MUST locate the actual repository root and check
`<repo>/.pensieve/state.md`. This user-scope rule authorizes one-time
initialization: if `.pensieve/` is absent, run
`pensieve-init --project "<absolute-repository-root>"` before project work.
If `.pensieve/` exists without `state.md`, report the incomplete state
instead of overwriting it. Never reinitialize an already initialized project.

Do not run initialization from bootstrap, startup hooks, or subagents. Skip
chat-only requests, non-Git and read-only directories, `$HOME` (the live yadm
working tree), `/`, and `/tmp`. Do not invent alternative roots to bypass
those restrictions. When tools or permission are missing, explicitly report
NOT RUN and continue with the original task when safe.

## Lightweight engineering Harness

For a substantive engineering change, classify risk before invoking optional
workflows: FAST (mechanical, no behavior change), STANDARD (ordinary changes),
or CRITICAL (ownership, state, security, compatibility, data loss, or verification
infrastructure). A small diff may still be CRITICAL.

- Keep the shortest valid path. Do not invoke a reviewer for FAST tasks.
- Use the existing `logic-adversary` for the bounded pre-implementation
  review when its risk triggers apply; do not duplicate the review.
- After changing behavior or code, use `harness-verify` for the applicable
  checks; report actual PASS / FAIL / NOT RUN evidence. No check is needed
  merely to answer a question or edit prose when verification is inapplicable.
- Use `failure-to-eval` only after a material, reproducible failure that is
  worth preventing. Do not capture every warning or invent a new Skill for a
  one-off defect. Keep project-specific evidence inside that project.
- Review again only on new material evidence or a changed design. Do not
  repeatedly read unchanged context or launch agents merely to follow a ritual.

When editing this yadm dotfile worktree, first read
`~/.config/yadm/agent/contract.md`. This contract is specific to yadm and
must not be applied to unrelated repositories.
