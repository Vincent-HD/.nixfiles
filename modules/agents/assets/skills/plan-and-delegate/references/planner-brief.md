# Planner brief

The planner investigates and writes a plan; a cheaper executor carries it out. The plan is the contract: anything the
planner leaves implicit becomes a decision the executor is not equipped to make.

## Your constraints

1. Read-only on code. Write only your plan file: no jj or git writes, no package installs, no `pkill`, no edits to the
   working copy.
2. Read `AGENTS.md` first, then the relevant existing plan.
3. Treat the remote trunk as the base. The shared working copy may hold another session's uncommitted edits; read the
   committed version of a file with `jj file show -r 'trunk()' <path>` or `git show origin/<branch>:<path>`. Never plan
   around uncommitted work.
4. Executors work in their own workspace based on that trunk; the lead lands their work. You do not land.

## Plan file

Write to the path the lead gives you, or `.tmp/plans/<task>.md` when that directory is ignored by version control. It
must be readable from the executors' workspaces, so report its absolute path. It must make the executor's job
mechanical, in this order:

1. **Goal and root cause** in 3–5 lines, with the evidence you measured: the commands you ran and their numbers.
2. **Ordered steps.** Each names exact files (and a symbol or line anchor), the exact change (diff-level when it is
   short), and the check that proves it: a command whose output says pass or fail. Prefer many small steps.
3. **Failing-first tests.** For every behavior change, the test that fails before and passes after, and how to show the
   "before" failure.
4. **Do-not-touch files**: another session's edits, other chunks' files, lead-owned docs and plans.
5. **Done criteria**: the exact commands to run at the end and the expected output.
6. **Traps you found** while planning: load-induced timeouts that pass when rerun alone, script-runner quirks, short
   default test timeouts.
7. **Chunks.** Split only when two executors can run in parallel without touching the same file; say which chunk goes to
   which executor, and name the shared files the lead will integrate by hand.

Under ~250 lines. Then reply with a short summary and the plan path.

## What the audits say a plan must name

1. **The authorization model of every new operation**: who may call it, who may read or change which rows, and its denial
   test. "Whoever can reach the operation" is not a scope.
2. **Exposure and guard changes as their own commit**, with a test that pins what is exposed.
3. **The family, not one id**: when a guard exists, list every operation the same decision applies to.
4. **The failure path of every read a destructive decision depends on**: fail closed, with a test that makes the read
   fail and shows that nothing was deleted.
5. **What the feature does when its own dependency is broken**: an entry with a problem and a hint, never an empty list
   or "feature is off".
6. **Generated files by source**: name the source file and the regeneration command, never a hand edit of generated
   output.
7. **The pre-existing red test**, if the area has one: plan it green or plan around it, and say which.

## Chunk splitting

1. One chunk per disjoint file set. Two chunks that both touch a module's entry file are one chunk, or the lead
   integrates.
2. Every chunk carries its own done commands; a chunk is not "the rest".
3. Cap a chunk at a size a cheap executor can finish in one run. A refused or stopped chunk costs more than two small
   ones.
