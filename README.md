# Enyxma OS Core (`v0.2.0`)

> **Language / Dil:** **English** | [Türkçe](./README.tr.md)

> **Sovereign, Declarative, and Zero-Entropy Operating System Core.**

Enyxma OS is a pure, declarative, and sovereign NixOS core distribution backbone free of desktop dotfile clutter.

System user interfaces, panels, and window manager integrations are managed as independent micro-repositories. The core repository (`enyxma/nixos`) orchestrates hardware abstractions, kernel and bootloader hardening, Btrfs subvolumes, a zero-entropy root filesystem, baseline network policies, and security rules.

---

## 🏛️ Architectural Principles — CONSTITUTION.md

All code and configuration in this repository are governed by [CONSTITUTION.md](./CONSTITUTION.md):

1. **Sovereign Distribution Base:** Not a dotfile or theme collection; an independent Linux operating system backbone.
2. **Zero-Trust:** `npm` and `npx` are strictly forbidden in the system and repository; all dependencies are sourced from the Nix Store with cryptographic hashes.
3. **Zero Entropy & Ephemeral Root:** The root filesystem holds no persistent state. Persistence is explicitly isolated under the `/persist` subvolume.
4. **Modular Namespace:** All system options are declaratively exposed under the `enyxma.*` namespace. Hardcoded user identities and arbitrary hardware paths are prohibited.
5. **Cryptographic Purity:** No plaintext secrets or tokens may be committed; all Git commits are signed with an authorized key.
6. **Code Hygiene:** Code that fails `deadnix`, `statix`, or `alejandra` checks is rejected.

---

## 🧩 Enyxma Lego Architecture

The core system composes external micro-repositories as modular Lego blocks via `flake.nix`:

* **Core Backbone:** `enyxma/nixos` — This repository
* **Window Manager:** `enyxma/hyprland` — Pure Lua Hyprland layer (`hl.dsp.*`)
* **Desktop Shell:** `enyxma/shell` — Quickshell-based dual-theme desktop shell & Settings 2.0
* **Screen Recorder:** `enyxma/record` — Zero-copy GPU screen recorder daemon, Studio UI, and RNNoise module

---

## ⚙️ Core Modules

| Module | Scope | Key Capabilities |
| :--- | :--- | :--- |
| `enyxma.core` | Base System | Flakes, Lix (`useLix`), automatic store optimization, configurable `timeZone` & `locale` with `mkDefault`, core CLI tools |
| `enyxma.hardware` | Hardware & Power | `hardware.graphics`, redistributable firmware, `zramSwap` (`zstd`) |
| `enyxma.security` | Zero-Trust | Sysctl kernel hardening, polkit + `hyprpolkitagent`, sudo, zero-trust `npm`/`npx` ban |
| `enyxma.network` | Network & Firewall | NetworkManager, TCP SYN cookies, strict firewall rules |
| `enyxma.audio` | Audio Stack | Low-latency PipeWire, WirePlumber, PulseAudio compatibility |
| `enyxma.persistence` | Native Impermanence | `/persist` Btrfs bind-mount directory and file management |
| `enyxma.desktop` | Graphics Stack | Hyprland, Wayland environment variables, XDG portals, SDDM, fonts |
| `enyxma.update` | Safe Updates | `enyxma` / `enyxma-update` (`status`, `apply`, `check`, `rollback`, `doctor`), `flake.lock` restore on failed `nix eval`, `nh`, `nvd`, `nom` |

---

## 💾 Disk Architecture — Btrfs Subvolumes

Enyxma OS uses the following Btrfs subvolume hierarchy for zero entropy and state isolation:

```text
[Disk Partition]
├── ESP / FAT32    -> /boot    EFI System Partition
└── NIXOS / Btrfs
    ├── @root      -> /        Ephemeral root, wiped on every boot
    ├── @nix       -> /nix     Nix Store - zstd, noatime
    ├── @persist   -> /persist Persistent state - zstd, noatime, neededForBoot
    └── @home      -> /home    User profiles - zstd, noatime
```

---

## 🚀 Installation & Deployment

### 0. One-Command Starter Template

Initialize a clean starter configuration on any NixOS machine:

```bash
mkdir my-enyxma && cd my-enyxma
nix flake init -t git+https://codeberg.org/enyxma/nixos
```

### 1. Target Machine Configuration

Generate `hardware-configuration.nix` on the target system and wire it into `configuration.nix` (matching `templates/starter/`):

```bash
# Generate hardware profile:
sudo nixos-generate-config --show-hardware-config > hardware-configuration.nix
```

Enable the desired modules declaratively in `configuration.nix`:

```nix
{ lib, ... }:
{
  imports = [
    ./hardware-configuration.nix
  ];

  networking.hostName = lib.mkDefault "enyxma-host";

  boot.loader = {
    systemd-boot.enable = lib.mkDefault true;
    efi.canTouchEfiVariables = lib.mkDefault true;
  };

  enyxma = {
    core = {
      enable = true;
      timeZone = lib.mkDefault "UTC";
      locale = lib.mkDefault "en_US.UTF-8";
    };
    security.enable = true;
    network.enable = true;
    audio.enable = true;
    hardware.enable = true;
    desktop = {
      enable = true;
      hyprland.enable = true;
    };
    shell.enable = true;
    record.enable = true;
  };

  system.stateVersion = "26.05";
}
```

### 2. Build and Activate

```bash
# Activate configuration:
sudo nixos-rebuild switch --flake .#enyxma-host
```

---

## 🛠️ Task Runner — Justfile

Implicit background hooks like `direnv` are not used. All tasks run deterministically via `just`:

```bash
just fmt          # Format code with Alejandra and shfmt
just check        # Run Flake, deadnix, and statix constitutional checks
just scan-secrets # Scan repository for leaked keys, tokens, or temp files
just clean        # Clean build artifacts and temporary files
```

---

## 📜 License

GPL-3.0-or-later — See [LICENSE](./LICENSE) for details. Copyright © 2026 Enyxma OS Contributors.
