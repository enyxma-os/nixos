{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.gaming;
in {
  options.enyxma.gaming = {
    enable = lib.mkEnableOption "Enyxma Gaming Stack (Steam, Gamescope, Gamemode)";

    extraLaunchers = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install Lutris, Heroic, Bottles, ProtonUp-Qt, MangoHud, and GOverlay.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs = {
      steam = {
        enable = lib.mkDefault true;
        remotePlay.openFirewall = lib.mkDefault true;
      };

      gamescope = {
        enable = lib.mkOverride 900 true;
        capSysNice = lib.mkDefault true;
      };

      gamemode = {
        enable = lib.mkDefault true;
        enableRenice = lib.mkDefault true;
        settings = {
          general = {
            renice = lib.mkDefault 10;
            softrealtime = lib.mkDefault "auto";
          };
          gpu = {
            apply_gpu_optimisations = lib.mkDefault "accept-responsibility";
            gpu_device = lib.mkDefault 0;
            amd_performance_level = lib.mkDefault "high";
          };
        };
      };
    };

    environment.systemPackages = lib.mkIf cfg.extraLaunchers [
      pkgs.mangohud
      pkgs.goverlay
      pkgs.lutris
      pkgs.heroic
      pkgs.bottles
      pkgs.protonup-qt
    ];
  };
}
