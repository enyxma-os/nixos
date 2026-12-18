{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.passwords;
in {
  options.enyxma.passwords = {
    enable = lib.mkEnableOption "Enyxma KeePassXC Secret Service Integration";
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.keepassxc
    ];

    services.dbus.packages = [
      pkgs.keepassxc
    ];

    systemd.user.services.keepassxc = {
      description = "KeePassXC Password Manager Service";
      wantedBy = ["graphical-session.target"];
      partOf = ["graphical-session.target"];
      after = ["graphical-session.target"];
      serviceConfig = {
        ExecStart = "${pkgs.keepassxc}/bin/keepassxc --minimized";
        Restart = "on-failure";
        RestartSec = "3s";
        NoNewPrivileges = true;
        PrivateTmp = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
      };
    };
  };
}
