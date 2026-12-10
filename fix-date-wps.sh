#!/usr/bin/env bash
set -euo pipefail

# 1. Xác định user thực khi chạy qua sudo
TARGET_USER="${SUDO_USER:-${USER:-$(id -un)}}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
[ -n "$TARGET_HOME" ] || TARGET_HOME="$HOME"

# 2. Đọc thông tin hệ điều hành
OS_ID=""
OS_NAME=""
if [ -r /etc/os-release ]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  OS_ID="${ID:-}"
  OS_NAME="${PRETTY_NAME:-}"
fi

DESKTOP_ENV="${XDG_CURRENT_DESKTOP:-}${KDE_SESSION_VERSION:-}"

DISTRO="unknown"
if echo "$OS_ID $OS_NAME" | grep -qiE "linuxmint|mint"; then
  DISTRO="mint"
elif echo "$OS_ID $OS_NAME $DESKTOP_ENV" | grep -qiE "kubuntu|kde|plasma"; then
  DISTRO="kubuntu"
elif [ "$OS_ID" = "ubuntu" ]; then
  DISTRO="kubuntu"
fi

echo "Phát hiện hệ điều hành: ${OS_NAME:-$OS_ID} -> Nhánh cấu hình: ${DISTRO}"

# 3. Chọn locale chuẩn DMY và bật nếu chưa có
TARGET_LOCALE="en_GB.UTF-8"
if ! locale -a 2>/dev/null | grep -qi "^en_GB\.utf-\?8$" && locale -a 2>/dev/null | grep -qi "^vi_VN\.utf-\?8$"; then
  TARGET_LOCALE="vi_VN.UTF-8"
fi

if ! locale -a 2>/dev/null | grep -qi "^${TARGET_LOCALE%%.*}\.utf-\?8$"; then
  if [ -f /etc/locale.gen ]; then
    sed -i "s/^#\s*${TARGET_LOCALE}/${TARGET_LOCALE}/" /etc/locale.gen
    grep -q "^${TARGET_LOCALE}" /etc/locale.gen || echo "${TARGET_LOCALE} UTF-8" >> /etc/locale.gen
  fi
  locale-gen "$TARGET_LOCALE"
fi

# 4. Cấu hình chung cho user
PROFILE_FILE="${TARGET_HOME}/.profile"
if ! grep -q "LC_TIME=${TARGET_LOCALE}" "$PROFILE_FILE" 2>/dev/null; then
  {
    echo ""
    echo "# Cấu hình chuẩn ngày tháng DMY"
    echo "export LC_TIME=\"${TARGET_LOCALE}\""
  } >> "$PROFILE_FILE"
  chown "${TARGET_USER}:${TARGET_USER}" "$PROFILE_FILE" 2>/dev/null || true
fi

# 5. Nhánh riêng cho Kubuntu (KDE Plasma) vs Linux Mint
case "$DISTRO" in
  kubuntu)
    KDE_CFG_DIR="${TARGET_HOME}/.config"
    KDE_LOCALE_RC="${KDE_CFG_DIR}/plasma-localerc"
    mkdir -p "$KDE_CFG_DIR"
    if [ ! -f "$KDE_LOCALE_RC" ]; then
      cat > "$KDE_LOCALE_RC" <<EOF
[Formats]
LC_TIME=${TARGET_LOCALE}
EOF
    elif grep -q "^\[Formats\]" "$KDE_LOCALE_RC"; then
      if grep -q "^LC_TIME=" "$KDE_LOCALE_RC"; then
        sed -i "s/^LC_TIME=.*/LC_TIME=${TARGET_LOCALE}/" "$KDE_LOCALE_RC"
      else
        sed -i "/^\[Formats\]/a LC_TIME=${TARGET_LOCALE}" "$KDE_LOCALE_RC"
      fi
    else
      printf "\n[Formats]\nLC_TIME=%s\n" "$TARGET_LOCALE" >> "$KDE_LOCALE_RC"
    fi
    chown -R "${TARGET_USER}:${TARGET_USER}" "$KDE_CFG_DIR" 2>/dev/null || true
    ;;
  mint|*)
    # Linux Mint dùng cấu hình ~/.profile và wrapper WPS chuẩn
    :
    ;;
esac

# 6. Tạo wrapper cho WPS 12
REAL_WPS="/usr/bin/wps"
if [ ! -x "$REAL_WPS" ] && [ -x "/opt/kingsoft/wps-office/office6/wps" ]; then
  REAL_WPS="/opt/kingsoft/wps-office/office6/wps"
fi

cat > /usr/local/bin/wps <<EOF
#!/usr/bin/env bash
export LC_TIME="${TARGET_LOCALE}"
export LC_ALL="${TARGET_LOCALE}"
export LANG="${TARGET_LOCALE}"
exec "${REAL_WPS}" "\$@"
EOF
chmod +x /usr/local/bin/wps

# 7. Tạo file mẫu .xlsx có định dạng d/m/yyyy nếu có python3 + openpyxl
TEMPLATE_DIR="${TARGET_HOME}/.local/share/wps-templates"
TEMPLATE_FILE="${TEMPLATE_DIR}/template_d_m_yyyy.xlsx"
mkdir -p "$TEMPLATE_DIR"
chown -R "${TARGET_USER}:${TARGET_USER}" "${TARGET_HOME}/.local/share" 2>/dev/null || true

if python3 -c "import openpyxl" 2>/dev/null; then
  python3 - "$TEMPLATE_FILE" <<'PYEOF'
import datetime
import sys
import openpyxl

out_path = sys.argv[1]
wb = openpyxl.Workbook()
ws = wb.active
ws.title = "Sheet1"

base_date = datetime.date(2026, 11, 1)
for idx in range(60):
    cell = ws.cell(row=idx + 1, column=1, value=base_date + datetime.timedelta(days=idx))
    cell.number_format = "d/m/yyyy"

ws.column_dimensions["A"].width = 14
wb.save(out_path)
PYEOF
  chown "${TARGET_USER}:${TARGET_USER}" "$TEMPLATE_FILE" 2>/dev/null || true
fi

echo "Xong nhánh [${DISTRO}] với locale ${TARGET_LOCALE}. Đăng xuất/đăng nhập lại để áp dụng đầy đủ."
