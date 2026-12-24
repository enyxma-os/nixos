{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.passwords;
in {
  options.enyxma.passwords = {
    enable = lib.mkEnableOption "Enyxma KeePassXC Password Vault & OS Keyring Integration";
    keyring.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable GNOME Keyring with SDDM/Hyprlock PAM auto-unlock for org.freedesktop.secrets";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.keepassxc
    ];

    services.gnome.gnome-keyring.enable = lib.mkIf cfg.keyring.enable (lib.mkDefault true);
    security.pam.services = lib.mkIf cfg.keyring.enable {
      sddm.enableGnomeKeyring = lib.mkDefault true;
      hyprlock.enableGnomeKeyring = lib.mkDefault true;
    };

    systemd.user.services.keepassxc = {
      description = "KeePassXC Password Manager Service";
      wantedBy = ["graphical-session.target"];
      partOf = ["graphical-session.target"];
      requisite = ["graphical-session.target"];
      after = ["graphical-session.target"];
      serviceConfig = {
        ExecStart = "${pkgs.keepassxc}/bin/keepassxc --minimized";
        Restart = "on-failure";
        RestartSec = "3s";
        NoNewPrivileges = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
      };
    };
  };
}
