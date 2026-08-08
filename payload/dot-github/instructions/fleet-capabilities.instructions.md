---
description: "Fleet capability bindings — maps each fleet phase to the native GitHub Copilot agent or mode that executes it. THE SINGLE ADOPTION POINT: when a better native ships, edit one row here."
applyTo: "**"
---
# Fleet Capabilities — Phase → Native Binding

```
FLEET_VERSION: 2.1.0
Last aligned against: /plan mode + exit_plan_mode, explore, rubber-duck, code-review,
                      security-review, task, create-technical-spike + research-technical-spike,
                      suggest-awesome-github-copilot-{agents,skills,instructions}
```

This fleet is **Copilot-app-native with no fallbacks by design**. Native agents and modes are always
available in the GitHub Copilot app; if one disappears it is because something better replaced it,
which we want to adopt anyway. There is no degraded harness to support, so the fleet does not ship
reimplementations of capability the app already provides.

**`@validator` is the only custom agent**, because CEARFS scoring with an enforced ≥3 floor is the only
capability with no native equivalent.

---

## Binding table

Every fleet phase binds to exactly one executor. `fleet-loop/SKILL.md` implements these bindings; it
never redefines them.

| Phase | Native executor | Produces | Invocation gate |
|-------|-----------------|----------|-----------------|
| **0 — spike** | `create-technical-spike` + `research-technical-spike` | decision document in `SPIKE_DIR` | **only** when a blocking unknown prevents writing acceptance criteria |
| plan (default) | `/plan` mode → `exit_plan_mode` | human-approved plan | user-initiated (entry path A) |
| plan (cold start) | `plan-management` skill | plan | entry path B only |
| research | `explore` | context for the digest | non-trivial plans only |
| pre-build gate | `rubber-duck` | severity findings + verdict | entry path B **and** trigger policy fires |
| evidence → C, E | `code-review` | diff review findings | fan-out threshold met |
| evidence → S | `security-review` | vulnerability findings | sensitive-surface diff only |
| evidence → A, F | `explore` | convention/pattern check | fan-out threshold met |
| evidence → R | `task` | `TEST_COMMAND` / `COVERAGE_COMMAND` result | `TEST_COMMAND` ≠ `N/A` |
| score | **`@validator`** (custom) | CEARFS PASS/FAIL per task | always — no native equivalent |

`TEST_COMMAND`, `COVERAGE_COMMAND`, and `SPIKE_DIR` come from `fleet-config.instructions.md`, which
remains the only file you edit per project.

---

## Invocation-contract discipline

**Rule: every binding must respect its native's own documented usage guidance.** A native tool that
tells you when *not* to call it is stating a contract; ignoring it produces noise, cost, and low-signal
findings. The gates in the table above are not incidental — each one exists because the native asked
for it. Do not "simplify" them away.

Why each gated binding is gated:

- **`security-review` — sensitive-surface diffs only.** Its guidance says to invoke it when someone
  explicitly wants exploitable vulnerabilities found, and *not* merely because a broader review touches
  on security. Running it on every fleet pass would fire a security specialist at README typos. Gate on
  the diff touching **auth, input handling, secrets, network, dependencies, or serialization**.
  Otherwise `@validator` scores **S** by inspection and records that the specialist was not run.

- **`explore` — non-trivial scope only.** Its guidance says that for simple lookups (understanding one
  component, finding a symbol, reading a few known files) you should use `grep` / `glob` / `view`
  directly rather than delegating. The task tool adds: never delegate a codebase small enough to read
  directly. So `explore` is gated on the fan-out threshold, not called reflexively.

- **`rubber-duck` — unapproved plans only.** A `/plan` approval *is* a human pre-build gate. Running
  `rubber-duck` on an already-approved plan pays for the same gate twice.

- **`code-review` — requires a change set.** It reviews staged, unstaged, or branch diffs, so it can
  only run after execution, never before. It is also subject to the fan-out threshold.

- **`task` — only when there is a command to run.** With `TEST_COMMAND: N/A` there is no test gate;
  `@validator` judges **R** by inspection, per `quality-rubric.detail.instructions.md`.

- **Phase 0 spike — only on a blocking unknown.** Run it when an unresolved feasibility question, API
  unknown, or technical decision makes acceptance criteria unwritable. It is **not** a research warm-up:
  ordinary "I need context" is Phase 2 (`explore`). A spike that does not end in a decision has failed.

---

## Binding invariant: gate and evidence agents MUST be read-only

The fleet's core invariant is **read-only gates plus exactly one implementer**. An edit-capable agent
bound to a gate or evidence phase could silently "fix" the very work it is judging, and `@validator`
would then score contaminated output — passing a diff that no longer matches what was reviewed.

**Before binding any agent to a gate or evidence phase, read its declared `tools` and confirm it
cannot write.** This applies to every future adoption, not just today's.

Ported VS Code chatmodes are the common trap. They frequently declare `edit` / `edit/editFiles`, name
VS Code-only tools (`codebase`, `problems`, `vscodeAPI`), and pin `model:`. Verified example — of the 7
`software-engineering-team` agents, **6 declare `edit/editFiles`**. Adopt one only after constraining
its tool list to read-only.

### Phase 0 is an explicit, bounded exemption
Phase 0 is an **authoring** phase, not a gate or evidence phase — its deliverable *is* a written
document, so `research-technical-spike` legitimately declares `edit` (and `execute`, for prototypes).
That is not a violation of the rule above; it is outside its scope. But it is only safe under
containment:

1. **Writes stay in `SPIKE_DIR`.** The spike document is the only artifact the spike phase may leave
   behind.
2. **Prototypes are throwaway.** Anything the spike creates to test a hypothesis — scratch files, test
   harnesses, scaffolding — must be reverted before Phase 1. Working tree must be clean when planning
   starts.
3. **Phase 0 never implements.** It answers a question; the plan and the implementation come after.

Without containment, spike leftovers land in the diff `@validator` scores, which breaks the
single-implementer invariant just as surely as an edit-capable reviewer would.

---

## Parallelism rules

Sub-agents differ in whether they are safe to launch concurrently. This determines the shape of the
evidence phase.

| Executor | Parallel-safe? | Why |
|----------|----------------|-----|
| `explore` | ✅ yes | read-only |
| `code-review` | ✅ yes | read-only |
| `security-review` | ✅ yes | read-only |
| `task` | ❌ no | **side effects** — runs commands, mutates the working tree (caches, coverage files, build output) |
| `rubber-duck` | ❌ no | side effects |

Consequences, applied in `fleet-loop`:

1. The read-only trio (`explore`, `code-review`, `security-review`) launches in **one message** as a
   parallel fan-out.
2. `task` runs **separately and after** that fan-out. Running it first would let test artifacts
   contaminate the diff that `code-review` and `security-review` see.

**Fan-out threshold (tunable default): more than 3 changed files or more than 200 changed lines.**
Below the threshold, skip the read-only fan-out entirely — `@validator` reads the diff directly and
scores all six dimensions itself. The fan-out is a scaling tool, not a ritual. This is a fleet-behavior
default, so it lives here rather than in `fleet-config.instructions.md` (which holds only project paths
and commands).

---

## Adoption procedure — when a better native ships

### Step 0 — discover candidates (periodic maintenance, NOT a loop phase)
Run the `awesome-copilot` suggestion skills against this repo to surface candidate bindings:

- `suggest-awesome-github-copilot-agents`
- `suggest-awesome-github-copilot-skills`
- `suggest-awesome-github-copilot-instructions`

They scan repository context, recommend relevant marketplace agents/skills, skip ones already
installed, and flag installed items that have since been updated — which is exactly the "has something
better shipped?" question this file exists to answer.

> **Run this on a cadence (or when a fleet phase feels weak) — never as part of a fleet pass.**
> It is repo-wide discovery, unrelated to the mission in flight. Wiring it into the loop would pay a
> marketplace scan on every run for a result that changes maybe monthly. It is not a phase, has no
> gate, and appears nowhere in `fleet-loop`.

### Step 1 — evaluate the candidate
1. Does it duplicate a phase we already bind? If it merely restates one, skip it.
2. Read its **declared `tools`**. For a gate or evidence phase it must be read-only (see the binding
   invariant above). For any phase, treat `edit`/`execute` as requiring a containment story.
3. Read its **own usage guidance** and encode it as the invocation gate. A tool that says when not to
   call it is stating a contract.
4. Confirm it is not a ported VS Code chatmode relying on tools that do not exist here.

### Step 2 — bind it
1. Edit **one row** in the binding table above: swap the executor, and set its invocation gate to match
   the new native's documented usage guidance.
2. If it changes parallel-safety, update the parallelism table too.
3. Bump `FLEET_VERSION` and update the "Last aligned against" line.
4. Only if the phase's *inputs or outputs* change does `fleet-loop/SKILL.md` need touching.

Adding a new custom agent should be a last resort. Before writing one, confirm no native covers the
capability — the whole point of this file is that reimplementations drift while bindings do not.

---

## Available but deliberately unbound

Recorded so the evaluation is not repeated from scratch. Both would need their tool lists constrained
to read-only before binding (see the binding invariant).

**`se-system-architecture-reviewer`** — declares `['codebase', 'edit/editFiles', 'search', 'web/fetch']`.

Covers a **real gap**: `rubber-duck` critiques the plan and `code-review` critiques the diff, but
nothing in the fleet reviews *architecture* — scalability, reliability, service boundaries, failure
domains. Unbound because that review is wasted on most plans, and firing it every run is the same
mistake the `explore` and `security-review` gates exist to prevent.

*To bind later:* constrain tools to read-only, add it to Phase 6a (it is read-only once constrained, so
it is parallel-safe), and gate it narrowly — new services, cross-service boundaries, persistence or
scaling changes. It would feed **C** and **E** alongside `code-review`.

**`se-security-reviewer`** — declares `['codebase', 'edit/editFiles', 'search', 'problems']`.

Covers the **OWASP LLM/ML Top 10**, which native `security-review` does not. Native remains the default
**S** binding; this is a candidate *escalation* when the target project is itself an AI system (model
serving, prompt handling, training pipelines, agent tooling). Binding it would mean running it in
addition to native `security-review`, not instead of it.

---

## Evaluated and rejected

Recorded so these are not revisited.

- **`structured-autonomy-plan` / `-implement` / `-generate`** — a competing, weaker planner. Hard-codes
  a specific application name in its research guide and uses VS Code-only `#tool:runSubagent` syntax.
  Decisively: it writes every plan to `plans/{feature-name}/plan.md`, so **every plan file is named
  `plan.md`**. That destroys the `plan_id == filename stem == digest key` invariant, since every stem
  would be `plan`. (Note this is a *structural* incompatibility, not a filename clash —
  `plans/checkout-flow.md` and `plans/checkout-flow/plan.md` coexist fine on disk, so renaming does not
  rescue it.)
- **`tdd-red` / `tdd-green` / `tdd-refactor`** — GitHub-issue-driven rather than plan-driven, so they
  do not compose with the plan/acceptance-criteria model. `tdd-refactor` also claims quality authority
  that belongs to `@validator`; overlapping mandates on the same output is how gates get bypassed.
- **Remaining `se-*` agents** (product manager, UX, technical writer, DevOps/CI, Responsible AI) —
  out of scope for a build loop.
