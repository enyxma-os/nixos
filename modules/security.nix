{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.security;
  blockedNpm = pkgs.writeShellScriptBin "npm" ''
    echo "HATA: npm kullanımı bu sistemde kesinlikle yasaktır. pnpm kullanınız." >&2
    echo "Kural referansı: CONSTITUTION.md Madde 2" >&2
    exit 1
  '';
  blockedNpx = pkgs.writeShellScriptBin "npx" ''
    echo "HATA: npx kullanımı bu sistemde kesinlikle yasaktır. pnpm dlx veya Nix derivation kullanınız." >&2
    echo "Kural referansı: CONSTITUTION.md Madde 2" >&2
    exit 1
  '';
in {
  options.enyxma.security = {
    enable = lib.mkEnableOption "Enyxma Zero-Trust Security Baseline";
    banNpm = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Zero-trust policy to ban npm and npx binaries";
    };
    hardenedKernel = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable security hardening sysctl parameters";
    };
  };

  config = lib.mkIf cfg.enable {
    security = {
      sudo = {
        enable = lib.mkDefault true;
        execWheelOnly = lib.mkDefault true;
      };
      polkit.enable = lib.mkDefault true;
    };

    boot.kernel.sysctl = lib.mkIf cfg.hardenedKernel {
      "kernel.kptr_restrict" = lib.mkOverride 900 2;
      "kernel.dmesg_restrict" = lib.mkOverride 900 1;
      "kernel.printk" = lib.mkOverride 900 "3 3 3 3";
      "kernel.unprivileged_bpf_disabled" = lib.mkOverride 900 1;
      "fs.protected_hardlinks" = lib.mkOverride 900 1;
      "fs.protected_symlinks" = lib.mkOverride 900 1;
      "fs.protected_fifos" = lib.mkOverride 900 2;
      "fs.protected_regular" = lib.mkOverride 900 2;
      "fs.suid_dumpable" = lib.mkOverride 900 0;
    };

    environment.systemPackages =
      [
        pkgs.hyprpolkitagent
      ]
      ++ lib.optionals cfg.banNpm [
        blockedNpm
        blockedNpx
        pkgs.pnpm
      ];

    systemd.user.services.hyprpolkitagent = {
      description = "Hyprland Polkit Authentication Agent";
      wantedBy = ["graphical-session.target"];
      partOf = ["graphical-session.target"];
      requisite = ["graphical-session.target"];
      after = ["graphical-session.target"];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
        Restart = "on-failure";
        RestartSec = 1;
        TimeoutStopSec = 10;
        PrivateTmp = true;
        LockPersonality = true;
      };
    };
  };
}
