---
name: plan-management
description: "Plan creation with AI-DLC validation guardrails. Triggers: plan, create plan, new plan, work on plan, AI validation, verification strategy."
---

# plan-management — AI Validation Guardrail (AI-DLC)

## Purpose
Creates and manages plans with built-in AI validation guardrails. Enforces the Plan → Generate → Verify → Iterate lifecycle.

## Triggers
- "plan" / "create plan" / "new plan"
- "work on plan [slug or title]"
- "AI validation" / "verification strategy"

## Core Rule
**AI output is untrusted until validated.**

Every plan involving AI-assisted work MUST include an AI validation section before implementation tasks. Plans without a validation strategy are incomplete.

## Plan Creation Workflow

### 1. Create Plan File
- Location: `<PLAN_DIR>/<slug>.md` (see `fleet-config.instructions.md`; default `plans/`)
- **The filename is a kebab-case slug derived from the title — no number prefix, no date prefix.**
  `plans/strip-azure-powershell.md`, `plans/reduce-uacm-startup-time.md`
- **`plan_id` == the slug == the filename stem.** One stable, human-readable key identifies the plan
  file, the digest file, and the digest's own `plan_id` field. There is no second identifier to keep
  in sync.
- Include: frontmatter (below), tasks, acceptance criteria, AI validation section

> **Why no `NNN-` prefix — do not "fix" this by reintroducing one.** Sequential numbering requires
> scanning the directory for the current maximum, so two sessions creating a plan at the same time
> both read the same maximum and both write the same number. A slug is derived from the title alone
> and needs no directory scan.
>
> **The tradeoff, accepted deliberately:** a pure slug loses `ls`-order sortability. Ordering now
> lives in frontmatter, which is *more* accurate anyway — `completed` records when work actually
> landed, whereas a sequence number only ever recorded when the plan was **filed**. Plans are often
> filed in one order and completed in another.

#### Collision recovery
If `<slug>.md` already exists:
- **Same plan** (same objective/title) → **resume it**. Do not create a duplicate.
- **Genuinely different plan** → append a short **random** disambiguator: `strip-azure-powershell-a3f2.md`.
  Update `plan_id` to match the new stem.

Use a random suffix, **never** `-2` / `-3`: two concurrent sessions would both compute `-2` and collide
again, which is the exact failure sequential numbering has.

> **Scope of this mitigation.** It is collision *recovery*, not race *elimination*. Two sessions that
> both check for `<slug>.md`, both find nothing, and both write it will still collide — closing that
> window needs a lock or an atomic create-exclusive, which is out of scope here. In practice the
> exposure is small: the fleet's execution fan-out dispatches **tasks** to child sessions, and those
> sessions never create plan files, so concurrent plan creation only arises from independent user
> sessions.

### 2. Frontmatter (required)
Ordering and provenance live here, not in the filename.

```yaml
---
title: Trim UnifiedAzureContextManager cold-import cost
plan_id: reduce-uacm-startup-time      # == filename stem == digest key
status: complete                       # draft | in-progress | complete | abandoned | superseded
created: 2026-08-07T16:12:00Z
started: 2026-08-07T16:40:00Z
completed: 2026-08-07T18:05:00Z        # authoritative for implementation order
branch: carmencr-microsoft-reduce-uacm-startup
supersedes: []                          # slugs
superseded_by: null                     # slug
depends_on: []                          # plan-level deps (distinct from task-level `Depends on:`)
spike: null                             # spike filename stem, if this plan came from one
---
```

**Implementation order is derived from `completed`**, falling back to `started`, then `created`.
**Never** derive order from the filename — the filename carries no ordering information by design.

| Field | Who reads it |
|-------|--------------|
| `title` | the fleet completion report (`Plan: [title]`) |
| `plan_id` | digest filename + the digest's `plan_id`; intentionally mirrors the stem so a plan stays self-identifying when its content is moved or pasted without its filename |
| `status` | digest lifecycle — `complete`, `abandoned`, and `superseded` each trigger digest archival |
| `created` / `started` / `completed` | ordering derivation (above) |
| `superseded_by` | digest lifecycle (a superseded plan's digest is archived) |
| `depends_on` | **before starting a plan, confirm every slug listed here has `status: complete`** |
| `spike` | **read the spike's `## Decision` before revising this plan**, and cite it when `rubber-duck` challenges an assumption the spike already settled — a closed decision should not be re-litigated |
| `supersedes` | human provenance only — the reverse index of `superseded_by`, for reconstructing history |
| `branch` | human provenance only — records the *primary* branch. When work is fanned out across sessions there will be additional branches this field does not capture. |

`status` is a **state**, not a location. A completed plan keeps `status: complete` and is *moved* to
`<PLAN_DIR>/archive/`; there is no `archived` status.

#### Spike documents use a different status vocabulary — map, don't merge
Plans created from a Phase 0 spike reference it via `spike:`. The spike document lives in `<SPIKE_DIR>`
and is produced by the **vendored `create-technical-spike` skill**, whose template is not ours to edit —
local changes would be clobbered the next time that plugin updates. So translate at the boundary rather
than trying to unify:

| Spike `status` | Plan `status` |
|----------------|---------------|
| `🔴 Not Started` | (no plan yet) |
| `🟡 In Progress` | (no plan yet — the decision isn't made) |
| `🟢 Complete` | plan may be written; `draft` → `in-progress` → `complete` from there |

What *does* already line up, and should stay that way: kebab-case filenames, and the shared `title` and
`created` keys. Only the `status` values differ.

### 3. Plan output contract (required)
Every task MUST declare its dependencies and the files it will touch. Together these form the
dependency graph that the `fleet-loop` skill reads to decide whether tasks can run in parallel
sessions. A bare linear ordering is not enough — it cannot distinguish "task 2 follows task 1" from
"task 2 *depends on* task 1".

| Field | Values | Purpose |
|-------|--------|---------|
| `Depends on:` | `none` or `Task N, N` | Which tasks must complete first |
| `Files:` | comma-separated paths (or `TBD`) | What the task will touch; two tasks may only run in parallel if these sets are **disjoint** |

Use `none` explicitly rather than omitting `Depends on:` — an omitted field is treated as unknown, and
`fleet-loop` falls back to serial execution rather than guessing. Use `TBD` for `Files:` only when the
paths genuinely cannot be known in advance; it also forces serial execution.

### 4. Plan Template
```markdown
---
title: Short human-readable title
plan_id: my-plan-slug          # MUST equal this file's stem
status: draft                  # draft | in-progress | complete | abandoned | superseded
created: 2026-08-07T16:12:00Z
started: null
completed: null
branch: null
supersedes: []
superseded_by: null
depends_on: []
spike: null                    # spike filename stem, if this plan came from a Phase 0 spike
---

# [Title]

## Objective
[What this plan accomplishes]

## AI Usage Declaration
- **AI will generate**: [list what AI produces]
- **AI will NOT be trusted to decide**: [list human decisions]
- **Expected failure modes**: hallucinated APIs, incorrect logic, missing edge cases, security mistakes

## Validation Strategy
- [ ] [Deterministic test or check for each AI-generated artifact]
- [ ] [Schema validation, compile/build checks]
- [ ] [Regression tests]
- [ ] Quality rubric gate: @validator scores all 6 C·E·A·R·F·S dimensions (each must be ≥3)

## Tasks
- [ ] Task 1: [description]
  - Depends on: none
  - Files: path/to/a.ext, path/to/b.ext
  - Verify: [how to confirm this is correct]
- [ ] Task 2: [description]
  - Depends on: Task 1
  - Files: path/to/c.ext
  - Verify: [how to confirm this is correct]
```

There is **no `## Status` section** — `status`, `created`, `started`, and `completed` live in
frontmatter. Keeping both would mean maintaining two sources of truth that silently drift.

> **Note the placeholder style.** The frontmatter uses realistic sample *values* rather than the
> `[bracketed]` placeholders used in the body. Frontmatter is machine-read, and `[Title]` is valid YAML
> for a one-element **list** — so a half-filled template would parse with the wrong types instead of
> failing loudly. Body placeholders are prose and stay bracketed.

### 5. Execution Workflow
When the user says **"work on plan [slug or title]"**:
1. Resolve the plan: exact `<slug>.md` match first; otherwise fuzzy-match the request against plan
   `title` frontmatter and the slug itself. If several plans match, list the candidates and ask.
   Tolerate legacy `NNN-*.md` filenames when resolving.
2. Check `depends_on` — every slug listed must have `status: complete`. If not, surface the blocker
   before starting.
3. Set `status: in-progress` and stamp `started` (and `branch`) if not already set.
4. Find the next incomplete task
5. Execute the task
6. Run the verification step
7. Mark task complete
8. Move to next task
9. When all tasks done, run final validation (includes C·E·A·R·F·S quality rubric scoring — all dimensions must be ≥3)
10. On success, set `status: complete` and stamp `completed` — this timestamp is what establishes
    implementation order relative to other plans.

### Rules
- NEVER skip verification steps
- NEVER mark a task complete without running its verify step
- If verification fails, iterate — don't move on
- Every task MUST carry `Depends on:` and `Files:` (see the plan output contract above)
- Keep frontmatter current — `status` and the timestamps are read by the digest lifecycle and by
  ordering derivation, so a stale value misleads every later session
- Archive completed plans (move to `<PLAN_DIR>/archive/`). Archiving is a **move**, not a status:
  the plan keeps `status: complete`.

### Mandatory Test Rule
Any plan that **creates or modifies** files in the project's `SOURCE_DIRS` (see
`fleet-config.instructions.md`) MUST include:
1. At least one task that adds or updates **test files** in `TEST_DIRS`
2. A validation step that runs `fleet-config` `TEST_COMMAND` with zero failures
3. A coverage check: `fleet-config` `COVERAGE_COMMAND` must not regress

If `TEST_COMMAND` is `N/A` (project has no automated tests), this rule is waived.
Plans that only change instructions, skills, or documentation are exempt.

## Pattern
✅ Plan → Review → Execute → Verify → Iterate
❌ Plan → Generate → Done
