{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.desktop;
  sddmThemePkg = pkgs.sddm-astronaut.override {
    themeConfig = {
      Background = "Backgrounds/astronaut.png";
      DimBackground = "0.4";
      CropBackground = "true";

      PartialBlur = "true";
      HaveFormBackground = "true";
      FormPosition = "center";
      RoundCorners = "12";

      HideVirtualKeyboard = "true";

      HeaderTextColor = "#c0caf5";
      DateTextColor = "#a9b1d6";
      TimeTextColor = "#7aa2f7";

      BackgroundColor = "#1a1b26";
      DimBackgroundColor = "#1a1b26";
      FormBackgroundColor = "#1f2335";

      LoginFieldBackgroundColor = "#24283b";
      PasswordFieldBackgroundColor = "#24283b";
      LoginFieldTextColor = "#c0caf5";
      PasswordFieldTextColor = "#c0caf5";
      UserIconColor = "#7aa2f7";
      PasswordIconColor = "#7aa2f7";
      PlaceholderTextColor = "#565f89";
      WarningColor = "#292e42";

      LoginButtonBackgroundColor = "#7aa2f7";
      LoginButtonTextColor = "#1a1b26";

      SystemButtonsIconsColor = "#c0caf5";
      SessionButtonTextColor = "#c0caf5";

      DropdownBackgroundColor = "#1f2335";
      DropdownSelectedBackgroundColor = "#292e42";
      DropdownTextColor = "#c0caf5";

      HighlightBackgroundColor = "#292e42";
      HighlightBorderColor = "#7aa2f7";
      HighlightTextColor = "#7aa2f7";

      HoverUserIconColor = "#7dcfff";
      HoverPasswordIconColor = "#7dcfff";
      HoverSystemButtonsIconsColor = "#7dcfff";
      HoverSessionButtonTextColor = "#7dcfff";

      ForceLastUser = "true";
      PasswordFocus = "true";
      HideCompletePassword = "true";
    };
  };
in {
  options.enyxma.desktop = {
    enable = lib.mkEnableOption "Enyxma Wayland Desktop Infrastructure";

    defaultApps = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install default file manager (Thunar) and browser (LibreWolf).";
    };

    sddm.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable SDDM Wayland login manager with Enyxma Tokyo Night Storm theme.";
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

    security.pam.services.swaylock = {};

    services = {
      upower.enable = lib.mkDefault true;
      udisks2.enable = lib.mkDefault true;
      gvfs.enable = lib.mkDefault true;
      tumbler.enable = lib.mkDefault true;
      power-profiles-daemon.enable = lib.mkDefault true;
      xserver.enable = lib.mkIf cfg.sddm.enable (lib.mkDefault true);
      displayManager = lib.mkIf cfg.sddm.enable {
        defaultSession = lib.mkIf ((config.enyxma.desktop.hyprland.enable or false) || (config.programs.hyprland.enable or false)) (lib.mkDefault "hyprland-uwsm");
        sddm = {
          enable = lib.mkDefault true;
          wayland.enable = lib.mkDefault true;
          theme = lib.mkDefault "sddm-astronaut-theme";
          extraPackages = [
            pkgs.kdePackages.qtmultimedia
            pkgs.kdePackages.qtsvg
          ];
          settings.Theme = {
            CursorTheme = lib.mkDefault "breeze_cursors";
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
