{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.enyxma.update;
  defaultFlakePath =
    if cfg.flakePath != null
    then cfg.flakePath
    else "";

  flakeStatusPy = pkgs.writeText "enyxma-flake-status.py" ''
    import datetime
    import json
    import os
    import re
    import subprocess
    import sys

    TAG_RE = re.compile(r"^v?\d+\.\d+")

    def main():
        if len(sys.argv) < 3:
            sys.exit(1)
        flake_dir = sys.argv[1]
        stale_days = int(sys.argv[2])
        quiet = "--quiet" in sys.argv[3:]
        notify = "--notify" in sys.argv[3:]
        mode = "status"
        if "--list-group" in sys.argv[3:]:
            idx = sys.argv.index("--list-group")
            mode = sys.argv[idx + 1] if idx + 1 < len(sys.argv) else "all"

        lock_path = os.path.join(flake_dir, "flake.lock")
        if not os.path.isfile(lock_path):
            if not quiet:
                print(f"HATA: {lock_path} bulunamadi.", file=sys.stderr)
            sys.exit(1)

        with open(lock_path, "r", encoding="utf-8") as f:
            data = json.load(f)

        root_inputs = data.get("nodes", {}).get("root", {}).get("inputs", {})
        now = datetime.datetime.now(datetime.timezone.utc)
        rows = []
        stale_count = 0
        oldest_days = 0

        for name, node_key in sorted(root_inputs.items()):
            if not isinstance(node_key, str):
                continue
            node = data.get("nodes", {}).get(node_key, {})
            loc = node.get("locked", {})
            orig = node.get("original", {})
            lm = loc.get("lastModified")
            ref = orig.get("ref") or loc.get("ref") or "-"
            rev = (loc.get("rev") or "")[:7]
            is_pinned = bool(TAG_RE.match(str(ref)))
            if lm:
                dt = datetime.datetime.fromtimestamp(lm, datetime.timezone.utc)
                date_str = dt.strftime("%Y-%m-%d")
                age_days = max(0, (now - dt).days)
            else:
                date_str = "?"
                age_days = 0

            is_stale = (not is_pinned) and (age_days > stale_days)
            if is_stale:
                stale_count += 1
            if (not is_pinned) and age_days > oldest_days:
                oldest_days = age_days

            rows.append({
                "name": name,
                "date": date_str,
                "ageDays": age_days,
                "ref": ref,
                "rev": rev,
                "pinned": is_pinned,
                "stale": is_stale,
            })

        if mode != "status":
            selected = []
            for r in rows:
                n = r["name"]
                if r["pinned"]:
                    continue
                if mode == "enyxma":
                    if n.startswith("enyxma") or n in ("hyprland", "shell", "record"):
                        selected.append(n)
                elif mode == "unstable":
                    if n in ("nixpkgs-unstable", "nix-gaming", "nixos-hardware", "sops-nix", "impermanence"):
                        selected.append(n)
                elif mode == "stable":
                    if n in ("nixpkgs", "home-manager"):
                        selected.append(n)
                elif mode == "all":
                    selected.append(n)
            print(" ".join(selected))
            return

        if stale_count == 0:
            summary_tr = f"Tum girdiler guncel · En eski {oldest_days} gun"
            summary_en = f"All inputs fresh · Oldest {oldest_days}d"
        else:
            summary_tr = f"{stale_count} girdi {stale_days} gunden eski · En eski {oldest_days} gun"
            summary_en = f"{stale_count} inputs older than {stale_days}d · Oldest {oldest_days}d"

        cache_root = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
        cache_dir = os.path.join(cache_root, "enyxma")
        os.makedirs(cache_dir, exist_ok=True)
        cache_file = os.path.join(cache_dir, "update-status.json")
        tmp_file = cache_file + ".tmp"
        payload = {
            "checkedAt": now.strftime("%Y-%m-%d %H:%M UTC"),
            "flakeDir": flake_dir,
            "staleThresholdDays": stale_days,
            "totalInputs": len(rows),
            "staleCount": stale_count,
            "oldestDays": oldest_days,
            "summaryTr": summary_tr,
            "summaryEn": summary_en,
            "inputs": rows,
        }
        with open(tmp_file, "w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False, indent=2)
        os.replace(tmp_file, cache_file)

        if not quiet:
            CYAN = "\033[1;36m"
            GREEN = "\033[1;32m"
            YELLOW = "\033[1;33m"
            RED = "\033[1;31m"
            DIM = "\033[2m"
            RESET = "\033[0m"
            print(f"{CYAN}✦ Enyxma Flake Guncellik Durumu{RESET}  ({flake_dir})")
            print(f"{CYAN}────────────────────────────────────────────────────────────────{RESET}")
            print(f"{'Girdi':20s} {'Tarih':12s} {'Yas':8s} {'Dal / Surum':18s} {'Commit'}")
            for r in rows:
                if r["pinned"]:
                    col = DIM
                    age_s = "sabitli"
                elif r["ageDays"] >= 30:
                    col = RED
                    age_s = f"{r['ageDays']}g"
                elif r["ageDays"] > stale_days:
                    col = YELLOW
                    age_s = f"{r['ageDays']}g"
                else:
                    col = GREEN
                    age_s = f"{r['ageDays']}g"
                print(f"{r['name']:20s} {r['date']:12s} {col}{age_s:8s}{RESET} {r['ref'][:17]:18s} {r['rev']}")
            print("")
            print(f"Ozet: {summary_tr}")

        if notify and stale_count > 0:
            notify_bin = "${pkgs.libnotify}/bin/notify-send"
            if os.path.exists(notify_bin):
                subprocess.run(
                    [
                        notify_bin,
                        "-a", "Enyxma OS",
                        "Enyxma Guncellik Kontrolu",
                        f"{summary_tr} — detay: enyxma status",
                    ],
                    check=False,
                )

    if __name__ == "__main__":
        main()
  '';

  enyxmaUpdate = pkgs.writeShellScriptBin "enyxma-update" ''
    set -euo pipefail

    BOLD="\033[1m"
    CYAN="\033[1;36m"
    GREEN="\033[1;32m"
    YELLOW="\033[1;33m"
    RED="\033[1;31m"
    RESET="\033[0m"

    DEFAULT_FLAKE="${defaultFlakePath}"
    STALE_DAYS="${toString cfg.staleDays}"

    find_flake_dir() {
      if [ -n "''${ENYXMA_FLAKE_DIR:-}" ] && [ -f "$ENYXMA_FLAKE_DIR/flake.nix" ]; then
        echo "$ENYXMA_FLAKE_DIR"
      elif [ -n "$DEFAULT_FLAKE" ] && [ -f "$DEFAULT_FLAKE/flake.nix" ]; then
        echo "$DEFAULT_FLAKE"
      elif [ -n "''${NH_FLAKE:-}" ] && [ -f "$NH_FLAKE/flake.nix" ]; then
        echo "$NH_FLAKE"
      elif [ -f "/persist/nixos-config/flake.nix" ]; then
        echo "/persist/nixos-config"
      elif [ -f "/persist/enyxma/flake.nix" ]; then
        echo "/persist/enyxma"
      elif [ -f "$HOME/enyxma/flake.nix" ]; then
        echo "$HOME/enyxma"
      elif [ -f "./flake.nix" ]; then
        pwd
      else
        echo "$HOME/enyxma"
      fi
    }

    FLAKE_DIR=$(find_flake_dir)
    TARGET_HOST=$(hostname 2>/dev/null || echo "nixos")

    show_header() {
      echo -e "''${CYAN}✦ Enyxma OS Guncelleme Yoneticisi''${RESET}"
      echo -e "''${CYAN}─────────────────────────────────────────────────────''${RESET}"
    }

    do_status() {
      shift || true
      ${pkgs.python3}/bin/python3 ${flakeStatusPy} "$FLAKE_DIR" "$STALE_DAYS" "$@"
    }

    do_apply() {
      GROUP="''${2:-all}"
      show_header
      echo -e "''${BOLD}Hedef Dizin:''${RESET} $FLAKE_DIR"
      echo -e "''${BOLD}Hedef Makine:''${RESET} $TARGET_HOST"
      echo -e "''${BOLD}Guncelleme Grubu:''${RESET} $GROUP"
      echo ""

      INPUTS=$(${pkgs.python3}/bin/python3 ${flakeStatusPy} "$FLAKE_DIR" "$STALE_DAYS" --quiet --list-group "$GROUP")
      if [ -z "$INPUTS" ]; then
        echo -e "''${YELLOW}Bu grup icin guncellenecek girdi bulunamadi.''${RESET}"
        exit 0
      fi

      if ! nix eval --raw "$FLAKE_DIR#nixosConfigurations.$TARGET_HOST.config.system.build.toplevel.name" >/dev/null 2>&1; then
        echo -e "''${YELLOW}Hata:''${RESET} $FLAKE_DIR icinde '$TARGET_HOST' hedefi bulunamadi."
        exit 1
      fi

      LOCK_BACKUP=""
      if [ -f "$FLAKE_DIR/flake.lock" ]; then
        LOCK_BACKUP=$(mktemp)
        cp "$FLAKE_DIR/flake.lock" "$LOCK_BACKUP"
      fi

      echo -e "Guncellenecek girdiler: ''${CYAN}$INPUTS''${RESET}"
      (cd "$FLAKE_DIR" && nix flake update $INPUTS)

      echo ""
      echo -e "''${CYAN}✦ Yapilandirma dogrulaniyor (nix eval)...''${RESET}"
      if ! DRV=$(nix eval --raw "$FLAKE_DIR#nixosConfigurations.$TARGET_HOST.config.system.build.toplevel.drvPath"); then
        if [ -n "$LOCK_BACKUP" ] && [ -f "$LOCK_BACKUP" ]; then
          cp "$LOCK_BACKUP" "$FLAKE_DIR/flake.lock"
          rm -f "$LOCK_BACKUP"
          echo -e "''${YELLOW}Dogrulama basarisiz oldu; flake.lock eski haline geri alindi.''${RESET}"
        fi
        exit 1
      fi
      rm -f "$LOCK_BACKUP"
      echo -e "''${GREEN}Dogrulama basarili:''${RESET} $DRV"

      ${pkgs.python3}/bin/python3 ${flakeStatusPy} "$FLAKE_DIR" "$STALE_DAYS" --quiet

      CUR_SYS=$(readlink -f /run/current-system 2>/dev/null || echo "")
      NEEDS_BOOT=0
      if [ -n "$CUR_SYS" ]; then
        CUR_REFS=$(nix-store -qR "$CUR_SYS" 2>/dev/null || true)
        NEW_SYSTEMD=$(nix eval --raw "$FLAKE_DIR#nixosConfigurations.$TARGET_HOST.config.systemd.package.outPath" 2>/dev/null || echo "")
        NEW_KERNEL=$(nix eval --raw "$FLAKE_DIR#nixosConfigurations.$TARGET_HOST.config.boot.kernelPackages.kernel.outPath" 2>/dev/null || echo "")
        if [ -n "$NEW_SYSTEMD" ] && ! printf '%s\n' "$CUR_REFS" | grep -Fxq "$NEW_SYSTEMD"; then
          NEEDS_BOOT=1
        fi
        if [ -n "$NEW_KERNEL" ] && ! printf '%s\n' "$CUR_REFS" | grep -Fxq "$NEW_KERNEL"; then
          NEEDS_BOOT=1
        fi
      fi

      echo ""
      if [ "$NEEDS_BOOT" -eq 1 ]; then
        echo -e "''${YELLOW}Oneri:''${RESET} Cekirdek, systemd veya dbus degisimi tespit edildi. Canli oturumu korumak icin:"
        echo -e "  ''${CYAN}cd $FLAKE_DIR && nh os boot .''${RESET}  ardindan  ''${CYAN}reboot''${RESET}"
      else
        echo -e "''${GREEN}Oneri:''${RESET} Canli gecis icin:"
        echo -e "  ''${CYAN}cd $FLAKE_DIR && nh os switch .''${RESET}"
      fi
    }

    do_check() {
      ${pkgs.python3}/bin/python3 ${flakeStatusPy} "$FLAKE_DIR" "$STALE_DAYS"
      if [ -d "$FLAKE_DIR/.git" ]; then
        BRANCH=$(git -C "$FLAKE_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "main")
        if git -C "$FLAKE_DIR" fetch origin "$BRANCH" --quiet 2>/dev/null; then
          BEHIND=$(git -C "$FLAKE_DIR" rev-list --count "HEAD..origin/$BRANCH" 2>/dev/null || echo "0")
          if [ "$BEHIND" -gt 0 ]; then
            echo ""
            echo -e "''${YELLOW}Uzak depoda $BEHIND yeni commit var:''${RESET}"
            git -C "$FLAKE_DIR" log --oneline --color=always "HEAD..origin/$BRANCH"
          fi
        fi
      fi
    }

    do_rollback() {
      show_header
      echo -e "''${YELLOW}Geri alma islemi baslatiliyor...''${RESET}"
      sudo nixos-rebuild switch --rollback
      echo -e "''${GREEN}Bir onceki Enyxma nesline basariyla donuldu.''${RESET}"
    }

    ACTION="''${1:-status}"

    case "$ACTION" in
      status|--status|-s)
        do_status "$@"
        ;;
      apply|update|--update)
        do_apply "$@"
        ;;
      check|--check|-c)
        do_check
        ;;
      rollback|--rollback|-r)
        do_rollback
        ;;
      *)
        show_header
        echo "Kullanim: enyxma-update <komut>"
        echo ""
        echo "Komutlar:"
        echo "  status [--quiet] [--notify]   Flake kilit yaslarini gosterir ve onbellege yazar"
        echo "  apply [enyxma|unstable|stable|all]  Secilen grubu gunceller ve nix eval ile dogrular"
        echo "  check                         Flake durumu ve uzak git degisikliklerini denetler"
        echo "  rollback                      Bir onceki calisan NixOS nesline geri doner"
        ;;
    esac
  '';

  enyxmaCli = pkgs.writeShellScriptBin "enyxma" ''
    set -euo pipefail
    SUB="''${1:-help}"
    shift || true

    case "$SUB" in
      status)
        exec ${enyxmaUpdate}/bin/enyxma-update status "$@"
        ;;
      apply|update|up)
        exec ${enyxmaUpdate}/bin/enyxma-update apply "$@"
        ;;
      check)
        exec ${enyxmaUpdate}/bin/enyxma-update check "$@"
        ;;
      rollback)
        exec ${enyxmaUpdate}/bin/enyxma-update rollback "$@"
        ;;
      *)
        echo "Enyxma OS Yonetim Komutlari"
        echo ""
        echo "Kullanim: enyxma <komut>"
        echo ""
        echo "Komutlar:"
        echo "  status                          Flake girdi yaslarini ve guncellik tablosunu gosterir"
        echo "  apply [enyxma|unstable|stable|all]  Moduler flake guncellemesi yapar ve dogrular"
        echo "  check                           Flake ve git guncellemelerini denetler"
        echo "  rollback                        Onceki nesle geri doner"
        ;;
    esac
  '';
in {
  options.enyxma.update = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = config.enyxma.core.enable;
      description = "Enable Enyxma Update CLI, NH helper, and optional weekly passive check.";
    };

    flakePath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Default NixOS flake directory for nh and enyxma-update.";
    };

    staleDays = lib.mkOption {
      type = lib.types.int;
      default = 14;
      description = "Age threshold in days before a flake input is flagged as stale.";
    };

    weeklyCheck.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Run a passive weekly read-only flake freshness check with desktop notification.";
    };

    nhClean.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable weekly nh store garbage collection.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.nh = {
      enable = lib.mkDefault true;
      flake = lib.mkIf (cfg.flakePath != null) (lib.mkDefault cfg.flakePath);
      clean = lib.mkIf cfg.nhClean.enable {
        enable = lib.mkDefault true;
        dates = lib.mkDefault "weekly";
        extraArgs = lib.mkDefault "--keep-since 4d --keep 3";
      };
    };

    environment.systemPackages = [
      pkgs.nvd
      pkgs.nix-output-monitor
      enyxmaUpdate
      enyxmaCli
    ];

    systemd.user.services.enyxma-update-check = lib.mkIf cfg.weeklyCheck.enable {
      description = "Enyxma Passive Weekly Flake Freshness Check";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${enyxmaUpdate}/bin/enyxma-update status --quiet --notify";
      };
    };

    systemd.user.timers.enyxma-update-check = lib.mkIf cfg.weeklyCheck.enable {
      description = "Enyxma Passive Weekly Flake Freshness Timer";
      wantedBy = ["timers.target"];
      timerConfig = {
        OnCalendar = "weekly";
        Persistent = true;
        RandomizedDelaySec = "15m";
      };
    };
  };
}
