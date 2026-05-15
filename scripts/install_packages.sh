#!/bin/bash

# Отказоустойчивость: остановка при любой ошибке
set -euo pipefail

log_info() { echo -e "  [INFO] $1"; }
log_warn() { echo -e "  \033[0;33m[WARN] $1\033[0m"; }
log_err() { echo -e "  \033[0;31m[ERROR] $1\033[0m" >&2; }

if [[ $EUID -ne 0 ]]; then
   log_err "Этот скрипт должен выполняться с правами root."
   exit 1
fi

echo "-------------------------------------------------"
log_info "Подготовка к установке пакетов r7-office и 1c-preinstall..."

# Установка компонента apt-https для работы с защищенными репозиториями (необходимо для Р7 в ALT Linux)
if ! rpm -q apt-https >/dev/null 2>&1; then
    log_info "Установка пакета apt-https (требуется для внешних репозиториев)..."
    apt-get install -y ca-certificates apt-https >/dev/null
fi

# Проверка и добавление репозитория r7-office (как видно на скриншоте 1)
REPO_URL="https://alt-repo.r7-office.ru"
if ! grep -qr "$REPO_URL" /etc/apt/sources.list* /etc/apt/sources.list.d/* 2>/dev/null; then
    log_info "Подключение репозитория R7-Office..."
    apt-repo add "rpm $REPO_URL r7/x86_64 r7" >/dev/null || true
else
    log_info "Репозиторий R7-Office уже подключен."
fi

# Эффект со скриншота 1: Обновление списков пакетов
log_info "Выполнение apt-get update (Обновление списков пакетов)..."
apt-get update

# Эффект со скриншота 2: Установка пакетов Р7-Офис и метапакета 1С
log_info "Выполнение apt-get install r7-office 1c-preinstall..."
if apt-get install -y r7-office 1c-preinstall; then
    echo -e "\n  \033[0;32m[УСПЕХ] Пакеты 'r7-office' и '1c-preinstall' успешно установлены.\033[0m"
else
    log_err "Произошла ошибка при установке пакетов. Проверьте подключение к сети."
    exit 1
fi

echo "-------------------------------------------------"