{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.desktop;
  sddmThemeSrc = ../assets/sddm-theme;
  sddmWallpaperLine =
    if cfg.sddm.wallpaper != null
    then "backgroundPath=${cfg.sddm.wallpaper}"
    else "backgroundPath=";
  sddmThemeConf = pkgs.writeText "enyxma-sddm-theme.conf" ''
    [General]
    styleProfile=${cfg.sddm.style}
    accentColor=${cfg.sddm.accent}
    ${sddmWallpaperLine}
  '';
  sddmThemePkg = pkgs.runCommandLocal "enyxma-sddm-theme" {} ''
    mkdir -p "$out/share/sddm/themes/enyxma"
    cp ${sddmThemeSrc}/metadata.desktop "$out/share/sddm/themes/enyxma/metadata.desktop"
    cp ${sddmThemeSrc}/Main.qml "$out/share/sddm/themes/enyxma/Main.qml"
    cp ${sddmThemeConf} "$out/share/sddm/themes/enyxma/theme.conf"
  '';
in {
  options.enyxma.desktop = {
    enable = lib.mkEnableOption "Enyxma Wayland Desktop Infrastructure";

    defaultApps = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install default file manager (Thunar) and browser (LibreWolf).";
    };

    sddm = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable SDDM Wayland login manager with the native Enyxma Qt6 theme.";
      };

      style = lib.mkOption {
        type = lib.types.enum ["solid" "glass"];
        default = "solid";
        description = "Surface profile for the Enyxma SDDM login card.";
      };

      accent = lib.mkOption {
        type = lib.types.str;
        default = "#f0b429";
        description = "Primary accent hex color for the Enyxma SDDM theme.";
      };

      wallpaper = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Optional background image path for the Enyxma SDDM theme.";
      };
    };

    fonts.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install default Enyxma typography and icon fonts.";
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.bluetooth = {
      enable = lib.mkDefault true;
      powerOnBoot = lib.mkDefault true;
      settings.General = {
        Experimental = lib.mkDefault true;
        FastConnectable = lib.mkDefault true;
      };
    };

    environment.sessionVariables = {
      NIXOS_OZONE_WL = lib.mkDefault "1";
      ELECTRON_OZONE_PLATFORM_HINT = lib.mkDefault "auto";
      MOZ_ENABLE_WAYLAND = lib.mkDefault "1";
      QT_QPA_PLATFORM = lib.mkDefault "wayland;xcb";
      QT_WAYLAND_DISABLE_WINDOWDECORATION = lib.mkDefault "1";
    };

    xdg.portal = {
      enable = lib.mkDefault true;
      extraPortals = [pkgs.xdg-desktop-portal-gtk];
      config = {
        common.default = lib.mkOverride 1100 ["gtk"];
        hyprland = {
          default = lib.mkOverride 1100 ["hyprland" "gtk"];
          "org.freedesktop.impl.portal.FileChooser" = lib.mkDefault ["gtk"];
        };
      };
    };

    environment.systemPackages =
      [
        pkgs.quickshell
        pkgs.awww
        pkgs.matugen
        pkgs.brightnessctl
        pkgs.playerctl
        pkgs.pamixer
        pkgs.cliphist
        pkgs.wl-clipboard
        pkgs.libnotify
        pkgs.grim
        pkgs.slurp
        pkgs.hyprlock
        pkgs.hypridle
        pkgs.hyprsunset
        pkgs.kdePackages.breeze
        pkgs.adwaita-icon-theme
        pkgs.bibata-cursors
        pkgs.papirus-icon-theme
      ]
      ++ lib.optionals cfg.defaultApps [
        pkgs.thunar
        pkgs.thunar-volman
        pkgs.librewolf
      ]
      ++ lib.optionals cfg.sddm.enable [
        sddmThemePkg
      ];

    services = {
      upower.enable = lib.mkDefault true;
      udisks2.enable = lib.mkDefault true;
      gvfs.enable = lib.mkDefault true;
      tumbler.enable = lib.mkDefault true;
      power-profiles-daemon.enable = lib.mkDefault true;
      displayManager = lib.mkIf cfg.sddm.enable {
        defaultSession = lib.mkIf ((config.enyxma.desktop.hyprland.enable or false) || (config.programs.hyprland.enable or false)) (lib.mkDefault "hyprland-uwsm");
        sddm = {
          enable = lib.mkDefault true;
          wayland.enable = lib.mkDefault true;
          theme = lib.mkDefault "enyxma";
          settings.Theme = {
            CursorTheme = lib.mkDefault "Bibata-Modern-Classic";
            CursorSize = lib.mkDefault "24";
          };
        };
      };
    };

    security.pam.services.hyprlock = {};

    fonts = lib.mkIf cfg.fonts.enable {
      enableDefaultPackages = lib.mkDefault true;
      packages = [
        pkgs.nerd-fonts.jetbrains-mono
        pkgs.inter
        pkgs.orbitron
        pkgs.noto-fonts
        pkgs.noto-fonts-cjk-sans
        pkgs.noto-fonts-color-emoji
      ];
      fontconfig.defaultFonts = {
        monospace = lib.mkDefault ["JetBrainsMono Nerd Font"];
        sansSerif = lib.mkDefault ["Inter"];
        serif = lib.mkDefault ["Noto Serif"];
      };
    };
  };
}
