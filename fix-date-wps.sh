#!/usr/bin/env bash
set -euo pipefail

TARGET_LOCALE="en_GB.UTF-8"
WPS_PROCS=("wpsoffice" "wps" "et" "wpp" "wpscloudsvr")

# Xac dinh user thuong va thu muc home thuc te khi chay qua sudo
REAL_USER="${SUDO_USER:-${USER:-}}"
if [ -z "$REAL_USER" ] || [ "$REAL_USER" = "root" ]; then
    REAL_USER="$(logname 2>/dev/null || true)"
fi
if [ -z "$REAL_USER" ] || [ "$REAL_USER" = "root" ]; then
    echo "[ERR] Khong xac dinh duoc user thuong. Hay chay: curl -fsSL ... | sudo bash"
    exit 1
fi

REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"
if [ -z "$REAL_HOME" ] || [ ! -d "$REAL_HOME" ]; then
    echo "[ERR] Khong tim thay thu muc home cua user: $REAL_USER"
    exit 1
fi

list_wps_pids() {
    local proc pids=""
    for proc in "${WPS_PROCS[@]}"; do
        pids+=$(pgrep -u "$REAL_USER" -x "$proc" 2>/dev/null || true)
        pids+=$'\n'
    done
    printf '%s\n' "$pids" | awk 'NF && !seen[$0]++'
}

has_running_wps() {
    [ -n "$(list_wps_pids)" ]
}

force_close_wps() {
    local proc
    for proc in "${WPS_PROCS[@]}"; do
        pkill -u "$REAL_USER" -x "$proc" 2>/dev/null || true
    done
    pkill -u "$REAL_USER" -f "/opt/kingsoft/wps-office/office6/" 2>/dev/null || true
    sleep 1
}

# ==============================================================================
# 0. HOI XAC NHAN TRUOC KHI DONG WPS & CHAY CAI DAT
# ==============================================================================
confirm_and_close_wps() {
    if ! has_running_wps; then
        echo "[OK] Khong co tien trinh WPS nao dang chay."
        echo ""
        return 0
    fi

    echo "========================================================================"
    echo "[CANH BAO] Phat hien WPS Office dang chay tren user: $REAL_USER"
    echo "PID dang chay: $(list_wps_pids | tr '\n' ' ')"
    echo "Neu chon 'y', script se dong tat ca tien trinh WPS de ap dung cau hinh."
    echo "Neu con file chua save, hay chon 'n' de luu file va dong WPS truoc."
    echo "========================================================================"

    if [ ! -r /dev/tty ]; then
        echo "[ERR] Khong co /dev/tty de hoi xac nhan. Hay dong WPS roi chay lai."
        exit 1
    fi

    local reply=""
    read -r -p "Tiep tuc dong WPS va cai dat? [y/N]: " reply </dev/tty
    case "${reply,,}" in
        y|yes)
            echo "[INFO] Dang dong tat ca tien trinh WPS cua $REAL_USER..."
            force_close_wps
            echo "[OK] Da dong WPS, tiep tuc cai dat."
            echo ""
            ;;
        *)
            echo "[DUNG] Da huy de ban luu file. Hay dong WPS roi chay lai lenh."
            exit 0
            ;;
    esac
}

# Nhan dien Linux Mint hoac Kubuntu
DISTRO_ID="unknown"
if [ -f /etc/os-release ]; then
    . /etc/os-release
    if [[ "${ID:-}" == "linuxmint" ]] || [[ "${ID_LIKE:-}" == *"linuxmint"* ]]; then
        DISTRO_ID="mint"
    elif [[ "${ID:-}" == "ubuntu" ]] && { [[ "${XDG_CURRENT_DESKTOP:-}" == *"KDE"* ]] || dpkg -l 2>/dev/null | grep -qE '^\S+\s+(kubuntu-desktop|plasma-desktop)\b'; }; then
        DISTRO_ID="kubuntu"
    elif [[ "${ID:-}" == "ubuntu" ]]; then
        DISTRO_ID="ubuntu"
    else
        DISTRO_ID="${ID:-unknown}"
    fi
fi

# ==============================================================================
# 1. CAI DAT CAU HINH DD/MM/YYYY CHO HE DIEU HANH & WPS SPREADSHEETS 12
# ==============================================================================
install_date_fix() {
    echo "=== [1/2] CAI DAT CAU HINH DD/MM/YYYY ($DISTRO_ID | user: $REAL_USER) ==="

    if ! locale -a | grep -qi "^en_GB\.utf8$\|^en_GB\.UTF-8$"; then
        locale-gen "${TARGET_LOCALE}"
    fi
    update-locale

    touch /etc/default/locale
    if grep -q '^LC_TIME=' /etc/default/locale; then
        sed -i "s/^LC_TIME=.*/LC_TIME=\"${TARGET_LOCALE}\"/" /etc/default/locale
    else
        echo "LC_TIME=\"${TARGET_LOCALE}\"" >> /etc/default/locale
    fi

    USER_PROFILE="${REAL_HOME}/.profile"
    touch "$USER_PROFILE"
    if grep -q '^export LC_TIME=' "$USER_PROFILE"; then
        sed -i "s/^export LC_TIME=.*/export LC_TIME=\"${TARGET_LOCALE}\"/" "$USER_PROFILE"
    else
        echo "export LC_TIME=\"${TARGET_LOCALE}\"" >> "$USER_PROFILE"
    fi

    if [ "$DISTRO_ID" = "kubuntu" ]; then
        KDE_LOCALE_CONF="${REAL_HOME}/.config/plasma-localerc"
        mkdir -p "${REAL_HOME}/.config"
        if [ ! -f "$KDE_LOCALE_CONF" ]; then
            cat > "$KDE_LOCALE_CONF" <<EOF
[Formats]
LC_TIME=${TARGET_LOCALE}
EOF
        else
            python3 - "$KDE_LOCALE_CONF" "$TARGET_LOCALE" <<'PY'
import configparser, sys
path, loc = sys.argv[1], sys.argv[2]
cp = configparser.RawConfigParser()
cp.optionxform = str
cp.read(path, encoding="utf-8")
if not cp.has_section("Formats"):
    cp.add_section("Formats")
cp.set("Formats", "LC_TIME", loc)
with open(path, "w", encoding="utf-8") as f:
    cp.write(f, space_around_delimiters=False)
PY
        fi
    fi

    LOCAL_APPS="${REAL_HOME}/.local/share/applications"
    mkdir -p "$LOCAL_APPS"
    for df in /usr/share/applications/wps-office-et.desktop /usr/share/applications/wps-office-prometheus.desktop /usr/share/applications/wps-office-wps.desktop; do
        if [ -f "$df" ]; then
            base="$(basename "$df")"
            cp -f "$df" "$LOCAL_APPS/$base"
            sed -i "s|^Exec=\([^[:space:]]*\)|Exec=env LC_ALL=${TARGET_LOCALE} LANG=${TARGET_LOCALE} LANGUAGE=en_GB:en \1|" "$LOCAL_APPS/$base"
        fi
    done
    update-desktop-database "$LOCAL_APPS" 2>/dev/null || true

    KS_DIR="${REAL_HOME}/.config/Kingsoft"
    KS_CONF="${KS_DIR}/Office.conf"
    mkdir -p "$KS_DIR"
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

    chown -R "${REAL_USER}:${REAL_USER}" "$KS_DIR" "$LOCAL_APPS" "$USER_PROFILE"
    [ "$DISTRO_ID" = "kubuntu" ] && [ -f "${REAL_HOME}/.config/plasma-localerc" ] && \
        chown "${REAL_USER}:${REAL_USER}" "${REAL_HOME}/.config/plasma-localerc" || true

    echo "-> Da xong buoc cai dat."
    echo ""
}

# ==============================================================================
# 2. KIEM TRA TRANG THAI DA AP DUNG TREN MINT / KUBUNTU & WPS 12
# ==============================================================================
verify_date_fix() {
    echo "=== [2/2] KIEM TRA TRANG THAI AP DUNG ($DISTRO_ID | user: $REAL_USER) ==="

    if locale -a | grep -qi "^en_GB\.utf8$\|^en_GB\.UTF-8$"; then
        echo "[OK]   Locale ${TARGET_LOCALE} da co"
    else
        echo "[MISS] Locale ${TARGET_LOCALE} chua co"
    fi

    if grep -q "^LC_TIME=[\"']\?${TARGET_LOCALE}[\"']\?" /etc/default/locale 2>/dev/null; then
        echo "[OK]   /etc/default/locale -> $(grep '^LC_TIME=' /etc/default/locale)"
    else
        echo "[MISS] /etc/default/locale chua dat LC_TIME=${TARGET_LOCALE}"
    fi

    if grep -q "^export LC_TIME=[\"']\?${TARGET_LOCALE}[\"']\?" "${REAL_HOME}/.profile" 2>/dev/null; then
        echo "[OK]   ${REAL_HOME}/.profile -> $(grep '^export LC_TIME=' "${REAL_HOME}/.profile")"
    else
        echo "[MISS] ${REAL_HOME}/.profile chua dat export LC_TIME=${TARGET_LOCALE}"
    fi

    if [ "$DISTRO_ID" = "kubuntu" ]; then
        if grep -q "^LC_TIME=${TARGET_LOCALE}" "${REAL_HOME}/.config/plasma-localerc" 2>/dev/null; then
            echo "[OK]   Kubuntu plasma-localerc -> LC_TIME=${TARGET_LOCALE}"
        else
            echo "[MISS] Kubuntu plasma-localerc chua dat LC_TIME=${TARGET_LOCALE}"
        fi
    else
        echo "[INFO] Khong phai Kubuntu ($DISTRO_ID) -> bo qua plasma-localerc"
    fi

    ET_DESKTOP="${REAL_HOME}/.local/share/applications/wps-office-et.desktop"
    if [ -f "$ET_DESKTOP" ] && grep -q "LC_ALL=${TARGET_LOCALE}" "$ET_DESKTOP"; then
        echo "[OK]   WPS Spreadsheets desktop -> $(grep -m1 '^Exec=' "$ET_DESKTOP")"
    else
        echo "[MISS] WPS Spreadsheets desktop chua ep LC_ALL=${TARGET_LOCALE}"
    fi

    KS_CONF="${REAL_HOME}/.config/Kingsoft/Office.conf"
    if [ -f "$KS_CONF" ] && grep -q "^UseSystemSeparators=false" "$KS_CONF"; then
        echo "[OK]   Office.conf -> UseSystemSeparators=false"
    else
        echo "[MISS] Office.conf chua dat UseSystemSeparators=false"
    fi
}

confirm_and_close_wps
install_date_fix
verify_date_fix
