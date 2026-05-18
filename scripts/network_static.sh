#!/bin/bash
set -euo pipefail

log_info() { echo -e "  [INFO] $1"; }
log_err() { echo -e "  [ERROR] $1" >&2; }

CON_NAME="Wired Connection"

# Проверка существования профиля
if ! nmcli -t -f NAME connection show | grep -Fxq "$CON_NAME"; then
    log_err "Профиль '$CON_NAME' не найден. Сначала выполните пункт 2."
    exit 1
fi

# Определение привязанного интерфейса
IFACE=$(nmcli -t -f connection.interface-name connection show "$CON_NAME" | cut -d: -f2)

# Получение текущего IP (от DHCP), если он есть
CURRENT_IP=""
if [ -n "$IFACE" ]; then
    # Вытягиваем ip вида x.x.x.x/y
    CURRENT_IP=$(ip -4 addr show dev "$IFACE" 2>/dev/null | awk '/inet / {print $2}' | head -n1 || true)
fi

echo "-------------------------------------------------"
# Если IP из DHCP нет, предложим пустую строку
read -p "Введите IP адрес с маской [${CURRENT_IP:-нет IP}]: " USER_IP
USER_IP=${USER_IP:-$CURRENT_IP}

if [ -z "$USER_IP" ]; then
    log_err "IP адрес не задан. Прерывание."
    exit 1
fi

# Если пользователь ввел IP без указания маски, добавляем /22 (255.255.252.0)
if [[ ! "$USER_IP" == */* ]]; then
    USER_IP="${USER_IP}/22"
    log_info "К адресу автоматически добавлена маска подсети /22 -> $USER_IP"
fi

# Дефолтные значения из скриншота 3
DEFAULT_DNS="10.193.220.2,10.193.220.3"
DEFAULT_GW="10.193.220.18"

read -p "Введите DNS сервер(ы) через запятую [$DEFAULT_DNS]: " USER_DNS
USER_DNS=${USER_DNS:-$DEFAULT_DNS}

read -p "Введите шлюз [$DEFAULT_GW]: " USER_GW
USER_GW=${USER_GW:-$DEFAULT_GW}
echo "-------------------------------------------------"

log_info "Применение настроек к '$CON_NAME'..."

# Перевод в ручной режим и запись параметров
nmcli connection modify "$CON_NAME" ipv4.addresses "$USER_IP"
nmcli connection modify "$CON_NAME" ipv4.method manual

if [ -n "$USER_DNS" ]; then
    nmcli connection modify "$CON_NAME" ipv4.dns "$USER_DNS"
fi

if [ -n "$USER_GW" ]; then
    nmcli connection modify "$CON_NAME" ipv4.gateway "$USER_GW"
fi

log_info "Перезапуск сетевого соединения..."
nmcli connection down "$CON_NAME" >/dev/null 2>&1 || true
if nmcli connection up "$CON_NAME" >/dev/null 2>&1; then
    log_info "Настройки успешно применены!"
    log_info "Текущий адрес на интерфейсе $IFACE:"
    ip -4 a show dev "$IFACE" | awk '/inet / {print "  -> "$2}'
else
    log_err "Сбой при запуске соединения. Проверьте правильность введенных данных."
fi
