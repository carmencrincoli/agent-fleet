---
name: pre-push-review
description: "Review a branch with the app's code-review agent and a checklist of common failure modes, fix serious findings, and repeat. Use before pushing or opening a pull request for any non-trivial change, or when asked for a pre-push review."
---

# Pre-push Review

One review pass finds only some of the problems. This adds a checklist and a repeat loop to the app's own
`code-review` agent. Skip it when nothing can behave wrongly, such as a typo or a comment edit.

## 1. Gather the inputs

1. **The diff.** Fetch the branch this work will merge into and find the merge base with it. The review
   covers everything since then: commits, uncommitted edits, and new untracked files. If work was split
   across sessions, integrate it first.
2. **The intent.** Collect the acceptance criteria, plan, or issue.
3. **The repo's own rules.** Look up `REVIEW_RULES` in
   `.github/instructions/fleet-config.instructions.md`. If the key is missing or `N/A`, there are none.
   If it names a file that doesn't exist, tell the user; don't quietly skip it.

## 2. Review

Start a new `code-review` agent for each pass, with this prompt filled in:

```text
Review everything in <repo path> since <merge base>: commits, uncommitted edits, and these untracked
files: <list or "none">. Report only; don't edit.

Intent: <acceptance criteria or a short summary>
Repo rules: <REVIEW_RULES path: read it and check every entry, or "none">
Already rejected: <earlier findings judged wrong, with the reason, or "none">

Read every changed file in full, not only the changed lines, and follow callers and callees where a
change affects them. Don't stop at the first few findings: work through every changed file and every
item below, then report everything you found.

1. Invariants. What does each module promise, and which functions could break that promise? Try to
   build an input that validation accepts and later code mishandles.
2. Sibling paths. When one path checks or handles something, which other paths need the same?
3. State over time. What if config or another run changes things between a write and a later read? What
   about retries, repeat calls, and partial failure?
4. False success. Can a failure, an empty result, or a skipped step be read as success, or as "nothing
   there"?
5. Untrusted strings. Do outside values reach URIs, commands, paths, or filters without being escaped
   or checked?
6. Dry runs and declined prompts. Do they change anything, or report success for work that didn't happen?
7. Disagreement. Do the plan, docs, schema, and code say different things?

For each finding give the file and line, the input or sequence that triggers it, what goes wrong, and
whether it is serious. Serious means wrong results, lost or corrupted data, a security hole, a crash, or
broken documented behavior. End with the files you read in full and any file or item you didn't cover.
```

If the agent fails, or leaves files or items uncovered, that part hasn't been reviewed. Run it again on
the gap; don't count the pass as clean. For a diff too big for one agent, split the files between several
and give each the whole checklist.

## 3. Fix and repeat

1. Check each finding against the code. Reject the wrong ones, and note why for the next pass.
2. Fix the serious ones at the cause, and look for the same mistake elsewhere in the diff. Add a test
   where one would have caught it. Rerun the checks that cover the fix.
3. Review the whole diff again, not just the fixes.

Stop when a pass finds nothing serious, or after three passes. If the third pass still finds something
serious, fix it but don't push. Tell the user which fixes haven't been reviewed, and let them choose
between another pass and shipping as is.

If the branch changes after a clean pass in a way that isn't trivial, review it again before pushing.

## 4. Report

Say how many passes ran, whether the last one was clean, what was fixed, what was rejected and why, and
which lesser findings are still open. If the review couldn't run, say that plainly. This skill doesn't
commit or push.
