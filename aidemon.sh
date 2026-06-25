#!/usr/bin/env bash
#
# Aidemon - AIDE File Integrity Monitor Daemon
# Monitors file and directory integrity based on AIDE configuration rules.
#

# --- CONFIGURATION ---
AIDE_BIN="${AIDE_BIN:-/usr/sbin/aide}"
DB_DIR="${DB_DIR:-/var/lib/aide}"
LOG_DIR="${LOG_DIR:-/var/log/aide}"
INTERFACE="${INTERFACE:-eth0}"

# Configuration files
AIDE_DB="${DB_DIR}/aide.db.gz"
AIDE_DB_NEW="${DB_DIR}/aide.db.new.gz"

# Output/Log files
SUMMARY_LOG="${LOG_DIR}/aidemon.log"
DETAILED_LOG="${LOG_DIR}/detailed_logs.txt"

# Print Banner
cat << "EOF"

###########################################################################################################################################
    ___     _     __                               
   /   |   (_)___/ /__  ____ ___  ____  ____       
  / /| |  / / __  / _ \/ __ `__ \/ __ \/ __ \      
 / ___ / / / /_/ /  __/ / / / / / /_/ / / / /      
/_/  |_|/_/\__,_/\___/_/ /_/ /_/\____/_/ /_/       
                                                   

###########################################################################################################################################
EOF

# --- SANITY CHECKS ---
if [ ! -x "$AIDE_BIN" ]; then
    echo "Error: AIDE binary not found or not executable at '$AIDE_BIN'" >&2
    exit 1
fi

# Ensure workspace directories exist
mkdir -p "$DB_DIR" "$LOG_DIR"

# Temporary files (will be cleaned up on exit)
MAIL_FILE=$(mktemp -p "$DB_DIR" mail.XXXXXX.txt)
RESULT_FILE=$(mktemp -p "$DB_DIR" result.XXXXXX.txt)

cleanup() {
    rm -f "$MAIL_FILE" "$RESULT_FILE"
}
trap cleanup EXIT

# --- HELPER FUNCTIONS ---

get_ip_address() {
    local ip=""
    # Method 1: Try using route matching (modern standard)
    if command -v ip >/dev/null 2>&1; then
        ip=$(ip route get 1.1.1.1 2>/dev/null | awk '{print $7}')
    fi
    # Method 2: Fallback to hostname -I
    if [ -z "$ip" ]; then
        ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    fi
    # Method 3: Fallback to ifconfig
    if [ -z "$ip" ] && [ -x /usr/sbin/ifconfig ]; then
        ip=$(/usr/sbin/ifconfig "$INTERFACE" 2>/dev/null | grep -i inet | awk '{print $2}' | sed 's/addr://')
    fi
    # Fallback to localhost
    echo "${ip:-127.0.0.1}"
}

parse_metric() {
    local key="$1"
    local value
    value=$(grep -i "$key" "$MAIL_FILE" | head -n 1 | cut -d: -f2- | xargs 2>/dev/null)
    echo "${value:-0}"
}

verify_db_file() {
    if [ -f "$AIDE_DB" ]; then
        echo "Scanning system integrity..."
        scan_fim
    elif [ -f "$AIDE_DB_NEW" ]; then
        echo "New baseline database found. Swapping to active baseline..."
        mv "$AIDE_DB_NEW" "$AIDE_DB"
        scan_fim
    else
        echo "Baseline database not found. Initializing filesystem database..."
        echo "Crawling started (this might take some time)..."
        "$AIDE_BIN" --init
        mv "$AIDE_DB_NEW" "$AIDE_DB"
        echo "Baseline database initialized successfully."
    fi
}

scan_fim() {
    # Run check. AIDE --check returns non-zero when differences are found.
    # We ignore the exit code using || true to process output files normally.
    "$AIDE_BIN" --check > "$RESULT_FILE" || true
    
    local ip
    ip=$(get_ip_address)
    
    echo "Server IP : $ip" > "$MAIL_FILE"
    # Remove the first line of the result file and append it to mail file
    tail -n +2 "$RESULT_FILE" >> "$MAIL_FILE"
    
    write_logs "$ip"
}

write_logs() {
    local ip="$1"
    local date_today
    date_today=$(date +%Y-%m-%d)
    local time_now
    time_now=$(date +%r | awk -F" " '{print $1}')
    
    if grep -q "Looks okay" "$MAIL_FILE"; then
        echo "$date_today $time_now, $ip, Differences not found, integrity_monitor2." >> "$SUMMARY_LOG"
        
        {
            echo ""
            echo "+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+"
            echo ""
            echo "Start timestamp: $date_today $time_now"
            cat "$MAIL_FILE"
        } >> "$DETAILED_LOG"
    else
        local log_date
        log_date=$(grep "Start timestamp:" "$MAIL_FILE" | awk -F: '{print $2":"$3":"$4}' | xargs 2>/dev/null)
        if [ -z "$log_date" ]; then
            log_date="$date_today $time_now"
        fi
        
        local total_files
        total_files=$(parse_metric "Total")
        local added_files
        added_files=$(parse_metric "Added")
        local removed_files
        removed_files=$(parse_metric "Removed")
        local changed_files
        changed_files=$(parse_metric "Changed")
        
        echo "$log_date, $ip, Differences found, $total_files, $added_files, $removed_files, $changed_files, integrity_monitor1." | xargs >> "$SUMMARY_LOG"
        
        {
            echo ""
            echo "+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+"
            echo ""
            cat "$MAIL_FILE"
        } >> "$DETAILED_LOG"
    fi
}

# --- MAIN EXECUTION ---
echo "Initializing File Monitoring..."
echo
sleep .10
verify_db_file
echo

echo "Updating baseline for filesystem..."
"$AIDE_BIN" --update || true
if [ -f "$AIDE_DB_NEW" ]; then
    rm -f "$AIDE_DB"
    mv "$AIDE_DB_NEW" "$AIDE_DB"
    echo "Filesystem baseline database updated successfully."
else
    echo "Warning: Baseline database update did not produce a new file." >&2
fi
echo "Done!"
