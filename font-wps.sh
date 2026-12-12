#!/usr/bin/env bash
# ============================================================================
# WPS Office 12: cài Microsoft Core Fonts + 2 gói VNI, font tương thích
# Calibri/Cambria và đặt Times New Roman làm font mặc định an toàn.
# Không thay đổi cấu hình VDKey, Fcitx5 hoặc IBus.
# Hỗ trợ Ubuntu, Kubuntu và Linux Mint.
# ============================================================================
set -Eeuo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; CYAN='\033[0;36m'; NC='\033[0m'
GDRIVE_FONT_IDS=(
  '1a4Z3aPT3lAIy_V8SwKsZgDv7eY1RptvN'
  '1N6mkOZonvxfjLowAxza961lkaIJwrGH_'
)
TMP_DIR="$(mktemp -d /tmp/font-wps.XXXXXX)"
MS_FONT_DIR='/usr/local/share/fonts/ms-fonts'
VNI_FONT_DIR='/usr/local/share/fonts/vni-fonts'
FONTCONFIG_FIX='/etc/fonts/conf.d/99-wps-vietnamese-fix.conf'

cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

if [[ ${EUID} -ne 0 ]]; then
  command -v sudo >/dev/null 2>&1 || { echo -e "${RED}[LỖI] Cần sudo để cài font hệ thống.${NC}" >&2; exit 1; }
  sudo -v
  SCRIPT_PATH="$(readlink -f "$0")"
  exec sudo -E bash "$SCRIPT_PATH" "$@"
fi

log() { echo -e "${CYAN}$*${NC}"; }
warn() { echo -e "${YELLOW}[CẢNH BÁO] $*${NC}"; }

install_font_files() {
  local src="$1" dst="$2" count=0 f
  mkdir -p "$dst"
  while IFS= read -r -d '' f; do
    install -m 0644 "$f" "$dst/$(basename "$f")"
    ((count+=1))
  done < <(find "$src" -type f \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' \) -print0)
  echo "$count"
}

download_gdrive_zip() {
  local file_id="$1" out_zip="$2" cookie="$TMP_DIR/cookies-$file_id.txt"
  local url="https://drive.google.com/uc?export=download&id=${file_id}"
  curl -fsSL -L -c "$cookie" "$url" -o "$out_zip" 2>/dev/null || true
  if unzip -tq "$out_zip" >/dev/null 2>&1; then return 0; fi
  local token=''
  if [[ -f "$out_zip" ]]; then
    token="$(grep -aoE 'confirm=([0-9A-Za-z_-]+)' "$out_zip" | head -n1 | cut -d= -f2 || true)"
  fi
  if [[ -n "$token" ]]; then
    curl -fsSL -L -b "$cookie" "https://drive.google.com/uc?export=download&confirm=${token}&id=${file_id}" -o "$out_zip" 2>/dev/null || true
    unzip -tq "$out_zip" >/dev/null 2>&1 && return 0
  fi
  curl -fsSL -L "https://drive.usercontent.google.com/download?id=${file_id}&export=download&confirm=t" -o "$out_zip" 2>/dev/null || return 1
  unzip -tq "$out_zip" >/dev/null 2>&1
}

log '=============================================================='
log ' CÀI FONT WPS 12 — GIỮ NGUYÊN VDKEY / FCITX5 / IBUS'
log '=============================================================='

log '[1/7] Cài công cụ và font tương thích...'
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y curl ca-certificates unzip cabextract fontconfig python3 \
  fonts-crosextra-carlito fonts-crosextra-caladea
mkdir -p "$TMP_DIR" "$MS_FONT_DIR" "$VNI_FONT_DIR"

log '[2/7] Tải và cài 11 bộ Microsoft Core Fonts...'
CORE_FONTS=(andale32.exe arial32.exe arialb32.exe comic32.exe courie32.exe georgi32.exe impact32.exe times32.exe trebuc32.exe verdan32.exe webdin32.exe)
CORE_OK=0
for f in "${CORE_FONTS[@]}"; do
  archive="$TMP_DIR/$f"; out="$TMP_DIR/core-${f%.exe}"
  mkdir -p "$out"
  if curl --fail --location --silent --show-error --retry 3 --retry-delay 2 \
      "https://downloads.sourceforge.net/corefonts/$f" -o "$archive" \
      && cabextract -q -L -d "$out" "$archive" >/dev/null 2>&1; then
    n="$(install_font_files "$out" "$MS_FONT_DIR")"
    if (( n > 0 )); then ((CORE_OK+=1)); else warn "$f không chứa font TTF/OTF/TTC."; fi
  else
    warn "Không tải/giải nén được $f; tiếp tục gói khác."
  fi
done

log '[3/7] Cài font tương thích Calibri/Cambria...'
echo 'Carlito tương thích metric Calibri; Caladea tương thích metric Cambria.'
echo 'Đây là font thay thế tương thích, không phải font Microsoft nguyên bản.'

log '[4/7] Tải và cài hai gói Google Drive (Microsoft bổ sung và VNI)...'
DRIVE_OK=0
for i in "${!GDRIVE_FONT_IDS[@]}"; do
  id="${GDRIVE_FONT_IDS[$i]}"; zip="$TMP_DIR/drive-$((i+1)).zip"; out="$TMP_DIR/drive-$((i+1))"
  mkdir -p "$out"
  if download_gdrive_zip "$id" "$zip"; then
