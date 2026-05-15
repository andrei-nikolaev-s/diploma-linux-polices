#!/bin/bash
set -euo pipefail

log_info() { echo -e "  [INFO] $1"; }
log_warn() { echo -e "  \033[0;33m[WARN] $1\033[0m"; }
log_err() { echo -e "  \033[0;31m[ERROR] $1\033[0m" >&2; }

if [[ $EUID -ne 0 ]]; then
   log_err "Скрипт ввода в домен должен выполняться с правами root."
   exit 1
fi

echo "-------------------------------------------------"
read -p "Введите доменное имя [NKSE.NET]: " DOMAIN_NAME
DOMAIN_NAME=${DOMAIN_NAME:-NKSE.NET}

read -p "Введите рабочую группу [NKSE]: " WORKGROUP
WORKGROUP=${WORKGROUP:-NKSE}

CURRENT_HOSTNAME=$(hostname -s)
read -p "Введите имя компьютера [$CURRENT_HOSTNAME]: " COMP_NAME
COMP_NAME=${COMP_NAME:-$CURRENT_HOSTNAME}

read -p "Введите логин администратора домена [morozov]: " ADMIN_USER
ADMIN_USER=${ADMIN_USER:-morozov}

# Скрытый ввод пароля
read -s -p "Введите пароль администратора: " ADMIN_PASS
echo
echo "-------------------------------------------------"

if [[ -z "$ADMIN_PASS" ]]; then
    log_err "Пароль не может быть пустым. Прерывание."
    exit 1
fi

# Проверка доступности контроллера домена (DNS) [1]
if ! ping -c 1 -W 2 "$DOMAIN_NAME" >/dev/null 2>&1; then
    log_warn "Не удается пропинговать $DOMAIN_NAME. Проверьте правильность настройки DNS (пункт 3)."
    log_warn "Скрипт продолжит работу, но возможны ошибки при подключении."
fi

# Проверка и установка обязательных пакетов для корректной работы AD и GPO в ALT Linux [1]
PACKAGES="task-auth-ad-sssd gpupdate"
MISSING_PACKAGES=""

for pkg in $PACKAGES; do
    if ! rpm -q "$pkg" &>/dev/null; then
        MISSING_PACKAGES="$MISSING_PACKAGES $pkg"
    fi
done

if [[ -n "$MISSING_PACKAGES" ]]; then
    log_info "Установка недостающих пакетов:$MISSING_PACKAGES ..."
    apt-get update >/dev/null || true
    if apt-get install -y $MISSING_PACKAGES >/dev/null; then
        log_info "Пакеты успешно установлены."
    else
        log_err "Ошибка при установке пакетов. Проверьте подключение к репозиториям."
        exit 1
    fi
fi

log_info "Применение имени компьютера ($COMP_NAME)..."
hostnamectl set-hostname "$COMP_NAME"

log_info "Попытка входа в домен $DOMAIN_NAME через SSSD с включением групповых политик..."

# Использование штатной утилиты system-auth (backend Центра управления системой) [1]
# Флаг --gpo ставит галочку "Включить групповые политики" как на вашем скриншоте 4
if system-auth write ad "$DOMAIN_NAME" "$COMP_NAME" "$WORKGROUP" "$ADMIN_USER" "$ADMIN_PASS" --gpo; then
    echo -e "\n  \033[0;32m[УСПЕХ] Добро пожаловать в домен $DOMAIN_NAME.\033[0m"
    log_info "Внимание! Изменение домена заработает только после перезагрузки компьютера."
else
    log_err "Не удалось войти в домен. Возможные причины:"
    log_err "1. Неверный пароль или логин ($ADMIN_USER)."
    log_err "2. Расхождение времени с контроллером домена."
    log_err "3. Неправильный DNS-сервер (необходимо указать DNS контроллера)."
fi