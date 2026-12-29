# agent-fleet

A small set of quality rules for repos worked on with the **GitHub Copilot app**. The app decides how
work gets planned, split up, and shipped. These files say what "done" means.

## What gets installed

| File in your repo | What it does | Who owns it |
|-------------------|--------------|-------------|
| `.github/instructions/definition-of-done.instructions.md` | Six rules for every change: checkable criteria, evidence, checking the combined result, reviewing before pushing, shipping only what was reviewed, keeping lasting decisions in Git | agent-fleet |
| `.github/instructions/fleet-config.instructions.md` | Your directories, commands, and local rules. Overrides the shared rules. | Your repo |
| `.github/skills/pre-push-review/SKILL.md` | Runs the app's own `code-review` agent with a checklist of common failure modes, fixes serious findings, and repeats, up to three passes | agent-fleet |
| `.github/agents/validator.agent.md` | `@validator`, an optional second opinion that scores finished work on correctness, completeness, adherence, robustness, formatting, and security (CEARFS) | agent-fleet |

Put project-specific rules in `fleet-config`, not in the other files. Upgrades never overwrite it. If the
repo has its own list of known failure modes, set `REVIEW_RULES` there and the review checks those too.

### Why review before pushing

A review that runs only on request mostly doesn't run, and a single pass finds only some of the problems.
So the definition of done asks for a review of every non-trivial change, and the skill repeats it until a
pass finds nothing serious.

## Install or upgrade

Clone this repo, then ask an agent in the target repo:

> Read `C:\path\to\agent-fleet\SETUP.md` and install or upgrade the fleet in this repo.

Or preview it yourself. Nothing changes until you add `-Apply`:

```powershell
.\Install-Fleet.ps1 -Target C:\path\to\repo -ShowEdits
```

The same command handles new installs and upgrades from 1.x, 2.x, or 3.0. It removes retired files you
never edited and leaves the ones you did for you to reconcile. [SETUP.md](SETUP.md) has the full steps.

The installer also checks the instruction files that agents load automatically. It warns about these, but
never changes them:

- Instruction files over 20 KB.
- Change logs kept inside instruction files.
- File types that no scoped instruction file covers although a closely related type is covered, such as
  rules scoped to `**/*.ps1` in a repo that also has `.psm1` files.

## What to use instead of the old loop

Version 3.0 retires the fleet loop, because the app now does that work itself.

| Before | Now |
|--------|-----|
| "Run fleet", `fleet-loop` | Describe the task. Use `/fleet` to split work inside one session. |
| `plan-management`, `@planner` | `/plan`. Save a plan to `plans/` only if it must outlive the session. |
| `@researcher`, research digests | The app explores as needed. Share context through a Project's Library or a committed file. |
| `@critic`, pre-build gate | `/rubber-duck` |
| Parallel sessions, joined by hand | A Project or `/orchestrate`; `/pr-stack` for dependent pull requests |
| Evidence phase | `pre-push-review`, which the definition of done asks for; `/security-review` for sensitive changes |
| Mandatory `@validator` score | Ask for `@validator` when a change is worth a second opinion |
| Test and coverage gates in instructions | Required CI checks |
| Automatic commit and push | Ask for it, or use `/pr-open` and Agent Merge |

## Changing this repo

- Files are stored in `payload/dot-github/` so they don't apply to this repo. The installer copies them to
  `.github/`.
- The installer compares installed files with this repo's Git history, so don't rewrite published history.
- To retire a file, delete it from `payload/` and add its path to `$retired` in `Install-Fleet.ps1`.
- Before adding anything, check whether the app already does it.
