#!/bin/bash

# Ensure script is run as root
if [ "$EUID" -ne 0 ]; then
    echo "Error: Please run setup.sh as root." >&2
    exit 1
fi

echo "Installation started...Please wait !"
echo
sleep 1

# Rename RPM package if necessary
if [ -f "aide-0.15.1-13.el7.x86_64.rpm" ]; then
    mv aide-0.15.1-13.el7.x86_64.rpm aide.rpm
fi

# Verify if AIDE is already installed
if rpm -q aide >/dev/null 2>&1; then
    echo "AIDE is already installed."
else
    if [ -f "aide.rpm" ]; then
        echo "Installing rpm..."
        rpm -Uvh aide.rpm
        echo "rpm installed !"
    else
        echo "Warning: aide.rpm not found in the current directory. Skipping AIDE installation."
    fi
fi
echo

echo "Copying configuration files..."
mkdir -p /var/lib/aide

if [ -f "aide.rpm" ]; then
    cp aide.rpm /var/lib/aide/
fi

if [ -f "/etc/aide.conf" ]; then
    mv /etc/aide.conf /etc/aide.conf.bk
fi

if [ -f "aide.conf" ]; then
    cp aide.conf /etc/
    cp aide.conf /var/lib/aide/
else
    echo "Error: aide.conf file not found in current directory!" >&2
    exit 1
fi

if [ -f "aidemon.sh" ]; then
    cp aidemon.sh /var/lib/aide/
    chmod +x /var/lib/aide/aidemon.sh
else
    echo "Error: aidemon.sh file not found in current directory!" >&2
    exit 1
fi
echo
echo "Copying Done !"
echo
touch /etc/cron.d/aidemon
echo "Creating Cron job..."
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

echo "$cron_schedule root /var/lib/aide/aidemon.sh" > /etc/cron.d/aidemon
echo "Cron job configured to run every $interval_desc!"
echo

echo "Do you want to initialize and capture the baseline database now? (y/n): "
read capture_baseline
if [[ "$capture_baseline" =~ ^[Yy]$ ]]; then
    echo "Initializing baseline database... This might take some time..."
    /var/lib/aide/aidemon.sh
else
    echo "Skipped baseline initialization. You can initialize it later by running: /var/lib/aide/aidemon.sh"
fi
echo

echo ###############################
echo
echo "Installation Completed...!"
echo 
echo ###############################