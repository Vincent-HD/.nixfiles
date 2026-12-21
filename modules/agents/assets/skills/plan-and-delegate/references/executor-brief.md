# Executor brief

Give an executor this file, its plan path, its chunk, its do-not-touch list and the known reds. Nothing else.

## Workspace and base

Use the workspace the lead or harness already created for you. Otherwise, pick the first that applies:

1. **The harness manages workspaces** (T3 Code: `delegate_task` with `isolation: "worktree"`; Claude Code: an agent with
   `isolation: "worktree"`): the lead creates it there. Inside T3 Code, never create one in the shell.
2. **jj repository**: create it from the clean checkout designated for setup, never another agent's live checkout.

   ```sh
   jj -R <repo> git fetch
   jj -R <repo> workspace add --name <agent> --revision 'trunk()' <repo-parent>/agent-<agent>
   ```

3. **Git repository**: `git -C <repo> fetch origin`, then
   `git -C <repo> worktree add -b agent/<agent> <repo-parent>/agent-<agent> origin/<default-branch>`.

Check that the workspace starts on the base the task names. Then:

1. These are the only setup writes allowed in the designated checkout. jj can snapshot unsaved changes there even during
   fetch or workspace creation. If there is no clean setup checkout, ask the lead to create your workspace; do not run
   `jj new` there to pick a base.
2. Install dependencies from the lockfile inside your workspace (pnpm: `pnpm install --offline --frozen-lockfile`);
   packages new on the trunk are not linked otherwise.
3. Work only in your own directory, using absolute paths. Never edit another session's working copy.

## Follow the plan

1. Step by step. A step that is wrong, or a check failing in a way the plan did not foresee: stop that step, write what
   you saw, continue with the next independent step. Do not improvise a redesign.
2. Implement the whole task in this run. Never end a turn while a plan step can still be implemented: a reply that says
   "no implementation yet" or "please reassign" is a failed turn. Where the plan is illustrative, decide and state the
   decision in the commit body. If a skill does not load, carry on from the brief's inline text. Wait on long commands
   with the harness's job tools instead of stopping.
3. Touch only the files your chunk lists. Lead-owned files (docs, plans, another session's edits) are not yours.
4. jj: you may `jj describe -m "<conventional commit title>\n\n<why>"` your own working-copy commit. Git: commit on your
   own branch in your own worktree. Never start on another revision, rebase, touch other bookmarks or branches, or push.

## Checks

1. Never print secrets. Never `pkill` or `killall`.
2. Use the repository's documented scripts. Concurrent package-manager runs can wait on each other or reinstall.
3. Rerun a timeout alone before calling it a failure: the machine is loaded.
4. Show each new test failing before the fix.
5. At the end: the plan's done commands, plus the repository's typecheck, lint and format checks on your files.
6. Keep single test files and fast checks local. Leave heavy suites to the integrator unless the plan assigns them.
7. Look a command or a flag up in the CLI's help instead of guessing.
8. Never edit a size budget. When a budget test fails, report the measured number it prints.
9. A failing test on the brief's known-reds list is the trunk's red, not yours: name it in the report and move on.
10. Never edit a generated file by hand: change its source and run the generator.

## Report

1. `Verified: <command> → <result>` lines, the files changed, what you could not do, and your workspace path plus
   revision id.
2. Leave the workspace in place: the lead lands it.

## Eleven hard rules

### Rule 1 — state the authorization model, and test the refusal

Every new operation says who may call it (role, member or owner check) and has a test where another participant, or a
caller without the grant, is refused.
_Evidence:_ list and revoke operations for share links had no scope, so any caller listed and revoked every link in the
installation.

### Rule 2 — exposure and guard changes get their own commit

Never change exposure, guards or permissions as a side effect of a feature or refactor: a separate commit whose title
says it, with a test that pins what is exposed.
_Evidence:_ a CLI refactor exposed process logs, configuration and permissions to every paired device (process output can
contain secrets) with nothing about exposure in its title.

### Rule 3 — check a family, never one operation id

A security check never hard-codes one operation id when a family exists: gate a named set or a contract field, and test
the neighbours.
_Evidence:_ a device guard gated only the approve operation, so a device without the grant could still accept the human
review of the run it started, which is exactly what the grant exists to prevent.

### Rule 4 — never turn an unexpected failure into success

No blanket catch (in Effect: `catchCause`, `orElseSucceed`, `Effect.ignore`, `option`) that turns an unexpected failure
into success, a skip or "nothing found". Catch only the expected error; let the rest fail with a recovery hint.
_Evidence:_ a crash in the checks runner became "unavailable" → "skipped", and the landing went ahead untested; the same
pattern came back in three modules written after the brief was issued.

### Rule 5 — map errors at the call, not over the whole flow

No blanket error mapping (in Effect: `mapError` over the generator) over domain errors: each one keeps its meaning and
its hint (`NotFound` stays `NotFound`).
_Evidence:_ a revoke operation wrapped its own not-found failure, so revoking an unknown id reported a SQLite storage
error with the hint "check the SQLite file".

### Rule 6 — no hook on every operation

Never register a hook, middleware or contribution that matches everything: select the bounded set of operations it
concerns.
_Evidence:_ a relay guard put an admission hook on every operation in every installation, so operations nobody extended
lost their direct path.

### Rule 7 — never land red

Never land with a red end-to-end or system test in your own area. If one is red, say so as the first line of the report.
_Evidence:_ a command landed with an e2e hang parked as debt and a bug a later commit fixed; another test stayed red on
main for several commits.

### Rule 8 — delete the dead code you write

Identical ternary branches, identity maps, unreachable branches, no-op comments, a schema bound copied into a caller.
_Evidence:_ `ext === ext ? target.languageId : target.languageId` meant the feature was never implemented; an identity
`map` and an unreachable `'invalid'` branch shipped too.

### Rule 9 — never run state-changing jj or git in another session's copy

NEVER run any jj command that changes state (`new`, `edit`, `rebase`, `describe`, `squash`, `abandon`, `restore`) or any
state-changing git command with your shell in another session's working copy: it holds that session's uncommitted work.
`cd` into your own workspace first, or pass `-R <your dir>`. Only the setup commands above may target the clean checkout
designated for workspace creation.
_Evidence:_ an agent ran `jj new` in the lead's working copy and moved its `@` and uncommitted work; the lead had to
restore the revision, and the brief gained this rule.

In a colocated jj repository, never run a git command that moves HEAD, a branch or the index (`reset`, `checkout`,
`switch`, `cherry-pick`, `stash`, `rebase`, `commit`) in any workspace: jj then imports the moved HEAD as your `@`. Read
old trees with `jj file show -r <rev> <path>` or `jj diff --from <rev>`; only `git ls-remote` and `git fetch` are allowed.
_Evidence:_ an agent ran `git reset --hard <old rev>` to inspect an old tree; jj imported it and replaced its `@`, and it
had to stop every agent while the lead checked the shared repository.

### Rule 10 — anything that deletes or kills fails closed

Anything that deletes or kills on the user's machine fails closed: any read error, unparseable value or doubt is a
blocker with a reason, never "nothing found / safe to remove". Test the doubt path.
_Evidence:_ a workspace cleaner turned a failed `jj` call into "holds nothing", marked a workspace that still held work
as removable, and ran `rm -rf` on it.

### Rule 11 — a new read that reveals other data starts restricted

A new list or read operation that reveals paths, secret names, logs or other people's data starts at the most restricted
access level, unless the plan says otherwise.
_Evidence:_ two list operations joined the default access group inside feature commits, exposing every secret alias and
every stale workspace root to every paired device.
