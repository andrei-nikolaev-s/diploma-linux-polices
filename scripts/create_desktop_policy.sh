#!/bin/bash
set -euo pipefail

SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
POLICY_DIR="$(cd "$SCRIPTS_DIR/.." &>/dev/null && pwd)/policies/desktop_policy"

echo "Создание структуры политики рабочего стола в: $POLICY_DIR"
mkdir -p "$POLICY_DIR/payload"

# =========================================================================
# 1. КОНФИГУРАЦИЯ ПОЛИТИКИ
# =========================================================================
cat << 'EOF' > "$POLICY_DIR/policy.conf"
POLICY_ID="desktop_policy"
POLICY_VERSION="1.0"
REBOOT_REQUIRED="no"
EOF

# =========================================================================
# 2. СКРИПТ УСТАНОВКИ (Выполняется движком от имени root)
# =========================================================================
cat << 'EOF' > "$POLICY_DIR/install.sh"
#!/bin/bash
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"

# Отключение "Альт Центр" (Greeting) для всех пользователей
mkdir -p /etc/xdg/autostart
echo -e "[Desktop Entry]\nHidden=true" > /etc/xdg/autostart/altcenter.desktop
echo -e "[Desktop Entry]\nHidden=true" > /etc/xdg/autostart/alt-center.desktop

# База эталонных ярлыков
mkdir -p /usr/share/alt_policies/payload_desktop
cp "$DIR/payload/yandex-browser.desktop" /usr/share/alt_policies/payload_desktop/
cp "$DIR/payload/trash.desktop" /usr/share/alt_policies/payload_desktop/
cp "$DIR/payload/Р7-Офис.desktop" /usr/share/alt_policies/payload_desktop/
cp "$DIR/payload/1С НКСЭ.desktop" /usr/share/alt_policies/payload_desktop/

# Установка системного скрипта проверки и восстановления
cp "$DIR/payload/restore_desktop_icons.sh" /usr/local/bin/
chmod +x /usr/local/bin/restore_desktop_icons.sh

# Разрешаем запуск скрипта восстановления без пароля sudo (только для него!)
echo "ALL ALL=(ALL) NOPASSWD: /usr/local/bin/restore_desktop_icons.sh" > /etc/sudoers.d/restore_icons
chmod 440 /etc/sudoers.d/restore_icons

# Автозапуск проверки для всех пользователей при старте
cp "$DIR/payload/check-desktop-icons.desktop" /etc/xdg/autostart/

# Скрипт подготовки панели задач KDE (выполняется до старта plasmashell)
mkdir -p /etc/xdg/plasma-workspace/env
cp "$DIR/payload/panel_policy.sh" /etc/xdg/plasma-workspace/env/
chmod +x /etc/xdg/plasma-workspace/env/panel_policy.sh

# Первичный проход для уже существующих пользователей локального ПК
for d in /home/*; do
    if [ -d "$d" ]; then
        username=$(basename "$d")
        sudo /usr/local/bin/restore_desktop_icons.sh "$username"
    fi
done
EOF
chmod +x "$POLICY_DIR/install.sh"
cp "$POLICY_DIR/install.sh" "$POLICY_DIR/update.sh"

# =========================================================================
# 3. СКРИПТ УДАЛЕНИЯ ПОЛИТИКИ
# =========================================================================
cat << 'EOF' > "$POLICY_DIR/remove.sh"
#!/bin/bash
rm -f /etc/xdg/autostart/altcenter.desktop
rm -f /etc/xdg/autostart/alt-center.desktop
rm -rf /usr/share/alt_policies/payload_desktop
rm -f /usr/local/bin/restore_desktop_icons.sh
rm -f /etc/sudoers.d/restore_icons
rm -f /etc/xdg/autostart/check-desktop-icons.desktop
rm -f /etc/xdg/plasma-workspace/env/panel_policy.sh
# Мы не удаляем сами файлы у пользователей при отзыве политики, только снимаем защиту
for d in /home/*; do
    if [ -d "$d" ]; then
        chattr -i "$d/Desktop"/*.desktop 2>/dev/null || true
        chattr -i "$d/Рабочий стол"/*.desktop 2>/dev/null || true
    fi
done
EOF
chmod +x "$POLICY_DIR/remove.sh"

# =========================================================================
# 4. ПОЛЕЗНАЯ НАГРУЗКА (Логика скриптов)
# =========================================================================

# --- 4.1. Скрипт восстановления файлов (от root) ---
cat << 'EOF' > "$POLICY_DIR/payload/restore_desktop_icons.sh"
#!/bin/bash
TARGET_USER="$1"
if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" == "root" ]; then exit 0; fi

USER_HOME=$(eval echo "~$TARGET_USER")
DESKTOP_DIR="$USER_HOME/Desktop"
if [ -d "$USER_HOME/Рабочий стол" ]; then
    DESKTOP_DIR="$USER_HOME/Рабочий стол"
fi

mkdir -p "$DESKTOP_DIR"
chown "$TARGET_USER" "$DESKTOP_DIR"

# Удаление туториала и лишних ссылок
find "$DESKTOP_DIR" -maxdepth 1 -type f \( -iname "*tutorial*" -o -iname "*туториал*" -o -iname "*altcenter*" \) | while read f; do
    chattr -i "$f" 2>/dev/null || true
    rm -f "$f"
done

# Функция развертывания
deploy_icon() {
    local name="$1"
    local src="/usr/share/alt_policies/payload_desktop/$name"
    local dst="$DESKTOP_DIR/$name"
    
    if [ ! -f "$dst" ]; then
        cp "$src" "$dst"
        chmod +x "$dst"
        chown "$TARGET_USER" "$dst"
        chattr +i "$dst" # Защита от удаления
    fi
}

deploy_icon "yandex-browser.desktop"
deploy_icon "trash.desktop"
deploy_icon "Р7-Офис.desktop"
deploy_icon "1С НКСЭ.desktop"
EOF

# --- 4.2. Автозапуск триггера восстановления ---
cat << 'EOF' > "$POLICY_DIR/payload/check-desktop-icons.desktop"
[Desktop Entry]
Type=Application
Name=Check Desktop Icons Policy
Exec=sh -c 'sudo /usr/local/bin/restore_desktop_icons.sh "$USER"'
Terminal=false
NoDisplay=true
EOF

# --- 4.3. Скрипт модификации панели задач (от пользователя) ---
cat << 'EOF' > "$POLICY_DIR/payload/panel_policy.sh"
#!/bin/bash
PLASMA_CONFIG="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
if [ -f "$PLASMA_CONFIG" ]; then
    # Заменяем Chrome на Яндекс (открепление/закрепление)
    sed -i 's/google-chrome.desktop/yandex-browser.desktop/g' "$PLASMA_CONFIG"
    
    # Добавляем 1С и Р7 в список ярлыков на панели
    if grep -q "launchers=" "$PLASMA_CONFIG"; then
        if ! grep -q "1С НКСЭ.desktop" "$PLASMA_CONFIG"; then
            sed -i 's/launchers=\(.*\)/launchers=\1,applications:1С НКСЭ.desktop/' "$PLASMA_CONFIG"
        fi
        if ! grep -q "Р7-Офис.desktop" "$PLASMA_CONFIG"; then
            sed -i 's/launchers=\(.*\)/launchers=\1,applications:Р7-Офис.desktop/' "$PLASMA_CONFIG"
        fi
    fi
fi
EOF

# =========================================================================
# 5. ВАШИ ЯРЛЫКИ (.desktop ФАЙЛЫ)
# =========================================================================

cat << 'EOF' > "$POLICY_DIR/payload/yandex-browser.desktop"
#!/usr/bin/env xdg-open
[Desktop Entry]
Version=1.0
Name=Yandex Browser
Comment=Access the Internet
Exec=/usr/bin/yandex-browser-stable %U
StartupNotify=true
Terminal=false
Icon=yandex-browser
Type=Application
Categories=Network;WebBrowser;
EOF

cat << 'EOF' > "$POLICY_DIR/payload/trash.desktop"
[Desktop Entry]
Name=Trash
Name[ru]=Корзина
Comment=Contains removed files
Comment[ru]=Содержит удаленные файлы
Icon=user-trash-full
EmptyIcon=user-trash
Type=Link
URL=trash:/
OnlyShowIn=KDE;
EOF

cat << 'EOF' > "$POLICY_DIR/payload/Р7-Офис.desktop"
#!/usr/bin/env xdg-open
[Desktop Entry]
Version=1.0
Name=R7-OFFICE. Professional (desktop version)
Name[ru]=Р7-Офис. Профессиональный (десктопная версия)
GenericName=Document Editor
GenericName[ru]=Редактор документов
Comment=Edit office documents
Comment[ru]=Редактировать офисные документы
Type=Application
Exec=/usr/bin/r7-office-desktopeditors %U
Terminal=false
Icon=r7-office
Categories=Office;WordProcessor;Spreadsheet;Presentation;
EOF

cat << 'EOF' > "$POLICY_DIR/payload/1С НКСЭ.desktop"
[Desktop Entry]
Version=1.0
Type=Application
Terminal=false
Exec=/opt/1cv8/x86_64/8.3.21.1674/1cv8c
Categories=Office;Finance;
Name[ru_RU]=1С:Предприятие - Тонкий клиент 64 (8.3.21.1674)
Name=1C:Enterprise - Thin client 64 (8.3.21.1674)
Comment[ru]=Запуск в режиме 1С:Предприятия
Comment=Run in 1C:Enterprise mode
Icon=1cv8c-8.3.21-1674
EOF

echo -e "\033[0;32mПолитика 'desktop_policy' успешно создана в $POLICY_DIR.\033[0m"