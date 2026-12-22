# Enyxma OS Core

> **Dil:** [English](./README.md) | **Türkçe**

Geçici Btrfs kök, modüler `enyxma.*` seçenekleri ve bağımsız masaüstü flake'leri üzerine kurulu deklaratif NixOS çekirdeği.

## Hızlı Başlangıç

Herhangi bir NixOS makinesinde başlangıç iskeleti oluşturun:

```bash
mkdir my-enyxma && cd my-enyxma && \
  nix flake init -t git+https://codeberg.org/enyxma/nixos
```

Donanım profilini üretip sistemi uygulayın:

```bash
sudo nixos-generate-config --show-hardware-config > hardware-configuration.nix
sudo nixos-rebuild switch --flake .#enyxma-host
```

## Bileşenler

Enyxma OS bağımsız repoları `flake.nix` üzerinden birleştirir:

- `enyxma/nixos` — NixOS çekirdek, donanım, güvenlik, Btrfs kalıcılık ve güvenli güncelleme
- `enyxma/hyprland` — Saf Lua Hyprland yapılandırması (`hl.dsp.*`)
- `enyxma/shell` — Solid/Glass yüzey profilli Quickshell masaüstü kabuğu, Ayarlar ve Enyxma Kit
- `enyxma/record` — Sıfır kopya GPU ekran kaydedici, Stüdyo arayüzü ve PipeWire RNNoise

## Çekirdek Modüller

| Modül | Kapsam | Yetenekler |
| :--- | :--- | :--- |
| `enyxma.core` | Taban | Flakes, Lix, store optimizasyonu, `timeZone` ve `locale` varsayılanları |
| `enyxma.hardware` | Donanım | `hardware.graphics`, firmware, `zstd` ile `zramSwap` |
| `enyxma.security` | Güvenlik | Sysctl sertleştirme, polkit + `hyprpolkitagent`, sudo, `npm`/`npx` yasağı |
| `enyxma.network` | Ağ | NetworkManager, TCP SYN cookies, güvenlik duvarı |
| `enyxma.audio` | Ses | PipeWire, WirePlumber, PulseAudio uyumluluğu |
| `enyxma.persistence` | Kalıcılık | `/persist` Btrfs bind-mount dizin ve dosyaları |
| `enyxma.desktop` | Grafik | Hyprland, Wayland ortamı, XDG portalları, SDDM, yazı tipleri |
| `enyxma.update` | Güncelleme | `enyxma-update` (`status`, `apply`, `check`, `rollback`, `doctor`), `nh`, `nvd`, `nom` |

## Btrfs Düzeni

```text
[Disk]
├── ESP / FAT32  -> /boot
└── NIXOS / Btrfs
    ├── @root    -> /        Geçici kök
    ├── @nix     -> /nix     Nix Store (zstd, noatime)
    ├── @persist -> /persist Kalıcı veriler (neededForBoot)
    └── @home    -> /home    Kullanıcı profilleri
```

## İlkeler

Mimari kurallar [CONSTITUTION.md](./CONSTITUTION.md) içindedir: Nix Store tabanlı bağımlılıklar, geçici kök, `enyxma.*` isim alanı yalıtımı, imzalı commit'ler ve `deadnix`/`statix`/`alejandra` denetimleri.

## Geliştirme

```bash
just fmt          # Alejandra ve shfmt biçimlendirme
just check        # Flake, deadnix ve statix kontrolleri
just scan-secrets # Gitleaks gizli anahtar taraması
just clean        # Derleme artıklarını temizle
```

## Lisans

GPL-3.0-or-later — [LICENSE](./LICENSE)
