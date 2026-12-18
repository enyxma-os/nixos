{
  config,
  lib,
  ...
}:
with lib; let
  cfg = config.enyxma.persistence;
in {
  options.enyxma.persistence = {
    enable = mkEnableOption "Enyxma Native Impermanence";
    persistPath = mkOption {
      type = types.str;
      default = "/persist";
      description = "Path to persistent storage subvolume";
    };
    directories = mkOption {
      type = types.listOf types.str;
      default = [
        "/var/log"
        "/var/lib/nixos"
        "/var/lib/systemd"
        "/var/lib/sddm"
        "/var/lib/bluetooth"
        "/var/lib/alsa"
        "/etc/NetworkManager/system-connections"
      ];
      description = "Directories to bind mount from persist";
    };
    files = mkOption {
      type = types.listOf types.str;
      default = [
        "/etc/machine-id"
        "/etc/ssh/ssh_host_ed25519_key"
        "/etc/ssh/ssh_host_ed25519_key.pub"
        "/etc/ssh/ssh_host_rsa_key"
        "/etc/ssh/ssh_host_rsa_key.pub"
      ];
      description = "Files to link from persist";
    };
  };

  config = mkIf cfg.enable {
    fileSystems =
      (listToAttrs (map (dir: {
          name = dir;
          value = {
            device = "${cfg.persistPath}${dir}";
            fsType = "none";
            options = ["bind" "noexec" "nodev" "nosuid"];
            depends = [cfg.persistPath];
          };
        })
        cfg.directories))
      // {
        "${cfg.persistPath}" = {
          neededForBoot = true;
        };
      };

    systemd.tmpfiles.rules =
      (map (dir: "d ${cfg.persistPath}${dir} 0755 root root -") cfg.directories)
      ++ (map (file: "d ${cfg.persistPath}${builtins.dirOf file} 0755 root root -") cfg.files)
      ++ (map (file: "L+ ${file} - - - - ${cfg.persistPath}${file}") cfg.files)
      ++ [
        "z ${cfg.persistPath}/etc/NetworkManager/system-connections 0700 root root -"
        "z ${cfg.persistPath}/var/lib/bluetooth 0700 root root -"
        "z ${cfg.persistPath}/etc/ssh/ssh_host_ed25519_key 0600 root root -"
        "z ${cfg.persistPath}/etc/ssh/ssh_host_rsa_key 0600 root root -"
      ]
      ++ lib.optional config.services.displayManager.sddm.enable "z ${cfg.persistPath}/var/lib/sddm 0750 sddm sddm -";
  };
}
