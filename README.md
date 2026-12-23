# agent-fleet

A small set of quality rules for repos worked on with the **GitHub Copilot app**. The app decides how
work gets planned, split up, and shipped. These files say what "done" means.

## What gets installed

| File in your repo | What it does | Who owns it |
|-------------------|--------------|-------------|
| `.github/instructions/definition-of-done.instructions.md` | Five rules for every change: checkable criteria, evidence, checking the combined result, shipping only what was reviewed, keeping lasting decisions in Git | agent-fleet |
| `.github/instructions/fleet-config.instructions.md` | Your directories, commands, and local rules. Overrides the shared rules. | Your repo |
| `.github/agents/validator.agent.md` | `@validator`, an optional second opinion that scores finished work on correctness, completeness, adherence, robustness, formatting, and security (CEARFS) | agent-fleet |

Put project-specific rules in `fleet-config`, not in the other two files. Upgrades never overwrite it.

## Install or upgrade

Clone this repo, then ask an agent in the target repo:

> Read `C:\path\to\agent-fleet\SETUP.md` and install or upgrade the fleet in this repo.

Or preview it yourself. Nothing changes until you add `-Apply`:

```powershell
.\Install-Fleet.ps1 -Target C:\path\to\repo -ShowEdits
```

The same command handles new installs and upgrades from 1.x or 2.x. It removes retired files you never
edited and leaves the ones you did for you to reconcile. [SETUP.md](SETUP.md) has the full steps.

## What to use instead of the old loop

Version 3.0 retires the fleet loop, because the app now does that work itself.

| Before | Now |
|--------|-----|
| "Run fleet", `fleet-loop` | Describe the task. Use `/fleet` to split work inside one session. |
| `plan-management`, `@planner` | `/plan`. Save a plan to `plans/` only if it must outlive the session. |
| `@researcher`, research digests | The app explores as needed. Share context through a Project's Library or a committed file. |
| `@critic`, pre-build gate | `/rubber-duck` |
| Parallel sessions, joined by hand | A Project or `/orchestrate`; `/pr-stack` for dependent pull requests |
| Evidence phase | Ask for a code review; `/security-review` for sensitive changes |
| Mandatory `@validator` score | Ask for `@validator` when a change is worth a second opinion |
| Test and coverage gates in instructions | Required CI checks |
| Automatic commit and push | Ask for it, or use `/pr-open` and Agent Merge |

## Changing this repo

- Files are stored in `payload/dot-github/` so they don't apply to this repo. The installer copies them to
  `.github/`.
- The installer compares installed files with this repo's Git history, so don't rewrite published history.
- To retire a file, delete it from `payload/` and add its path to `$retired` in `Install-Fleet.ps1`.
- Before adding anything, check whether the app already does it.
