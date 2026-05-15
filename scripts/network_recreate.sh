#!/bin/bash
set -euo pipefail

log_info() { echo -e "  [INFO] $1"; }
log_err() { echo -e "  [ERROR] $1" >&2; }

# Автоопределение Ethernet интерфейса
IFACE=$(nmcli -t -f DEVICE,TYPE device | grep ':ethernet$' | cut -d: -f1 | head -n1 || true)

if [ -z "$IFACE" ]; then
    log_err "Сетевой интерфейс (ethernet) не найден."
    exit 1
fi
log_info "Обнаружен интерфейс: $IFACE"

# Поиск и удаление существующих подключений на этом интерфейсе
CONNS=$(nmcli -t -f NAME,DEVICE connection show | grep ":$IFACE$" | cut -d: -f1 || true)

if [ -n "$CONNS" ]; then
    while read -r CONN; do
        log_info "Удаление профиля соединения: $CONN"
        nmcli connection delete "$CONN" || true
    done <<< "$CONNS"
else
    log_info "Старые профили для $IFACE не найдены."
fi

# Создание нового подключения в соответствии со скриншотом 1
log_info "Создание нового соединения 'Wired Connection'..."
nmcli connection add type ethernet ifname "$IFACE" con-name "Wired Connection"

log_info "Запуск соединения..."
if nmcli connection up "Wired Connection" >/dev/null 2>&1; then
    log_info "Соединение успешно поднято."
else
    log_err "Не удалось активировать соединение (возможно, не подключен кабель)."
fi