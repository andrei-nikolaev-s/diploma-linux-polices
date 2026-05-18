#!/bin/bash

# Обеспечение отказоустойчивости
set -euo pipefail

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# Определение директории (поддержка сетевых папок)
SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"

if [[ $EUID -ne 0 ]]; then
   echo -e "${RED}[ВНИМАНИЕ] Менеджер запущен не от имени root (su -).${NC}"
   echo -e "${YELLOW}Для внесения системных изменений требуются права суперпользователя.${NC}"
   echo "-------------------------------------------------"
   sleep 2
fi

while true; do
    echo -e "\n${CYAN}=================================================${NC}"
    echo -e "${CYAN} Менеджер настройки ALT Linux Education 11.1${NC}"
    echo -e "${CYAN}=================================================${NC}"
    echo " 1. Настроить права sudo (control & wheel)"
    echo " 2. Пересоздать сетевой интерфейс (Wired Connection)"
    echo " 3. Настроить статический IP, DNS и шлюз"
    echo " 4. Авторизация в домене Active Directory"
    echo " 5. Установка нативных пакетов (r7-office и 1c-preinstall)"
    echo " 6. Установка сторонних пакетов (.rpm, .run, bash)"
    echo " 7. Синхронизация политик (Установка/Обновление/Удаление)"
    echo " 0. Выход"
    echo -e "${CYAN}=================================================${NC}"
    
    read -p "Выберите действие (0-7): " CHOICE

    case "$CHOICE" in
        1) bash "$SCRIPTS_DIR/setup_sudo.sh" "$(read -p "Введите имя пользователя: " u; echo $u)" ;;
        2) bash "$SCRIPTS_DIR/network_recreate.sh" ;;
        3) bash "$SCRIPTS_DIR/network_static.sh" ;;
        4) bash "$SCRIPTS_DIR/domain_join.sh" ;;
        5) bash "$SCRIPTS_DIR/install_packages.sh" ;;
        6) bash "$SCRIPTS_DIR/install_third_party.sh" ;;
        7) 
            if [[ -f "$SCRIPTS_DIR/policy_engine.sh" ]]; then
                bash "$SCRIPTS_DIR/policy_engine.sh"
            else
                echo -e "${RED}[ОШИБКА] Модуль policy_engine.sh не найден.${NC}"
            fi
            ;;
        0) echo -e "${GREEN}Выход. До свидания!${NC}"; exit 0 ;;
        *) echo -e "${RED}Неверный выбор.${NC}" ;;
    esac
done