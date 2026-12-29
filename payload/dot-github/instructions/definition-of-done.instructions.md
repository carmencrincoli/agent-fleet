---
description: "Definition of done: acceptance criteria, verification evidence, pre-push review, durable decisions. Applies to every change."
applyTo: "**"
---
# Definition of Done

How work gets planned, split up, and shipped is the Copilot app's job. This file only says what must be
true before work is called done. Scale it to the change: a typo needs no ceremony.

Project paths, commands, and local rules live in `fleet-config.instructions.md`. **Where that file and
this one disagree, `fleet-config` wins.**

1. **Agree how it will be checked.** Before non-trivial work, state acceptance criteria that can be
   verified. If you can't write them, resolve the unknown first. For work that stores state, the
   criteria also say what must stay true through retries, partial failures, and config changes.
2. **Show evidence.** Run the checks that cover the change and report each command and its result. A CI
   run counts if it ran on the exact commit being delivered. If a check wasn't run, say so and why.
   Changed code in `SOURCE_DIRS` needs tests in `TEST_DIRS`, unless `TEST_COMMAND` is `N/A`.
3. **Check the combined result.** When work was split across agents or sessions, verify the integrated
   diff, not just each piece. Child sessions can't see uncommitted files in your worktree: commit what
   they need, or put it in their prompt.
4. **Review before pushing.** Before a non-trivial change is pushed, run the `pre-push-review` skill on
   the integrated diff. Fix serious findings, then review again. Report anything still open.
5. **Ship only what was reviewed.** Stage files by path, never `git add -A`, and confirm the staged diff
   is the one you checked. Commit, push, open a PR, or merge only as far as the user asked.
6. **Keep lasting decisions in Git.** When a plan or decision must outlive the session, write it to
   `<PLAN_DIR>/<short-name>.md`: the decision, why, what was rejected, acceptance criteria, and status.
   Otherwise the session's own plan is enough.

## Optional second opinion

`@validator` scores finished work against its acceptance criteria. Suggest it for consequential changes,
such as auth, data migrations, public contracts, or work merged from several sessions. Run it only when
the user asks or agrees. Its verdict is advice; required CI checks are the merge gate.
