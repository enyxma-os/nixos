{
  config,
  lib,
  ...
}: {
  options.enyxma.hardware = {
    enable = lib.mkEnableOption "Enyxma Universal Hardware and Storage Defaults";
  };

  config = lib.mkIf config.enyxma.hardware.enable {
    hardware = {
      enableRedistributableFirmware = lib.mkDefault true;
      graphics = {
        enable = lib.mkDefault true;
        enable32Bit = lib.mkDefault true;
      };
    };

    zramSwap = {
      enable = lib.mkDefault true;
      algorithm = lib.mkDefault "zstd";
    };

    services = {
      fwupd.enable = lib.mkDefault true;
      fstrim = {
        enable = lib.mkDefault true;
        interval = lib.mkDefault "weekly";
      };
    };
  };
}
