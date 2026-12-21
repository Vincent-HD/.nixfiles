# Investigation commands

Run from the flake root. Start with the smallest check that answers the question.
See the [tool guide](docs/TOOLS.md) for tool selection and the [update guide](docs/UPDATE_COMMANDS.md)
for package versions, hashes and holds.

- [Does the configuration evaluate?](#does-the-configuration-evaluate)
- [Which module or input supplied this value?](#which-module-or-input-supplied-this-value)
- [What will Home Manager install?](#what-will-home-manager-install)
- [Why does a package fail to build?](#why-does-a-package-fail-to-build)
- [What differs on the running host?](#what-differs-on-the-running-host)

Set these once per shell. The Home Manager examples target the Linux host.

```bash
linux=.#nixosConfigurations.pc-fixe
darwin=.#darwinConfigurations.vincent-macbook-pro
hm="$linux.config.home-manager.users.$(nix eval --raw .#username)"
system=$(nix eval --impure --raw --expr builtins.currentSystem)
```

If the CLI reports a disabled feature, prefix the affected command with
`NIX_CONFIG='extra-experimental-features = nix-command flakes dynamic-derivations'`.
For evaluation cache contention, retry with `--no-eval-cache`.

## Does the configuration evaluate?

Check the affected host, or both for shared code. If a new module is missing,
check whether Git tracks it. The local Git flake omits untracked files.

```bash
git status --short
nix eval --raw "$linux.config.system.build.toplevel.drvPath"
nix eval --raw "$darwin.system"
```

Use a focused check first. Run the broader checks for changes across the flake.
Add `--show-trace` to a failing evaluation to locate the originating expression.

```bash
nix eval --json ".#checks.$system" --apply builtins.attrNames
nix build --no-link ".#checks.$system.statix"
nix flake check --no-build
nix flake check
```

On the target platform, inspect the build plan before realizing the system.
These commands leave the active generation alone.

```bash
target="$linux.config.system.build.toplevel"  # On macOS use "$darwin.system"
nix build --dry-run "$target"
next=$(nix build --no-link --print-out-paths "$target") &&
  nvd diff /run/current-system "$next"
```

## Which module or input supplied this value?

Compare the merged option with its definition sites. For complex values,
select just the file names to avoid serializing functions or entire package sets.

```bash
option=services.pipewire.enable
nix eval --json "$linux.config.$option"
nix eval --json "$linux.options.$option.definitionsWithLocations" \
  --apply 'builtins.map (definition: definition.file)'
```

Inspect the locked upstream source when an option or default is unclear.
Replace `home-manager` with the input name from flake.nix.

```bash
source_dir=$(nix eval --impure --raw --expr \
  '(builtins.getFlake (toString ./.)).inputs.home-manager.outPath')
rg -n 'activationPackage' "$source_dir/modules"
```

## What will Home Manager install?

Find the selected packages and repeated names. Multiple variants can share a name.
Compare with `$linux.config.environment.systemPackages` for system-wide installs.

```bash
nix eval --json "$hm.home.packages" --apply 'builtins.map (p: p.name)' |
  jaq -r '.[]' | sort | uniq -c | sort -rn
nix eval --raw "$hm.programs.zsh.initContent" | zsh -n
```

Read inline files via `.text`. For a generated `.source`, build it first.
Evaluation alone can return a store path that does not exist yet.

```bash
nix eval --raw "$hm.xdg.configFile.\"niri/config.kdl\".text"
nix eval --json "$hm.xdg.configFile" --apply builtins.attrNames
file='example/config.json'  # Choose a generated entry from the list
nix build --no-link --print-out-paths "$hm.xdg.configFile.\"$file\".source"
```

Build the activation package to inspect launchers and managed files together.
Validate Niri with its sibling includes in place.

```bash
generation=$(nix build --no-link --print-out-paths "$hm.home.activationPackage") &&
  niri validate -c "$generation/home-files/.config/niri/config.kdl"
rg '^Exec=' "$generation/home-path/share/applications" -g '*.desktop'
```

## Why does a package fail to build?

Check the selected version and source before debugging a patch. For a nixpkgs
package as configured on Linux, use e.g. `pkg="$linux.pkgs.hello"` instead.

```bash
pkg=".#packages.$system.gamescope-lanczos"
nix eval --raw "$pkg.version"
nix eval --raw "$pkg.src.outPath"
nix derivation show "$pkg" | jaq '.derivations[] | {outputs, dependencies: (.inputs.drvs | keys)}'
nix build --no-link --print-out-paths -L "$pkg"
```

For a dependency failure, use the failing derivation path from the error in
`nix log`. For a hash mismatch, compare the pinned revision and output hash before
running the [package updater](docs/UPDATE_COMMANDS.md).

```bash
nix log "$pkg"
nix eval --raw "$pkg.src.rev"  # For revision-based sources
nix derivation show "$pkg.src" | jaq '.derivations[].outputs.out'
```

## What differs on the running host?

### NVIDIA video decoding in Electron

Check driver support, then sample the decoder during playback. Identify the
application by its GPU process's user data directory. Graphics activity alone
does not establish hardware decoding.

```bash
vainfo --display drm --device /dev/dri/renderD128
ps -eo pid,args | grep '[t]ype=gpu-process' | grep -oE '^[ ]*[0-9]+|--(user-data-dir|enable-features)=[^ ]+'
nvidia-smi pmon -s u -c 10
```

If the driver works in the shell, trace a fresh launch with an isolated profile.
Check for a successful open after any missing library paths.

```bash
profile=$(mktemp -d)
strace -f -e openat -o "$profile/opens" "$app" --user-data-dir="$profile" --enable-logging=stderr
grep -E 'libva(-drm)?\.so|_drv_video\.so|libnvcuvid\.so' "$profile/opens"
```

On pc-fixe, Equibop 3.3.4 uses Electron 45.3.4. A local WebRTC loopback
with its Linux decode flags reproduced Chromium's [NVIDIA device exclusion](https://github.com/chromium/chromium/blob/156.0.8078.100/media/gpu/vaapi/vaapi_wrapper.cc#L130).
Enabling `VaapiOnNvidiaGPUs` alone exposed a second problem. Electron could
not load `libva.so.2`. Adding the library directory from `pkgs.libva` to the
test process's `LD_LIBRARY_PATH` alongside that flag switched VP9 from
`libvpx` to `ExternalDecoder (VaapiVideoDecoder)`. H.264, VP8 and AV1 also
reported hardware decoding. Check inbound WebRTC stats for
`decoderImplementation` and `powerEfficientDecoder` during a real call.
The global Electron video decode status reported enabled even with software VP9.

Test reception with a separate sender and compare the rendered colors with
the source. Check the inbound RTP report’s `codecId` against the codec report’s
`mimeType`. An empty codec preference list restores defaults.
For capture, wait for the first video frame before stopping the tracks.
Obtaining a track alone does not confirm the portal selection succeeded.

### Linux services and generations

Compare the loaded unit, its drop-ins and this boot's logs. Omit `--user` for
a system service. Different booted and current paths can explain a kernel mismatch.

```bash
unit=pipewire.service
systemctl --user cat "$unit"
systemctl --user status "$unit" --no-pager
journalctl --user -b -u "$unit" -n 80 --no-pager
readlink -f /run/booted-system /run/current-system
journalctl -b -u nix-daemon.service -n 80 --no-pager
```

### Niri, DMS and audio

For slow logins, compare user service durations with the boot timeline. Overlapping
waits can reflect the same portal timeout.

```bash
systemd-analyze --user blame | head -20
journalctl --user -b -o short-monotonic -u niri.service -u dms.service -u "xdg-desktop-portal*" --no-pager
systemctl --user show-environment | grep -E "^(GDK_DEBUG|GTK_USE_PORTAL|XDG_CURRENT_DESKTOP)="
```

Check live window IDs and outputs before editing rules. DMS widget visibility
depends on the focused screen. Use `wpctl` to check the selected audio devices.

```bash
niri validate
niri msg --json windows | jaq '.[] | {app_id, title, workspace_id}'
niri msg outputs
dms ipc call widget list
wpctl status
```

### macOS LaunchAgents

Compare the installed plist with the job loaded into the user's GUI session.

```bash
label='com.example.agent'  # Replace with the LaunchAgent label
plutil -p "$HOME/Library/LaunchAgents/$label.plist"
launchctl print "gui/$(id -u)/$label"
```
