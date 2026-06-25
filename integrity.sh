#!/bin/bash

# Ensure script is run as root
if [ "$EUID" -ne 0 ]; then
    echo "Error: Please run integrity.sh as root." >&2
    exit 1
fi

if [ $# -ne 1 ]; then
    echo "Usage: $0 <start|stop|check>"
    exit 1
fi

if [ "$1" = "stop" ]; then
    # Use sed to remove the line containing the given path from the file
    sed -i '/\/var\/lib\/aide\/aidemon.sh/d' /etc/cron.d/aidemon
    echo -e "\e[32mService stopped.\e[0m"
elif [ "$1" = "start" ]; then
    # Check if cron entry already exists
    if grep -q "/var/lib/aide/aidemon.sh" /etc/cron.d/aidemon; then
        echo -e "\e[32mService already running...\e[0m"
    else
        # Add cron entry
        echo "Choose scan interval unit:"
        echo "1) Minutes"
        echo "2) Hours"
        read -p "Enter choice [1-2]: " unit_choice
        read -p "Enter interval value: " interval_value

        if [ "$unit_choice" = "1" ]; then
            cron_schedule="*/$interval_value * * * *"
            interval_desc="$interval_value minutes"
        else
            cron_schedule="0 */$interval_value * * *"
            interval_desc="$interval_value hours"
        fi

        echo "$cron_schedule root /var/lib/aide/aidemon.sh" >> /etc/cron.d/aidemon
        echo -e "\e[32mCron entry added and service started (every $interval_desc)\e[0m"
    fi
elif [ "$1" = "check" ]; then
    # Verify if database exists
    if [ ! -f "/var/lib/aide/aide.db.gz" ]; then
        echo -e "\e[31mError: Baseline database does not exist. Please capture a baseline first.\e[0m"
        exit 1
    fi

    # Find AIDE binary
    AIDE_BIN="/usr/sbin/aide"
    if [ ! -x "$AIDE_BIN" ]; then
        if command -v aide >/dev/null 2>&1; then
            AIDE_BIN=$(command -v aide)
        else
            echo -e "\e[31mError: AIDE binary not found or not executable.\e[0m"
            exit 1
        fi
    fi

    echo "Running integrity check on-demand..."
    echo "Scanning system files against baseline database..."
    "$AIDE_BIN" --check || true
else
    echo "Usage: $0 <start|stop|check>"
    exit 1
fi