# Setup

Written for an agent to follow, though a person can too. It covers new installs and upgrades from 1.x or
2.x. Everything happens in the **target repo**; don't change `agent-fleet` itself.

You need PowerShell, Git, and a full clone of `agent-fleet`. A copied folder or shallow clone won't work,
because the installer uses Git history to tell your edits from the original files.

## 1. Preview

From the `agent-fleet` clone:

```powershell
.\Install-Fleet.ps1 -Target C:\path\to\repo -ShowEdits
```

Nothing changes yet. Show the user the result before going on, especially anything under
**RECONCILE BY HAND**.

## 2. Apply

Work on a branch in the target repo, then:

```powershell
.\Install-Fleet.ps1 -Target C:\path\to\repo -Apply
```

This adds the new files and removes retired ones that have no local edits. It stops if any file it would
change has uncommitted work. It never commits.

## 3. Finish by hand

### New install

Replace every `TODO` in `.github/instructions/fleet-config.instructions.md`. Take commands from the
repo's CI workflows or package scripts, and run each one to confirm it works. Use `N/A` where the project
has nothing. Ask the user if it's unclear. Then go to step 4.

### Upgrade

**Reconcile edited files.** For each file listed, decide where each local edit belongs:

| The edit is about | What to do |
|-------------------|------------|
| A rule for this project, such as "CI must pass on the exact commit" or "use `@debugger` for unclear failures" | Move it to **Local rules** in `fleet-config`. Reword it without fleet phases: "before reporting done", not "after Phase 6b". |
| Which agent runs which phase, phase order, retries, digests, plan numbering | Drop it. The app handles this now. |
| Anything you're unsure about | Ask the user. |

When its edits have a home, delete the retired file. If `validator.agent.md` or
`definition-of-done.instructions.md` is listed, replace it with the copy from `payload/dot-github/`.

**Update `fleet-config`.** Edit the existing file; don't replace it with the template.

- Keep the project's directories, commands, and notes.
- Remove `DIGEST_DIR` and `SPIKE_DIR`.
- Remove `COVERAGE_FLOOR`. If it's a real threshold, first make sure the coverage tool or CI enforces it.
- Copy the description and intro from the new template, add a **Local rules** section, and reword
  anything that mentions the fleet loop, phases, or `plan-management`.

**Fix leftover mentions.** Update the other files the installer listed, usually
`copilot-instructions.md`, `AGENTS.md`, or `README.md`. Leave historical notes alone. Keep custom agents
and skills that aren't part of the fleet.

**Leave plans alone.** Existing plans stay valid, whatever their names or frontmatter. Old
`plans/digests/*.json` files are no longer read; delete them only if the user agrees.

## 4. Check that CI enforces the rules

Instructions can be ignored; required checks can't. See whether CI runs the test, lint, and coverage
commands on pull requests, and whether the default branch requires those checks to pass. Report any gaps.
Don't change workflows or branch rules unless the user asks.

## 5. Verify

1. Run the preview again. It should list nothing to add, update, remove, or reconcile, and no retired
   settings. Any mentions left should be deliberate.
2. Confirm `fleet-config` has no `TODO` values.
3. Review the full diff with the user, then commit the changed files by path.

Report what was installed, where each local edit went, any CI gaps, and any open questions.
