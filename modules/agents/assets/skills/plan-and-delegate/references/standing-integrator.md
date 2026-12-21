# Standing integrator

One integrator lands a whole parallel batch, after every executor reported ([../SKILL.md](../SKILL.md) §4). It is the
only agent that merges shared files and builds the batch's tip, and it owns that batch until handoff or an authorized
push. The rules below are the ones refused or broken landings paid for.

## Rebuild a refused stack, never rewrite someone else's

A stack refused for conflicts or a moved trunk moves onto today's trunk:

```sh
jj log -r '((trunk()..<tip>)+ ~ (trunk()..<tip>)) | ((working_copies() ~ @) & (trunk()..<tip>))'  # empty: nothing sits on it
jj rebase -b <tip> -d 'trunk()'                    # nothing sits on it: rebase the originals
jj duplicate -r 'trunk()..<tip>' -d 'trunk()'      # something does: duplicate, then abandon the originals once landed
```

In a git repository, cherry-pick the executors' commits by id onto a fresh integration branch in your own worktree.

1. Never rewrite a revision outside the batch you were handed: no `jj rebase`, `jj describe`, `jj squash` or `jj abandon`
   on another workspace's revisions, and never a landed commit — not even for a one-line typo, which becomes a new
   revision on top. A history edit starts with `jj status` in your own workspace. A stack that another workspace holds as
   `@` or builds on counts as something sitting on it.
2. Fix the conflict on the stack you land. `jj log -r 'conflicts() & (trunk()..<tip>)'` is empty before handoff.
3. A duplicated stack leaves its originals behind: abandon them once the trunk holds each one (same patch or same tree),
   so no workspace shows a second copy of a landed change.
4. Report the tip by commit id. Never pass `--ignore-immutable`, and never resolve a tip through a bookmark or the latest
   copy of a change id: both move under you.

## Integrate only your own batch

1. When the repository has a merge queue, use its documented entry point and never replace another line's entry: ask the
   lead.
2. On a retry, paste the failed attempt's result lines verbatim. A summary is not actionable.

## Read the log before touching code

1. Read the assertion in the full log, not the summary; the failing test name is the entry point into the code.
2. Reproduce before fixing, and state a falsifiable cause. Run that one file twice for a suspected load flake: two passes
   mean retry once, a repeat failure is real.

## Fix at the cause, never loosen a test

1. No `.skip`, no deleted assertion, no widened expectation, no raised lint cap or size budget, no retry flag that hides
   a real failure. Those move the failure onto the trunk, where every helper then chases it.
2. A budget failure reports the number it measured and the host that measured it; the lead decides.
3. A flaky test is quarantined with an owner and a reason where the repository supports it — never deleted, never
   silently rerun.
4. **A red on the trunk is fixed or quarantined promptly**, with a regression test that fails before and passes after, or
   with a quarantine entry. A batch that still carries it is not green.

## Pool the heavy checks

1. The integrator runs the full typecheck, full test projects and end-to-end suites once for the batch, on the
   repository's CI or remote test host when it has one.
2. Run them one at a time on a shared machine: concurrent cold typechecks are how it runs out of memory mid-batch.
3. Name the host with every number you report.

## Stop every process you start, by PID

1. Record the PID of every server or watcher you start (`echo $!`) and stop that PID with `kill` (TERM, then KILL only
   after it ignores TERM). Never `pkill -f` or `killall`: the machine hosts other agents' work.
2. Bind a dev server or a scratch instance to a free port and its own scratch home, and remove only the scratch clone or
   worktree you created, never a shared one.
3. Name the PIDs you stopped in the final report; a process nobody claimed is a leak.
