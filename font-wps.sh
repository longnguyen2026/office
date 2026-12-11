#!/usr/bin/env bash
# ==============================================================================
# Script: Cài đặt Microsoft Core Fonts + font thay thế Calibri/Cambria + Font VNI
#         và cấu hình Fontconfig cho WPS Office 12
# Tương thích: Ubuntu, Kubuntu, Linux Mint
# ==============================================================================

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

# Hai bộ font Google Drive gốc: giữ nguyên cả hai nguồn tải.
GDRIVE_FONT_IDS=(
    "1a4Z3aPT3lAIy_V8SwKsZgDv7eY1RptvN"
    "1N6mkOZonvxfjLowAxza961lkaIJwrGH_"
)
TMP_DIR="/tmp/fahasa_fonts_setup_$$"
MS_FONT_DIR="/usr/local/share/fonts/ms-fonts"
VNI_FONT_DIR="/usr/local/share/fonts/vni-fonts"
FONTCONFIG_FIX="/etc/fonts/conf.d/99-wps-vietnamese-fix.conf"

# Tự động nâng quyền sudo nếu chạy bằng user thường
if [[ $EUID -ne 0 ]]; then
    if sudo -n true 2>/dev/null || sudo -v; then
        exec sudo -E bash "$0" "$@"
    else
        echo -e "${RED}[LỖI] Cần quyền sudo để cài đặt font vào hệ thống.${NC}"
        exit 1
    fi
fi

cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo -e "${CYAN}==============================================================${NC}"
echo -e "${CYAN}   CÀI ĐẶT FONT MICROSOFT, FONT THAY THẾ, VNI & FIX WPS 12   ${NC}"
echo -e "${CYAN}==============================================================${NC}"

# 1. Cài đặt công cụ giải nén & quản lý font
echo -e "${YELLOW}[1/5] Cài đặt công cụ hỗ trợ (curl, unzip, cabextract, fontconfig)...${NC}"
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    curl unzip cabextract fontconfig >/dev/null

mkdir -p "$TMP_DIR" "$MS_FONT_DIR" "$VNI_FONT_DIR"

# 2. Tải & cài bộ Microsoft Core Fonts (Times New Roman, Arial, Verdana...)
echo -e "${YELLOW}[2/5] Đang tải và cài đặt bộ Microsoft Core Fonts (Times New Roman...)...${NC}"
CORE_FONTS=(
    andale32.exe arial32.exe arialb32.exe comic32.exe courie32.exe
    georgi32.exe impact32.exe times32.exe trebuc32.exe verdan32.exe
    webdin32.exe
)

for f in "${CORE_FONTS[@]}"; do
    if curl -fsSL "https://downloads.sourceforge.net/corefonts/$f" -o "$TMP_DIR/$f"; then
        cabextract -q -L -d "$MS_FONT_DIR" "$TMP_DIR/$f" || \
            echo -e "${YELLOW}[CẢNH BÁO] Không giải nén được $f, bỏ qua.${NC}"
    else
        echo -e "${YELLOW}[CẢNH BÁO] Không tải được $f, bỏ qua.${NC}"
    fi
done

# 3. Cài font thay thế tương thích Calibri và Cambria
# Carlito tương thích bố cục với Calibri; Caladea tương thích bố cục với Cambria.
# Đây là font thay thế, không phải font Microsoft chính hãng.
echo -e "${YELLOW}[3/5] Cài đặt font thay thế Calibri và Cambria...${NC}"
if DEBIAN_FRONTEND=noninteractive apt-get install -y \
    fonts-crosextra-carlito fonts-crosextra-caladea; then
    echo -e "${GREEN}[SUCCESS] Đã cài Carlito (thay Calibri) và Caladea (thay Cambria).${NC}"
else
    echo -e "${RED}[LỖI] Không cài được Carlito/Caladea từ kho APT. Dừng để tránh báo hoàn tất thiếu font.${NC}"
    exit 1
fi

# Dọn file rác không phải font trong thư mục ms-fonts
find "$MS_FONT_DIR" -type f ! \
    \( -iname "*.ttf" -o -iname "*.otf" -o -iname "*.ttc" \) -delete

# 4. Tải, giải nén và cài cả HAI bộ font từ Google Drive
echo -e "${YELLOW}[4/5] Đang tải và cài đặt hai bộ font Google Drive...${NC}"
FONT_SOURCE_INDEX=0
for DRIVE_ID in "${GDRIVE_FONT_IDS[@]}"; do
    FONT_SOURCE_INDEX=$((FONT_SOURCE_INDEX + 1))
    DOWNLOAD_URL="https://drive.usercontent.google.com/download?id=${DRIVE_ID}&export=download&confirm=t"
    ZIP_FILE="$TMP_DIR/google-font-${FONT_SOURCE_INDEX}.zip"
    EXTRACT_DIR="$TMP_DIR/google-font-${FONT_SOURCE_INDEX}-extracted"

    echo -e "${CYAN}[INFO] Bộ font Google Drive ${FONT_SOURCE_INDEX}/2: ${DRIVE_ID}${NC}"
    if curl -fL --connect-timeout 30 --retry 3 --retry-delay 4 \
        "$DOWNLOAD_URL" -o "$ZIP_FILE" && \
        unzip -tq "$ZIP_FILE" >/dev/null 2>&1; then
        mkdir -p "$EXTRACT_DIR"
        unzip -oq "$ZIP_FILE" -d "$EXTRACT_DIR"
        FONT_COUNT=$(find "$EXTRACT_DIR" -type f \
            \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' \) | wc -l)
        find "$EXTRACT_DIR" -type f \
            \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' \) \
            -exec cp -f {} "$VNI_FONT_DIR/" \;
        if (( FONT_COUNT > 0 )); then
            echo -e "${GREEN}[SUCCESS] Đã giải nén và cài bộ font ${FONT_SOURCE_INDEX}/2.${NC}"
        else
            echo -e "${YELLOW}[CẢNH BÁO] ZIP ${FONT_SOURCE_INDEX}/2 hợp lệ nhưng không tìm thấy TTF/OTF/TTC.${NC}"
        fi
    else
        echo -e "${RED}[CẢNH BÁO] Không tải được hoặc ZIP bộ font ${FONT_SOURCE_INDEX}/2 không hợp lệ.${NC}"
    fi
done

# 4A. Xử lý riêng Linux Mint: chỉ cách ly Calibri Microsoft trùng lặp
# Không nhầm Carlito (font thay thế) thành Calibri chính hãng.
if [[ -r /etc/os-release ]]; then
    . /etc/os-release
else
    ID=""
fi

if [[ "${ID:-}" == "linuxmint" ]]; then
    echo -e "${CYAN}[INFO] Phát hiện Linux Mint: kiểm tra xung đột Calibri...${NC}"

    fc-cache -f "$MS_FONT_DIR" >/dev/null 2>&1 || true

    CALIBRI_REG="$(fc-match -f '%{file}' 'Calibri:style=Regular' 2>/dev/null || true)"
    CALIBRI_FAMILY=""

    if [[ -n "$CALIBRI_REG" && -f "$CALIBRI_REG" ]] && command -v fc-scan >/dev/null 2>&1; then
        CALIBRI_FAMILY="$(fc-scan --format '%{family}' "$CALIBRI_REG" 2>/dev/null | head -n 1 || true)"
    fi

    # Chỉ tiếp tục nếu font được chọn thực sự có family Calibri,
    # không phải Carlito hoặc một font fallback khác.
    if [[ "$CALIBRI_FAMILY" =~ (^|,|[[:space:]])Calibri([,]|$) ]]; then
        CALIBRI_SYSTEM_DIR="$(dirname "$CALIBRI_REG")"

        if [[ "$CALIBRI_SYSTEM_DIR" != "$MS_FONT_DIR" ]]; then
            MINT_CALIBRI_BACKUP="/var/lib/wps-fonts/mint-calibri-quarantine/$(date +%Y%m%d-%H%M%S)"
            mkdir -p "$MINT_CALIBRI_BACKUP"

            while IFS= read -r -d '' font_file; do
                mv "$font_file" "$MINT_CALIBRI_BACKUP/"
            done < <(
                find "$MS_FONT_DIR" -maxdepth 1 -type f \
                    \( -iname 'calibri*.ttf' -o -iname 'calibri*.otf' -o -iname 'calibri*.ttc' \) \
                    -print0
            )

            if [[ -z "$(find "$MINT_CALIBRI_BACKUP" -maxdepth 1 -type f -print -quit)" ]]; then
                rmdir "$MINT_CALIBRI_BACKUP" 2>/dev/null || true
            else
                echo -e "${GREEN}[INFO] Phát hiện Calibri thật từ: $CALIBRI_SYSTEM_DIR${NC}"
                echo -e "${YELLOW}[INFO] Đã cách ly các file Calibri trùng trong: $MINT_CALIBRI_BACKUP${NC}"
                echo -e "${YELLOW}[INFO] Có thể khôi phục các file này về $MS_FONT_DIR nếu cần.${NC}"
            fi
        else
            echo -e "${YELLOW}[INFO] Calibri đang được chọn từ thư mục do script quản lý; không cách ly.${NC}"
        fi
    else
        echo -e "${YELLOW}[INFO] Không tìm thấy Calibri Microsoft thật; giữ nguyên Carlito và các font hiện có.${NC}"
    fi
fi

# 5. Phân quyền, tạo file fix lỗi nhảy font WPS 12 và cập nhật cache
echo -e "${YELLOW}[5/5] Cấu hình Fontconfig cho WPS 12 và cập nhật cache...${NC}"
chmod 755 "$MS_FONT_DIR" "$VNI_FONT_DIR"
find "$MS_FONT_DIR" "$VNI_FONT_DIR" -type f -exec chmod 644 {} +

cat << 'EOF' > "$FONTCONFIG_FIX"
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <!-- Giữ Times New Roman làm họ font ưu tiên theo cấu hình hiện tại -->
  <alias>
    <family>Times New Roman</family>
    <prefer>
      <family>Times New Roman</family>
    </prefer>
  </alias>
</fontconfig>
EOF

chmod 644 "$FONTCONFIG_FIX"
fc-cache -fv >/dev/null

TOTAL_MS="$(find "$MS_FONT_DIR" -type f \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' \) | wc -l)"
TOTAL_VNI="$(find "$VNI_FONT_DIR" -type f \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' \) | wc -l)"

echo -e "${GREEN}==============================================================${NC}"
echo -e "${GREEN}✔ HOÀN TẤT CÀI ĐẶT FONT & CẤU HÌNH WPS OFFICE 12!${NC}"
echo -e "${GREEN}  - Microsoft Core Fonts : ${TOTAL_MS} file font trong $MS_FONT_DIR${NC}"
echo -e "${GREEN}  - Font thay thế        : Carlito (Calibri), Caladea (Cambria)${NC}"
echo -e "${GREEN}  - VNI Fonts            : ${TOTAL_VNI} file font${NC}"
echo -e "${GREEN}  - Fontconfig Fix       : ${FONTCONFIG_FIX}${NC}"
echo -e "${GREEN}==============================================================${NC}"

echo
echo "Kiểm tra font đang được hệ thống chọn:"
fc-match "Calibri"
fc-match "Cambria"
fc-match "Times New Roman"
