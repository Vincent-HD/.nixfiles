{ config, ... }:
let
  username = config.flake.username;
in
{
  # PS5 stream interceptor (https://github.com/yash-garg/PS5Streamer) rebuilt as on-demand NixOS services:
  # a DNS spoofer sends the PS5's Twitch ingest lookups to this host, and nginx-rtmp receives the stream
  # and republishes it under a fixed name that OBS can pull.
  config.flake.modules.nixos.ps5Streamer =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.custom.ps5Streamer;

      # Hostnames the PS5 resolves to reach Twitch ingest; dnsmasq `address=` also matches their subdomains.
      twitchIngestHosts = [
        "contribute.live-video.net"
        "ingest.global-contribute.live-video.net"
        "live.twitch.tv"
        "live-sin.twitch.tv"
        "live-nrt.twitch.tv"
        "live-syd.twitch.tv"
        "live-fra.twitch.tv"
        "live-ams.twitch.tv"
        "live-lhr.twitch.tv"
        "live-jfk.twitch.tv"
        "live-lax.twitch.tv"
        "live-sea.twitch.tv"
      ];

      # nginx built with the RTMP module only for this service.
      nginxRtmp = pkgs.nginx.override { modules = [ pkgs.nginxModules.rtmp ]; };

      # The PS5 publishes to /app/<twitch key>; push it to /obs/ps5 so the OBS URL never changes.
      nginxConfig = pkgs.writeText "ps5-streamer-nginx.conf" ''
        worker_processes 1;
        pid /run/ps5-streamer-rtmp/nginx.pid;
        error_log stderr warn;

        events {
          worker_connections 512;
        }

        rtmp {
          access_log off;

          server {
            listen ${toString cfg.rtmpPort};
            chunk_size 4096;

            application app {
              live on;
              record off;
              push rtmp://127.0.0.1:${toString cfg.rtmpPort}/obs/ps5;
            }

            application live2 {
              live on;
              record off;
              push rtmp://127.0.0.1:${toString cfg.rtmpPort}/obs/ps5;
            }

            application obs {
              live on;
              record off;
              allow publish 127.0.0.1;
              deny publish all;
            }
          }
        }
      '';

      # Resolves the LAN address at start time, then runs dnsmasq that spoofs only the ingest hosts.
      dnsSpoofer = pkgs.writeShellApplication {
        name = "ps5-streamer-dns";
        runtimeInputs = [
          pkgs.dnsmasq
          pkgs.gawk
          pkgs.iproute2
        ];
        text = ''
          lan_ip="$(ip -4 -o addr show dev ${cfg.interface} | awk '{ split($4, a, "/"); print a[1]; exit }')"
          if [ -z "$lan_ip" ]; then
            echo "No IPv4 address on ${cfg.interface}" >&2
            exit 1
          fi
          echo "Spoofing Twitch ingest hosts to $lan_ip"

          exec dnsmasq \
            --keep-in-foreground \
            --log-facility=- \
            --log-queries \
            --conf-file=/dev/null \
            --pid-file \
            --interface=${cfg.interface} \
            --bind-interfaces \
            --no-resolv \
            --no-hosts \
            ${lib.concatMapStringsSep " " (upstream: "--server=${upstream}") cfg.upstreamDns} \
            ${lib.concatMapStringsSep " " (host: "--address=/${host}/\"$lan_ip\"") twitchIngestHosts}
        '';
      };

      # User-facing command to start, stop and inspect the interceptor.
      controlCommand = pkgs.writeShellApplication {
        name = "ps5-streamer";
        runtimeInputs = [
          pkgs.gawk
          pkgs.iproute2
          pkgs.mpv-unwrapped
          pkgs.systemd
        ];
        text = ''
          stream_url="rtmp://127.0.0.1:${toString cfg.rtmpPort}/obs/ps5"

          lan_ip() {
            ip -4 -o addr show dev ${cfg.interface} | awk '{ split($4, a, "/"); print a[1]; exit }'
          }

          case "''${1:-status}" in
            start)
              systemctl start ps5-streamer.target
              echo "PS5 DNS → primary $(lan_ip), secondary 1.1.1.1"
              echo "OBS Media Source → $stream_url"
              ;;
            stop)
              systemctl stop ps5-streamer.target
              ;;
            restart)
              systemctl restart ps5-streamer.target
              ;;
            status)
              systemctl --no-pager status ps5-streamer-dns.service ps5-streamer-rtmp.service || true
              ;;
            logs)
              exec journalctl --follow --unit ps5-streamer-dns.service --unit ps5-streamer-rtmp.service
              ;;
            url)
              echo "$stream_url"
              ;;
            watch)
              # Fixed window title and app id so the window is easy to pick in Equibop's screen share.
              # low-latency probes for only 0.1 s and misses the video track; 1 s only delays startup.
              # Audio goes to a silent sink: the PS5 is already heard directly, while Equibop can still
              # capture mpv's own output stream.
              systemctl is-active --quiet ps5-streamer.target || systemctl start ps5-streamer.target
              exec mpv \
                --profile=low-latency \
                --ao=pipewire \
                --audio-device=pipewire/ps5_stream_silent \
                --demuxer-lavf-analyzeduration=1 \
                --cache=no \
                --force-window=immediate \
                --keep-open=yes \
                --title=PS5 \
                --wayland-app-id=ps5-streamer \
                "$stream_url"
              ;;
            *)
              echo "Usage: ps5-streamer {start|stop|restart|status|logs|url|watch}" >&2
              exit 1
              ;;
          esac
        '';
      };
    in
    {
      options.custom.ps5Streamer = {
        interface = lib.mkOption {
          type = lib.types.str;
          description = "LAN interface the PS5 reaches; its IPv4 address is the spoofed ingest target.";
        };
        rtmpPort = lib.mkOption {
          type = lib.types.port;
          default = 1935;
          description = "Port nginx-rtmp listens on; the PS5 always uses 1935.";
        };
        upstreamDns = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [
            "1.1.1.1"
            "1.0.0.1"
          ];
          description = "Resolvers for every query that is not a Twitch ingest host.";
        };
      };

      config = {
        environment.systemPackages = [ controlCommand ];

        # Silent sink for `ps5-streamer watch`; lowest priority so it never becomes the default output.
        services.pipewire.configPackages = [
          (pkgs.writeTextDir "share/pipewire/pipewire.conf.d/40-ps5-stream-silent-sink.conf" ''
            context.objects = [
              {
                factory = adapter
                args = {
                  factory.name = support.null-audio-sink
                  node.name = "ps5_stream_silent"
                  node.description = "PS5 stream (silent)"
                  media.class = "Audio/Sink"
                  object.linger = true
                  priority.session = 0
                  priority.driver = 0
                  audio.position = [ FL FR ]
                }
              }
            ]
          '')
        ];

        # Grouping target: started only on demand through `ps5-streamer start`.
        systemd.targets.ps5-streamer = {
          description = "PS5 stream interceptor";
          wants = [
            "ps5-streamer-dns.service"
            "ps5-streamer-rtmp.service"
          ];
        };

        # RTMP receiver, unprivileged since 1935 is not a privileged port.
        systemd.services.ps5-streamer-rtmp = {
          description = "PS5 stream interceptor RTMP receiver";
          partOf = [ "ps5-streamer.target" ];
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          serviceConfig = {
            ExecStart = "${lib.getExe nginxRtmp} -p /run/ps5-streamer-rtmp/ -e stderr -c ${nginxConfig} -g 'daemon off;'";
            DynamicUser = true;
            RuntimeDirectory = "ps5-streamer-rtmp";
            Restart = "on-failure";
          };
        };

        # DNS spoofer; dnsmasq binds :53 as root and then drops to nobody itself.
        systemd.services.ps5-streamer-dns = {
          description = "PS5 stream interceptor DNS spoofer";
          partOf = [ "ps5-streamer.target" ];
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          serviceConfig = {
            ExecStart = lib.getExe dnsSpoofer;
            Restart = "on-failure";
          };
        };

        # Lets the user start and stop the interceptor without sudo.
        security.polkit.extraConfig = ''
          polkit.addRule(function (action, subject) {
            if (action.id == "org.freedesktop.systemd1.manage-units"
                && subject.user == "${username}"
                && ["ps5-streamer.target", "ps5-streamer-dns.service", "ps5-streamer-rtmp.service"]
                     .indexOf(action.lookup("unit")) >= 0) {
              return polkit.Result.YES;
            }
          });
        '';

        # Only the PS5's LAN needs DNS and RTMP; nothing listens unless the target is started.
        networking.firewall.interfaces.${cfg.interface} = {
          allowedTCPPorts = [
            53
            cfg.rtmpPort
          ];
          allowedUDPPorts = [ 53 ];
        };
      };
    };
}
