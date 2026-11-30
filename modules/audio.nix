{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.audio;
in {
  options.enyxma.audio = {
    enable = lib.mkEnableOption "Enyxma Low-Latency Audio Stack";

    lowLatency = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Apply PipeWire low-latency quantum tuning (disable if using an external low-latency module).";
    };
  };

  config = lib.mkIf cfg.enable {
    services.pulseaudio.enable = lib.mkDefault false;
    security.rtkit.enable = lib.mkDefault true;

    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      wireplumber.enable = true;

      extraConfig.pipewire."92-low-latency" = lib.mkIf cfg.lowLatency {
        "context.properties" = {
          "default.clock.rate" = 48000;
          "default.clock.quantum" = 256;
          "default.clock.min-quantum" = 64;
          "default.clock.max-quantum" = 512;
        };
      };

      extraConfig.pipewire-pulse."92-low-latency" = lib.mkIf cfg.lowLatency {
        "pulse.properties" = {
          "pulse.min.req" = "32/48000";
          "pulse.default.req" = "64/48000";
          "pulse.max.req" = "512/48000";
        };
      };
    };

    environment.systemPackages = [
      pkgs.pulseaudio
      pkgs.pavucontrol
    ];
  };
}
