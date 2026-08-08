# agent-fleet — Portable Agent Fleet

A self-contained, project-agnostic distribution of an autonomous agent loop for the **GitHub Copilot
app**, plus plan management and the CEARFS quality rubric.

It **binds to native Copilot agents rather than reimplementing them**. Each phase of the loop maps to a
native agent or mode — `/plan`, `explore`, `rubber-duck`, `code-review`, `security-review`, `task` — and
the distribution ships exactly **one custom agent**, `@validator`, because CEARFS scoring with an
enforced ≥3 floor is the only capability with no native equivalent.

It is parameterized: the only project-specific values (source/test dirs, test/coverage/lint commands) live in
**one** file — `fleet-config.instructions.md`. Every other file references that config, so installing into a
new project means *copy + edit one file*.

## Contents
```
agent-fleet/
├── SETUP.md          ← give this to an agent in the target project; it installs/upgrades the fleet
├── README.md         ← this file (human overview)
└── payload/
    ├── dot-github/   ← INSTALL AS `.github/` (renamed; a literal .github can't be stored in transport)
    │   ├── agents/        validator (.agent.md) — the only custom agent
    │   ├── skills/        fleet-loop/, plan-management/ (SKILL.md)
    │   └── instructions/  fleet-config (EDIT), fleet-capabilities, fleet, plan,
    │                      quality-rubric (+ detail)
    └── plans/digests/  README (digest convention; keeps its name)
```

> **Why `dot-github/`?** GitHub treats a top-level `.github/` folder specially and won't let you upload one
> under that name in this transport. So the payload ships it as `dot-github/`; the installer (SETUP.md)
> expands it back to the real `.github/` in the target repo. `plans/` is copied as-is.

## The loop
**(Spike) → Plan → Research → Digest → Pre-build gate → Execute → Evidence → Score**

| Phase | Executor |
|-------|----------|
| spike *(rare)* | `create-technical-spike` + `research-technical-spike` — only when a blocking unknown makes acceptance criteria unwritable |
| plan | `/plan` mode (its human approval doubles as the pre-build gate), or `plan-management` on a cold start |
| research | `explore` — non-trivial plans only |
| digest | the primary writes `plans/digests/<slug>.json` — multi-session plans only |
| pre-build gate | `rubber-duck` — only when the plan was *not* `/plan`-approved |
| execute | the primary; optionally fanned out to parallel sessions for independent tasks |
| evidence | `code-review` + `security-review` + `explore` in parallel, then `task` |
| score | **`@validator`** — CEARFS PASS/FAIL per task |

Bindings live in `fleet-capabilities.instructions.md`. **Adopting a better native is a one-row edit
there** — not a rewrite of four agent files. That file also records the read-only invariant for gate
and evidence agents, options evaluated but left unbound, and how to discover new candidates.

## Install (two ways)

**Agent-driven (recommended).** In the target project, point an agent at the installer:
> "Read `agent-fleet/SETUP.md` and install the fleet into this project."

The agent copies the payload (renaming `dot-github/` -> `.github/`), detects the stack, fills in
`fleet-config.instructions.md`, and verifies. It also handles the **upgrade** case (merge, never clobber a
customized config; remove agents retired in 2.x).

**Manual.** Copy `payload/dot-github/*` into the target repo's `.github/` and `payload/plans/*` into its
`plans/`, then edit `.github/instructions/fleet-config.instructions.md` for your stack.

## What you must configure
Just `fleet-config.instructions.md`: `SOURCE_DIRS`, `TEST_DIRS`, `TEST_COMMAND`, `COVERAGE_COMMAND`,
`COVERAGE_FLOOR`, `LINT_COMMAND`, `PLAN_DIR`, `DIGEST_DIR`, `SPIKE_DIR`. Set the commands to `N/A` for
repos with no test toolchain. See `SETUP.md` for per-stack examples (Go / Node / Rust / docs-only).

## Requirement
The **GitHub Copilot app**, which provides the native agents and `/plan` mode the fleet binds to, plus
support for custom `.agent.md` agents.

**No fallbacks, by design.** Natives are always available in the app, so the fleet does not ship
reimplementations to degrade to. If a native is ever replaced, it is because something better shipped —
and adopting it is a one-row edit in `fleet-capabilities.instructions.md`.

## Notes
- This `agent-fleet/` folder is a **staging/distribution** artifact — keep it out of the product repo (or
  delete after copying). Don't ship `SETUP.md` / this `README.md` into target projects; only the `payload/`
  (expanded so `dot-github/` becomes `.github/`).
