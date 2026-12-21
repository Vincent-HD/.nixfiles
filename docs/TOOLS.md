# Tool guide

Start with the task below. The Nix modules define what each host installs. This guide
records when to reach for a tool and what would justify adding another one.

## What to use today

| Task | First choice | Where to look |
| --- | --- | --- |
| Find a terminal command or alias | Run `type -a <name>` in the active shell. | [Command-line module](../modules/command-line/default.nix) |
| Try a CLI once | Run `, <command>` with comma, or `nix shell nixpkgs#<package> -c <command>` when the package is known. | [Comma configuration](../modules/comma.nix) |
| Edit and check Nix | Use nil for editor diagnostics and nixfmt for formatting. Evaluate the affected hosts to catch module errors. | [Editor tools](../modules/coding/nix-tools.nix) and [validation commands](../INVESTIGATION_COMMANDS.md) |
| Investigate a build or configuration | Start with `nix eval` for option values. Use `rom` to follow a build and `nvd` to compare system closures. | [Investigation commands](../INVESTIGATION_COMMANDS.md) |
| Refresh pinned dependencies | Use `nix run .#update-pins` for upgrades. Use `-- --check` to check updater coverage and holds. | [Update guide](UPDATE_COMMANDS.md) |
| Patch package sources | Use `patches` with local diffs or `fetchpatch`. Use `overrideAttrs` to extend an existing derivation and preserve its previous patches. | [Gamescope example](../packages/gamescope-lanczos/default.nix) |
| Find an agent integration | Search the shared Executor catalog before adding an MCP server. Check registered skills for existing workflows. | [Agent skills](../modules/agents/skills.nix) |
| Find a local web UI | Open Service Hub. Keep API and MCP endpoints out of its registry. | [Service registry](../modules/dms/plugins/service-hub/services.json) |

## Nix CLI essentials

### Inspect and validate

Start with the changed file. Run these checks from the repository root, replacing
the example path as needed. All three leave the source untouched.

```bash
nixfmt --check modules/niri.nix
deadnix --fail modules/niri.nix
statix check --config checks/statix.toml modules/niri.nix
```

- **nixfmt** checks layout. Drop `--check` to format the file. Use `nix fmt -- --ci`
  for a repository-wide formatting check.
- **deadnix** flags unused bindings and arguments. **Statix** detects suspicious
  expressions and uses the repository's lint configuration.
- **nix eval** checks the affected host graph. Evaluate both hosts for shared code.
  Follow the [validation steps](../INVESTIGATION_COMMANDS.md#does-the-configuration-evaluate)
  for focused checks, build plans and closure comparisons.
- **rom** shows progress for long builds, e.g. `rom build .#gamescope-lanczos -- --no-link`.
  `nh` uses its own renderer, not rom. **nvd** compares the result with the active system.
- **nh** wraps host rebuilds. Reserve `nh os switch .#pc-fixe` and
  `nh darwin switch .#vincent-macbook-pro` for intentional activation on the corresponding host.

### Work with packages and environments

- **comma** finds a provider by command name, e.g. `, shellcheck --version`.
  Use `nix shell nixpkgs#shellcheck -c shellcheck --version` to select the provider explicitly.
- **direnv** loads project environments. Check `direnv status` when tools are missing.
  Review `.envrc` before granting trust with `direnv allow`. **nix-direnv** caches flake environments.
- **nurl** generates a fetcher from an upstream URL. For a whole derivation,
  try `nix run nixpkgs#nix-init -- -u https://github.com/owner/project` in a scratch directory.
  Adapt the result to the [package conventions](UPDATE_COMMANDS.md) before adding it.
- **jaq** filters JSON from `nix eval --json`. Use `rg` for text inside a pinned input
  and `fd` for file names. See [source tracing](../INVESTIGATION_COMMANDS.md#which-module-or-input-supplied-this-value).

## When to add a tool

1. Identify a recurring task and the limitation of the current approach. Try a CLI
   temporarily before adding it to a host.
2. Put permanent tools in the module that owns the workflow. Prefer nixpkgs.
   For a custom package, follow the [shared updater conventions](UPDATE_COMMANDS.md).
3. Add a row above when the choice needs explaining. Link to the owning configuration
   or procedure so versions, package lists and command recipes stay in one place.

## Candidates

Keep a candidate here only when there is a concrete reason to revisit it. Record the
upstream link, the current workaround and the trigger for a trial. Move it into the
table on adoption, or remove it when the need disappears.

### [Nix Patcher](https://github.com/Malix-Labs/Nix_Patcher) — deferred

**Revisit when** a pending upstream fix would otherwise require copying a NixOS,
Home Manager or nix-darwin module, or maintaining a fork of a flake input.
The existing Gamescope patches already fit the standard package workflow.

**Trial** the smallest affected module or flake with a pinned diff. Check relative
imports and evaluate the affected hosts with `--option allow-import-from-derivation false`
both before and after the patch to detect any new evaluation-time build dependency.
Record the upstream PR and remove the patch once the locked input includes the fix.
