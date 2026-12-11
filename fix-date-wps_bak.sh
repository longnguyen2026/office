#!/usr/bin/env bash
set -euo pipefail

TARGET_LOCALE="en_GB.UTF-8"
WPS_PROCS=("wpsoffice" "wps" "et" "wpp" "wpscloudsvr")

# Identify the desktop user when this installer is run with sudo.
REAL_USER="${SUDO_USER:-${USER:-}}"
if [[ -z "$REAL_USER" || "$REAL_USER" == "root" ]]; then
    REAL_USER="$(logname 2>/dev/null || true)"
fi
if [[ -z "$REAL_USER" || "$REAL_USER" == "root" ]]; then
    echo "[ERR] Cannot identify the normal user. Run with: sudo bash $0"
    exit 1
fi

REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"
if [[ -z "$REAL_HOME" || ! -d "$REAL_HOME" ]]; then
    echo "[ERR] Cannot find home directory for $REAL_USER"
    exit 1
fi

list_wps_pids() {
    local proc
    for proc in "${WPS_PROCS[@]}"; do
        pgrep -u "$REAL_USER" -x "$proc" 2>/dev/null || true
    done | awk 'NF && !seen[$0]++'
}

has_running_wps() {
    [[ -n "$(list_wps_pids)" ]]
}

close_wps_after_confirmation() {
    if ! has_running_wps; then
        echo "[OK] No main WPS processes are running."
        return
    fi

    echo "=================================================================="
    echo "[WARNING] WPS is running for user: $REAL_USER"
    echo "PIDs: $(list_wps_pids | tr '\n' ' ')"
    echo "The installer needs to close WPS once so the next launch starts"
    echo "with the new locale. Save all documents before continuing."
    echo "=================================================================="
    if [[ ! -r /dev/tty ]]; then
        echo "[ERR] No interactive terminal. Close WPS manually and run again."
        exit 1
    fi

    local reply=""
    read -r -p "Close WPS and continue? [y/N]: " reply </dev/tty
    case "${reply,,}" in
        y|yes)
            echo "[INFO] Sending TERM to WPS..."
            local proc
            for proc in "${WPS_PROCS[@]}"; do
                pkill -TERM -u "$REAL_USER" -x "$proc" 2>/dev/null || true
            done
            # Wait up to 8 seconds for WPS to exit normally.
            for _ in {1..8}; do
                has_running_wps || break
                sleep 1
            done
            if has_running_wps; then
                echo "[WARNING] Some WPS processes did not exit; sending KILL."
                for proc in "${WPS_PROCS[@]}"; do
                    pkill -KILL -u "$REAL_USER" -x "$proc" 2>/dev/null || true
                done
                sleep 1
            fi
            if has_running_wps; then
                echo "[ERR] WPS is still running. Stop it manually, then rerun."
                exit 1
            fi
            echo "[OK] WPS closed."
            ;;
        *)
            echo "[CANCELLED] Save and close WPS, then rerun the installer."
            exit 0
            ;;
    esac
}

# Ensure the locale used by the known-working manual command exists.
ensure_locale() {
    if ! locale -a | grep -qiE '^en_GB\.utf8$'; then
        echo "[INFO] Generating $TARGET_LOCALE..."
        locale-gen "$TARGET_LOCALE"
    fi
    if ! locale -a | grep -qiE '^en_GB\.utf8$'; then
        echo "[ERR] $TARGET_LOCALE is still unavailable after locale-gen."
        exit 1
    fi
}

install_launcher_wrapper() {
    local bin_dir="$REAL_HOME/.local/bin"
    local wrapper="$bin_dir/wps-launch-dmy"
    install -d -m 0755 -o "$REAL_USER" -g "$(id -gn "$REAL_USER")" "$bin_dir"

    cat > "$wrapper" <<'WRAPPER'
#!/usr/bin/env bash
# Start WPS with the same locale combination verified to parse DD/MM/YYYY.
set -e
export LC_ALL="en_GB.UTF-8"
export LANG="en_GB.UTF-8"
export LANGUAGE="en_GB:en"

if [[ $# -lt 1 ]]; then
    echo "Usage: wps-launch-dmy /usr/bin/et|/usr/bin/wps [arguments...]" >&2
    exit 2
fi

program="$1"
shift
case "$program" in
    /usr/bin/et|/usr/bin/wps)
        exec "$program" "$@"
        ;;
    *)
        echo "Refusing unexpected WPS executable: $program" >&2
        exit 2
        ;;
esac
WRAPPER
    chmod 0755 "$wrapper"
    chown "$REAL_USER:$(id -gn "$REAL_USER")" "$wrapper"
    echo "[OK] Installed wrapper: $wrapper"
}

patch_desktop_file() {
    local source="$1" destination="$2" executable="$3" file_name="$4"
    [[ -f "$source" ]] || return 0

    install -d -m 0755 -o "$REAL_USER" -g "$(id -gn "$REAL_USER")" "$(dirname "$destination")"
    cp "$source" "$destination"

    # Patch only the Desktop Entry group, preserve the rest of the vendor file.
    python3 - "$destination" "$REAL_HOME/.local/bin/wps-launch-dmy" "$executable" "$file_name" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
wrapper = sys.argv[2]
program = sys.argv[3]
name = sys.argv[4]
lines = path.read_text(encoding="utf-8").splitlines()

# Desktop Entry quoting: quote executable paths and escape backslashes/quotes.
def dq(value):
    return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'

new_exec = f"Exec={dq(wrapper)} {program}"
if name == "wps-office-et.desktop":
    new_exec += " %F"
elif name == "wps-office-prometheus.desktop":
    new_exec += " %F"
else:
    new_exec += " %U"

out = []
in_desktop_entry = False
seen_exec = False
seen_dbus = False
inserted_dbus = False
for line in lines:
    if line.startswith("[") and line.endswith("]"):
        if in_desktop_entry and not inserted_dbus:
            out.append("DBusActivatable=false")
            inserted_dbus = True
        in_desktop_entry = (line == "[Desktop Entry]")
        out.append(line)
        continue
    if in_desktop_entry and line.startswith("Exec=") and not seen_exec:
        out.append(new_exec)
        seen_exec = True
    elif in_desktop_entry and line.startswith("DBusActivatable="):
        out.append("DBusActivatable=false")
        seen_dbus = True
        inserted_dbus = True
    else:
        out.append(line)

if in_desktop_entry and not inserted_dbus:
    out.append("DBusActivatable=false")
if not seen_exec:
    raise SystemExit(f"No Exec= entry found in {path}")

path.write_text("\n".join(out) + "\n", encoding="utf-8")
PY
    chown "$REAL_USER:$(id -gn "$REAL_USER")" "$destination"
    chmod 0644 "$destination"
    echo "[OK] Patched $destination"
}

verify_installation() {
    local wrapper="$REAL_HOME/.local/bin/wps-launch-dmy"
    local et_desktop="$REAL_HOME/.local/share/applications/wps-office-et.desktop"

    echo
    echo "===== VERIFY WPS DMY LAUNCHER ====="
    if [[ -x "$wrapper" ]] && grep -q 'LC_ALL="en_GB.UTF-8"' "$wrapper"; then
        echo "[OK] Wrapper exists and exports LC_ALL=en_GB.UTF-8"
    else
        echo "[MISS] Wrapper missing or incorrect"
    fi

    if [[ -f "$et_desktop" ]] && grep -q 'wps-launch-dmy.* /usr/bin/et' "$et_desktop" && grep -q '^DBusActivatable=false$' "$et_desktop"; then
        echo "[OK] Spreadsheets desktop entry calls the wrapper; D-Bus activation disabled"
        grep -E '^(Exec|DBusActivatable)=' "$et_desktop"
    else
        echo "[MISS] Spreadsheets desktop entry is not correctly patched"
    fi

    echo
    echo "[INFO] This verifies launcher configuration, not a running WPS process."
    echo "[INFO] Start WPS from the Applications m#!/usr/bin/env bash
set -euo pipefail

TARGET_LOCALE="en_GB.UTF-8"
WPS_PROCS=("wpsoffice" "wps" "et" "wpp" "wpscloudsvr")

# Identify the desktop user when this installer is run with sudo.
REAL_USER="${SUDO_USER:-${USER:-}}"
if [[ -z "$REAL_USER" || "$REAL_USER" == "root" ]]; then
    REAL_USER="$(logname 2>/dev/null || true)"
fi
if [[ -z "$REAL_USER" || "$REAL_USER" == "root" ]]; then
    echo "[ERR] Cannot identify the normal user. Run with: sudo bash $0"
    exit 1
fi

REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"
if [[ -z "$REAL_HOME" || ! -d "$REAL_HOME" ]]; then
    echo "[ERR] Cannot find home directory for $REAL_USER"
    exit 1
fi

list_wps_pids() {
    local proc
    for proc in "${WPS_PROCS[@]}"; do
        pgrep -u "$REAL_USER" -x "$proc" 2>/dev/null || true
    done | awk 'NF && !seen[$0]++'
}

has_running_wps() {
    [[ -n "$(list_wps_pids)" ]]
}

close_wps_after_confirmation() {
    if ! has_running_wps; then
        echo "[OK] No main WPS processes are running."
        return
    fi

    echo "=================================================================="
    echo "[WARNING] WPS is running for user: $REAL_USER"
    echo "PIDs: $(list_wps_pids | tr '\n' ' ')"
    echo "The installer needs to close WPS once so the next launch starts"
    echo "with the new locale. Save all documents before continuing."
    echo "=================================================================="
    if [[ ! -r /dev/tty ]]; then
        echo "[ERR] No interactive terminal. Close WPS manually and run again."
        exit 1
    fi

    local reply=""
    read -r -p "Close WPS and continue? [y/N]: " reply </dev/tty
    case "${reply,,}" in
        y|yes)
            echo "[INFO] Sending TERM to WPS..."
            local proc
            for proc in "${WPS_PROCS[@]}"; do
                pkill -TERM -u "$REAL_USER" -x "$proc" 2>/dev/null || true
            done
            # Wait up to 8 seconds for WPS to exit normally.
            for _ in {1..8}; do
                has_running_wps || break
#!/usr/bin/env bash
set -euo pipefail

TARGET_LOCALE="en_GB.UTF-8"
WPS_PROCS=("wpsoffice" "wps" "et" "wpp" "wpscloudsvr")

# Identify the desktop user when this installer is run with sudo.
REAL_USER="${SUDO_USER:-${USER:-}}"
if [[ -z "$REAL_USER" || "$REAL_USER" == "root" ]]; then
    REAL_USER="$(logname 2>/dev/null || true)"
fi
if [[ -z "$REAL_USER" || "$REAL_USER" == "root" ]]; then
    echo "[ERR] Cannot identify the normal user. Run with: sudo bash $0"
    exit 1
fi

REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"
if [[ -z "$REAL_HOME" || ! -d "$REAL_HOME" ]]; then
    echo "[ERR] Cannot find home directory for $REAL_USER"
    exit 1
fi

list_wps_pids() {
    local proc
    for proc in "${WPS_PROCS[@]}"; do
        pgrep -u "$REAL_USER" -x "$proc" 2>/dev/null || true
    done | awk 'NF && !seen[$0]++'
}

has_running_wps() {
    [[ -n "$(list_wps_pids)" ]]
}

close_wps_after_confirmation() {
    if ! has_running_wps; then
        echo "[OK] No main WPS processes are running."
        return
    fi

    echo "=================================================================="
    echo "[WARNING] WPS is running for user: $REAL_USER"
    echo "PIDs: $(list_wps_pids | tr '\n' ' ')"
    echo "The installer needs to close WPS once so the next launch starts"
    echo "with the new locale. Save all documents before continuing."
    echo "=================================================================="
    if [[ ! -r /dev/tty ]]; then
        echo "[ERR] No interactive terminal. Close WPS manually and run again."
        exit 1
    fi

    local reply=""
    read -r -p "Close WPS and continue? [y/N]: " reply </dev/tty
    case "${reply,,}" in
        y|yes)
            echo "[INFO] Sending TERM to WPS..."
            local proc
            for proc in "${WPS_PROCS[@]}"; do
                pkill -TERM -u "$REAL_USER" -x "$proc" 2>/dev/null || true
            done
            # Wait up to 8 seconds for WPS to exit normally.
            for _ in {1..8}; do
                has_running_wps || break
enu, then check /proc/PID/environ."
}

# Main installation
close_wps_after_confirmation
ensure_locale
install_launcher_wrapper

LOCAL_APPS="$REAL_HOME/.local/share/applications"
patch_desktop_file \
    /usr/share/applications/wps-office-et.desktop \
    "$LOCAL_APPS/wps-office-et.desktop" \
    /usr/bin/et wps-office-et.desktop
patch_desktop_file \
    /usr/share/applications/wps-office-prometheus.desktop \
    "$LOCAL_APPS/wps-office-prometheus.desktop" \
    /usr/bin/wps wps-office-prometheus.desktop
patch_desktop_file \
    /usr/share/applications/wps-office-wps.desktop \
    "$LOCAL_APPS/wps-office-wps.desktop" \
    /usr/bin/wps wps-office-wps.desktop

# Keep the existing spreadsheet separator preferences unchanged.
KS_DIR="$REAL_HOME/.config/Kingsoft"
KS_CONF="$KS_DIR/Office.conf"
install -d -m 0755 -o "$REAL_USER" -g "$(id -gn "$REAL_USER")" "$KS_DIR"
touch "$KS_CONF"
python3 - "$KS_CONF" <<'PY'
import configparser, sys
path = sys.argv[1]
cp = configparser.RawConfigParser()
cp.optionxform = str
cp.read(path, encoding="utf-8")
if not cp.has_section("et"):
    cp.add_section("et")
cp.set("et", "UseSystemSeparators", "false")
cp.set("et", "DecimalSeparator", ".")
cp.set("et", "ThousandsSeparator", ",")
with open(path, "w", encoding="utf-8") as f:
    cp.write(f, space_around_delimiters=False)
PY
chown "$REAL_USER:$(id -gn "$REAL_USER")" "$KS_CONF"

update-desktop-database "$LOCAL_APPS" 2>/dev/null || true
if command -v kbuildsycoca6 >/dev/null 2>&1; then
    runuser -u "$REAL_USER" -- env HOME="$REAL_HOME" kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
fi

verify_installation

echo
echo "[DONE] WPS DMY launcher installed for $REAL_USER."
echo "Open WPS Spreadsheets from the Applications menu."
echo "If you use a pinned old taskbar icon, unpin it and pin the updated menu entry again."
