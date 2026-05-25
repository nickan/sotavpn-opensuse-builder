#!/bin/bash
set -e

# Цвета для вывода
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Сборка SotaVPN AppImage для openSUSE Leap 15.6 ===${NC}"

# 1. Поиск исходного пакета
SRC_PKG=""
SEARCH_PATHS=("./sotavpn-latest-x64.pkg.tar.zst" "$HOME/Загрузки/sotavpn-latest-x64.pkg.tar.zst" "$HOME/Downloads/sotavpn-latest-x64.pkg.tar.zst")

for path in "${SEARCH_PATHS[@]}"; do
    if [ -f "$path" ]; then
        SRC_PKG="$path"
        break
    fi
done

if [ -z "$SRC_PKG" ]; then
    echo -e "${RED}Ошибка: Не найден исходный пакет sotavpn-latest-x64.pkg.tar.zst!${NC}"
    echo -e "Пожалуйста, скачайте его с официального сайта и положите в текущую папку."
    exit 1
fi

echo -e "${GREEN}Используется исходный пакет: $SRC_PKG${NC}"

# Создаем временную директорию для сборки
BUILD_DIR="SotaVPN.AppDir"
rm -rf "$BUILD_DIR" tmp_extract
mkdir -p "$BUILD_DIR" tmp_extract

# 2. Распаковка оригинального клиента
echo -e "${BLUE}Распаковка оригинального клиента...${NC}"
tar -xf "$SRC_PKG" -C tmp_extract
cp -r tmp_extract/usr "$BUILD_DIR/"

# Настройка desktop-файла и иконки в корне AppDir
cp "$BUILD_DIR/usr/share/applications/org.interhive.sota.connect.desktop" "$BUILD_DIR/"
cp "$BUILD_DIR/usr/share/icons/hicolor/512x512/apps/org.interhive.sota.connect.png" "$BUILD_DIR/"
sed -i 's|Exec=/usr/bin/sotavpn|Exec=sotavpn|g' "$BUILD_DIR/org.interhive.sota.connect.desktop"

# 3. Скачивание и интеграция библиотек совместимости
LIB_DIR="$BUILD_DIR/usr/lib/sota-connect/lib"
mkdir -p "$LIB_DIR"

echo -e "${BLUE}Скачивание библиотек совместимости...${NC}"
# GLib 2.80 (с поддержкой g_once_init_enter_pointer) из Ubuntu 24.04 LTS (Noble)
wget -q --show-progress --inet4-only -O tmp_extract/glib.deb http://archive.ubuntu.com/ubuntu/pool/main/g/glib2.0/libglib2.0-0t64_2.80.0-6ubuntu3.8_amd64.deb
# libffi8 для нового GLib
wget -q --show-progress --inet4-only -O tmp_extract/libffi.deb http://archive.ubuntu.com/ubuntu/pool/main/libf/libffi/libffi8_3.4.6-1build1_amd64.deb
# libayatana-appindicator3 для трея из openSUSE Leap 15.6
wget -q --show-progress --inet4-only -O tmp_extract/libayatana.rpm https://download.opensuse.org/distribution/leap/15.6/repo/oss/x86_64/libayatana-appindicator3-1-0.5.91-bp156.2.5.x86_64.rpm

echo -e "${BLUE}Распаковка библиотек...${NC}"
# Извлекаем deb (GLib)
7z x tmp_extract/glib.deb -otmp_extract/glib_deb -y > /dev/null
tar -xf tmp_extract/glib_deb/data.tar.zst -C tmp_extract/
cp -d tmp_extract/usr/lib/x86_64-linux-gnu/libglib-2.0.so.0* "$LIB_DIR/"
cp -d tmp_extract/usr/lib/x86_64-linux-gnu/libgio-2.0.so.0* "$LIB_DIR/"
cp -d tmp_extract/usr/lib/x86_64-linux-gnu/libgobject-2.0.so.0* "$LIB_DIR/"
cp -d tmp_extract/usr/lib/x86_64-linux-gnu/libgmodule-2.0.so.0* "$LIB_DIR/"
cp -d tmp_extract/usr/lib/x86_64-linux-gnu/libgthread-2.0.so.0* "$LIB_DIR/"

# Извлекаем deb (libffi)
7z x tmp_extract/libffi.deb -otmp_extract/libffi_deb -y > /dev/null
tar -xf tmp_extract/libffi_deb/data.tar.zst -C tmp_extract/
cp -d tmp_extract/usr/lib/x86_64-linux-gnu/libffi.so.8* "$LIB_DIR/"

# Извлекаем rpm (libayatana)
(cd tmp_extract && rpm2cpio libayatana.rpm | cpio -idmv > /dev/null 2>&1)
cp -d tmp_extract/usr/lib64/libayatana-appindicator3.so.1* "$LIB_DIR/"

# 4. Создание AppRun скрипта
echo -e "${BLUE}Создание скрипта AppRun...${NC}"
cat > "$BUILD_DIR/AppRun" << 'EOF'
#!/bin/sh
SELF=$(readlink -f "$0")
HERE=$(dirname "$SELF")
export LD_LIBRARY_PATH="${HERE}/usr/lib/sota-connect/lib:${LD_LIBRARY_PATH}"
exec "${HERE}/usr/lib/sota-connect/sotavpn" "$@"
EOF
chmod +x "$BUILD_DIR/AppRun"

# 5. Сборка AppImage
echo -e "${BLUE}Загрузка appimagetool...${NC}"
wget -q --show-progress -O appimagetool https://github.com/AppImage/AppImageKit/releases/download/continuous/appimagetool-x86_64.AppImage
chmod +x appimagetool

echo -e "${BLUE}Упаковка в AppImage...${NC}"
ARCH=x86_64 ./appimagetool "$BUILD_DIR" SotaVPN-x86_64.AppImage

# 6. Очистка временных файлов
echo -e "${BLUE}Очистка временных файлов...${NC}"
rm -rf "$BUILD_DIR" tmp_extract appimagetool

echo -e "${GREEN}=== Сборка успешно завершена! ===${NC}"
echo -e "Исполняемый файл: ${GREEN}SotaVPN-x86_64.AppImage${NC}"
