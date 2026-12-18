{
  description = "Enyxma OS starter configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    enyxma = {
      url = "git+https://codeberg.org/enyxma/nixos";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.hyprland.follows = "enyxma-hyprland";
      inputs.shell.follows = "enyxma-shell";
      inputs.record.follows = "enyxma-record";
    };

    enyxma-hyprland = {
      url = "git+https://codeberg.org/enyxma/hyprland";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    enyxma-shell = {
      url = "git+https://codeberg.org/enyxma/shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    enyxma-record = {
      url = "git+https://codeberg.org/enyxma/record";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.quickshell.follows = "enyxma-shell/quickshell";
    };
  };

  outputs = {
    nixpkgs,
    enyxma,
    enyxma-hyprland,
    enyxma-shell,
    enyxma-record,
    ...
  }: {
    nixosConfigurations.enyxma-host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        enyxma.nixosModules.default
        enyxma-hyprland.nixosModules.default
        enyxma-shell.nixosModules.default
        enyxma-record.nixosModules.default
        ./configuration.nix
      ];
    };
  };
}
