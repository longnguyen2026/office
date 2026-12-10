#!/bin/bash
set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${CYAN}========================================================${NC}"
echo -e "${CYAN}   CẤU HÌNH ĐỊNH DẠNG NGÀY CHUẨN D/M/YYYY CHO WPS 12      ${NC}"
echo -e "${CYAN}========================================================${NC}"

# 1. Kiểm tra nếu WPS đang chạy
WPS_PROCS="wps|et|wpp|wpspdf|wpsoffice|ksolaunch"
if pgrep -xE "$WPS_PROCS" >/dev/null 2>&1; then
    echo -e "${YELLOW}[WARN] Phát hiện WPS Office đang mở. Cần đóng WPS để tránh ghi đè mất cấu hình.${NC}"
    if [ -r /dev/tty ]; then
        printf "Bạn có muốn đóng toàn bộ WPS Office ngay bây giờ không? [y/N]: " > /dev/tty
        read -r REPLY < /dev/tty
        if [[ "$REPLY" =~ ^[Yy]$ ]]; then
            killall -9 wps et wpp wpspdf wpsoffice ksolaunch wpscloudsvr 2>/dev/null || true
            sleep 1
            echo -e "${GREEN}[OK] Đã đóng toàn bộ tiến trình WPS Office.${NC}"
        else
            echo -e "${RED}[ABORT] Hủy thao tác để bảo vệ dữ liệu đang mở.${NC}"
            exit 1
        fi
    else
        echo -e "${RED}[ERROR] Không thể xác nhận qua terminal. Vui lòng đóng WPS thủ công rồi chạy lại.${NC}"
        exit 1
    fi
else
    echo -e "${GREEN}[OK] No main WPS processes are running.${NC}"
fi

# 2. Kích hoạt locale en_GB.UTF-8 trên hệ thống
if ! locale -a 2>/dev/null | grep -qiE '^en_GB\.utf-?8$'; then
    echo -e "${CYAN}[INFO] Đang kích hoạt locale en_GB.UTF-8...${NC}"
    if [ "$EUID" -eq 0 ]; then
        sed -i 's/^# *\(en_GB\.UTF-8 UTF-8\)/\1/' /etc/locale.gen 2>/dev/null || true
        locale-gen en_GB.UTF-8 >/dev/null 2>&1 || true
    else
        sudo sed -i 's/^# *\(en_GB\.UTF-8 UTF-8\)/\1/' /etc/locale.gen 2>/dev/null || true
        sudo locale-gen en_GB.UTF-8 >/dev/null 2>&1 || true
    fi
fi

# 3. Tạo wrapper toàn hệ thống tại /usr/local/bin (ưu tiên cao hơn /usr/bin, chặn mọi cách mở WPS)
echo -e "${CYAN}[INFO] Tạo wrapper toàn hệ thống tại /usr/local/bin...${NC}"
for app in wps et wpp wpspdf; do
    if [ -x "/usr/bin/$app" ]; then
        WRAPPER_SYS="/usr/local/bin/$app"
        if [ "$EUID" -eq 0 ]; then
            cat << EOF > "$WRAPPER_SYS"
#!/bin/bash
export LC_TIME="en_GB.UTF-8"
export LC_NUMERIC="en_US.UTF-8"
exec /usr/bin/$app "\$@"
EOF
            chmod +x "$WRAPPER_SYS"
        else
            sudo bash -c "cat << 'EOF' > '$WRAPPER_SYS'
#!/bin/bash
export LC_TIME=\"en_GB.UTF-8\"
export LC_NUMERIC=\"en_US.UTF-8\"
exec /usr/bin/$app \"\$@\"
EOF
chmod +x '$WRAPPER_SYS'"
        fi
        echo -e "${GREEN}[OK] Installed global wrapper: $WRAPPER_SYS${NC}"
    fi
done

# 4. Xác định danh sách user cần cấu hình
TARGET_HOMES=()
if [ "$EUID" -eq 0 ]; then
    for dir in /home/*; do
        [ -d "$dir" ] || continue
        u=$(basename "$dir")
        id "$u" &>/dev/null && TARGET_HOMES+=("$dir")
    done
else
    TARGET_HOMES+=("$HOME")
fi

# 5. Vá các file .desktop (kể cả desktop shortcut nếu có) & cập nhật Office.conf cho từng user
for USER_HOME in "${TARGET_HOMES[@]}"; do
    TARGET_USER=$(basename "$USER_HOME")
    TARGET_GROUP=$(id -gn "$TARGET_USER" 2>/dev/null || echo "$TARGET_USER")

    # Dọn wrapper cũ ở ~/.local/bin nếu có để tránh rối
    rm -f "$USER_HOME/.local/bin/wps-launch-dmy"

    APP_DIR="$USER_HOME/.local/share/applications"
    mkdir -p "$APP_DIR"
    for sys_desktop in /usr/share/applications/*wps*.desktop; do
        [ -f "$sys_desktop" ] || continue
        base_name=$(basename "$sys_desktop")
        local_desktop="$APP_DIR/$base_name"
        cp -f "$sys_desktop" "$local_desktop"
        sed -i 's|^Exec=/usr/bin/\(wps\|et\|wpp\|wpspdf\)|Exec=/usr/local/bin/\1|g' "$local_desktop"
        echo -e "${GREEN}[OK] Patched $local_desktop${NC}"
    done

    # Cập nhật Office.conf (dùng strict=False để gộp section [6.0] trùng lặp)
    CONF_DIR="$USER_HOME/.config/Kingsoft"
    CONF_FILE="$CONF_DIR/Office.conf"
    mkdir -p "$CONF_DIR"

    python3 - "$CONF_FILE" << 'PYEOF'
import configparser
import os
import sys

conf_path = sys.argv[1]
config = configparser.ConfigParser(strict=False, interpolation=None)
config.optionxform = str

if os.path.exists(conf_path):
    config.read(conf_path, encoding="utf-8")

if not config.has_section("General"):
    config.add_section("General")
config.set("General", "languages", "en_US")

if not config.has_section("6.0"):
    config.add_section("6.0")
config.set("6.0", "common\\Locale", "2057")
config.set("6.0", "et\\DateFormat", "d/m/yyyy")

with open(conf_path, "w", encoding="utf-8") as f:
    config.write(f, space_around_delimiters=False)
PYEOF

    echo -e "${GREEN}[OK] Updated $CONF_FILE (merged [6.0] safely)${NC}"

    if [ "$EUID" -eq 0 ]; then
        chown -R "$TARGET_USER:$TARGET_GROUP" "$APP_DIR" "$CONF_DIR" 2>/dev/null || true
        USER_ID=$(id -u "$TARGET_USER" 2>/dev/null || true)
        if [ -n "$USER_ID" ] && [ -S "/run/user/$USER_ID/bus" ]; then
            sudo -u "$TARGET_USER" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$USER_ID/bus" update-desktop-database "$APP_DIR" 2>/dev/null || true
            sudo -u "$TARGET_USER" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$USER_ID/bus" kbuildsycoca6 2>/dev/null || sudo -u "$TARGET_USER" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$USER_ID/bus" kbuildsycoca5 2>/dev/null || true
        fi
    else
        update-desktop-database "$APP_DIR" 2>/dev/null || true
        kbuildsycoca6 2>/dev/null || kbuildsycoca5 2>/dev/null || true
    fi
done

echo -e "${GREEN}[SUCCESS] Hoàn tất cấu hình định dạng ngày d/m/yyyy trên WPS Office 12!${NC}"
