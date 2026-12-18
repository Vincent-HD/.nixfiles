{ ... }:
{
  # NixOS: Dux Files, DMS's file manager, with the services it relies on.
  config.flake.modules.nixos.duxFiles =
    { ... }:
    {
      programs.dux-files = {
        enable = true;
        # Keep the daemon warm so windows, FileManager1 calls, and dialogs open instantly.
        systemd.enable = true;
        # Register the dfiles FileChooser backend; `modules/niri.nix` selects it.
        portal.enable = true;
      };

      # GTK backends must read settings directly while the portal dispatcher waits for them.
      systemd.user.services.xdg-desktop-portal-gnome.serviceConfig.UnsetEnvironment = [
        "GDK_DEBUG=portals"
        "GTK_USE_PORTAL=1"
      ];
      systemd.user.services.xdg-desktop-portal-gtk.serviceConfig.UnsetEnvironment = [
        "GDK_DEBUG=portals"
        "GTK_USE_PORTAL=1"
      ];

      # GVfs backs Trash and network locations (SFTP, SMB, WebDAV, NFS).
      services.gvfs.enable = true;

      # udisks2 backs mounting, ejecting, and unlocking removable drives.
      services.udisks2.enable = true;
    };

  # Home Manager: make Dux Files the default file manager and file chooser for every toolkit.
  config.flake.modules.homeManager.duxFiles =
    { ... }:
    let
      # GTK 3 reads GTK_USE_PORTAL and GTK 4 reads GDK_DEBUG=portals to route open/save dialogs through the portal.
      portalDialogVariables = {
        GTK_USE_PORTAL = "1";
        GDK_DEBUG = "portals";
      };
    in
    {
      # Open directories from xdg-open and other desktop applications in Dux Files.
      xdg.mimeApps = {
        enable = true;
        defaultApplications = {
          "inode/directory" = [ "dev.duxlabs.files.desktop" ];
        };
      };

      # Apply the portal dialog switch to shells and to apps started by systemd user services (DMS, launchers).
      home.sessionVariables = portalDialogVariables;
      systemd.user.sessionVariables = portalDialogVariables;
    };
}
