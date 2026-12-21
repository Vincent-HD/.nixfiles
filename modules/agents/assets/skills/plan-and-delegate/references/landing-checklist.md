# Landing checklist

One landing, one pass of this list. Focused checks while working; the full set once, before handoff or push. Never push
without authorization.

## 1. Workspaces and history

1. `jj status` and `jj log -r 'conflicts()'` (or `git status`) in every workspace the landing touches.
2. The executor left its change described with its conventional commit title and its "why".
3. No revision another workspace holds as `@` or has checked out is rewritten.
4. After every `jj new`, `jj edit` or rebase that moves the landing working copy, confirm the checkout happened (`jj st`
   shows no changes and no error) before editing or describing. A checkout that fails (for example a busy git
   `index.lock` in a colocated repo) leaves the old tree on disk, and the next snapshot silently records it as a revert of
   everything in between. Before pushing, `jj diff -r @ --stat` must show only the files you meant to change.
5. The landing is one logical change per revision; generated files were regenerated from their source, never merged by
   hand.

## 2. Integrate a parallel batch

1. One integrator, after every chunk reports. Never each executor merging its own copy of a shared file.
2. Shared file touched by two chunks: keep both sides when the hunks are independent, regenerate when the file is
   generated, and resolve only real edits.
3. Re-run the checks below once on the integrated tree; a chunk that passed alone proves nothing about the merged result.

## 3. The full check set

Take the exact commands from the repository's instructions, run each from its root and require exit 0:

1. Typecheck.
2. Lint.
3. Format check.
4. Docs build and checks, when the repository has them.
5. Generated output is in sync with its source.
6. Focused tests for every changed area, the feature's end-to-end test, and the batch's full unit set once, even when a
   selection tool picked fewer: it can miss a test reached through generated code.
7. A build or evaluation of every affected target.

## 4. Landing conditions that are easy to miss

1. Every new operation has its evidence, or an explicit `none`.
2. Every new user-facing capability is exposed on every channel the product supports.
3. No lint cap or size budget was raised to pass.
4. The diff has no `as unknown as`, no `@ts-`, no `.skip(`, no `TODO`, no lint-disable without a reason.
5. No red end-to-end test in the landed area, and no security boundary shipped with its e2e test parked as debt.
6. Collect failures and fix them in one pass, then rerun once. Never land fix by fix, never retry a failed check
   unchanged.

## 5. Release

1. Never push without authorization; say exactly what will be pushed and where.
2. Record what landed in the plan, with the revision ids: the slice's state and where to resume.

## 6. Failures that look like bad code and are not

1. **A generated file conflicts.** Take the trunk's copy, regenerate with the owning generator, re-add. Never hand-merge
   it. A modify/delete (the trunk split a file into a directory, or the reverse) is the same: take the trunk's layout,
   then regenerate.
2. **A size budget measured on a different host than the check.** Name the machine and report the number.
3. **`/tmp` as a small tmpfs.** A run's scratch fills it and unrelated checks fail. Point `TMPDIR` at a larger volume and
   delete what you wrote.
4. **A transient "no revision".** A concurrent ref writer holds a lock (`packed-refs.lock`). Check the id from a quiet
   checkout, then retry once; a second failure is real.
5. **A shared repo lock.** A live holder of `index.lock` or `packed-refs.lock` means wait, never delete the lock. Remove
   only a lock whose owner is confirmed dead, once, with the reason recorded.
