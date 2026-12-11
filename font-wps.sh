#!/usr/bin/env bash
# ==============================================================================
# Script: Cài đặt Full Font Microsoft (Times New Roman, Calibri...) + Font VNI
#         và cấu hình khóa lỗi nhảy font khi gõ tiếng Việt trên WPS Office 12
# Tương thích: Linux Mint, Kubuntu, Ubuntu
# ==============================================================================

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

GDRIVE_VNI_ID="1N6mkOZonvxfjLowAxza961lkaIJwrGH_"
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
echo -e "${CYAN}   CÀI ĐẶT FONT MICROSOFT, VNI & FIX LỖI FONT WPS 12          ${NC}"
echo -e "${CYAN}==============================================================${NC}"

# 1. Cài đặt công cụ giải nén & quản lý font
echo -e "${YELLOW}[1/5] Cài đặt công cụ hỗ trợ (curl, unzip, cabextract, fontconfig)...${NC}"
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl unzip cabextract fontconfig >/dev/null

mkdir -p "$TMP_DIR" "$MS_FONT_DIR" "$VNI_FONT_DIR"

# 2. Tải & cài bộ Microsoft Core Fonts (Times New Roman, Arial, Verdana...)
echo -e "${YELLOW}[2/5] Đang tải và cài đặt bộ Microsoft Core Fonts (Times New Roman...)...${NC}"
CORE_FONTS=(andale32.exe arial32.exe arialb32.exe comic32.exe courie32.exe georgi32.exe impact32.exe times32.exe trebuc32.exe verdan32.exe webdin32.exe)
for f in "${CORE_FONTS[@]}"; do
    curl -fsSL "https://downloads.sourceforge.net/corefonts/$f" -o "$TMP_DIR/$f" && \
    cabextract -q -L -d "$MS_FONT_DIR" "$TMP_DIR/$f" || true
done

# 3. Tải & cài bộ ClearType Fonts (Calibri, Cambria, Consolas...)
echo -e "${YELLOW}[3/5] Đang tải và cài bộ ClearType Fonts (Calibri, Cambria...)...${NC}"
PPVIEWER_URL="https://archive.org/download/PowerPointViewer_201801/PowerPointViewer.exe"
PPVIEWER_EXE="$TMP_DIR/ppviewer.exe"
PPVIEWER_CAB="$TMP_DIR/ppviewer.cab"

# Có timeout và retry để tránh curl chờ vô thời hạn; hiện thanh tiến trình tải.
if curl -fL --connect-timeout 15 --max-time 180 --retry 2 --retry-delay 3 \
    --progress-bar "$PPVIEWER_URL" -o "$PPVIEWER_EXE"; then#!/usr/bin/env bash
# ==============================================================================
# Script: Cài đặt Full Font Microsoft (Times New Roman, Calibri...) + Font VNI
#         và cấu hình khóa lỗi nhảy font khi gõ tiếng Việt trên WPS Office 12
# Tương thích: Linux Mint, Kubuntu, Ubuntu 11.12.2026
# ==============================================================================

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

GDRIVE_VNI_ID="1N6mkOZonvxfjLowAxza961lkaIJwrGH_"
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
echo -e "${CYAN}   CÀI ĐẶT FONT MICROSOFT, VNI & FIX LỖI FONT WPS 12          ${NC}"
echo -e "${CYAN}==============================================================${NC}"

# 1. Cài đặt công cụ giải nén & quản lý font
echo -e "${YELLOW}[1/5] Cài đặt công cụ hỗ trợ (curl, unzip, cabextract, fontconfig)...${NC}"
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl unzip cabextract fontconfig >/dev/null

mkdir -p "$TMP_DIR" "$MS_FONT_DIR" "$VNI_FONT_DIR"

# 2. Tải & cài bộ Microsoft Core Fonts (Times New Roman, Arial, Verdana...)
echo -e "${YELLOW}[2/5] Đang tải và cài đặt bộ Microsoft Core Fonts (Times New Roman...)...${NC}"
CORE_FONTS=(andale32.exe arial32.exe arialb32.exe comic32.exe courie32.exe georgi32.exe impact32.exe times32.exe trebuc32.exe verdan32.exe webdin32.exe)
for f in "${CORE_FONTS[@]}"; do
    curl -fsSL "https://downloads.sourceforge.net/corefonts/$f" -o "$TMP_DIR/$f" && \
    cabextract -q -L -d "$MS_FONT_DIR" "$TMP_DIR/$f" || true
done

# 3. Tải & cài bộ ClearType Fonts (Calibri, Cambria, Consolas...)
echo -e "${YELLOW}[3/5] Đang tải và cài bộ ClearType Fonts (Calibri, Cambria...)...${NC}"
PPVIEWER_URL="https://archive.org/download/PowerPointViewer_201801/PowerPointViewer.exe"
PPVIEWER_EXE="$TMP_DIR/ppviewer.exe"
PPVIEWER_CAB="$TMP_DIR/ppviewer.cab"

# Có timeout và retry để tránh curl chờ vô thời hạn; hiện thanh tiến trình tải.

    if [[ -s "$PPVIEWER_EXE" ]] && \
       cabextract -q -L -F "ppviewer.cab" -d "$TMP_DIR" "$PPVIEWER_EXE" >/dev/null 2>&1 && \
       [[ -s "$PPVIEWER_CAB" ]]; then
        if cabextract -q -L -F "*.ttf" -d "$MS_FONT_DIR" "$PPVIEWER_CAB" >/dev/null 2>&1; then
            echo -e "${GREEN}[SUCCESS] Đã giải nén bộ ClearType Fonts.${NC}"
        else
            echo -e "${YELLOW}[CẢNH BÁO] Không trích xuất được font TTF từ ppviewer.cab; tiếp tục các bước còn lại.${NC}"
        fi
    else
        echo -e "${YELLOW}[CẢNH BÁO] Không giải nén được ppviewer.cab; bỏ qua ClearType Fonts và tiếp tục.${NC}"
    fi
else
    echo -e "${YELLOW}[CẢNH BÁO] Tải ClearType Fonts thất bại hoặc quá thời gian; bỏ qua bước 3 và tiếp tục bước 4.${NC}"
fi

# Dọn file rác không phải font trong thư mục ms-fonts
find "$MS_FONT_DIR" -type f ! \( -iname "*.ttf" -o -iname "*.otf" -o -iname "*.ttc" \) -delete

# 4. Tải & cài bộ font VNI từ Google Drive
echo -e "${YELLOW}[4/5] Đang tải và cài đặt bộ font VNI từ Google Drive...${NC}"
DOWNLOAD_URL="https://drive.usercontent.google.com/download?id=${GDRIVE_VNI_ID}&export=download&confirm=t"
if curl -fsSL "$DOWNLOAD_URL" -o "$TMP_DIR/vni.zip" && unzip -tq "$TMP_DIR/vni.zip" >/dev/null 2>&1; then
    unzip -oq "$TMP_DIR/vni.zip" -d "$TMP_DIR/vni_extracted"
    find "$TMP_DIR/vni_extracted" -type f \( -iname "*.ttf" -o -iname "*.otf" -o -iname "*.ttc" \) -exec cp -f {} "$VNI_FONT_DIR/" \;
else
    echo -e "${RED}[CẢNH BÁO] Không tải được gói font VNI từ Google Drive, bỏ qua bước này.${NC}"
fi

# 4A. Xử lý riêng Linux Mint: tránh trùng Calibri do script vừa cài
# Chỉ áp dụng trên Linux Mint. Kubuntu/Ubuntu giữ nguyên hành vi cài font hiện tại.
if [[ -r /etc/os-release ]]; then
    . /etc/os-release
else
    ID=""
fi

if [[ "${ID:-}" == "linuxmint" ]]; then
    echo -e "${CYAN}[INFO] Phát hiện Linux Mint: kiểm tra xung đột các bộ Calibri...${NC}"

    # Cập nhật cache thư mục vừa cài trước khi xác định font đang được chọn.
    fc-cache -f "$MS_FONT_DIR" >/dev/null 2>&1 || true

    # Chỉ xử lý khi cả 4 kiểu Calibri đều đã được hệ thống tìm thấy
    # trong cùng một thư mục khác với thư mục font do script quản lý.
    CALIBRI_REG=$(fc-match -f '%{file}' 'Calibri:style=Regular' 2>/dev/null || true)
    CALIBRI_BOLD=$(fc-match -f '%{file}' 'Calibri:style=Bold' 2>/dev/null || true)
    CALIBRI_ITALIC=$(fc-match -f '%{file}' 'Calibri:style=Italic' 2>/dev/null || true)
    CALIBRI_BOLDITALIC=$(fc-match -f '%{file}' 'Calibri:style=Bold Italic' 2>/dev/null || true)

    if [[ -n "$CALIBRI_REG" && -n "$CALIBRI_BOLD" && \
          -n "$CALIBRI_ITALIC" && -n "$CALIBRI_BOLDITALIC" && \
          -f "$CALIBRI_REG" && -f "$CALIBRI_BOLD" && \
          -f "$CALIBRI_ITALIC" && -f "$CALIBRI_BOLDITALIC" ]]; then
        CALIBRI_SYSTEM_DIR=$(dirname "$CALIBRI_REG")
        if [[ "$CALIBRI_SYSTEM_DIR" != "$MS_FONT_DIR" && \
              "$(dirname "$CALIBRI_BOLD")" == "$CALIBRI_SYSTEM_DIR" && \
              "$(dirname "$CALIBRI_ITALIC")" == "$CALIBRI_SYSTEM_DIR" && \
              "$(dirname "$CALIBRI_BOLDITALIC")" == "$CALIBRI_SYSTEM_DIR" ]]; then
#!/usr/bin/env bash
# ==============================================================================
# Script: Cài đặt Full Font Microsoft (Times New Roman, Calibri...) + Font VNI
#         và cấu hình khóa lỗi nhảy font khi gõ tiếng Việt trên WPS Office 12
# Tương thích: Linux Mint, Kubuntu, Ubuntu 11.12.2026
# ==============================================================================

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

GDRIVE_VNI_ID="1N6mkOZonvxfjLowAxza961lkaIJwrGH_"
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
echo -e "${CYAN}   CÀI ĐẶT FONT MICROSOFT, VNI & FIX LỖI FONT WPS 12          ${NC}"
echo -e "${CYAN}==============================================================${NC}"

# 1. Cài đặt công cụ giải nén & quản lý font
echo -e "${YELLOW}[1/5] Cài đặt công cụ hỗ trợ (curl, unzip, cabextract, fontconfig)...${NC}"
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl unzip cabextract fontconfig >/dev/null

mkdir -p "$TMP_DIR" "$MS_FONT_DIR" "$VNI_FONT_DIR"

# 2. Tải & cài bộ Microsoft Core Fonts (Times New Roman, Arial, Verdana...)
echo -e "${YELLOW}[2/5] Đang tải và cài đặt bộ Microsoft Core Fonts (Times New Roman...)...${NC}"
CORE_FONTS=(andale32.exe arial32.exe arialb32.exe comic32.exe courie32.exe georgi32.exe impact32.exe times32.exe trebuc32.exe verdan32.exe webdin32.exe)
for f in "${CORE_FONTS[@]}"; do
    curl -fsSL "https://downloads.sourceforge.net/corefonts/$f" -o "$TMP_DIR/$f" && \
    cabextract -q -L -d "$MS_FONT_DIR" "$TMP_DIR/$f" || true
done

# 3. Tải & cài bộ ClearType Fonts (Calibri, Cambria, Consolas...)
echo -e "${YELLOW}[3/5] Đang tải và cài bộ ClearType Fonts (Calibri, Cambria...)...${NC}"
PPVIEWER_URL="https://archive.org/download/PowerPointViewer_201801/PowerPointViewer.exe"
PPVIEWER_EXE="$TMP_DIR/ppviewer.exe"
PPVIEWER_CAB="$TMP_DIR/ppviewer.cab"

# Có timeout và retry để tránh curl chờ vô thời hạn; hiện thanh tiến trình tải.

            MINT_CALIBRI_BACKUP="/var/lib/wps-fonts/mint-calibri-quarantine/$(date +%Y%m%d-%H%M%S)"
            mkdir -p "$MINT_CALIBRI_BACKUP"

            # Chỉ chuyển bản Calibri do script vừa cài; không đụng vào font hệ thống.
            while IFS= read -r -d '' font_file; do
                mv "$font_file" "$MINT_CALIBRI_BACKUP/"
            done < <(find "$MS_FONT_DIR" -maxdepth 1 -type f \
                \( -iname 'calibri*.ttf' -o -iname 'calibri*.otf' -o -iname 'calibri*.ttc' \) -print0)

            if [[ -z "$(find "$MINT_CALIBRI_BACKUP" -maxdepth 1 -type f -print -quit)" ]]; then
                rmdir "$MINT_CALIBRI_BACKUP" 2>/dev/null || true
            else
                echo -e "${GREEN}[INFO] Linux Mint đang dùng đủ 4 kiểu Calibri từ: $CALIBRI_SYSTEM_DIR${NC}"
                echo -e "${YELLOW}[INFO] Đã cách ly bản Calibri trùng do script cài tại: $MINT_CALIBRI_BACKUP${NC}"
                echo -e "${YELLOW}[INFO] Có thể khôi phục bằng cách chép các file trong thư mục trên về $MS_FONT_DIR${NC}"
            fi
        else
            echo -e "${YELLOW}[INFO] Không cách ly Calibri: 4 kiểu chữ không cùng một thư mục hệ thống an toàn.${NC}"
        fi
    else
        echo -e "${YELLOW}[INFO] Không cách ly Calibri: Mint chưa có đủ 4 kiểu Calibri hợp lệ.${NC}"
    fi
fi

# 5. Phân quyền, tạo file fix lỗi nhảy font WPS 12 và cập nhật cache
echo -e "${YELLOW}[5/5] Cấu hình khóa font Times New Roman cho WPS 12 và cập nhật cache...${NC}"
chmod 755 "$MS_FONT_DIR" "$VNI_FONT_DIR"
find "$MS_FONT_DIR" "$VNI_FONT_DIR" -type f -exec chmod 644 {} +

cat << 'EOF' > "$FONTCONFIG_FIX"
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <!-- Đảm bảo Times New Roman luôn ưu tiên file times.ttf gốc khi gõ tiếng Việt -->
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

TOTAL_MS=$(find "$MS_FONT_DIR" -type f | wc -l)
TOTAL_VNI=$(find "$VNI_FONT_DIR" -type f | wc -l)

echo -e "${GREEN}==============================================================${NC}"
echo -e "${GREEN}✔ HOÀN TẤT CÀI ĐẶT FONT & CẤU HÌNH WPS OFFICE 12!${NC}"
echo -e "${GREEN}  - Microsoft Fonts : ${TOTAL_MS} font (Times New Roman, Arial, Calibri...)${NC}"
echo -e "${GREEN}  - VNI Fonts       : ${TOTAL_VNI} font${NC}"
echo -e "${GREEN}  - Fontconfig Fix  : ${FONTCONFIG_FIX}${NC}"
echo -e "${GREEN}==============================================================${NC}"
