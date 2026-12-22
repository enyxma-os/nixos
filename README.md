# Enyxma OS Core

> **Language:** **English** | [Türkçe](./README.tr.md)

Declarative NixOS core backbone with ephemeral Btrfs root, modular `enyxma.*` options, and decoupled desktop flakes.

## Quickstart

Initialize a starter configuration on any NixOS machine:

```bash
mkdir my-enyxma && cd my-enyxma && \
  nix flake init -t git+https://codeberg.org/enyxma/nixos
```

Generate your hardware profile and build:

```bash
sudo nixos-generate-config --show-hardware-config > hardware-configuration.nix
sudo nixos-rebuild switch --flake .#enyxma-host
```

## Components

Enyxma OS composes independent repositories via `flake.nix`:

- `enyxma/nixos` — NixOS core, hardware, security, Btrfs persistence, and safe updates
- `enyxma/hyprland` — Pure Lua Hyprland configuration (`hl.dsp.*`)
- `enyxma/shell` — Adaptive Solid/Glass Quickshell desktop shell, Settings, and Enyxma Kit
- `enyxma/record` — Zero-copy GPU screen recorder daemon, Studio UI, and PipeWire RNNoise

## Core Modules

| Module | Scope | Capabilities |
| :--- | :--- | :--- |
| `enyxma.core` | Base | Flakes, Lix, store optimization, `timeZone` & `locale` defaults, core CLI tools |
| `enyxma.hardware` | Hardware | `hardware.graphics`, firmware, `zramSwap` with `zstd` |
| `enyxma.security` | Security | Sysctl hardening, polkit + `hyprpolkitagent`, sudo, `npm`/`npx` ban |
| `enyxma.network` | Network | NetworkManager, TCP SYN cookies, firewall defaults |
| `enyxma.audio` | Audio | PipeWire, WirePlumber, PulseAudio compatibility |
| `enyxma.persistence` | State | `/persist` Btrfs bind-mount directories and files |
| `enyxma.desktop` | Graphics | Hyprland, Wayland env, XDG portals, SDDM, fonts |
| `enyxma.update` | Updates | `enyxma-update` (`status`, `apply`, `check`, `rollback`, `doctor`), `nh`, `nvd`, `nom` |

## Btrfs Layout

```text
[Disk]
├── ESP / FAT32  -> /boot
└── NIXOS / Btrfs
    ├── @root    -> /        Ephemeral root
    ├── @nix     -> /nix     Nix Store (zstd, noatime)
    ├── @persist -> /persist Persistent state (neededForBoot)
    └── @home    -> /home    User profiles
```

## Principles

Governance rules live in [CONSTITUTION.md](./CONSTITUTION.md): zero-trust Nix store dependencies, ephemeral root, `enyxma.*` namespace isolation, signed commits, and `deadnix`/`statix`/`alejandra` checks.

## Development

```bash
just fmt          # Format with Alejandra and shfmt
just check        # Flake, deadnix, and statix checks
just scan-secrets # Secret scan with gitleaks
just clean        # Remove build artifacts
```

## License

GPL-3.0-or-later — [LICENSE](./LICENSE)
