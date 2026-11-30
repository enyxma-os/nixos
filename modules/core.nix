{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.core;
in {
  options.enyxma.core = {
    enable = lib.mkEnableOption "Enyxma Core Base System";

    useLix = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Use Lix (pkgs.lix) as the default Nix implementation and enable cache.lix.systems.";
    };

    timeZone = lib.mkOption {
      type = lib.types.str;
      default = "UTC";
      description = "Sistem saat dilimi.";
    };

    locale = lib.mkOption {
      type = lib.types.str;
      default = "en_US.UTF-8";
      description = "Varsayılan sistem dili.";
    };
  };

  config = lib.mkIf cfg.enable {
    nix = {
      package = lib.mkIf cfg.useLix (lib.mkDefault pkgs.lix);

      settings = {
        experimental-features = ["nix-command" "flakes"];
        auto-optimise-store = lib.mkDefault true;
        warn-dirty = lib.mkDefault false;
        trusted-users = lib.mkDefault ["root" "@wheel"];
        max-jobs = lib.mkDefault "auto";
        cores = lib.mkDefault 0;
        min-free = lib.mkDefault (2 * 1024 * 1024 * 1024);
        max-free = lib.mkDefault (10 * 1024 * 1024 * 1024);

        substituters =
          [
            "https://cache.nixos.org"
            "https://nix-community.cachix.org"
            "https://hyprland.cachix.org"
          ]
          ++ lib.optionals cfg.useLix ["https://cache.lix.systems"];

        trusted-public-keys =
          [
            "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
            "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
          ]
          ++ lib.optionals cfg.useLix [
            "cache.lix.systems-1:aBnZUw8zA7H35Cz2RyKFVs3H4PlGTLawyY5KRbvJR8o="
          ];
      };

      # Avoid mutual-exclusion assertion when programs.nh.clean.enable is true
      gc = {
        automatic = lib.mkDefault (!config.programs.nh.clean.enable);
        dates = lib.mkDefault "weekly";
        options = lib.mkDefault "--delete-older-than 14d";
      };
    };

    zramSwap.enable = lib.mkDefault true;

    time.timeZone = lib.mkDefault cfg.timeZone;
    i18n.defaultLocale = lib.mkDefault cfg.locale;

    environment.systemPackages = [
      pkgs.git
      pkgs.curl
      pkgs.wget
      pkgs.vim
      pkgs.pciutils
      pkgs.usbutils
      pkgs.which
      pkgs.htop
      pkgs.btop
      pkgs.tree
      pkgs.psmisc
      pkgs.just
      pkgs.python3
      pkgs.lua5_4
    ];
  };
}
