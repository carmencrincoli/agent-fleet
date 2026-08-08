---
name: fleet-loop
description: "Autonomous fleet loop: Plan → Research → Digest → Pre-build gate → Execute → Evidence → Score. Binds to native Copilot agents; @validator scores CEARFS. Triggers: fleet, fleet loop, run fleet, autonomous loop."
---

# 🔁 Fleet Loop — Autonomous Orchestration

**IMMEDIATELY begin the fleet loop. Do NOT wait for additional input.**

## How It Works
Every phase binds to a **native** Copilot agent or mode, except scoring — see
`fleet-capabilities.instructions.md` for the authoritative binding table. **`@validator` is the only
custom agent.** This skill implements those bindings; it never redefines them.

Sub-agents are stateless and cannot write files or run SQL — **only you** (the primary) persist
artifacts and pass context into each delegation.

0. **Spike** *(rare)* — `create-technical-spike` + `research-technical-spike` resolve a blocking unknown
1. **Plan** — `/plan` mode (approved by the human), or `plan-management` on a cold start
2. **Research** — `explore` gathers context
3. **Digest** — *you* synthesize and write `<DIGEST_DIR>/<slug>.json` (multi-session plans only)
4. **Pre-build gate** — `rubber-duck` (only when the plan was **not** human-approved)
5. **Execute** — *you* implement each task (optionally fanned out to parallel sessions)
6. **Evidence** — `code-review` / `security-review` / `explore` in parallel, then `task`
7. **Score** — `@validator` judges CEARFS from that evidence; PASS/FAIL per task

*(Phases are numbered by the list above; the digest is phase 3, the gate phase 4, and so on.)*

## Two entry paths
Plan mode is **user-initiated** — the loop cannot put itself into `/plan`. So a plan reaches the loop
one of two ways, and this determines whether the pre-build gate runs:

| Path | How the plan arrived | Phase 4 |
|------|----------------------|---------|
| **A — human-approved** (default) | User planned via `/plan` and approved through `exit_plan_mode` | **SKIP** — a human already gated it |
| **B — cold start** | User said "run fleet" directly; you author the plan via `plan-management` | Run `rubber-duck` if the trigger policy fires |

Record which path applied; the completion report states it.

## Canonical Loop Ordering

```
MAX_VALIDATE_RETRIES = 3
MAX_CRITIC_CYCLES = 2

Phase 0: if blocking_unknown_prevents_acceptance_criteria(mission):     # RARE
             spike = create_technical_spike(question)                   # -> SPIKE_DIR
             research_technical_spike(spike)                            # fills in the Decision
             revert any prototype files; working tree must be clean
             # the decision now feeds Phase 1

Phase 1: if plan was approved via /plan:  plan = approved_plan; path = A
         else:                            plan = plan_management(mission); path = B

Phase 2: if plan is non-trivial:  research = explore(plan)
Phase 3: if plan spans sessions:  digest = synthesize_and_write(research)   # you

Phase 4: if path == B and critic_triggered(plan):
             cycle = 0
             loop:
                 verdict = rubber_duck(plan, digest)
                 if verdict != "blocking" or cycle >= MAX_CRITIC_CYCLES: break
                 plan = revise(mission, plan, findings)
                 if scope_or_files_changed(plan):
                     research = explore(plan); digest = synthesize_and_write(research)
                 cycle++

Phase 5: implement each task (read digest first)          # optional fan-out — see below

Phase 6a: if fan_out_threshold_met(diff):                 # PARALLEL — one message, read-only
              code-review(diff)                                        -> C, E
              security-review(diff)   if sensitive_surface(diff)       -> S
              explore(conventions)                                     -> A, F
Phase 6b: if TEST_COMMAND != N/A:  task(TEST_COMMAND, COVERAGE_COMMAND) -> R   # SERIAL, side effects

Phase 7: result = @validator(plan, evidence)
         if FAIL: fix and re-validate failed tasks only (≤ MAX_VALIDATE_RETRIES)
         if ALL PASS: commit → report
```

---

## Phase 0: Spike (rare — skip by default)

**The loop assumes a plan can be written.** When it can't — unproven feasibility, an unresolved
technical decision, an unknown third-party API — planning on guesses produces acceptance criteria that
cannot be verified. Phase 0 exists for exactly that case.

### Gate — run ONLY when a blocking unknown prevents writing acceptance criteria
Ask: *can I state, right now, how we would verify this work is done?* If yes, **skip Phase 0**.

Run it when:
- feasibility is genuinely unproven (not merely unfamiliar), **or**
- a technical decision with materially different implementations is unresolved, **or**
- an external API/platform capability is unknown and the plan's shape depends on the answer.

**Do not run it** for ordinary "I need context" — that is Phase 2 (`explore`). A spike that does not
end in a **decision** has failed; note it and skip with one line
("Phase 0 skipped: no blocking unknown").

### Procedure
1. `create-technical-spike` writes a time-boxed spike document to `<SPIKE_DIR>` (see `fleet-config`;
   default `docs/spikes/`), named `[category]-[short-description]-spike.md`.
2. `research-technical-spike` investigates and fills in **Investigation Results** and **Decision**.
3. **Resolve into a plan.** The spike's `## Decision` → `### Recommendation` is the input to Phase 1;
   the plan records `spike: <spike-filename-stem>` in its frontmatter for decision provenance.
4. Proceed to Phase 1 normally. Phase 0 never implements the decision it reaches.

### Containment (required)
`research-technical-spike` declares `edit` **and** `execute` — unlike every gate and evidence binding,
it can write files and run commands. That is legitimate (its deliverable *is* a document), but it must
be contained or spike leftovers end up in the diff `@validator` scores, breaking the
single-implementer invariant:

- **Writes stay in `<SPIKE_DIR>`.** The spike document is the only artifact Phase 0 may leave behind.
- **Prototypes are throwaway.** Revert scratch files, harnesses, and scaffolding before Phase 1.
  Verify with `git status` — the working tree must be clean when planning starts.
- **Never let a spike prototype become the implementation.** It answered a question; Phase 5 writes the
  real thing.

### Sequencing against entry paths
- **Path B (cold start)** — this is where Phase 0 earns its place: you are authoring the plan and hit
  the unknown yourself.
- **Path A (`/plan`-approved)** — normally skip. Plan mode asks clarifying questions, so a human has
  already resolved or accepted the unknowns. Run Phase 0 only if the approved plan **explicitly calls
  for a spike**.

---

## Phase 1: Planning

**Path A (preferred).** The user planned via `/plan` and approved through `exit_plan_mode`. Use that
plan as-is. The approval is the pre-build gate — do not re-gate it.

**Path B (cold start).** Author the plan yourself using the `plan-management` skill. Follow its template
and its **plan output contract**: every task carries `Depends on:` and `Files:` fields.

Either way the plan must have numbered tasks, acceptance criteria, and a validation command or check per
task. If it does not, fix that before proceeding.

### Plan identity and ordering
- The plan file is `<PLAN_DIR>/<slug>.md` — a kebab-case slug, **no number or date prefix**.
- `plan_id` == the slug == the filename stem, and is also the digest key.
- **Implementation order comes from frontmatter `completed`** (falling back to `started`, then
  `created`) — **never** from the filename, which carries no ordering information by design.
- Before starting, check the plan's `depends_on`: every slug listed must have `status: complete`.
- If the plan carries **`spike:`**, read that spike's `## Decision` section before revising the plan —
  and cite it if `rubber-duck` challenges an assumption the spike already settled. A closed decision
  should not be re-litigated from scratch.
- Keep `status` current (`draft` → `in-progress` → `complete`). The digest lifecycle reads it.
- Legacy `NNN-*.md` plans are still readable; do not rename them. See `plan-management` for the naming
  rules, frontmatter field set, and collision recovery.

## Phase 2: Research

Delegate to **`explore`** — relevant files, conventions to follow, patterns, risks. Batch related
questions into one call; launch genuinely independent explorations in parallel.

**Gate:** non-trivial plans only. `explore`'s own guidance is that simple lookups — understanding one
component, finding a symbol, reading a few known files — should be done directly with `grep` / `glob` /
`view`. Do not delegate work you can finish in a few tool calls.

## Phase 3: Digest — persist (CANONICAL definition lives here)

**You** (the primary) own the digest. `explore` returns prose, not schema-conformant JSON — **you
synthesize the digest** from its report. Do not ask `explore` for exact JSON; it runs a lightweight
model and has no such output contract, so demanding schema conformance invites parse failures.

### Canonical path
`<DIGEST_DIR>/<slug>.json` (see `fleet-config`; default `plans/digests/`). Committed.

`<slug>` is the plan's `plan_id`, which equals the plan filename's stem — one human-readable key for
the plan file, the digest file, and the digest's `plan_id` field. For plan
`plans/strip-azure-powershell.md` the digest is `plans/digests/strip-azure-powershell.json`.

> **Legacy plans.** Installs predating the slug convention have `NNN-*.md` filenames. Tolerate them:
> use the existing stem or number as `plan_id` and key the digest the same way. Do not rename old
> plans just to satisfy the new convention.

### Canonical schema (single source of truth — all readers reference this, never redefine it)
```json
{
  "schema_version": 1,
  "plan_id": "string — the plan's slug (== plan filename stem)",
  "generated_at": "ISO-8601 string",
  "source_plan_path": "<PLAN_DIR>/<slug>.md",
  "git_head": "short sha (best-effort, may be omitted)",
  "research_scope": "one-line description",
  "relevant_files": [{ "path": "string", "purpose": "string", "confidence": 0.0 }],
  "patterns": ["string"],
  "gotchas": ["string"],
  "reuse_notes": [{ "path": "string", "trust": "high | low" }]
}
```

`source_plan_path` is retained even though it usually reduces to `<PLAN_DIR>/<plan_id>.md`: for legacy
`NNN-*` plans the stem and the `plan_id` differ, so the explicit path is what still resolves them.

`confidence` 0.0–1.0 (1.0 = directly verified this session). `trust: high` = verified this session, safe
to rely on; `trust: low` = inferred, re-verify before relying.

The digest carries only **plan-scoped working context** — which specific files, patterns, and gotchas
matter for THIS plan. Never duplicate what the repo instructions (`.github/instructions/*`) already say:
no tech stack, architecture, or general conventions.

### Write procedure
1. Synthesize the object above from `explore`'s findings.
2. Validate it: it must parse (e.g. PowerShell `ConvertFrom-Json`) **and** contain the required
   top-level keys (`schema_version`, `plan_id`, `relevant_files`). `plan_id` must equal the plan's slug.
3. On success → write/overwrite `<DIGEST_DIR>/<slug>.json`.
4. On failure → write **no** digest and proceed search-based. The digest is advisory, never required.

### Conditional creation (trigger) — narrow
The digest exists to spare **future sessions** redundant discovery. Within a single session you already
hold that context, so the digest earns its place only when the work will outlive the session.

**Create a digest only when the plan spans multiple sessions.**

**Skip it** — and say so in one line ("Digest skipped: single-session plan") — when the plan:
- completes in one session, **or**
- is trivial or has few tasks, **or**
- touches only a handful of files you have already read.

### Read contract
- **New plan**: no digest exists — plan from the repo instructions + mission only.
- **After research**: `rubber-duck`, you (implementer), and `@validator` read the digest first.
- **Resumed/revised plan**: an existing digest MAY be read first, but treat it as stale unless refreshed.

All readers: **read the digest first to avoid redundant discovery, but still search** when
confidence/trust is low, the plan changed, files are missing, or the digest does not cover the task.
Advisory, not exclusive.

### Lifecycle / staleness
A digest is **stale** when the plan materially changed, relevant files changed, the digest predates the
working branch, or a reviewer finds a mismatch — refresh it. When the plan's frontmatter `status`
reaches **`complete`, `abandoned`, or `superseded`**, archive or delete its digest (e.g. remove
`<DIGEST_DIR>/<slug>.json` when the plan moves to `<PLAN_DIR>/archive/`). A non-null `superseded_by`
is the same signal.

## Phase 4: Pre-build gate — `rubber-duck`

**Run only when BOTH are true:**
1. **Path B** — the plan was *not* human-approved via `/plan`. A `/plan` approval is already a human
   pre-build gate; running `rubber-duck` on top of it pays for the same gate twice.
2. The **trigger policy** fires — ANY of:
   - plan has > 3 tasks
   - changes agent / skill / instruction behavior
   - introduces persistence or state
   - adopts external-framework ideas
   - changes orchestration flow
   - has unclear acceptance criteria
   - spans multiple sessions

Otherwise skip with an explicit one-line note ("Pre-build gate skipped: plan human-approved via /plan"
or "…trivial single-session plan").

### Required output contract
`rubber-duck` is stateless and takes its output format from your prompt. Pass the plan content and the
digest path/content, then append this block **verbatim** — do not paraphrase it, or the verdict that
drives the revision loop will not come back in a parseable form:

```text
Critique this PLAN — not an implementation. Answer one question: are we about to build the right
thing, as simply as possible? Apply these lenses in priority order:
  1. Assumptions — surface implicit ones; for each, construct a concrete counter-scenario where it
     fails; flag if failure likelihood is above low.
  2. Over-engineering / YAGNI — speculative abstractions, premature optimization, future-proofing.
  3. Scope — too much (cleanup not required by the acceptance criteria) or too little (missing
     prerequisite or dependency).
  4. Plan coherence — wrong task ordering, unverifiable or vague acceptance criteria, or a digest
     that contradicts the plan.
  5. Coupling & simplicity — is there a smaller change the existing architecture already supports?

Output exactly this structure:

## Findings
### [blocking | warning | suggestion] — [short title]
- Issue: [what is wrong, and which assumption/scope/ordering it touches]
- Impact: [why it matters]
- Plan change required: [a concrete simpler alternative — a change to the PLAN, never code]
(repeat per finding, blocking first)

## What's Sound
- [genuinely good decisions worth keeping]

## Verdict
One word on its own line: pass | warning | blocking
  pass     = no blocking or warning findings
  warning  = non-blocking concerns only
  blocking = at least one blocking finding; the plan must be revised before execution

Reserve `blocking` for exactly these: unverifiable acceptance criteria, wrong ordering, hidden or
invalid assumptions, excessive scope, missing dependencies, over-engineered mechanisms. Everything
else is warning or suggestion. Do NOT score the CEARFS rubric — that is @validator's job, post-build.
Do NOT raise style or formatting nits — that is the validator's F dimension.
```

### On `blocking`
Revise the plan using: **original mission + current plan + blocking findings + digest path**. If the
plan carries `spike:` and a finding contests something that spike already settled, answer with the
spike's Decision rather than reopening it. If the revision changes research scope or touched files,
re-run `explore` and refresh the digest before continuing. **Bound: max 2 revision cycles**, then stop
and surface the impasse to the user.

### On `warning` / `pass`
Continue to execution; record any warnings.

## Phase 5: Execution

Implement each task in order. **Read the digest first** (if one exists), honoring `reuse_notes.trust`
(low → re-verify before relying) and `confidence` (low → prioritize scrutiny). Follow the patterns
research identified. After each task, do a quick self-check. Search when the digest is thin or stale.

### Optional: parallel execution fan-out

The plan's `Depends on:` and `Files:` fields (see `plan-management`) describe a dependency graph. When
that graph has genuinely independent branches, tasks can run in parallel sessions instead of serially.

**Opt-in and human-confirmed.** Propose fan-out; never start it automatically.

**Procedure:**
1. Read `Depends on:` and `Files:` for every task.
2. Group tasks whose dependencies are already satisfied **and** whose `Files:` sets are disjoint.
3. For each independent group, `create_session` (leave `base_branch` unset unless stacking is
   explicitly wanted) and `send_session_message` with the task, its acceptance criteria, and the digest
   path. The app's `autopilot_fleet` continue-action exists for this.
4. **Join at validation** — wait for every session, gather the changes, then run Phases 6–7 **once**
   over the combined result. Do not validate per-session.

**Do NOT fan out when:**
- the plan is trivial or has fewer than 2 genuinely independent tasks
- two candidate tasks share any file in their `Files:` sets
- merge-conflict risk is high (broad refactors, formatting sweeps, generated files)
- tasks are sequential in substance even if they look independent on paper
- **`Depends on:` or `Files:` are missing or ambiguous** — fall back to serial execution rather than
  guessing. Serial is the default; fan-out must be positively justified.

## Phase 6: Evidence gathering

`@validator` is a **judge**, not an investigator — it scores from evidence you supply. Gather it here.

### Threshold gate
Fan out **only when the diff exceeds the threshold in `fleet-capabilities.instructions.md`** (default:
more than 3 changed files or more than 200 changed lines). Below it, skip Phase 6a entirely and let
`@validator` read the diff directly — delegating a change small enough to read yourself is pure
overhead. Still run Phase 6b if there is a test command.

### Phase 6a — parallel, read-only (ONE message)
All three are read-only and independent, so launch them **in a single message** to run concurrently:

| Executor | Input | Yields |
|----------|-------|--------|
| `code-review` | `git diff` (staged/unstaged/branch) | **C**, **E** |
| `security-review` | `git diff` | **S** |
| `explore` | convention/pattern conformance check | **A**, **F** |

**`security-review` is conditional.** Run it only when the diff touches **auth, input handling,
secrets, network, dependencies, or serialization**. Its own guidance says not to invoke it merely
because a broader review includes security concerns. When skipped, tell `@validator` "security-review
not run — no sensitive surface in diff" so it scores **S** by inspection rather than assuming coverage.

### Phase 6b — serial, side-effecting
Run **`task`** with `fleet-config` `TEST_COMMAND` and `COVERAGE_COMMAND` → yields **R**. Include
`LINT_COMMAND` if set. Skip entirely when `TEST_COMMAND` is `N/A`; `@validator` then judges **R** by
inspection.

> **Why `task` is not in the 6a fan-out.** `task` **has side effects** — it runs commands and mutates
> the working tree (caches, coverage files, build output), and is not parallel-safe. It also runs
> *after* 6a so that test artifacts cannot contaminate the diff `code-review` and `security-review`
> see. See the parallelism rules in `fleet-capabilities.instructions.md`.

## Phase 7: Scoring

Hand `@validator` the plan **and all evidence gathered in Phase 6** — the review findings, the test
output, the convention check, and the digest path. Note explicitly which evidence sources were skipped
and why.

`@validator` checks every task against its acceptance criteria, scores all six CEARFS dimensions, and
returns PASS/FAIL per task with evidence.

### On FAIL
1. Read the failure evidence carefully.
2. Fix the specific issues `@validator` identified.
3. Re-run `@validator` on the **failed tasks only**, re-gathering just the evidence those tasks need.
4. If still failing after **3** retries, stop and report what was attempted, what keeps failing, and
   suggested next steps.

### On ALL PASS
1. **Test gate** — already executed in Phase 6b; confirm it was clean:
   - `TEST_COMMAND` — zero failures required.
   - `COVERAGE_COMMAND` — must not regress `COVERAGE_FLOOR`.
   - If coverage dropped: add tests before proceeding (treat as a FAIL, loop back to Phase 5).
   - If `TEST_COMMAND` is `N/A`, this gate is skipped.
2. Commit changes: `git add -A && git commit -m "Complete: [plan title]"`
3. Push if a remote exists: `git push`
4. Output the completion report.

## Completion Report
```
✅ FLEET COMPLETE
Plan: [title]              Entry path: [A human-approved | B cold start]
Tasks: [X/X passed]        Execution: [serial | fan-out across N sessions]
Gate cycles: [N]           Validate retries: [N]
Spike: [none | <spike-stem> — decision that shaped the plan]
Evidence: [code-review ✓ | security-review skipped — no sensitive surface | task ✓ | explore ✓]
Summary: [one-line description of what was done]
```
