# Vibepollo package notes

Vibepollo is a Sunshine/Apollo fork. Upstream only supports its Linux host on Arch with KDE Plasma
(Hyprland is experimental). This package builds the host binary and web UI, and `modules/vibepollo.nix`
runs it as a user service in the Niri session with `capture=wlr`.

Every deviation from upstream is listed here. Upstream status was last checked on 2026-12-27 against
2.18.9 (packaged), 2.24.41 (prerelease), and `master` at `227cd5e`, plus all issues and pull requests.

## Checking whether a fix is still needed

Run the checks below from the root of the new release's source tree:

```bash
src=$(nix build --no-link --print-out-paths .#vibepollo.src) && cd "$src"
```

This is the unpatched source. When a fix is no longer needed, delete it, its comment, and its entry here.
A patch that no longer applies is not proof that upstream fixed the problem: run the check first.

### 1. `native-nvenc-wlroots.patch`

- **Symptom:** the encoder probe succeeds, then every stream ends without video and the log shows
  `NvEnc: native device creation failed`.
- **Cause:** `make_nvenc_encode_device` is implemented for KMS capture but not in `wlgrab.cpp`, so the
  base class returns null. The probe misses it because it uses a synthetic display.
- **Upstream:** unfixed and unreported.
- **Still needed if** this prints nothing: `grep make_nvenc_encode_device src/platform/linux/wlgrab.cpp`
- **Fallback:** drop the patch and add `encoder=nvenc_legacy` to `ExecStart` in `modules/vibepollo.nix`.
  It uses FFmpeg on the same NVENC hardware, but has no reference frame invalidation (packet loss
  recovery without a keyframe) and fewer quality options.

### 2. `nixos-wrapper-capabilities.patch`

- **Symptom:** the host exits at startup with `verifying the exact entry capability set`.
- **Cause:** upstream expects capabilities in the permitted set only. NixOS `security.wrappers` passes
  them through the ambient set, which also makes them effective and inheritable. The patch clears those
  two sets before the comparison; the permitted set must still match exactly.
- **Upstream:** unfixed and unreported.
- **Still needed if** the function containing this check still compares `original` without first clearing
  `CAP_EFFECTIVE` and `CAP_INHERITABLE`:
  `grep -B25 'verifying the exact entry capability set' src/platform/linux/capability_sanitizer.h`

### 3. `pyrowave-without-truehdr.patch`

- **Symptom:** compilation fails in `src/video.cpp` when `SUNSHINE_ENABLE_NV_TRUEHDR` is off.
- **Upstream:** fixed in 2.24.41, not in `master` at `227cd5e`.
- **Still needed if** an `rtx_hdr_active` use near the last match is not inside
  `#ifdef SUNSHINE_ENABLE_NV_TRUEHDR`: `grep -n -B4 synthesize_rtx_hdr_metadata src/video.cpp`

### 4. Virtual gamepad udev rules (`sed` in `installPhase`)

- **Symptom:** games cannot open the emulated gamepads (permission denied).
- **Cause:** the rules match pads named `Sunshine ...`, but the host creates them as `Apollo ...`.
- **Upstream:** unfixed and unreported.
- **Still needed if** this finds a match: `grep '"Sunshine ' src_assets/linux/misc/60-sunshine.rules`
- This `sed` fails silently, so also confirm the names the host uses: `grep -rn '(virtual)' src/platform/linux`

### 5. NVML path (`substituteInPlace` in `postPatch`)

- **Symptom:** no NVIDIA GPU statistics in the web UI.
- **Cause:** upstream only searches FHS library directories. This is permanent unless upstream loads the
  library by bare name: `grep libnvidia-ml src/platform/linux/host_stats.cpp`

### 6. `NIX_LDFLAGS = "-lz"`

- **Symptom:** linking fails with undefined zlib symbols such as `deflate`.
- **Cause:** upstream uses zlib without linking it; it normally arrives through dependencies disabled here.
- **Still needed if** the package fails to link without it.

The remaining `postPatch` steps (web UI, packaging, and Boost) adapt the build to Nix and are not upstream bugs.

## Known limitations

- The global frame limiter logs a warning and does nothing: it calls
  `/usr/libexec/vibeshine/vibepollo-steam-launch`, which this package does not build.
- wlroots capture cannot produce HDR, and neither Linux NVENC backend supports YUV 4:4:4 in 2.18.9.
- PyroWave may fail with wlroots capture. It is untested here; see upstream
  [#882](https://github.com/Nonary/Vibepollo/issues/882) and
  [#887](https://github.com/Nonary/Vibepollo/pull/887).

## Mouse stuck on the right side of the screen

- **Symptom:** with absolute mouse input, the pointer cannot reach the left part of the streamed screen.
- **Cause:** the enabled outputs do not start at `x=0`. Vibepollo scales coordinates over a desktop measured
  from 0, while Niri spreads them over the enabled outputs only. With just the NanoKVM screen on at `x=5360`,
  the pointer stayed in the rightmost 26%. Sunshine had the same symptom.
- **Check:** `niri msg outputs`; the leftmost enabled output must be at `0, 0`.
- **Fix:** set `HDMI-A-1` to `x=0` in the DMS display profile `sunshine`, stored outside this repository in
  `~/.config/DankMaterialShell/monitors.json`, then run `dms ipc call outputs setProfile sunshine`.
  Reconnect the client afterwards.

## Testing an update

A successful build and encoder probe do not prove that streaming works (see fix 1). Start a stream from
a Moonlight client, then check the service log:

```bash
journalctl --user -u vibepollo -n 200 | grep -E 'Linux encoder dimensions|Encode loop|native device'
```

Expect `encoder=nvenc` and, at debug log level, an `Encode loop` line whose `encoded` count grows by about
the stream's frame rate every second.

On 2026-12-27, 2.18.9 with these patches passed at 1080p60 on an RTX 3080 Ti: HEVC and H.264 each encoded
602 frames in 10 seconds, and a received HEVC frame matched a desktop screenshot (SSIM 0.985). That run
used a local test client and a simulated capability wrapper. Audio, gamepads, NVML statistics, and the
installed service were not tested.
