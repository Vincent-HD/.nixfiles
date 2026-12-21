# Dorion vs RustCord vs Serein on NixOS, Niri and NVIDIA

**Research checked: 2026-12-21 (UTC).** This compares upstream documentation, source, release notes, and selected relevant GitHub issues for an x86_64 NixOS user on Niri/Wayland with an RTX 3080 Ti, who mainly watches Discord streams and uses Equicord. It is not a benchmark, and no configuration was changed.

## Executive summary

- **Dorion is the closest fit if Equicord is a requirement.** Its README explicitly lists optional Equicord support and browser-compatible plugins. Upstream v7.1.0 is a CEF build and includes the Linux H.264 negotiation fix from #559. The Nixpkgs `nixos-unstable` package definition checked here is still v6.13.2 and builds against WebKitGTK, so `nix-shell -p dorion` does not currently mean “upstream v7.1.0 with the v7 CEF path.” Dorion also has no upstream guarantee of NVDEC on Linux.
- **Serein has the most explicit Linux stream-receive media path.** Its Rust/GStreamer receiver can negotiate H.264, HEVC and (Linux-only receive) AV1, and its documentation says stream/camera video retain hardware decoding when the required decoder and driver are available. An owner-run Linux AV1 1440p60 playback check is documented. This is stronger evidence for stream reception than a generic “GPU accelerated” claim, but it does not prove performance or interoperability on this RTX 3080 Ti. Serein has no documented Equicord compatibility; the EquicordPlus work found during this review is an open draft PR.
- **RustCord is the clearest native middle ground, with a specific receiving-video limitation on Linux.** It is a Rust client with a native UI and a WebKitGTK login page. Its incoming Go Live implementation is H.264-only; the code uses Windows Media Foundation/DXVA there, and OpenH264 software decode on Linux. Linux is explicitly experimental and the client runs through XWayland on Wayland. It has a real hand-ported Vencord plugin library, but not Equicord plugin loading.
- **For this user I would try Dorion v7.1.0 first only if Equicord must keep working.** Confirm the installed build is actually v7/CEF; the Nixpkgs package snapshot checked is older. If native stream playback and an auditable hardware-decoder path matter more than Equicord, Serein is the more interesting test candidate, but it is a nightly with explicit live-compatibility and Niri capture caveats. RustCord is a reasonable native alternative if XWayland and software H.264 receive are acceptable.

## Evidence labels and what is being compared

The statements below distinguish four kinds of evidence:

| Label | Meaning |
| --- | --- |
| **Documented / in code** | The upstream README, docs, or current source describes or implements it. This does not by itself prove it works on the target machine. |
| **Shipped fix** | A release or merged change names the fix and its version/date. |
| **User report** | A GitHub reporter describes a symptom. Treat it as a lead unless maintainers reproduce or confirm it. |
| **Unverified** | Upstream explicitly says a live test, platform path, or compatibility claim has not been validated. |

For video, keep these operations separate:

1. **Capture** reads the sender’s screen or camera.
2. **Encode** compresses the sender’s video, potentially with NVENC.
3. **Receive/decode** decompresses someone else’s stream, potentially with NVDEC.
4. **Colour conversion and presentation** move decoded pixels to the client renderer and display. GPU-rendered UI or GPU colour conversion does not prove NVDEC was used, and sender-side NVENC says nothing about receiving a stream.

The RTX 3080 Ti has NVIDIA’s fifth-generation decoder. NVIDIA documents AV1 decode for the RTX 30 series and lists H.264, HEVC, VP8, VP9, MPEG-2 and VC-1 for the fifth-generation decoder. This establishes that the GPU has relevant decode capability, not that any Discord client selects it. [NVIDIA RTX 3080/3080 Ti specifications](https://www.nvidia.com/en-us/geforce/graphics-cards/30-series/rtx-3080-3080ti/), [NVIDIA RTX 30 series codec clarification](https://www.nvidia.com/en-us/geforce/news/rtx-30-series-community-qa/).

No comparable performance test was found for these three clients on NixOS + Niri + RTX 3080 Ti. RustCord’s README benchmark is from Windows and an older build; Serein’s README table is a macOS comparison. Neither is used to rank this setup. [RustCord benchmark scope](https://github.com/VRonGitHub/RustCord/blob/main/README.md), [Serein performance findings](https://github.com/ViceVerse-cz/Serein/blob/main/docs/performance-findings.md).

## Comparison at a glance

| Area | Dorion | RustCord | Serein |
| --- | --- | --- | --- |
| **UI/runtime** | Rust/Tauri shell around Discord’s web app. Upstream v7 Linux uses CEF. Older v6 packaging uses WebKitGTK. | Native Rust client; WebKitGTK 4.1 is needed for login. | Native Rust + egui/wgpu client; native login WebView is ephemeral. |
| **Niri / Wayland** | No current upstream Niri guarantee. Linux H.264 issue was reported on Hyprland under XWayland. | Linux is marked experimental; explicitly runs through XWayland on Wayland. | Native Wayland-oriented design and portal capture path. Niri’s sender-side PipeWire negotiation had a recent fix, but live Niri capture remains unverified. |
| **Receiving video** | CEF/Chromium media path; the project does not document a Linux NVDEC guarantee. v7.1.0 fixes an H.264 codec-rewrite problem. | H.264 only. Windows can use DXVA; Linux uses OpenH264 software decode. | H.264/HEVC and Linux receive-only AV1 through GStreamer; native hardware decoder may be chosen if installed and ranked. Upstream has an owner-run 1440p60 AV1 test, not a 3080 Ti/Niri test. |
| **Outgoing video** | Web client / CEF path; the checked docs do not state a supported Linux NVENC pipeline. | Linux PipeWire/GStreamer capture; NVIDIA NVENC when the GStreamer encoder plugins are installed, otherwise CPU. | Linux portal/PipeWire/GStreamer, NVENC/VA-API/software attempts; native Niri capture validation is pending. |
| **Equicord** | Explicit optional Equicord support; use browser-compatible plugins. | No Equicord runtime. Rencord manually ports selected Vencord plugins. | No Equicord runtime. A draft PR proposes safe EquicordPlus coverage; it is not shipped compatibility. |
| **NixOS route** | README points to `nix-shell -p dorion`, but the Nixpkgs package snapshot checked is v6.13.2, not upstream v7.1.0. | Maintainer-owned flake builds x86_64-linux and aarch64-linux. | Maintainer-owned flake exposes `serein` for x86_64-linux and aarch64-darwin. |
| **Release state checked** | v7.1.0, released 2026-12-11. | v0.4.52 latest stable, released 2026-12-21; v0.4.53-beta.1 is a prerelease from later that day. | v1.0.0-nightly.20261219.137, prerelease from 2026-12-19. |

## Dorion

### Architecture and Equicord

Dorion’s current v7 Linux build uses CEF inside a Tauri application. The README documents a CEF fetch/build path and options for linking system CEF on NixOS; it also warns that the system CEF version must match the pinned `cef-dll-sys` version. This is materially different from the v6 Nixpkgs package discussed below. [Dorion shared-CEF build notes](https://github.com/SpikeHD/Dorion/blob/main/README.md#shared-cef).

The project’s README lists optional Vencord/Equicord support and says externally supplied plugins should be browser-compatible. That is the strongest direct compatibility match for a user already invested in Equicord. It is not a promise that every Equicord plugin works: browser-only variants and APIs matter, and plugins run inside a web-client environment. Shelter is also included. [Dorion features and plugin notes](https://github.com/SpikeHD/Dorion/blob/main/README.md#features).

### Stream reception, voice and DAVE

Dorion keeps Discord’s web-client media stack inside CEF rather than implementing a native receiver. This is likely to follow browser-client behavior more closely for voice, but the upstream README does not document its DAVE handling or a Linux hardware-decoding contract in enough detail to claim a specific NVDEC path. CEF’s GPU compositor and the ability to negotiate H.264 are not evidence that video frames are decoded by NVDEC.

The important recent issue is Linux H.264 negotiation:

- **#551, opened 2026-11-26; closed 2026-12-09 as completed in #559.** A reporter on NixOS 26.11, Linux 7.3.1 and Hyprland/XWayland described Error 2012 when a stream could not use VP8. The maintainer pointed to allowing H.264 when the browser supports it. [Issue #551](https://github.com/SpikeHD/Dorion/issues/551).
- **#559 shipped in v7.1.0 on 2026-12-11.** The PR title is “only rewrite H264 to VP8 when CEF can't encode it”; the release notes list the video codec rewrite fix. This restores codec negotiation when CEF reports H.264 capability. It does **not** establish NVDEC usage or a general fix for every Error 2012 case. [PR #559](https://github.com/SpikeHD/Dorion/pull/559), [v7.1.0 release](https://github.com/SpikeHD/Dorion/releases/tag/v7.1.0).

Two still-open reports are useful signals, but not evidence of a general defect on Niri:

- **#546, opened 2026-11-16 and open when checked 2026-12-21**, reports Error 2012 for more than one remote camera. The reporter described Windows 11 and v7.0.1; a plugin workaround was mentioned without a confirmed root cause. This concerns multiple cameras on Windows, not a confirmed Linux screen-share reception failure. [Issue #546](https://github.com/SpikeHD/Dorion/issues/546).
- **#447, opened 2026-03-08 and open when checked 2026-12-21**, reports remote voice sometimes stopping on Windows 10/11 and mentions testing with and without Equicord. It is an unconfirmed user report, not a Niri-specific or Linux-only diagnosis. [Issue #447](https://github.com/SpikeHD/Dorion/issues/447).

### NixOS, stability and privacy

Dorion’s README links `nix-shell -p dorion`, while explicitly saying the project does not maintain package repositories itself. The Nixpkgs `nixos-unstable` package file checked on 2026-12-21 pins **6.13.2** and depends on **WebKitGTK 4.1**. Upstream has since moved to v7.1.0/CEF. Therefore a Nixpkgs Dorion install can be behind both the upstream release and the CEF architecture that fixed #551. This is a package freshness issue, not a claim that the Nix build is broken. Verify the package source/version before relying on the v7 fix. [Dorion package note](https://github.com/SpikeHD/Dorion/blob/main/README.md#package-repositories), [Nixpkgs Dorion derivation](https://raw.githubusercontent.com/NixOS/nixpkgs/nixos-unstable/pkgs/by-name/do/dorion/package.nix).

The v7.1.0 release is recent and includes several Linux fixes in addition to the video rewrite. The README lists Linux basics, voice, Shelter and plugins as supported, but does not state a Niri/Wayland-specific support guarantee. Its known-issues section lists non-Windows font and external-image limitations. [Dorion v7.1.0](https://github.com/SpikeHD/Dorion/releases/tag/v7.1.0), [known issues](https://github.com/SpikeHD/Dorion/blob/main/README.md#known-issues).

The sources reviewed here do not provide a comparably explicit no-telemetry or credential-storage policy for Dorion. Its CEF/web-client and plugin surface gives it a larger browser/mod trust boundary than the native clients, but this alone says nothing about whether the upstream project sends telemetry. Treat third-party plugin trust separately from the client binary.

## RustCord

### Native architecture, Linux and Equicord

RustCord describes itself as a native Rust client with no Electron or browser engine for its main UI. On Linux, WebKitGTK 4.1 supplies the login page; the project README says Linux is experimental and that Wayland sessions run RustCord through XWayland. This is a clear fit if using a native client matters, but it is not a native Wayland client on Niri. [Linux requirements and Wayland note](https://github.com/VRonGitHub/RustCord/blob/main/README.md#linux-experimental).

Rencord is a real native plugin system inspired by Vencord. The README names hand-ported examples such as MessageLogger, ClearURLs, Translate, TypingTweaks and ShowMeYourName, and explicitly says Vencord plugins cannot run unchanged because RustCord has no web code for them to patch. Equicord’s plugin ecosystem is not automatically compatible. User-authored WASM plugins are intentionally restricted to reading/rewriting text of messages the user sends or edits, with no filesystem or network access, and require per-session fingerprint confirmation. [Rencord compatibility and list](https://github.com/VRonGitHub/RustCord/blob/main/README.md#rencord), [WASM plugin limits](https://github.com/VRonGitHub/RustCord/releases/tag/v0.4.51).

### Receiving streams vs sending them

RustCord supports voice, video and Go Live, and its README documents DAVE end-to-end encrypted calls. [RustCord feature list](https://github.com/VRonGitHub/RustCord/blob/main/README.md#highlights).

For **receiving** video, the code says the current implementation is **H.264 only**. It uses Media Foundation with DXVA hardware decode on Windows when available; the code falls back to software there. Linux uses OpenH264 software decoding. That is an explicit limitation for the RTX 3080 Ti: the card’s NVDEC could decode H.264, but RustCord’s current Linux receive path does not expose it. The native UI/rendering path does not change this. [Incoming video implementation](https://github.com/VRonGitHub/RustCord/blob/main/crates/voice/src/video_receive.rs), [Windows DXVA implementation](https://github.com/VRonGitHub/RustCord/blob/main/crates/voice/src/video_decode_windows.rs).

For **sending** Go Live, the story is different: Linux screen/window capture uses the desktop portal, PipeWire and GStreamer, and the README says NVIDIA NVENC and Intel/AMD VA-API are used when the needed GStreamer plugins are installed; otherwise encoding falls back to CPU. Stream audio comes through the PulseAudio client library (also usable with PipeWire); if that library is absent, a share has no audio. These are capture/encode requirements and do not accelerate received streams. [RustCord Linux video/audio requirements](https://github.com/VRonGitHub/RustCord/blob/main/README.md#linux-experimental).

### Stability, fixes, Nix and privacy

The current stable release is **0.4.52**, published on 2026-12-21. The latest beta on that date is 0.4.53-beta.1, published later the same day and not offered to normal stable-updating installs. The release cadence is active, but the README still calls Linux support experimental.

Recent delivered stream fixes matter:

- **#422 was opened on 2026-12-15 and closed as completed on 2026-12-20.** The reporter on Ubuntu 24.04/Wayland was stuck on “Waiting for the first frame”; the maintainer says it was fixed in 0.4.50. The shipped change explicitly requests each announced remote stream instead of relying on the catch-all request. [Issue #422](https://github.com/VRonGitHub/RustCord/issues/422), [0.4.50 release notes](https://github.com/VRonGitHub/RustCord/releases/tag/v0.4.50).
- **0.4.51 (2026-12-20)** fixed watched streams that could fall to about 1 frame per second by continuing to show arriving pictures rather than waiting for a full picture and discarding intermediate pictures. [0.4.51 release notes](https://github.com/VRonGitHub/RustCord/releases/tag/v0.4.51).
- **PR #463 merged on 2026-12-20** adds voice-path recovery after a network/VPN change. Its original reproduction was Windows 11, and the contributor said they had not repeated the real VPN switch after the fix; it is a useful shipped recovery path, not Linux/Niri audio validation. [PR #463](https://github.com/VRonGitHub/RustCord/pull/463).
- **0.4.52 (2026-12-21)** is the latest stable build; its release page says it brings a batch of user-reported fixes. The 0.4.53 beta adds a pop-out call window, but remains a prerelease. [0.4.52 and 0.4.53-beta.1](https://github.com/VRonGitHub/RustCord/releases).

The maintainer’s [Nix flake](https://github.com/VRonGitHub/RustCord/blob/main/flake.nix) builds x86_64-linux and aarch64-linux, with GTK3, WebKitGTK 4.1, GStreamer and PipeWire dependencies. It is a package, not a NixOS module. The flake sets `doCheck = false`, so a successful package build alone is not a client-integration test.

RustCord explicitly says it has no telemetry/tracking calls and keeps the login token in the system credential store. It also warns that it is unofficial and third-party clients may violate Discord’s Terms of Service and risk account flags. [Privacy/credential statement](https://github.com/VRonGitHub/RustCord/blob/main/README.md#highlights), [project warning](https://github.com/VRonGitHub/RustCord).

## Serein

### Native client, extensions and voice maturity

Serein is a Rust/egui/wgpu client with direct Discord gateway/REST and a native voice implementation. The README says it has no Electron/web runtime, while the login uses an ephemeral native WebView. It documents Opus and DAVE v1, and explicitly warns that live Discord interoperability and physical microphone/speaker behavior are not tested. That makes its native design and protocol code interesting, but its voice maturity is less established than the surface feature list may suggest. [Serein README](https://github.com/ViceVerse-cz/Serein/blob/main/README.md), [voice evidence and limits](https://github.com/ViceVerse-cz/Serein/blob/main/docs/voice.md).

Its extensions are Serein’s own opt-in Wasm API with declared capabilities and consent. The repository has an **open draft PR #1519**, opened 2026-12-17, titled “Expand extension backend and safe EquicordPlus coverage.” This is planned/manual porting work, not a shipped Equicord loader or general compatibility guarantee. [Serein extensions docs](https://github.com/ViceVerse-cz/Serein/blob/main/docs/extensions.md), [PR #1519](https://github.com/ViceVerse-cz/Serein/pull/1519).

### Receiving streams and the RTX 3080 Ti

Serein has the most detailed receive-side video documentation of these projects:

- Its native receiver handles H.264 and HEVC with bounded RTP reassembly and a dedicated decode worker. Linux live output is planar YUV with GPU colour conversion. The code/docs describe decoder accounting for hardware and software paths; the README says hardware-accelerated playback is supported. [Receive implementation](https://github.com/ViceVerse-cz/Serein/blob/main/crates/discord-voice/src/video_receive.rs), [voice/video documentation](https://github.com/ViceVerse-cz/Serein/blob/main/docs/voice.md).
- Linux viewers additionally offer receive-only AV1 ahead of HEVC/H.264 if the GStreamer parser, a ranked decoder and bounded pipeline initialize. Sending/camera paths remain H.264. The project records an owner-run **AV1 1440p60** playback interval on Linux from 2026-10-24; it says live 4K60, broad official-client parity and platform-wide behavior remain unverified. The test is useful evidence, but it is not an independent test on the target NixOS/Niri/3080 Ti setup. [Incoming stream codec and validation notes](https://github.com/ViceVerse-cz/Serein/blob/main/docs/voice.md#incoming-stream-recovery-and-pacing).
- The platform docs say live streams and cameras retain their hardware decoding path. Actual hardware availability depends on installed GStreamer plugins and the driver. **NVDEC, GPU colour conversion and final presentation are separate stages.** Serein also says it copies stream/camera pictures on every platform, so GPU decode does not imply zero-copy presentation. [Linux decoder/plugin requirements and copy behavior](https://github.com/ViceVerse-cz/Serein/blob/main/docs/platform-support.md).
- Serein intentionally skips NVIDIA `nvcodec` for **inline attachment playback** after an upstream report of multiple inline videos hanging a GTX 750 Ti/driver 580. This attachment-specific workaround should not be misread as disabling NVDEC for live streams; the same docs say streams/cameras retain hardware decode. [Platform support, including the attachment workaround](https://github.com/ViceVerse-cz/Serein/blob/main/docs/platform-support.md), [merged fix #1211](https://github.com/ViceVerse-cz/Serein/pull/1211).

There is a mixed user report on acceleration. **Issue #1315 is still Backlog/open**: opened 2026-12-02, the reporter first described missing acceleration on Arch/NVIDIA, corrected that assumption on Dec 3 after seeing hardware encode/decode during sharing/watching, then said on Dec 21 that decode did not work for video attachments and encode did not work when sharing with no viewers. The reporter described the observed behavior as intermittent. This is not a maintainer-confirmed failure of live-stream NVDEC, and the attachment observation lines up with Serein’s documented attachment-specific NVCodec avoidance. [Issue #1315 and dated comments](https://github.com/ViceVerse-cz/Serein/issues/1315).

### Niri portal report: outgoing capture, not watching

Niri reports for Serein concern the **sender’s capture/encoding path**, not a viewer decoding someone else’s stream. That distinction matters for this use case.

- **#755**, opened 2026-10-24 and still shown open when checked, reports Niri’s DMA-BUF/variable-frame-rate PipeWire offer failing against a fixed-rate GStreamer capture pipeline on an Intel system. [Issue #755](https://github.com/ViceVerse-cz/Serein/issues/755).
- **#1494**, opened 2026-12-15, reports the same general negotiation failure on Niri 26.04 + NVIDIA RTX 5080, using the GNOME portal backend. It records the portal offering BGRA with an NVIDIA block-linear DMA-BUF modifier and variable frame rate while all Serein capture/encoder modes fail. A reporter workaround with `xdg-desktop-portal-wlr` starts a stream, but the reporter says it runs at roughly one frame every 5–7 seconds and skips the monitor picker. This is not a recommendation for acceptable sharing. [Issue #1494, environment and workaround](https://github.com/ViceVerse-cz/Serein/issues/1494).
- A fix for variable-rate DMA-BUF negotiation, **#1496**, was included in nightly **1.0.0-nightly.20261217.135** on 2026-12-17. Its release note says it closes #1494 and #755; the #1494 issue page still appeared Backlog/open on 2026-12-21. The discussion said the change still needed live Niri+NVIDIA verification, and current platform docs continue to say native Linux portal validation and live Niri capture are pending. Treat it as a shipped fix attempt whose real-hardware confirmation is outstanding. [Nightly .135 release notes](https://github.com/ViceVerse-cz/Serein/releases/tag/v1.0.0-nightly.20261217.135), [issue #1494](https://github.com/ViceVerse-cz/Serein/issues/1494), [latest nightly](https://github.com/ViceVerse-cz/Serein/releases/tag/v1.0.0-nightly.20261219.137), [platform support status](https://github.com/ViceVerse-cz/Serein/blob/main/docs/platform-support.md).

For someone only watching streams, these Niri capture reports do not establish that incoming video is broken. They do show that Serein’s Niri integration as a whole is young and should be tested before relying on it for both watching and sharing.

### Audio, NixOS, stability and privacy

Serein’s voice implementation is extensive and uses DAVE v1, but the project documentation explicitly says real Discord interoperability, physical microphone/speaker behavior, and native Linux portal/driver performance still require owner-controlled testing. Its docs also describe diagnostic counters and bounded recovery without claiming those counters prove audible output. For a daily voice client, this is a substantial maturity caveat even if stream reception is the primary use. [Voice validation gates](https://github.com/ViceVerse-cz/Serein/blob/main/docs/voice.md).

Serein publishes the maintainer’s Nix packaging and a flake exposing `serein` for **x86_64-linux** and **aarch64-darwin** (not aarch64-linux). The Linux derivation includes GTK4/WebKitGTK 6, GStreamer base/good/bad/libav and PipeWire, plus Vulkan/OpenGL libraries. Those dependencies make the project easier to package reproducibly on NixOS, but the listed GStreamer set does not prove an NVIDIA decoder factory is available in the runtime; the project documentation says codec/driver support still depends on the system. [Nix package instructions](https://github.com/ViceVerse-cz/Serein/blob/main/packaging/nix/README.md), [Nix derivation](https://github.com/ViceVerse-cz/Serein/blob/main/packaging/nix/package.nix).

As checked on 2026-12-21, the newest published build is a **nightly prerelease**, not a stable release. The repository is active and documents protocol behavior in unusual detail, but a frequent nightly cadence should not be confused with independently validated production compatibility.

The README says tokens use the OS credential store by default, with a plaintext fallback only if the keyring is unavailable; local SQLite data is bounded and account-isolated but **not encrypted by the app**, and logout erases that account’s local data. It says there is no telemetry or tracking beacon. Its README also warns that direct access to a normal Discord account is unofficial and may carry Terms-of-Service/account risk. [Serein security/storage summary](https://github.com/ViceVerse-cz/Serein/blob/main/README.md#security--storage-policy), [storage policy](https://github.com/ViceVerse-cz/Serein/blob/main/docs/storage-policy.md).

## Recommendation for this exact user

1. **Equicord is the deciding constraint:** start with Dorion v7.1.0 if continuing to use Equicord is more important than a provable native NVDEC path. The H.264 negotiation regression affecting a NixOS/XWayland reporter was fixed and released. Before relying on it, check the installed version: the Nixpkgs package source checked here is v6.13.2/WebKitGTK, not v7.1.0/CEF.
2. **If Equicord can be dropped for stream viewing:** Serein is the strongest technical candidate to evaluate for Linux receive-side hardware decode because it explicitly implements GStreamer hardware-decoder selection, H.264/HEVC and Linux receive-only AV1, with a documented owner-run AV1 1440p60 test. Use a current nightly and validate the actual decoder selected on the 3080 Ti; do not infer NVDEC from a wgpu renderer or from a successful stream. Its own voice and Niri portal docs still leave important live tests open.
3. **If you prefer a recently active native UI over plugin continuity:** RustCord has frequent stable releases and recently fixed two concrete incoming-stream problems, but on Linux it currently decodes received H.264 through OpenH264 software. Its XWayland and experimental-Linux status are explicit. It is not the choice for Equicord or for leveraging NVDEC while watching.

The safest conclusion from upstream evidence is therefore conditional: **Dorion v7.1.0 for Equicord continuity; Serein for a carefully tested native-stream experiment; RustCord when a native client and recent stream-receive fixes matter more than Equicord or Linux NVDEC.** None of the three has a verified end-to-end result for this exact NixOS + Niri + RTX 3080 Ti combination.

## Primary sources

- [Dorion README](https://github.com/SpikeHD/Dorion/blob/main/README.md) · [releases](https://github.com/SpikeHD/Dorion/releases) · [issues](https://github.com/SpikeHD/Dorion/issues) · [Nixpkgs derivation](https://raw.githubusercontent.com/NixOS/nixpkgs/nixos-unstable/pkgs/by-name/do/dorion/package.nix)
- [RustCord README](https://github.com/VRonGitHub/RustCord/blob/main/README.md) · [releases](https://github.com/VRonGitHub/RustCord/releases) · [incoming-video source](https://github.com/VRonGitHub/RustCord/blob/main/crates/voice/src/video_receive.rs) · [Nix flake](https://github.com/VRonGitHub/RustCord/blob/main/flake.nix)
- [Serein README](https://github.com/ViceVerse-cz/Serein/blob/main/README.md) · [releases](https://github.com/ViceVerse-cz/Serein/releases) · [voice docs](https://github.com/ViceVerse-cz/Serein/blob/main/docs/voice.md) · [platform support](https://github.com/ViceVerse-cz/Serein/blob/main/docs/platform-support.md) · [issues](https://github.com/ViceVerse-cz/Serein/issues) · [Nix package](https://github.com/ViceVerse-cz/Serein/tree/main/packaging/nix)
- [NVIDIA RTX 30-series video engine clarification](https://www.nvidia.com/en-us/geforce/news/rtx-30-series-community-qa/)
