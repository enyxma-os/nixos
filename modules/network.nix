{
  config,
  lib,
  ...
}: let
  cfg = config.enyxma.network;
in {
  options.enyxma.network = {
    enable = lib.mkEnableOption "Enyxma Network and Firewall Baseline";
    hostName = lib.mkOption {
      type = lib.types.str;
      default = "enyxma";
      description = "System hostname";
    };
  };

  config = lib.mkIf cfg.enable {
    networking = {
      hostName = lib.mkDefault cfg.hostName;
      networkmanager.enable = lib.mkDefault true;
      firewall = {
        enable = lib.mkDefault true;
        allowPing = lib.mkDefault false;
        logRefusedConnections = lib.mkDefault false;
      };
    };

    boot.kernel.sysctl = {
      "net.ipv4.tcp_syncookies" = lib.mkOverride 900 1;
      "net.ipv4.conf.all.rp_filter" = lib.mkOverride 900 1;
      "net.ipv4.conf.default.rp_filter" = lib.mkOverride 900 1;
    };
  };
}
