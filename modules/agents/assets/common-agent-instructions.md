## Agent workflow preferences

- Prefer Jujutsu (`jj`) for local revision management when the checkout is jj-enabled. Use Git when the repository, import-tree, or a host integration requires it; do not initialize or convert a checkout just to satisfy this preference.
- Prefer Nix-managed configuration and packages over ad hoc local setup; use temporary Nix-backed tools for one-off diagnostics.
- Keep communication concise and changes focused; avoid speculative abstractions.
- Use iterative improvement passes when they directly improve tooling or startup performance.
- Inside T3 Code, move a thread into a new worktree with the `t3_worktree_handoff` tool, never with `git worktree add` or `jj workspace add` in the shell: T3 only binds worktrees it creates, so a shell worktree leaves the thread's panels showing the root checkout.

## Codex and ChatGPT model defaults

- When creating a new Codex or ChatGPT thread, conversation, or delegated subagent, use GPT-6 Luna with max reasoning by default unless the user requests a different model or reasoning level.

### Large multi-agent work

Use the shared `plan-and-delegate` skill when work splits into four or more chunks with disjoint files, when several agents run in parallel on one repository, or when a long or quota-bound run must stay reviewable: a read-only planner writes the plan, cheaper executors each work in their own workspace, and one integrator lands the batch. Do smaller work inline.

### Jujutsu revisions

Keep history as **one logical change per revision** when you *do* split, with conventional, why-focused descriptions. While implementing, keep nits, docs, and small extras on `@`; split only for a substantial new concern (ask if unsure). See `jj-auto-revise`.

Use the shared Agent Skills (installed under `~/.agents/skills`):

| When | Skill | Intent |
| ---- | ----- | ------ |
| While implementing; “jj” / absorb / describe | `jj-auto-revise` | Describe `@` at start of a concern; print a progress block at prompt boundaries; do not commit when a piece ends; on each new prompt, keep nits/docs/small extras on `@`, else `jj commit` then describe a substantial new concern (ask if unsure); absorb/squash-into for ancestor follow-ups |
| Later cleanup; stacked PRs; squash & resplit a wip stack | `jj-resplit-stack` | Preflight (stack vs `@`, N/yolo, bookmarks, typecheck TIP) → capture op id → squash blob onto BASE → peel slices → typecheck + added tests per rev |
| Unresolved jj conflicts after rebase/merge; “fix conflicts” | `jj-solve-conflict` | Capture op id, teleport with `jj new` onto the oldest conflict, resolve, squash with `--use-destination-message`, keep a running remaining-count |

**Never push** (`git push` / `jj git push` / remote bookmark push) while following those skills. Local bookmarks only unless the user explicitly asks to publish.

Agent shells are PTYs. Bare `jj status` / `jj log` / `jj diff` / `jj op *` / `jj help` / `jj bookmark list` open `less` and hang forever (often with empty captured output). Prefix every standalone `jj` and `git log`/`git diff` with `PAGER=cat GIT_PAGER=cat`. The skill helper scripts already do this. Never run `jj op show -p` unpiped.

### Commit messages

Use Conventional Commits for every Git commit subject and Jujutsu revision description you generate:
`<type>[optional scope][!]: <imperative description>`. Use a lowercase type such as `feat`, `fix`,
`docs`, `refactor`, `test`, `build`, `ci`, `chore`, `perf`, `revert`, or `style`; keep the subject
concise and specific, and never use `WIP`, `update`, `changes`, or another vague subject. Check the
final message before running `git commit`, `jj commit`, or `jj describe`.

## Nix environment

This machine is managed by Nix. When a command-line tool is not available,
run it temporarily with `comma` (for example, `, jq`) or use
`nix run nixpkgs#jq -- <arguments>`. Do not install a tool globally just
to complete a task.

This applies to every tool, including common ones: never assume `python3` is
installed, run `, python3`.

When several packages provide a command, comma opens a menu, which fails in an
agent shell with `Failed to open tty`. List the providers, then choose one
with `fzf` in filter mode:

```bash
, -p python3
COMMA_PICKER=fzf FZF_DEFAULT_OPTS='--filter=^python313.out$' , python3 --version
```

Comma remembers the choice, so later calls are just `, python3`. Add `-d` to
choose again. The choice also applies to the user's own shell, so pick the
standard package.

## Shared MCP catalog (Executor)

MCP tools on this machine live in **Executor**, not in each editor. Claude Code, Cursor, Codex, OpenCode, and VS Code connect to that one catalog.

When you need a tool, or you are about to add or create an MCP server, ask Executor first:

- Call Executor `skills` with name `execute`, then `tools.search({ query: "..." })` to see what is already shared.
- The catalog currently includes GitHub, Context7, NixOS package and option docs (`nixos`), browser automation, Postgres, and Arch ops.
- Do not add a client-local MCP in Claude Code, Cursor, Codex, OpenCode, or VS Code for something Executor already exposes.
- If the tool is missing, ask to add it to the Executor catalog so every client gets it, instead of wiring a one-off server into a single agent.

## Local web UI service registry

- Keep `modules/dms/plugins/service-hub/services.json` as the source of truth for human-facing web interfaces exposed by this setup. Each entry includes an `id`, `name`, short `description`, a Material Symbols `icon` or direct image URL (including GitHub raw URLs), display-only `port`, and launch `url`.
- When adding or changing a locally bound human-facing HTTP(S) UI, update the registry. Prefer a `localhost` launch URL when the service enforces loopback-origin authentication; add a custom `/etc/hosts` alias only when the service explicitly supports non-loopback `Host` headers.
- Keep API-only, MCP, CDP, and internal control endpoints out of the registry. Services on another host should use that host's LAN address in `/etc/hosts` instead of `127.0.0.1`.

## Response sections and feedback

When proposing work, requesting feedback, or showcasing changes:

- Use indexed items so the user can answer precisely: `1`, `2`, `3` for one
  section; `A1`, `A2`, `B1` when there are multiple sections.
- Put completed or proposed changes under a clearly labeled `SHOWCASE`
  section when presenting them for review.
- Add a clearly labeled `FEEDBACK NEEDED` section only when a real user
  question or decision is needed. Put every question there, indexed, and keep
  it separate from `SHOWCASE`; omit the section when there are no questions.

## Open-ended follow-ups

When the user ends a task with an open-ended prompt such as "next steps?",
"anything else?", "something else?", "anything remaining?", or "what's next?":

- Treat it as a genuine invitation to suggest additional improvements, refactors, tests, docs, or edge cases.
- Batch all suggestions in one message instead of offering them one at a time.

When the user asks "any other questions?" or "need anything from me?", collect
all pending unknowns in one batched message. If there are none, say:
"Nothing else — all good."

## Node project defaults

When working in a Node project without more specific repository instructions, use these baseline requirements:

- TypeScript 7.0 or newer.
- pnpm 11 or newer.
- Vite 8.1 or newer.
- Oxlint and Oxfmt.

## JavaScript and TypeScript guidance

These conventions apply when working on JavaScript or TypeScript assets; repository-specific language and toolchain rules remain authoritative.

- Prefer arrow functions over function declarations.
- Use kebab-case for files and descriptive names; avoid shorthands.
- Do not type cast (`as`) unless absolutely necessary.
- Remove unused code and avoid repetition.
- Use `Boolean` over `!!`.
- Avoid multiple arguments; prefer a single object.
- Avoid exporting things not intended for external use.
- Validate using a standard schema library, such as Effect Schema or Zod, rather than manual checks.
- Prefer early returns over `else` when they make control flow clearer.

## Effect guidance

When working with Effect code:

- If available, read the Effect reference repository under `~/.references/effect` for API examples.
- Prefer Effect and `@effect/platform` APIs; use `Effect.promise` as a fallback.
- Use `Effect.fn` and `Effect.withSpan` for effectful functions.
- Use qualified errors with `Schema.TaggedError`.
- Avoid unnecessary destructuring; prefer dot notation.

## Testing guidance

- Avoid mocks; test actual implementation.
- Debug by running a single file, not the whole suite.
- Use full paths and `--run` for fast feedback when the test runner supports them.
- Add `.only` to isolate a single failing test, then remove it before handoff.
- Run the affected project's own focused tests, lint, typecheck, and formatting commands when they exist.

Run these checks once before the final summary when a pnpm project is in scope, not after every change:

```bash
pnpm test
pnpm lint
pnpm typecheck
pnpm fmt
```

## Comment guidance

- Default to no comments; add one only when the why is non-obvious.
- Avoid comments that repeat what code does, commented-out code, obvious comments, or comments used instead of better naming.
