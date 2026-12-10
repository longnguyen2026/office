#!/usr/bin/env bash
set -euo pipefail

echo "=== Cấu hình mặc định d/m/yyyy cho hệ thống & WPS Spreadsheets 12 trên Linux Mint ==="

# 1. Chọn locale dùng ngày/tháng chuẩn DMY (ưu tiên vi_VN.UTF-8 nếu có, fallback en_GB.UTF-8)
TARGET_LOCALE="en_GB.UTF-8"
if locale -a 2>/dev/null | grep -qi "^en_GB\.utf-\?8$"; then
  TARGET_LOCALE="en_GB.UTF-8"
elif locale -a 2>/dev/null | grep -qi "^vi_VN\.utf-\?8$"; then
  TARGET_LOCALE="vi_VN.UTF-8"
fi

if ! locale -a 2>/dev/null | grep -qi "^${TARGET_LOCALE%%.*}\.utf-\?8$"; then
  echo "Đang bật locale ${TARGET_LOCALE}..."
  sudo sed -i "s/^# *${TARGET_LOCALE}/${TARGET_LOCALE}/" /etc/locale.gen
  sudo locale-gen "$TARGET_LOCALE"
fi

# 2. Ghi LC_TIME vào ~/.profile để áp dụng cho phiên đăng nhập người dùng
PROFILE_FILE="$HOME/.profile"
if ! grep -q "LC_TIME=$TARGET_LOCALE" "$PROFILE_FILE" 2>/dev/null; then
  {
    echo ""
    echo "# Cấu hình định dạng ngày tháng DMY cho phiên người dùng & WPS"
    echo "export LC_TIME=\"$TARGET_LOCALE\""
  } >> "$PROFILE_FILE"
fi

# 3. Tạo wrapper tại /usr/local/bin/wps để trỏ tới bản thực thi WPS thật và ép locale
REAL_WPS="/usr/bin/wps"
if [ ! -x "$REAL_WPS" ] && [ -x "/opt/kingsoft/wps-office/office6/wps" ]; then
  REAL_WPS="/opt/kingsoft/wps-office/office6/wps"
fi

sudo tee /usr/local/bin/wps >/dev/null <<EOF
#!/usr/bin/env bash
export LC_TIME="${TARGET_LOCALE}"
export LC_ALL="${TARGET_LOCALE}"
export LANG="${TARGET_LOCALE}"
exec "${REAL_WPS}" "\$@"
EOF
sudo chmod +x /usr/local/bin/wps

# 4. Tạo file mẫu (.xlsx) có sẵn định dạng hiển thị d/m/yyyy cho các ô ngày
TEMPLATE_DIR="$HOME/.local/share/wps-templates"
TEMPLATE_FILE="$TEMPLATE_DIR/template_d_m_yyyy.xlsx"
mkdir -p "$TEMPLATE_DIR"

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
print("Đã tạo file mẫu chuẩn d/m/yyyy tại:", out_path)
PYEOF

echo "Hoàn tất! Hãy đăng xuất/đăng nhập lại phiên Linux Mint hoặc mở WPS để kiểm tra."
