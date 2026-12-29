---
description: "Project-owned settings: source and test dirs, test/coverage/lint commands, plan location, and local rules that override the shared definition of done."
applyTo: "**"
---
# Fleet Config: Project Settings

This project owns this file. Fleet upgrades never overwrite it. If a value still says `TODO`, work it out
from the repo and fix it here.

## Settings

| Key | Value | Meaning |
|-----|-------|---------|
| `SOURCE_DIRS` | `TODO` | Where shippable code lives. Changes here need tests. |
| `TEST_DIRS` | `TODO` | Where tests live. |
| `TEST_COMMAND` | `TODO` | Runs the tests. `N/A` if the project has none. |
| `COVERAGE_COMMAND` | `TODO` | Checks coverage. `N/A` if there is none, or if only CI checks it. |
| `LINT_COMMAND` | `TODO` | Checks lint and formatting without changing files. `N/A` if there is none. |
| `PLAN_DIR` | `plans/` | Where plans and decisions that outlive a session are kept. |
| `REVIEW_RULES` | `N/A` | Path to this repo's list of known failure modes, which `pre-push-review` checks for. `N/A` if there is none. |

## Local rules

Put project-specific rules here, not in the other fleet files. They override
`definition-of-done.instructions.md`.

- None yet.
