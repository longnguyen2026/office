#!/usr/bin/env bash
# ==============================================================================
# Script: Cài đặt bộ font Unicode (MS Core Fonts) & VNI cho Linux Mint / Kubuntu
# Tương thích: WPS Office 12, LibreOffice, OnlyOffice
# ==============================================================================

set -euo pipefail

# Cấu hình màu sắc hiển thị
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

# Cấu hình đường dẫn & Google Drive ID
GDRIVE_FILE_ID="1N6mkOZonvxfjLowAxza961lkaIJwrGH_"
TMP_DIR="/tmp/fahasa_fonts_setup_$$"
VNI_FONT_DIR="/usr/local/share/fonts/vni-fonts"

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
echo -e "${CYAN}   CÀI ĐẶT FONT UNICODE (WINDOWS) & VNI CHO LINUX             ${NC}"
echo -e "${CYAN}==============================================================${NC}"

# 1. Cài đặt công cụ cần thiết
echo -e "${YELLOW}[1/4] Kiểm tra công cụ hỗ trợ (curl, unzip, fontconfig)...${NC}"
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl unzip fontconfig >/dev/null

# 2. Cài đặt bộ font Unicode chuẩn Windows (Times New Roman, Arial, Tahoma...)
echo -e "${YELLOW}[2/4] Cài đặt bộ font Unicode cơ bản (ttf-mscorefonts-installer)...${NC}"
echo "ttf-mscorefonts-installer msttcorefonts/accepted-mscorefonts-eula select true" | debconf-set-selections
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq ttf-mscorefonts-installer >/dev/null || {
    echo -e "${RED}[CẢNH BÁO] Không thể cài ttf-mscorefonts-installer qua apt, tiếp tục cài font VNI...${NC}"
}

# 3. Tải và giải nén bộ font VNI từ Google Drive
echo -e "${YELLOW}[3/4] Đang tải gói font VNI từ Google Drive...${NC}"
mkdir -p "$TMP_DIR"
DOWNLOAD_URL="https://drive.usercontent.google.com/download?id=${GDRIVE_FILE_ID}&export=download&confirm=t"

if ! curl -fsSL "$DOWNLOAD_URL" -o "$TMP_DIR/vni.zip"; then
    echo -e "${RED}[LỖI] Không thể kết nối để tải file từ Google Drive.${NC}"
    exit 1
fi

if ! unzip -tq "$TMP_DIR/vni.zip" >/dev/null 2>&1; then
    echo -e "${RED}[LỖI] File tải về không hợp lệ (kiểm tra lại quyền chia sẻ công khai trên Drive).${NC}"
    exit 1
fi

unzip -oq "$TMP_DIR/vni.zip" -d "$TMP_DIR/extracted"
mkdir -p "$VNI_FONT_DIR"
find "$TMP_DIR/extracted" -type f \( -iname "*.ttf" -o -iname "*.otf" -o -iname "*.ttc" \) -exec cp -f {} "$VNI_FONT_DIR/" \;

# 4. Phân quyền và làm mới bộ nhớ đệm font
echo -e "${YELLOW}[4/4] Phân quyền và cập nhật bộ nhớ đệm font hệ thống...${NC}"
chmod 755 "$VNI_FONT_DIR"
find "$VNI_FONT_DIR" -type f -exec chmod 644 {} +
fc-cache -fv >/dev/null

TOTAL_VNI=$(find "$VNI_FONT_DIR" -type f | wc -l)
echo -e "${GREEN}==============================================================${NC}"
echo -e "${GREEN}✔ HOÀN TẤT! Đã cài đặt bộ font Unicode và ${TOTAL_VNI} font VNI.${NC}"
echo -e "${GREEN}  Vui lòng khởi động lại WPS Office để áp dụng font mới.${NC}"
echo -e "${GREEN}==============================================================${NC}"
