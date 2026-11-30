{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.virtualisation;
in {
  options.enyxma.virtualisation = {
    enable = lib.mkEnableOption "Enyxma QEMU/KVM Virtualisation Stack";

    vmStorageDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional custom persistent directory for VM disk images.";
    };

    disableNestedAmd = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Disable AMD nested KVM to reduce VM-escape surface.";
    };

    restrictKvmGroup = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Restrict /dev/kvm device permissions to 0660 root:kvm.";
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.libvirtd = {
      enable = true;
      qemu = {
        package = lib.mkDefault pkgs.qemu_kvm;
        runAsRoot = lib.mkDefault true;
        swtpm.enable = lib.mkDefault true;
      };
    };

    networking = {
      firewall.checkReversePath = lib.mkDefault "loose";
      networkmanager.unmanaged = [
        "interface-name:virbr*"
        "interface-name:vnet*"
      ];
    };

    services.spice-vdagentd.enable = lib.mkDefault true;

    environment.systemPackages = [
      pkgs.virt-manager
      pkgs.virt-viewer
      pkgs.spice
      pkgs.spice-gtk
      pkgs.spice-protocol
      pkgs.bridge-utils
      pkgs.dnsmasq
      pkgs.ebtables
    ];

    systemd.tmpfiles.rules = lib.mkIf (cfg.vmStorageDir != null) [
      "d ${cfg.vmStorageDir} 0711 root root -"
    ];

    boot.extraModprobeConfig = lib.mkIf cfg.disableNestedAmd (lib.mkAfter ''
      options kvm-amd nested=0
    '');

    services.udev.extraRules = lib.mkIf cfg.restrictKvmGroup ''
      KERNEL=="kvm", GROUP="kvm", MODE="0660", OPTIONS+="static_node=kvm"
    '';
  };
}
