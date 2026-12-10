#!/usr/bin/env bash
set -euo pipefail

TARGET_USER="${SUDO_USER:-${USER:-$(id -un)}}"
TARGET_HOME="$(getent passwd "$TARGET_USER" 2>/dev/null | cut -d: -f6 || true)"
[ -n "${TARGET_HOME:-}" ] || TARGET_HOME="$HOME"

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

echo "[INFO] Hệ điều hành: ${OS_NAME:-$OS_ID} -> Nhánh: ${DISTRO}"

# Hỏi đóng WPS an toàn nếu đang chạy (đọc từ /dev/tty để không bị kẹt khi chạy qua pipe)
if pgrep -f -i "wps|et|wpp" >/dev/null 2>&1; then
  echo "[WARN] Đang phát hiện tiến trình WPS Office chạy ngầm (có thể làm mất file chưa lưu)."
  if [ -r /dev/tty ]; then
    printf "Đóng các tiến trình WPS Office ngay bây giờ để tiếp tục? [y/N]: " > /dev/tty
    read -r ans < /dev/tty || ans="n"
  else
    ans="n"
  fi
  if echo "$ans" | grep -qiE "^(y|yes)$"; then
    pkill -f -i "wps|et|wpp" 2>/dev/null || true
    sleep 1
  else
    echo "[INFO] Giữ nguyên tiến trình WPS đang chạy; một số cấu hình có thể cần mở lại WPS mới nhận."
  fi
fi

# Chọn locale chuẩn DMY
TARGET_LOCALE="en_GB.UTF-8"
if ! locale -a 2>/dev/null | grep -qi "en_GB" && locale -a 2>/dev/null | grep -qi "vi_VN"; then
  TARGET_LOCALE="vi_VN.UTF-8"
fi

if ! locale -a 2>/dev/null | grep -qi "^${TARGET_LOCALE%%.*}\.utf-\?8$"; then
  if [ -f /etc/locale.gen ]; then
    sed -i "s/^#\s*${TARGET_LOCALE}/${TARGET_LOCALE}/" /etc/locale.gen
    grep -qE "^#?\s*${TARGET_LOCALE}(\s|$)" /etc/locale.gen || echo "${TARGET_LOCALE} UTF-8" >> /etc/locale.gen
  fi
  locale-gen "$TARGET_LOCALE" || true
fi

# Ghi LC_TIME vào ~/.profile của user thực
PROFILE_FILE="${TARGET_HOME}/.profile"
touch "$PROFILE_FILE"
if ! grep -q "LC_TIME=${TARGET_LOCALE}" "$PROFILE_FILE" 2>/dev/null; then
  {
    echo ""
    echo "# Cấu hình định dạng ngày tháng DMY"
    echo "export LC_TIME=\"${TARGET_LOCALE}\""
  } >> "$PROFILE_FILE"
fi
chown "${TARGET_USER}:${TARGET_USER}" "$PROFILE_FILE" 2>/dev/null || true

# Cấu hình thêm cho Kubuntu (KDE Plasma)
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
    :
    ;;
esac

# Tạo wrapper /usr/local/bin/wps trỏ thẳng tới binary WPS thật (tránh lặp vô hạn)
REAL_WPS=""
for candidate in "/opt/kingsoft/wps-office/office6/wps" "/usr/bin/wps"; do
  if [ -x "$candidate" ]; then
    resolved="$(readlink -f "$candidate" 2>/dev/null || echo "$candidate")"
    if [ "$resolved" != "/usr/local/bin/wps" ] && [ "$candidate" != "/usr/local/bin/wps" ]; then
      REAL_WPS="$candidate"
      break
    fi
  fi
done

if [ -n "$REAL_WPS" ]; then
  cat > /usr/local/bin/wps <<EOF
#!/usr/bin/env bash
export LC_TIME="${TARGET_LOCALE}"
export LC_ALL="${TARGET_LOCALE}"
export LANG="${TARGET_LOCALE}"
exec "${REAL_WPS}" "\$@"
EOF
  chmod +x /usr/local/bin/wps
  echo "[OK] Đã tạo wrapper /usr/local/bin/wps -> ${REAL_WPS}"
fi

# Đọc an toàn Office.conf nếu tồn tại (tránh lỗi DuplicateSectionError trên [6.0])
OFFICE_CONF="${TARGET_HOME}/.config/Kingsoft/Office.conf"
if [ -f "$OFFICE_CONF" ] && command -v python3 >/dev/null 2>&1; then
  python3 - "$OFFICE_CONF" <<'PYEOF'
import configparser
import sys

conf_path = sys.argv[1]
cfg = configparser.ConfigParser(strict=False, interpolation=None)
cfg.optionxform = str
try:
    cfg.read(conf_path, encoding="utf-8")
except Exception as exc:
    print(f"[WARN] Bỏ qua đọc Office.conf: {exc}")
PYEOF
fi

# Tạo file mẫu .xlsx chuẩn d/m/yyyy nếu có python3 + openpyxl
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
  echo "[OK] Đã tạo file mẫu: ${TEMPLATE_FILE}"
fi

echo "[SUCCESS] Hoàn tất cấu hình ngày DMY (${TARGET_LOCALE}) cho nhánh [${DISTRO}]. Hãy đăng xuất/đăng nhập lại để nhận đủ."
