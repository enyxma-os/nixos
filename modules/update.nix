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
            summary_tr = f"Tüm girdiler güncel · En eski {oldest_days} gün"
            summary_en = f"All inputs up to date · Oldest {oldest_days}d"
        else:
            summary_tr = f"{stale_count} girdi {stale_days} günden eski · En eski {oldest_days} gün"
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

      AVAIL_GB=$(df -BG --output=avail /nix/store 2>/dev/null | tail -n 1 | tr -dc '0-9' || echo "99")
      if [ -n "$AVAIL_GB" ] && [ "$AVAIL_GB" -lt 5 ]; then
        echo -e "''${YELLOW}Yetersiz disk alani:''${RESET} /nix/store uzerinde yalnizca ''${AVAIL_GB} GiB bos yer var (en az 5 GiB onerilir)."
        echo -e "Once ''${CYAN}nh clean all''${RESET} ile eski nesilleri temizleyip tekrar deneyin."
        exit 1
      fi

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
      cleanup_lock_backup() {
        if [ -n "$LOCK_BACKUP" ] && [ -f "$LOCK_BACKUP" ]; then
          rm -f "$LOCK_BACKUP"
        fi
      }
      trap cleanup_lock_backup EXIT

      if [ -f "$FLAKE_DIR/flake.lock" ]; then
        LOCK_BACKUP=$(mktemp)
        cp "$FLAKE_DIR/flake.lock" "$LOCK_BACKUP"
      fi

      echo -e "Guncellenecek girdiler: ''${CYAN}$INPUTS''${RESET}"
      read -r -a INPUT_ARR <<< "$INPUTS"
      (cd "$FLAKE_DIR" && nix flake update "''${INPUT_ARR[@]}")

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

  enyxmaDoctorPy = pkgs.writeText "enyxma-doctor.py" ''
    import glob
    import json
    import os
    import shutil
    import subprocess
    import sys

    AS_JSON = "--json" in sys.argv
    WRITE_LOGS = "--logs" in sys.argv

    checks = []

    def add(group, name, status, detail, hint=""):
        checks.append({
            "group": group,
            "name": name,
            "status": status,
            "detail": detail,
            "hint": hint,
        })

    def run(cmd, env=None, timeout=4):
        try:
            p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, env=env)
            return p.returncode, p.stdout.strip(), p.stderr.strip()
        except Exception as e:
            return 1, "", str(e)

    env = os.environ.copy()
    xrd = env.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    env["XDG_RUNTIME_DIR"] = xrd

    if not env.get("WAYLAND_DISPLAY"):
        socks = sorted(glob.glob(os.path.join(xrd, "wayland-*")))
        socks = [s for s in socks if not s.endswith(".lock")]
        if socks:
            env["WAYLAND_DISPLAY"] = os.path.basename(socks[0])

    if not env.get("HYPRLAND_INSTANCE_SIGNATURE"):
        hdir = os.path.join(xrd, "hypr")
        if os.path.isdir(hdir):
            insts = sorted(os.listdir(hdir), key=lambda d: os.path.getmtime(os.path.join(hdir, d)), reverse=True)
            for d in insts:
                if os.path.exists(os.path.join(hdir, d, ".socket.sock")):
                    env["HYPRLAND_INSTANCE_SIGNATURE"] = d
                    break

    # 1. Session & Environment
    if os.environ.get("WAYLAND_DISPLAY"):
        add("session", "WAYLAND_DISPLAY", "OK", os.environ["WAYLAND_DISPLAY"])
    elif env.get("WAYLAND_DISPLAY"):
        add("session", "WAYLAND_DISPLAY", "WARN", f"Ortamda yok, soket algilandi: {env['WAYLAND_DISPLAY']}", "SSH/TTY disinda masaustu terminalinden calistirin")
    else:
        add("session", "WAYLAND_DISPLAY", "FAIL", "Aktif Wayland oturumu bulunamadi")

    if env.get("QS_CONFIG_PATH"):
        add("session", "QS_CONFIG_PATH", "WARN", f"Global tanimli: {env['QS_CONFIG_PATH']}", "enyxma-nixos guncellemesi ile kaldirilmasi onerilir")
    else:
        add("session", "QS_CONFIG_PATH", "OK", "Global kirlenme yok")

    rc_pol, out_pol, _ = run(["systemctl", "--user", "is-active", "hyprpolkitagent"], env=env)
    polkit = shutil.which("hyprpolkitagent") or shutil.which("polkit-gnome-authentication-agent-1")
    if rc_pol == 0:
        add("session", "Polkit GUI Ajani", "OK", "hyprpolkitagent.service active")
    elif polkit:
        add("session", "Polkit GUI Ajani", "OK", os.path.basename(polkit))
    else:
        add("session", "Polkit GUI Ajani", "WARN", "hyprpolkitagent aktif degil", "enyxma.security.enable = true ile kurulur")

    # 2. Hyprland & Lua API
    if shutil.which("hyprctl") and env.get("HYPRLAND_INSTANCE_SIGNATURE"):
        rc, out, err = run(["hyprctl", "configerrors"], env=env)
        if rc == 0 and not out:
            add("hyprland", "hyprctl configerrors", "OK", "Yapilandirma hatasi yok")
        elif rc == 0:
            add("hyprland", "hyprctl configerrors", "FAIL", out.splitlines()[0], "hyprctl configerrors ile detaylari inceleyin")
        else:
            add("hyprland", "hyprctl configerrors", "WARN", err or "Hyprland soketine ulasilamadi")

        rc_ev, out_ev, err_ev = run(["hyprctl", "eval", "assert(type(hl) == 'table' and type(hl.dsp) == 'table')"], env=env)
        if rc_ev == 0 and out_ev == "ok":
            add("hyprland", "Lua Dispatcher API", "OK", "hl.dsp.* canli dogrulandi")
        else:
            add("hyprland", "Lua Dispatcher API", "FAIL", err_ev or out_ev or "hl.dsp dogrulanamadi")
    else:
        add("hyprland", "Hyprland IPC", "WARN", "Aktif Hyprland ornegi bulunamadi")

    for bin_name in ("hypridle", "hyprlock"):
        p = shutil.which(bin_name)
        add("hyprland", bin_name, "OK" if p else "FAIL", p or "PATH icinde bulunamadi")

    # 3. Enyxma Shell & State
    rc_sh, out_sh, _ = run(["systemctl", "--user", "is-active", "enyxma-shell"], env=env)
    add("shell", "enyxma-shell.service", "OK" if rc_sh == 0 else "FAIL", out_sh or "inactive")

    rc_pid, pid_out, _ = run(["pgrep", "-f", "quickshell.*enyxma-shell"])
    if rc_pid == 0 and pid_out:
        pid = pid_out.splitlines()[0]
        try:
            with open(f"/proc/{pid}/environ", "rb") as f:
                raw_env = f.read().decode("utf-8", errors="ignore").split("\0")
            path_line = next((x[5:] for x in raw_env if x.startswith("PATH=")), "")
            if "/run/current-system/sw/bin" in path_line:
                add("shell", "enyxma-shell PATH", "OK", "/run/current-system/sw/bin mevcut")
            else:
                add("shell", "enyxma-shell PATH", "FAIL", "/run/current-system/sw/bin eksik", "enyxma-shell guncelleyip servisi yeniden baslatin")
        except Exception as e:
            add("shell", "enyxma-shell PATH", "WARN", str(e))

    cfg_dir = os.path.join(os.path.expanduser("~"), ".config", "enyxma")
    for fname in ("settings.json", "colors.json"):
        fpath = os.path.join(cfg_dir, fname)
        if not os.path.exists(fpath):
            add("shell", f"enyxma/{fname}", "WARN", "Henuz olusturulmamis")
        else:
            try:
                with open(fpath, "r", encoding="utf-8") as f:
                    json.load(f)
                add("shell", f"enyxma/{fname}", "OK", "Gecerli JSON")
            except Exception as e:
                add("shell", f"enyxma/{fname}", "FAIL", f"Bozuk JSON: {e}")

    # 4. Audio, Portals & Record
    for unit in ("pipewire", "wireplumber", "xdg-desktop-portal", "xdg-desktop-portal-hyprland", "enyxma-recordd", "enyxma-record-studio"):
        rc_u, out_u, _ = run(["systemctl", "--user", "is-active", unit], env=env)
        if unit == "enyxma-record-studio" and rc_u != 0 and shutil.which("enyxma-record-studio"):
            add("services", unit, "OK", "on-demand (hazir)")
        else:
            st = "OK" if rc_u == 0 else ("WARN" if unit.startswith("enyxma-record") else "FAIL")
            add("services", unit, st, out_u or "inactive")

    plugin_manifest = os.path.join(cfg_dir, "plugins", "record", "manifest.json")
    if os.path.exists(plugin_manifest):
        add("record", "KAYIT Bar Eklentisi", "OK", plugin_manifest)
    else:
        add("record", "KAYIT Bar Eklentisi", "WARN", "manifest.json bulunamadi", "enyxma.record.enable = true ve tmpfiles kontrol edin")

    if shutil.which("enyxma-record"):
        rc_r, out_r, err_r = run(["enyxma-record", "status", "--json"], env=env)
        if rc_r == 0:
            add("record", "enyxma-record IPC", "OK", "Daemon yanit veriyor")
        else:
            add("record", "enyxma-record IPC", "WARN", err_r or "Daemon yanit vermedi")

    runtime_dir = os.environ.get("XDG_RUNTIME_DIR")
    log_path = os.path.join(runtime_dir, "enyxma-doctor.log") if runtime_dir and os.path.isdir(runtime_dir) else None
    if WRITE_LOGS:
        _, j_out, _ = run([
            "journalctl", "--user",
            "-u", "enyxma-shell", "-u", "enyxma-recordd", "-u", "enyxma-record-studio",
            "-b", "-n", "120", "--no-pager"
        ], env=env, timeout=6)
        payload = json.dumps(checks, indent=2, ensure_ascii=False) + "\n\n=== USER JOURNAL ===\n" + j_out + "\n"
        if log_path:
            fd = os.open(log_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
            with os.fdopen(fd, "w", encoding="utf-8") as lf:
                lf.write(payload)
        else:
            import tempfile
            fd, log_path = tempfile.mkstemp(prefix="enyxma-doctor-", suffix=".log")
            with os.fdopen(fd, "w", encoding="utf-8") as lf:
                lf.write(payload)

    ok_n = sum(1 for c in checks if c["status"] == "OK")
    warn_n = sum(1 for c in checks if c["status"] == "WARN")
    fail_n = sum(1 for c in checks if c["status"] == "FAIL")

    if AS_JSON:
        print(json.dumps({"ok": ok_n, "warn": warn_n, "fail": fail_n, "checks": checks}, indent=2, ensure_ascii=False))
    else:
        GREEN, YELLOW, RED, CYAN, RESET, BOLD = "\033[32m", "\033[33m", "\033[31m", "\033[36m", "\033[0m", "\033[1m"
        print(f"{CYAN}{BOLD}Enyxma OS Sistem Sagligi (enyxma doctor){RESET}")
        print("")
        last_g = None
        for c in checks:
            if c["group"] != last_g:
                last_g = c["group"]
                print(f"{BOLD}[{last_g.upper()}]{RESET}")
            col = GREEN if c["status"] == "OK" else (YELLOW if c["status"] == "WARN" else RED)
            print(f"  {col}[{c['status']:4s}]{RESET} {c['name']:<28s} {c['detail']}")
            if c["hint"]:
                print(f"         -> {c['hint']}")
        print("")
        print(f"Ozet: {GREEN}{ok_n} OK{RESET}, {YELLOW}{warn_n} WARN{RESET}, {RED}{fail_n} FAIL{RESET}")
        if WRITE_LOGS:
            print(f"Gunluk dosyasi: {log_path}")

    sys.exit(1 if fail_n > 0 else 0)
  '';

  enyxmaDoctor = pkgs.writeShellScriptBin "enyxma-doctor" ''
    exec ${pkgs.python3}/bin/python3 ${enyxmaDoctorPy} "$@"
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
      doctor)
        exec ${enyxmaDoctor}/bin/enyxma-doctor "$@"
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
        echo "  doctor [--json] [--logs]        Tum Enyxma bilesenlerinin sagligini denetler"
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
      enyxmaDoctor
      enyxmaCli
    ];

    systemd.user.services.enyxma-update-check = lib.mkIf cfg.weeklyCheck.enable {
      description = "Enyxma Passive Weekly Flake Freshness Check";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${enyxmaUpdate}/bin/enyxma-update status --quiet --notify";
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateNetwork = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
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
