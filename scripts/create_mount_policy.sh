#!/bin/bash
set -euo pipefail

SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
POLICY_DIR="$(cd "$SCRIPTS_DIR/.." &>/dev/null && pwd)/policies/mount_shares"

echo "Создание структуры политики в: $POLICY_DIR"
mkdir -p "$POLICY_DIR/payload"

# 1. КОНФИГ
cat << 'EOF' > "$POLICY_DIR/policy.conf"
POLICY_ID="mount_shares"
POLICY_VERSION="1.0"
REBOOT_REQUIRED="yes"
EOF

# 2. СКРИПТ УСТАНОВКИ (Заменяет ручные действия из nano и mcedit)
cat << 'EOF' > "$POLICY_DIR/install.sh"
#!/bin/bash
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"

# Копируем скрипт (соответствует скриншоту 1 с nano)
cp "$DIR/payload/mount_shares.sh" /usr/local/bin/mount_shares.sh

# Даем права на исполнение (соответствует скриншоту 2)
chmod +x /usr/local/bin/mount_shares.sh

# Копируем автозапуск (соответствует скриншоту 2 с mcedit)
mkdir -p /etc/xdg/autostart
cp "$DIR/payload/mount-shares.desktop" /etc/xdg/autostart/mount-shares.desktop
EOF
chmod +x "$POLICY_DIR/install.sh"

# 3. СКРИПТ ОБНОВЛЕНИЯ
cp "$POLICY_DIR/install.sh" "$POLICY_DIR/update.sh"

# 4. СКРИПТ УДАЛЕНИЯ
cat << 'EOF' > "$POLICY_DIR/remove.sh"
#!/bin/bash
rm -f /usr/local/bin/mount_shares.sh
rm -f /etc/xdg/autostart/mount-shares.desktop
EOF
chmod +x "$POLICY_DIR/remove.sh"

# 5. ПОЛЕЗНАЯ НАГРУЗКА 1 (Ваш скрипт mount.sh.txt)
cat << 'EOF' > "$POLICY_DIR/payload/mount_shares.sh"
#!/bin/bash
# /usr/local/bin/mount_shares.sh

sleep 5

CURRENT_USER=$USER
USER_NAME=$(getent passwd "$USER" | cut -d ':' -f 5)
GVFS_DIR="/run/user/$(id -u)/gvfs"

STUD_HOMES="smb://srv3.nkse.net/stud_homes"
TEACHERS="smb://srv5.nkse.net/teachers_nkse"
HELP_INFO="smb://srv4.nkse.net/help_info"
DC="smb://dc.nkse.net"
TO="$DC/to"
NETWORK_RES="smb://dc.nkse.net/сетевые%20ресурсы%20нксэ"

BOOKMARKS_FILE="$HOME/.local/share/user-places.xbel"

if [ ! -f "$BOOKMARKS_FILE" ]; then
    mkdir -p "$(dirname "$BOOKMARKS_FILE")"
    cat > "$BOOKMARKS_FILE" <<XML_EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE xbel>
<xbel xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks" xmlns:kdepriv="http://www.kde.org/kdepriv" xmlns:mime="http://www.freedesktop.org/standards/shared-mime-info">
</xbel>
XML_EOF
fi

mount_and_bookmark() {
    local smb_uri="$1"
    local folder_name="$2"
    local bookmark_name="${3:-$folder_name}"
    
    gio mount "$smb_uri" >/dev/null 2>&1
    
    local link_path="$HOME/$folder_name.desktop"
    cat > "$link_path" <<LNK_EOF
[Desktop Entry]
Icon=folder-network
Type=Link
URL=$smb_uri
Name=$folder_name
LNK_EOF
    chmod +x "$link_path"
    
    if ! grep -qF "href=\"$smb_uri\"" "$BOOKMARKS_FILE"; then
        local tmp_xbel=$(mktemp)
        cp "$BOOKMARKS_FILE" "$tmp_xbel"
        sed -i '/<\/xbel>/d' "$tmp_xbel"
        cat >> "$tmp_xbel" <<BKM_EOF
 <bookmark href="$smb_uri">
  <title>$bookmark_name</title>
  <info>
   <metadata owner="http://freedesktop.org">
    <bookmark:icon name="folder-network"/>
   </metadata>
  </info>
 </bookmark>
</xbel>
BKM_EOF
        mv "$tmp_xbel" "$BOOKMARKS_FILE"
    fi
}

if id -nG "$CURRENT_USER" | grep -qw "students" || [[ "$CURRENT_USER" =~ ^[0-9]{11}$ ]]; then
    if [[ "$CURRENT_USER" =~ ^[0-9]{11}$ ]]; then
        P1=${CURRENT_USER:0:2}
        P2=${CURRENT_USER:2:6}
        P3=${CURRENT_USER:8:1}
        P4=${CURRENT_USER:9:2}
        mount_and_bookmark "$STUD_HOMES/$P1/$P2/$P3/$P4" "X" "Личный Диск (X)"
    fi
    mount_and_bookmark "$HELP_INFO" "Y" "Справочная информация (Y)"

elif id -nG "$CURRENT_USER" | grep -qw "admins"; then
    mount_and_bookmark "$TO" "T" "Технический отдел (T)"
    mount_and_bookmark "$NETWORK_RES" "V" "Сетевые Ресурсы (V)"
fi

if id -nG "$CURRENT_USER" | grep -qw "teachers"; then
    mount_and_bookmark "$TEACHERS" "Z" "Папка для обмена (Z)"
    mount_and_bookmark "$TEACHERS/$USER_NAME" "X" "Личная Папка (X)"
    mount_and_bookmark "$HELP_INFO/$USER_NAME" "Y" "Справочная информация (Y)"
fi
EOF

# 6. ПОЛЕЗНАЯ НАГРУЗКА 2 (Ваш файл desktop)
cat << 'EOF' > "$POLICY_DIR/payload/mount-shares.desktop"
[Desktop Entry]
Type=Application
Name=Mount Network Shares
Exec=/usr/local/bin/mount_shares.sh
Terminal=false
NoDisplay=true
EOF

echo -e "\033[0;32mПолитика 'mount_shares' успешно создана в $POLICY_DIR.\033[0m"