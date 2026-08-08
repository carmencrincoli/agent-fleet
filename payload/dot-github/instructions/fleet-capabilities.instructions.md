---
description: "Fleet capability bindings — maps each fleet phase to the native GitHub Copilot agent or mode that executes it. THE SINGLE ADOPTION POINT: when a better native ships, edit one row here."
applyTo: "**"
---
# Fleet Capabilities — Phase → Native Binding

```
FLEET_VERSION: 2.0.0
Last aligned against: /plan mode + exit_plan_mode, explore, rubber-duck, code-review,
                      security-review, task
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
| plan (default) | `/plan` mode → `exit_plan_mode` | human-approved plan | user-initiated (entry path A) |
| plan (cold start) | `plan-management` skill | plan | entry path B only |
| research | `explore` | context for the digest | non-trivial plans only |
| pre-build gate | `rubber-duck` | severity findings + verdict | entry path B **and** trigger policy fires |
| evidence → C, E | `code-review` | diff review findings | fan-out threshold met |
| evidence → S | `security-review` | vulnerability findings | sensitive-surface diff only |
| evidence → A, F | `explore` | convention/pattern check | fan-out threshold met |
| evidence → R | `task` | `TEST_COMMAND` / `COVERAGE_COMMAND` result | `TEST_COMMAND` ≠ `N/A` |
| score | **`@validator`** (custom) | CEARFS PASS/FAIL per task | always — no native equivalent |

`TEST_COMMAND` and `COVERAGE_COMMAND` come from `fleet-config.instructions.md`, which remains the only
file you edit per project.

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

1. Edit **one row** in the binding table above: swap the executor, and adjust its invocation gate to
   match the new native's documented usage guidance.
2. If it changes parallel-safety, update the parallelism table too.
3. Bump `FLEET_VERSION` and update the "Last aligned against" line.
4. Only if the phase's *inputs or outputs* change does `fleet-loop/SKILL.md` need touching.

Adding a new custom agent should be a last resort. Before writing one, confirm no native covers the
capability — the whole point of this file is that reimplementations drift while bindings do not.
