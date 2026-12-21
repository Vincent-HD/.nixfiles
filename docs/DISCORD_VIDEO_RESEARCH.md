# Discord received streams on Linux with NVIDIA

_Checked 2026-12-21. Scope: watching another user's Go Live stream, not sending a screen share._

## Findings

- **First isolate the video path.** Vesktop issue [#1207](https://github.com/Vencord/Vesktop/issues/1207) is still open. Comments include a Fedora/KDE/Wayland/NVIDIA report where viewing streams times out with error 2012; a Vesktop maintainer recommends turning off **Video Hardware Acceleration**. Another commenter reports the stream works in the browser and official client. Treat this as a reported workaround, not a guaranteed fix.
- **Equibop is not a separate media stack.** It is a [Vesktop fork](https://github.com/Equicord/Equibop) with Equicord preinstalled. Its Linux Wayland and audio screen-share features concern capture/sending, and do not establish better incoming-stream decoding.
- **Plugins can affect codec negotiation, not select an NVIDIA decoder.** Equicord's [StreamingCodecDisabler](https://github.com/Equicord/Equicord/blob/main/src/equicordplugins/streamingCodecDisabler/index.ts) marks selected codecs `encode: false`; it exposes no GPU decode control. Vencord's [WebScreenShareFixes](https://github.com/Vendicated/Vencord/blob/main/src/plugins/webScreenShareFixes.web/index.ts) adjusts sending bitrate/codecs; its optional AV1 setting is described as risky and may cause infinitely loading streams. Vesktop issue [#1168](https://github.com/Vencord/Vesktop/issues/1168) describes an incoming AV1 stream that played in Vencord but fell back to H.264 in Vesktop; forcing AV1 alone then failed. This suggests a client/codec-path difference, but does not prove an NVIDIA-specific fix. Vencord supports browser extensions ([install docs](https://docs.vencord.dev/installing/)), so browser Vencord is a useful comparison against Vesktop.

## Rust candidates

| Client | Plugin fit | Linux and received-stream evidence |
| --- | --- | --- |
| [RustCord](https://github.com/VRonGitHub/RustCord) | Rencord includes ports of popular Vencord plugins. | Linux is marked experimental. Its [0.4.51 release notes](https://github.com/VRonGitHub/RustCord/releases) specifically say watching a stream no longer drops to about 1 FPS. The project does not claim an NVIDIA-specific decode path, so test it as a native-client candidate rather than assuming NVDEC support. |
| [Serein](https://github.com/ViceVerse-cz/Serein) | Has its own opt-in extension SDK; no Vencord/Equicord plugin compatibility is claimed. | The project documents Linux Go Live receive, hardware-accelerated playback, and an owner test at 1440p60 in [`docs/voice.md`](https://github.com/ViceVerse-cz/Serein/blob/main/docs/voice.md). This is the most explicit Linux receive evidence found, but it is project-reported and not an NVIDIA-host validation. Its issue [#1507](https://github.com/ViceVerse-cz/Serein/issues/1507) is a Linux hybrid NVIDIA/Wayland **outgoing screen-share** problem, not a receive test. |
| [gravecord](https://github.com/LoreanXavier/gravecord) | Ports Vencord and Equicord plugins into native Rust. | Linux is experimental; its README says Wayland/Vulkan rendering has not been tested on real desktops. Its stronger H.264 hardware-decoding claims are for Windows, so it is a weak fit for dependable Linux/NVIDIA stream viewing today. |
| [Discord Phoenix](https://support.discord.com/hc/en-us/articles/45653406599575-How-to-Try-Discord-Phoenix-with-Nitro-Early-Access) | Official Rust client; Vencord has an open [Phoenix support request](https://github.com/Vendicated/Vencord/issues/4890), so plugin compatibility is unresolved. | Discord says Nitro members can try Phoenix on Linux during early access. It is a useful official-client comparison, but not a confirmed Equicord/Vencord host. |

## Practical shortlist

Compare the official Linux client or browser Vencord with Vesktop after toggling Video Hardware Acceleration. If a native Rust client is also desired, RustCord has the clearest recent received-stream fix; Serein is worth a separate trial when its own extension system is acceptable. No source found establishes that any third-party client reliably fixes received streams on this specific NVIDIA setup.
