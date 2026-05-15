#!/bin/bash

# Отказоустойчивость: остановка при любой ошибке
set -euo pipefail

# Функция логирования
log_info() { echo -e "  [INFO] $1"; }
log_err() { echo -e "  [ERROR] $1" >&2; }

TARGET_USER="${1:-}"

if [[ $EUID -ne 0 ]]; then
   log_err "Этот скрипт должен выполняться с правами root (su -)."
   exit 1
fi

if [[ -z "$TARGET_USER" ]]; then
    log_err "Не указан целевой пользователь."
    exit 1
fi

# 1. Добавление пользователя в группу wheel (как на скриншоте 4)
log_info "Добавление пользователя '$TARGET_USER' в группу wheel..."
if id "$TARGET_USER" &>/dev/null; then
    usermod -aG wheel "$TARGET_USER"
    log_info "Пользователь '$TARGET_USER' успешно добавлен в группу wheel."
else
    log_err "Пользователь '$TARGET_USER' не существует в системе."
    exit 1
fi

# 2. Настройка прав через утилиту control (специфика ALT Linux)
log_info "Настройка политик control для sudo..."
if command -v control >/dev/null 2>&1; then
    # Устанавливаем доступ к sudo только для членов группы wheel
    control sudo wheelonly
    log_info "Политика 'control sudo wheelonly' успешно применена."
else
    log_err "Утилита 'control' не найдена. Убедитесь, что это ALT Linux."
    exit 1
fi

# 3. Безопасное редактирование /etc/sudoers (как на скриншотах 2 и 3)
log_info "Внесение изменений в /etc/sudoers..."
SUDOERS_FILE="/etc/sudoers"
TEMP_SUDOERS=$(mktemp)

# Копируем текущий файл sudoers во временный файл
cat "$SUDOERS_FILE" > "$TEMP_SUDOERS"

# Раскомментируем строку для root
sed -i 's/^\s*#\s*\(root\s\+ALL=(ALL:ALL)\s\+ALL\)/\1/' "$TEMP_SUDOERS"

# Раскомментируем строку для группы wheel
sed -i 's/^\s*#\s*\(WHEEL_USERS\s\+ALL=(ALL:ALL)\s\+ALL\)/\1/' "$TEMP_SUDOERS"

# Проверка синтаксиса перед применением изменений с помощью visudo
log_info "Проверка синтаксиса сгенерированного файла sudoers..."
if visudo -c -f "$TEMP_SUDOERS" >/dev/null 2>&1; then
    # Если проверка пройдена, заменяем оригинальный файл
    cat "$TEMP_SUDOERS" > "$SUDOERS_FILE"
    chmod 440 "$SUDOERS_FILE"
    log_info "Файл /etc/sudoers успешно обновлен без синтаксических ошибок."
else
    log_err "В файле sudoers обнаружена синтаксическая ошибка. Изменения ОТМЕНЕНЫ во избежание поломки системы."
    rm -f "$TEMP_SUDOERS"
    exit 1
fi

# Очистка
rm -f "$TEMP_SUDOERS"
log_info "Модуль setup_sudo успешно завершил работу."