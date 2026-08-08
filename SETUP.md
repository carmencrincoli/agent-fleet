# SETUP.md — Fleet Installer (read this, then act)

You are an AI agent installing the **agent fleet** into the current project. This file is an executable
runbook: read it fully, then perform the steps. The fleet binds each phase of a
**Plan → Research → Digest → Gate → Execute → Evidence → Score** loop to a **native** GitHub Copilot
agent or mode, and ships exactly **one custom agent** (`@validator`) for the CEARFS quality rubric —
the only capability with no native equivalent.

Everything you install lives under `payload/` in this distribution. The install is just: copy `payload/`
into the target repo (mapping `dot-github/` -> `.github/`, see below), then fill in **one** config file.

> ⚠️ **Storage note — the `.github` rename.** This distribution stores the agent files under
> **`payload/dot-github/`**, NOT `payload/.github/`, because a literal `.github` folder can't be carried in
> this transport (GitHub treats a top-level `.github/` specially and rejects uploading it by that name).
> **On install you MUST recreate it as the real `.github/`** in the target repo: copy the *contents* of
> `payload/dot-github/` into the target's `.github/`. The `payload/plans/` folder keeps its name as-is.
> If you (an agent) are building/storing this fleet by reading a repo, always keep the source folder named
> `dot-github/` and only expand it to `.github/` at the install destination.

> **Native agents are assumed present.** This fleet runs exclusively in the GitHub Copilot app, where
> `/plan` mode, `explore`, `rubber-duck`, `code-review`, `security-review`, and `task` are always
> available. **Do not probe for them and do not build fallbacks** — if one is ever replaced, adoption is
> a one-row edit in `.github/instructions/fleet-capabilities.instructions.md`.

---

## Detect the mode first

- **Fresh install** — the target repo has no `.github/agents/validator.agent.md`. Do a full copy.
- **Update / upgrade** — some fleet files already exist. Do a careful merge (see "Updating an existing
  fleet"). **Never blindly overwrite** a customized `fleet-config.instructions.md`, and **do remove**
  the retired agent files listed there.

---

## Step 1 — Copy the payload into the repo root

Copy the payload into the target repo, **renaming `dot-github` -> `.github`** as you go:

```
payload/dot-github/agents/validator.agent.md         -> .github/agents/validator.agent.md
payload/dot-github/skills/fleet-loop/SKILL.md        -> .github/skills/fleet-loop/SKILL.md
payload/dot-github/skills/plan-management/SKILL.md   -> .github/skills/plan-management/SKILL.md
payload/dot-github/instructions/*.instructions.md    -> .github/instructions/
payload/plans/digests/README.md                      -> plans/digests/README.md
```

`instructions/` contains: `fleet-config`, `fleet-capabilities`, `fleet`, `plan`, `quality-rubric`,
`quality-rubric.detail`.

Create parent directories as needed. Do not copy this `SETUP.md` or the dist `README.md` into the target.

PowerShell (run from the `agent-fleet` folder) — note the `dot-github` -> `.github` rename:
```powershell
$dest = "C:\path\to\target-repo"
New-Item -ItemType Directory -Force -Path (Join-Path $dest ".github"), (Join-Path $dest "plans") | Out-Null
Copy-Item ".\payload\dot-github\*" (Join-Path $dest ".github") -Recurse -Force   # dot-github -> .github
Copy-Item ".\payload\plans\*"       (Join-Path $dest "plans")   -Recurse -Force
```

---

## Step 2 — Configure for the local stack (the ONLY required edit)

Open `.github/instructions/fleet-config.instructions.md` and set its values for THIS project. This is the
single source of truth the fleet reads for paths and commands. Detect the stack and fill it in:

1. **Identify the language / test runner.** Look for `pyproject.toml`/`setup.cfg` (Python → pytest),
   `package.json` (Node → the `test` script), `go.mod` (Go → `go test ./...`), `Cargo.toml` (Rust →
   `cargo test`), etc.
2. **Identify source + test dirs.** Where does shippable code live (`src/`, `app/`, `lib/`, `cmd/`…)?
   Where do tests live (`tests/`, `__tests__/`, `*_test.go`…)?
3. **Set** `SOURCE_DIRS`, `TEST_DIRS`, `TEST_COMMAND`, `COVERAGE_COMMAND`, `COVERAGE_FLOOR`, `LINT_COMMAND`.
4. **No tests?** Set `TEST_COMMAND` and `COVERAGE_COMMAND` to `N/A`. The fleet then skips the test gate and
   the validator judges Robustness by inspection.
5. Leave `PLAN_DIR` / `DIGEST_DIR` as defaults unless the project already has a different plan convention.

Confirm with the human if the stack is ambiguous. **No other file needs editing** — every other fleet file
references `fleet-config` instead of hard-coding paths/commands.

---

## Step 3 — Updating an existing fleet (merge, don't clobber)

If the target already has a fleet:

- **Remove retired agents (REQUIRED).** Fleet 2.x replaced three custom agents with natives. A
  copy-only upgrade leaves orphans behind that shadow the native bindings, so delete them explicitly:
  ```
  .github/agents/planner.agent.md      -> deleted (superseded by /plan mode)
  .github/agents/researcher.agent.md   -> deleted (superseded by the explore agent)
  .github/agents/critic.agent.md       -> deleted (superseded by rubber-duck; its verdict contract
                                          now lives in .github/skills/fleet-loop/SKILL.md)
  ```
  ```powershell
  Remove-Item (Join-Path $dest ".github\agents\planner.agent.md"),
              (Join-Path $dest ".github\agents\researcher.agent.md"),
              (Join-Path $dest ".github\agents\critic.agent.md") -Force -ErrorAction SilentlyContinue
  ```
- **`fleet-config.instructions.md`**: if it already exists, KEEP the existing values; only add any new keys
  introduced by this version. Never overwrite the human's configured paths/commands. (Fleet 2.x adds
  **no** new keys — leave it entirely alone.)
- **Agent file / skills / rubric / `fleet-capabilities`**: these are the upgrade payload — overwrite them
  with the new versions, but first check `git diff` for any local customizations the human made and
  preserve them (ask if unsure).
- **Existing plans**: plans written before 2.x lack the `Depends on:` / `Files:` fields. That is fine —
  the loop falls back to serial execution when they're missing. Don't rewrite old plans.
- **`plans/` and `plans/digests/`**: never delete existing plans or digests.
- If the target has extra fleet agents not in this dist (e.g. project-specific specialists), leave them
  untouched.

---

## Step 4 — Verify the install

1. **Frontmatter loads**: `validator.agent.md` has valid YAML frontmatter (`name`, `description`,
   `tools`); each `SKILL.md` has `name` + `description`; each `*.instructions.md` has `description`.
2. **Retired agents are gone**: no `planner.agent.md`, `researcher.agent.md`, or `critic.agent.md`
   remains under `.github/agents/`. `validator.agent.md` should be the only file there.
3. **Config resolves**: `fleet-config.instructions.md` has concrete values (no leftover placeholders) and
   the `TEST_COMMAND` actually runs in this repo (or is `N/A`).
4. **Cross-references resolve**: every fleet file path referenced by another fleet file exists.
5. **Digest parses**: write a tiny sample digest and confirm it parses (e.g. PowerShell `ConvertFrom-Json`)
   with keys `schema_version`, `plan_id`, `relevant_files`.
6. **Smoke test the loop** (optional but recommended): give the fleet a trivial mission ("add a one-line
   note to the README") and confirm it runs end-to-end — and that it correctly *skips* research, the
   digest, the pre-build gate, and the evidence fan-out for work that small.

Report what you installed, the `fleet-config` values you set, and anything the human should confirm.

---

## File manifest — what each file does

| File | Role | Edit per project? |
|------|------|-------------------|
| `.github/instructions/fleet-config.instructions.md` | **Single config**: source/test dirs + test/coverage/lint commands | **YES — the only required edit** |
| `.github/instructions/fleet-capabilities.instructions.md` | **Single adoption point**: phase → native binding table, invocation gates, parallelism rules, `FLEET_VERSION` | No — edit only to adopt a new native |
| `.github/instructions/fleet.instructions.md` | Always-loaded phase-binding summary + loop rules (thin stub) | No |
| `.github/instructions/plan.instructions.md` | Always-loaded AI-DLC guardrail stub (triggers plan-management) | No |
| `.github/instructions/quality-rubric.instructions.md` | CEARFS rubric stub (6 dims, each ≥3) | No |
| `.github/instructions/quality-rubric.detail.instructions.md` | Full CEARFS scoring guide (R dim reads `fleet-config`) | No |
| `.github/agents/validator.agent.md` | **The only custom agent** — judges CEARFS from supplied evidence (PASS/FAIL per task) | No |
| `.github/skills/fleet-loop/SKILL.md` | Orchestration loop, native bindings, `rubber-duck` output contract, canonical digest schema/lifecycle | No |
| `.github/skills/plan-management/SKILL.md` | Plan creation, AI-DLC guardrail, plan output contract (`Depends on:` / `Files:`) | No |
| `plans/digests/README.md` | Documents the digest convention | No |

---

## How to use the fleet after install

- **Create a plan**: use `/plan` mode (preferred — its approval doubles as the pre-build gate), or say
  "create a plan for X" → plan-management writes `<PLAN_DIR>/NNN-*.md`.
- **Run the loop**: say "run fleet" / "fleet loop" → runs the full loop. A plan already approved via
  `/plan` skips the pre-build gate; a cold start runs `rubber-duck` when the trigger policy fires.
- **Standalone critique**: hand `rubber-duck` a plan for a pre-build review (see the verbatim output
  contract in `fleet-loop/SKILL.md` if you want a parseable verdict).
- The research **digest** is written to `<DIGEST_DIR>/<plan-id>.json` for **multi-session plans only**;
  it's advisory — readers consult it first but still search when it's thin or stale.
