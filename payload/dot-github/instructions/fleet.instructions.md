---
description: "Fleet phases and their native Copilot bindings. @validator is the only custom agent; every other phase binds to a native agent or mode via fleet-capabilities."
applyTo: "**"
---
# Fleet — Native-Bound Agent Loop

This workspace runs a fleet loop orchestrated by the `fleet-loop` skill. It is **Copilot-app-native
with no fallbacks by design**: every phase binds to a native agent or mode except CEARFS scoring, which
has no native equivalent. **`@validator` is the only custom agent.**

## Phase bindings
Authoritative table: `fleet-capabilities.instructions.md`. Short form:

| Phase | Executor | Role |
|-------|----------|------|
| spike *(rare)* | `create-technical-spike` + `research-technical-spike` | Resolve a blocking unknown into a decision — only when acceptance criteria can't be written |
| plan | `/plan` mode → `exit_plan_mode`, or `plan-management` on a cold start | Plan with acceptance criteria, `Depends on:`, `Files:` |
| research | `explore` | Gather context; non-trivial plans only |
| pre-build gate | `rubber-duck` | Assumptions, scope, YAGNI, coherence → `pass\|warning\|blocking` |
| evidence | `code-review` (C,E) · `security-review` (S) · `explore` (A,F) · `task` (R) | Supply evidence to the judge |
| score | **`@validator`** | CEARFS PASS/FAIL per task — never fixes |

**Gate and evidence agents must be read-only.** An edit-capable agent bound to those phases could
"fix" the work it is judging, and `@validator` would score contaminated output. Verify a candidate's
declared `tools` before binding — see `fleet-capabilities.instructions.md`.

**Pre-build vs post-build**: `rubber-duck` is the **pre-build** gate (is the plan right + simple?) and
runs only when the plan was *not* human-approved via `/plan` and the trigger policy fires.
`@validator` is the **post-build** CEARFS gate (was it built right?). They do not overlap — the
pre-build gate never scores CEARFS or nitpicks style.

## Invoking the Fleet
Say any of: "run fleet", "fleet loop", "autonomous loop"
→ Invokes the `fleet-loop` skill → Plan → Research → Digest → Gate → Execute → Evidence → Score

## Loop Rules
- Every task must have acceptance criteria, plus `Depends on:` and `Files:`
- A plan approved via `/plan` skips the pre-build gate — do not gate the same plan twice
- The research digest (`<DIGEST_DIR>/<slug>.json`) is written only for **multi-session** plans; it is
  advisory — read first, but still search when stale
- `@validator` judges **supplied evidence**; it investigates directly only to fill gaps
- Validation is mandatory — no task is done until `@validator` says PASS
- On `blocking`: revise the plan (max 2 cycles). On validator FAIL: fix and re-validate (max 3)
- On ALL PASS: commit and report
