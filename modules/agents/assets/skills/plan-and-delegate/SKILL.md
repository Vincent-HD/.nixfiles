---
name: plan-and-delegate
description: Run large multi-agent work as a planner→executor pipeline — a read-only planner writes a mechanical plan under ~250 lines with failing-first tests and disjoint file chunks, a cheaper executor carries it out in its own workspace, and a lead lands the batch through one integrator and a fixed checklist. Use when the work spans more than three disjoint chunks, when several agents run in parallel against one repository, or when an overnight or quota-bound run must stay reviewable.
---

# Plan and delegate

Multi-agent work fails in two places: the plan leaves a decision to the executor, and the batch lands without one
consistent check. The rules below come from real parallel runs and audits of their results.

The user's and repository's instructions win over this skill on models, tools, workspaces and publishing. This skill
does not authorize a push. If you are yourself a delegated child, do your chunk; do not start another pipeline.

## When it is worth it

1. Four or more independent chunks with disjoint files: one planner, one executor per chunk, one lead.
2. Overnight or quota-bound runs where the expensive model plans and a cheap model executes.
3. Not for one file, one test or one review question: do it inline.

## 1. Planner (read-only, strongest model)

Read `AGENTS.md` and the relevant existing plan first. The planner writes only its plan file: no jj or git writes, no
installs, no kills, no edits to the working copy. Base everything on the remote trunk; another session's uncommitted
edits in a shared working copy are not your code. Measure the root cause before planning it: commands and numbers in the
goal, not a guess.

The plan must make the executor's job mechanical. File layout: [references/planner-brief.md](references/planner-brief.md).

1. Goal and measured evidence in 3–5 lines.
2. Ordered steps; each names exact files (and symbol or line anchor), the exact change, and the command whose output says
   pass/fail. Many small steps beat one big one.
3. Every behavior change: the test that fails before and passes after, and how to show the "before" failure.
4. Files the executor must not touch (another session's edits, other chunks' files, lead-owned docs).
5. Done criteria: exact commands and their expected output.
6. Traps found while planning (timeouts under load, script-runner quirks, short default test timeouts).
7. Chunks: split only when two executors can run without touching the same file; name which chunk goes to whom.
8. Every new operation states its authorization model (who may read or change which rows) and its denial test.

Keep it under ~250 lines. Reply with a short summary and the plan path.

## 2. Executors (cheap model)

Eleven hard rules, each carrying the audit defect that motivated it: [references/executor-brief.md](references/executor-brief.md).
Load them into every executor prompt; a rule the executor cannot read is a rule it will break on new code.

1. Follow the plan step by step. A wrong step or an unforeseen failure: record what you saw, skip it, continue with the
   next independent step. Never improvise a redesign.
2. One-file fixes are a different model tier than plan chunks: a small model stopped early on 5 of 7 chunks, and was
   fine on single-file work. Do not hand a cheap model a refactor it has already refused.
3. **Model tiers.** Use the models the user's instructions name. Give a cheap executor narrow, fully specified orders.
   When it is stuck (conflicts, a red check, a rebase onto a moved trunk, or two failed tries), escalate to a stronger
   model, never to another cheap one. If the needed model is unavailable, say so instead of switching silently.
4. **Design and UX decisions get a Claude review.** GPT models are weaker at UI design. A plan or order that changes the
   design (layout, styling, visual language) or makes a significant UX decision (a new flow, a new interaction model,
   moving where things live) is reviewed by a Claude model before dispatch, and its landed result gets a Claude review
   with desktop and phone screenshots. Small UI additions on existing patterns (a button, a field, a row) need none.
5. **Decisions nobody made do not stall the run.** When a plan step needs a product, UX or default-value choice the user
   did not make, look at how good comparable tools solve it, get an independent second opinion when the choice is
   significant, pick one, and report it for a veto. Only outward-facing, destructive, money or user-taste calls block on
   the user.
6. **Depth over breadth.** Run few orders at a time and finish them well; do not open new batches while started ones are
   still landing or failing.

## 3. Workspaces (one per agent)

1. Give each executor its own workspace on the remote trunk, through the harness when it manages workspaces. The
   [executor brief](references/executor-brief.md#workspace-and-base) has the options and exact commands. Never target a
   live agent checkout: jj can snapshot it while fetching or adding a workspace.
2. Install dependencies from the lockfile inside the new workspace: packages that are new on the trunk are not linked
   otherwise. Reinstall whenever the base moves.
3. Work only in your own directory, by absolute path.
4. **Never run a state-changing jj command (`new`, `edit`, `rebase`, `describe`, `squash`, `abandon`, `restore`) or git
   command with your shell in another session's working copy.** One agent did, and moved that session's `@` and
   uncommitted work. `cd` into your workspace first, or pass `-R <your dir>`.
5. You may describe your own workspace commit. Never touch bookmarks, rebase another revision, push, `pkill` or
   `killall`.

## 4. Parallel batches: one integrator

When chunks touch the same module or shared files, the lead runs a single integrator over the whole batch, after every
chunk reports. Never let each executor merge its own copies of a shared file.

1. Regenerate generated output from its source; never hand-merge a generated file.
2. Keep both sides of a shared file when the sides are independent hunks; resolve only real edits.
3. Check `jj log -r 'conflicts()'` (git: `git diff --name-only --diff-filter=U`) after any rebase or integration commit.

The integrator's own rules — rebuild a refused stack, integrate only your own batch, read the failing log, fix at the
cause, keep the trunk green, pool the heavy checks, stop the processes you started:
[references/standing-integrator.md](references/standing-integrator.md).

### Burst mode: many small slices, cheap executors, one integrator

1. **When.** More than four small, independent slices whose exact files are disjoint, a cheap route for the executors
   and one strong route for the integrator. Not for one file, one decision, or work that needs a design review first.
2. **Manifest.** [burst/manifest.example.json](burst/manifest.example.json): `id`, `title`, `expectedBase`, and per slice
   `{ id, title, touchset, acceptance, precheck }`. Touchsets are exact files. Before an executor starts, the lead
   refuses overlap, globs, directories and an empty precheck.
3. **Waves.** Split the slices into waves within the session's live-child cap: one executor per slice, no wave before the
   previous one reported.
4. **Hold.** A repo-wide change (rename, respell, generated-file regeneration) rewrites every touched line: do not start
   a burst while one is in flight. If the trunk moved past `expectedBase`, replan first.
5. **Executors.** Own workspace on `expectedBase`, describe the change first, then run the slice's precheck (format and
   lint on its files plus its own tests), one commit. Report the commit id and the precheck output. No push, no full
   typecheck: that is pooled for the integrator.
6. **Integrator.** Dedupe by slice id and patch, rebase onto the trunk, read every precheck result, fix at the cause, run
   the pooled typecheck, lint and full selected tests, then hand over one stack. A slice whose precheck is missing or red
   is held, never landed on trust.
7. **Tally.** Report each slice as AS-IS / FIX / DROP with its reason. A slice reads landed only when it is verified on
   the target branch.

## 5. Landing

The lead runs one checklist per landing, not per commit: [references/landing-checklist.md](references/landing-checklist.md).
Focused tests first; the batch's full set once, before handoff or push. Never push without authorization.

## 6. Audit every ~40 landed commits

A read-only audit by the strongest model over the landed range (`<base>::trunk()`), in its own workspace.

1. Grade sampled commits, name the top defects with `path:line`, and check rule by rule whether the brief was followed.
2. The finding that matters: executors follow a rule when it is named for the module they touch, and do not carry it to
   new code. Repeat the rule in the next brief; do not assume the previous brief taught it.
3. Fix the defects in a separate commit whose title says what class it fixes, with a regression test that can fail.

## 7. Quota

1. Keep the expensive planner lean: plan, do not implement.
2. Watch the month and week budget; when the executor's provider is near empty, settle the fallback before a chunk
   starts, not in the middle.
3. A chunk that cannot finish is handed back with its plan path and what stopped it, never silently abandoned.
4. Quality of the plan decides the result more than the model that executes a chunk.
5. A model refused by the harness's configuration is a settings gate, not a provider outage: check the allowed models
   before calling it unavailable.
6. When several accounts or providers are authorized, spread a batch over them up front: helpers sharing one account all
   stop together when its window empties. Never copy a rotating login between machines; the refresh race logs both out.
7. Stale or missing quota readings are "quota unknown", never capacity.
8. **An exhausted account.** Do not start a chunk on it and do not retry into it. Note the reset time and use the
   fallback the user allowed, with the plan path and what is done. Resume a helper that stopped mid-chunk; do not restart
   it from scratch.

## 8. Failed checks at landing

1. Read the verdict, then the assertion in the full log, before touching code. Run that one file alone twice. Passes
   2/2 → load flake, retry once. Fails → real, fix it.
2. Name the machine behind every measurement. Font widths, `tar`, `PATH` and bundle sizes differ between macOS and Linux,
   so a layout check or size budget can pass on one and fail on the other.
3. A test that reloads a page waits for its pending save first.
4. Stale generated output is a common failure: regenerate and rerun its checks before landing.
5. Fix a stack-caused failure in the revision that caused it, unless another workspace builds on that revision: then a
   tip revision.

## 9. Long autonomous runs

1. Save each user round as a brief file with its images before dispatching; a helper reads the brief, not the chat.
2. Rewriting a goal: keep every standing clause. Dropping "when the queue is empty, keep going" ended one night
   3.5 h early. A goal that should never end at an empty queue says so and completes only when the user says stop.
3. Respect the session's child cap and the machine's load. Helpers run single test files; a "related tests" command can
   spill into hundreds of files.
4. Decide the small things yourself and report them; ask only what inspection cannot answer.
5. Concurrent ref writers (a branch cleanup) can hold git's `packed-refs.lock`: check every `jj` exit before
   forgetting a workspace, or its unsaved description is lost.
6. Never run `jj op restore`, `jj op undo` or `jj undo` in a repository shared by several workspaces, even when another
   jj skill suggests it: the op log is shared, so it rewinds every agent's work since that operation. Undo your own
   change on single revisions instead (`jj abandon`, `jj restore --from`, `jj duplicate`, `jj rebase`), and recover a
   lost revision by id from `jj op log` / `jj evolog`.
7. Check disk as well as session capacity. Reclaim only confirmed orphaned work, and preserve dirty work first.

## 10. Red trunk and helper lifecycle

1. **Known reds.** Before dispatching a batch, run the relevant tests on the clean trunk and copy the failures into the
   brief, with the commit they were seen on. A helper that hits one names it and moves on; it never spends its run fixing
   a red it did not cause. Refresh the list when the trunk moves.
2. **The lead owns the red trunk.** Fix it with a regression test, or quarantine it with an owner and a reason where the
   repository supports that. A flake that passes alone is still recorded, never silently ignored.
3. **Never clean a workspace whose helper may still be resumed.** Forget and remove it only when the helper is inactive
   and its result is collected or abandoned on purpose; a resumed helper with a deleted workspace loses its uncommitted
   work and writes into nothing.
4. **Land from revision ids, never bookmarks.** Bookmarks move under you (editor extensions, other workspaces). Pin the
   tip by commit id; after a git rebase, one change id can resolve to someone else's copy.
5. **A fixer never moves a branch it did not create.** It builds on the pinned tip and adds commits on top or on its own
   branch; the lead integrates the result.
6. **Read every result when its notice arrives** and act on it in that turn (land, re-dispatch, record), never "later".
   Every recap lists the unlanded tips: workspace, revision id, what blocks each.
7. **A landed commit is never rewritten.** Never pass `--ignore-immutable`; a fix to something on the trunk is a new
   revision on top, even a one-line typo.
8. **Mark the plan row with the landing.** A row left `open` sends the next helper to build it again.
9. **Helpers never edit size budgets.** They report the measured number; the lead decides from the integrated build.
