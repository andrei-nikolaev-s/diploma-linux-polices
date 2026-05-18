#!/bin/bash
set -euo pipefail

log_info() { echo -e "  \033[0;36m[POLICY]\033[0m $1"; }
log_succ() { echo -e "  \033[0;32m[SUCCESS]\033[0m $1"; }
log_err()  { echo -e "  \033[0;31m[ERROR]\033[0m $1" >&2; }

if [[ $EUID -ne 0 ]]; then
   log_err "Модуль политик должен выполняться с правами root."
   exit 1
fi

SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
REMOTE_DIR="$(cd "$SCRIPTS_DIR/.." &>/dev/null && pwd)/policies"
LOCAL_STATE_DIR="/var/lib/alt_policies"

# Создаем локальную директорию состояния, если её нет
mkdir -p "$LOCAL_STATE_DIR"

if [[ ! -d "$REMOTE_DIR" ]]; then
    log_err "Сетевая папка с политиками не найдена: $REMOTE_DIR"
    exit 1
fi

REBOOT_NEEDED=0
echo "-------------------------------------------------"
log_info "Начало синхронизации политик..."

# 1. Проверка на УДАЛЕНИЕ (есть локально, но нет на сервере)
for local_pol in "$LOCAL_STATE_DIR"/*; do
    if [[ ! -d "$local_pol" ]]; then continue; fi
    pol_name=$(basename "$local_pol")
    
    if [[ ! -d "$REMOTE_DIR/$pol_name" ]]; then
        log_info "Политика '$pol_name' отсутствует на сервере. Удаление..."
        if bash "$local_pol/remove.sh"; then
            rm -rf "$local_pol"
            log_succ "Политика '$pol_name' успешно удалена."
            
            # Проверка флага перезагрузки из кэшированного конфига
            source "$local_pol.conf.cache" 2>/dev/null || true
            if [[ "${REBOOT_REQUIRED:-no}" == "yes" ]]; then REBOOT_NEEDED=1; fi
        else
            log_err "Ошибка при удалении политики '$pol_name'."
        fi
    fi
done

# 2. Проверка на УСТАНОВКУ и ОБНОВЛЕНИЕ
for remote_pol in "$REMOTE_DIR"/*; do
    if [[ ! -d "$remote_pol" ]]; then continue; fi
    pol_name=$(basename "$remote_pol")
    
    if [[ ! -f "$remote_pol/policy.conf" ]]; then
        log_err "Пропуск '$pol_name': отсутствует policy.conf"
        continue
    fi

    # Сбрасываем переменные перед загрузкой конфига
    unset POLICY_VERSION REBOOT_REQUIRED
    source "$remote_pol/policy.conf"
    
    REMOTE_VERSION=${POLICY_VERSION:-1.0}
    LOCAL_VERSION="0"
    
    if [[ -d "$LOCAL_STATE_DIR/$pol_name" ]] && [[ -f "$LOCAL_STATE_DIR/$pol_name.conf.cache" ]]; then
        LOCAL_VERSION=$(grep -oP '(?<=^POLICY_VERSION=).*' "$LOCAL_STATE_DIR/$pol_name.conf.cache" | tr -d '"' || echo "0")
    fi

    # Сравнение версий
    if [[ "$LOCAL_VERSION" == "0" ]]; then
        log_info "Обнаружена новая политика: '$pol_name' (v$REMOTE_VERSION). Установка..."
        if bash "$remote_pol/install.sh"; then
            cp -r "$remote_pol" "$LOCAL_STATE_DIR/$pol_name"
            cp "$remote_pol/policy.conf" "$LOCAL_STATE_DIR/$pol_name.conf.cache"
            log_succ "Политика '$pol_name' установлена."
            if [[ "${REBOOT_REQUIRED:-no}" == "yes" ]]; then REBOOT_NEEDED=1; fi
        else
            log_err "Ошибка установки политики '$pol_name'."
        fi

    elif [[ "$REMOTE_VERSION" > "$LOCAL_VERSION" ]]; then
        log_info "Обновление политики '$pol_name' (v$LOCAL_VERSION -> v$REMOTE_VERSION)..."
        if bash "$remote_pol/update.sh"; then
            rm -rf "$LOCAL_STATE_DIR/$pol_name"
            cp -r "$remote_pol" "$LOCAL_STATE_DIR/$pol_name"
            cp "$remote_pol/policy.conf" "$LOCAL_STATE_DIR/$pol_name.conf.cache"
            log_succ "Политика '$pol_name' обновлена."
            if [[ "${REBOOT_REQUIRED:-no}" == "yes" ]]; then REBOOT_NEEDED=1; fi
        else
            log_err "Ошибка обновления политики '$pol_name'."
        fi
    else
         log_info "Политика '$pol_name' актуальна (v$LOCAL_VERSION)."
    fi
done

echo "-------------------------------------------------"
if [[ $REBOOT_NEEDED -eq 1 ]]; then
    echo -e "\033[0;33m[ВНИМАНИЕ] Одна или несколько политик требуют перезагрузки системы.\033[0m"
    read -p "Выполнить перезагрузку сейчас? (y/N): " reboot_choice
    if [[ "$reboot_choice" == "y" || "$reboot_choice" == "Y" ]]; then
        log_info "Отправка команды reboot..."
        reboot
    fi
fi