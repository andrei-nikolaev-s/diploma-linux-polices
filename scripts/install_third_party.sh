#!/bin/bash
set -euo pipefail

log_info() { echo -e "  \033[0;32m[INFO]\033[0m $1"; }
log_warn() { echo -e "  \033[0;33m[WARN]\033[0m $1"; }
log_err()  { echo -e "  \033[0;31m[ERROR]\033[0m $1" >&2; }

if [[ $EUID -ne 0 ]]; then
   log_err "Этот скрипт должен выполняться с правами root."
   exit 1
fi

# Определение базовой директории ../install относительно скрипта
SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
INSTALL_DIR="$(cd "$SCRIPTS_DIR/.." &>/dev/null && pwd)/install"

# Алиасы (пути) для известных пакетов
DIR_YANDEX="$INSTALL_DIR/yandex"
DIR_KASPERSKY="$INSTALL_DIR/kaspersky"
DIR_1C="$INSTALL_DIR/1C"
DIR_CUSTOM="$INSTALL_DIR/packages"

# ================= ФУНКЦИИ УСТАНОВКИ =================

install_yandex() {
    log_info "Установка Яндекс Браузера..."
    if [[ -d "$DIR_YANDEX" ]] && ls "$DIR_YANDEX"/*.rpm >/dev/null 2>&1; then
        apt-get install -y "$DIR_YANDEX"/*.rpm
    else
        log_warn "Пакеты не найдены в $DIR_YANDEX"
    fi
}

install_1c() {
    log_info "Установка 1С:Предприятие (Thin Client)..."
    if [[ -d "$DIR_1C" ]]; then
        # Эффект со скриншота 2: распаковка архива если есть, затем запуск run
        local TAR_FILE=$(ls "$DIR_1C"/*.tar.gz 2>/dev/null | head -n 1 || true)
        if [[ -n "$TAR_FILE" ]]; then
            log_info "Распаковка $TAR_FILE..."
            tar -xvzf "$TAR_FILE" -C "$DIR_1C"
        fi
        
        local RUN_FILE=$(ls "$DIR_1C"/*.run 2>/dev/null | head -n 1 || true)
        if [[ -n "$RUN_FILE" ]]; then
            log_info "Запуск установщика $RUN_FILE (ожидайте окно GUI)..."
            chmod +x "$RUN_FILE"
            "$RUN_FILE"
        else
            log_warn "Файл .run не найден в $DIR_1C"
        fi
    else
        log_warn "Папка $DIR_1C не найдена."
    fi
}

install_kaspersky() {
    log_info "Установка Kaspersky Endpoint Security..."
    if [[ -d "$DIR_KASPERSKY" ]]; then
        local KESL_BASE=$(ls "$DIR_KASPERSKY"/kesl-1*.rpm 2>/dev/null | grep -v gui | head -n 1 || true)
        local KESL_GUI=$(ls "$DIR_KASPERSKY"/kesl-gui-*.rpm 2>/dev/null | head -n 1 || true)

        # 1. Установка базового пакета
        if [[ -n "$KESL_BASE" ]]; then
            apt-get install -y "$KESL_BASE"
        else
            log_warn "Базовый пакет kesl не найден в $DIR_KASPERSKY"
            return
        fi

        # 2. Первоначальная настройка (как на скриншоте 5 - консольный интерактив)
        if [[ -x "/opt/kaspersky/kesl/bin/kesl-setup.pl" ]]; then
            log_info "Запуск конфигуратора kesl-setup.pl..."
            /opt/kaspersky/kesl/bin/kesl-setup.pl
        fi

        # 3. Установка GUI пакета
        if [[ -n "$KESL_GUI" ]]; then
            log_info "Установка графического интерфейса Касперского..."
            apt-get install -y "$KESL_GUI"
        fi
    else
        log_warn "Папка $DIR_KASPERSKY не найдена."
    fi
}

install_nanocad() {
    # Скриншот 3: Установка скриптом из сети
    log_info "Установка NanoCAD через bash-скрипт..."
    wget -qO- https://repo.nanodev.ru/r25.0/get_ncad.sh | bash
}

install_custom_rpms() {
    log_info "Установка произвольных RPM пакетов..."
    if [[ ! -d "$DIR_CUSTOM" ]] || ! ls "$DIR_CUSTOM"/*.rpm >/dev/null 2>&1; then
        log_warn "RPM пакеты не найдены в $DIR_CUSTOM"
        return
    fi

    # Получаем список пакетов
    local rpms=("$DIR_CUSTOM"/*.rpm)
    echo -e "\nДоступные пакеты в $DIR_CUSTOM:"
    for i in "${!rpms[@]}"; do
        echo "  $((i+1)). $(basename "${rpms[$i]}")"
    done
    echo "  a. Установить ВСЕ пакеты"
    echo "  0. Пропустить"
    
    read -p "Выберите номера пакетов через запятую (например: 1,3) или 'a': " rpm_choice

    if [[ "$rpm_choice" == "0" || -z "$rpm_choice" ]]; then
        return
    elif [[ "$rpm_choice" == "a" || "$rpm_choice" == "A" ]]; then
        log_info "Установка всех RPM пакетов..."
        apt-get install -y "${rpms[@]}"
    else
        # Обработка пользовательского ввода
        IFS=',' read -ra indices <<< "$rpm_choice"
        local to_install=()
        for idx in "${indices[@]}"; do
            # Очистка пробелов
            idx=$(echo "$idx" | xargs)
            if [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -gt 0 ] && [ "$idx" -le "${#rpms[@]}" ]; then
                to_install+=("${rpms[$((idx-1))]}")
            else
                log_warn "Пропущен неверный номер: $idx"
            fi
        done
        
        if [ ${#to_install[@]} -gt 0 ]; then
            log_info "Установка выбранных пакетов..."
            apt-get install -y "${to_install[@]}"
        fi
    fi
}

# ================= МЕНЮ ВЫБОРА =================

echo "-------------------------------------------------"
echo " Меню установки сторонних пакетов"
echo "-------------------------------------------------"
echo " 1. Яндекс Браузер"
echo " 2. 1С:Предприятие (Thin Client)"
echo " 3. NanoCAD"
echo " 4. Kaspersky Endpoint Security"
echo " 5. Произвольные RPM пакеты из /install/packages"
echo " a. Установить ВСЁ сразу"
echo " 0. Назад"
echo "-------------------------------------------------"
read -p "Укажите номера через запятую (например: 1,2,4): " choices

if [[ "$choices" == "0" || -z "$choices" ]]; then
    exit 0
fi

# Если выбрано "Установить всё"
if [[ "$choices" == "a" || "$choices" == "A" ]]; then
    choices="1,2,3,4,5"
fi

# Парсинг и запуск
IFS=',' read -ra selected <<< "$choices"
for opt in "${selected[@]}"; do
    opt=$(echo "$opt" | xargs) # Триминг пробелов
    case "$opt" in
        1) install_yandex ;;
        2) install_1c ;;
        3) install_nanocad ;;
        4) install_kaspersky ;;
        5) install_custom_rpms ;;
        *) log_warn "Неизвестный пункт: $opt" ;;
    esac
done

echo "-------------------------------------------------"
log_info "Процесс установки стороннего ПО завершен."