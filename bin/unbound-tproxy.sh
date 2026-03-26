#!/bin/bash
set -euo pipefail

# 1. Deteksi Base Directory secara dinamis
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# 2. Load Configuration
CONF_FILE="$BASE_DIR/config/settings.conf"
if [[ -f "$CONF_FILE" ]]; then
    source "$CONF_FILE"
else
    echo "[Error] Configuration file not found at $CONF_FILE"
    exit 1
fi

# 3. Define Template Paths
NFT_FILE="$BASE_DIR/templates/unbound-tproxy.nft"
UNBOUND_CONF_TEMPLATE="$BASE_DIR/templates/unbound-tproxy.conf"

log() {
    echo "[unbound-tproxy] $1"
}

add_routing() {
    # Gunakan variabel dari settings.conf
    if ! $IP_BIN rule show | grep -q "fwmark $(printf '0x%x' $TPROXY_MARK) lookup $TPROXY_TABLE"; then
        $IP_BIN rule add fwmark $TPROXY_MARK lookup $TPROXY_TABLE pref $TPROXY_PREF
        log "Policy rule added (Mark: $TPROXY_MARK, Table: $TPROXY_TABLE)"
    fi

    if ! $IP_BIN route show table $TPROXY_TABLE | grep -q "local 0.0.0.0/0 dev lo"; then
        $IP_BIN route add local 0.0.0.0/0 dev lo table $TPROXY_TABLE
        log "Route added to table $TPROXY_TABLE"
    fi
}

remove_routing() {
    $IP_BIN rule del fwmark $TPROXY_MARK lookup $TPROXY_TABLE pref $TPROXY_PREF 2>/dev/null || true
    $IP_BIN route del local 0.0.0.0/0 dev lo table $TPROXY_TABLE 2>/dev/null || true
    log "Policy routing removed"
}

load_nft() {
    $NFT_BIN -f "$NFT_FILE"
    log "NFT rules loaded from $NFT_FILE"
}

remove_nft() {
    if $NFT_BIN list tables | grep -q "table ip unbound_tproxy"; then
        $NFT_BIN delete table ip unbound_tproxy
        log "NFT table removed"
    else
        log "NFT table not found, skipping removal"
    fi
}

write_unbound_conf() {
    cp "$UNBOUND_CONF_TEMPLATE" "$UNBOUND_CONF_DEST"
    log "Unbound TPROXY config written to $UNBOUND_CONF_DEST"
}

remove_unbound_conf() {
    rm -f "$UNBOUND_CONF_DEST"
    log "Unbound TPROXY config removed"
}

validate_unbound() {
    if ! $UNBOUND_CHECK >/dev/null 2>&1; then
        log "Unbound config invalid! - type '$UNBOUND_CHECK'"
        return 1
    fi
}

reload_unbound() {
    if systemctl is-active --quiet unbound; then
        log "Unbound is running, reloading..."
        if ! $UNBOUND_CTL reload; then
            log "Unbound reload failed!"
            return 1
        fi
        log "Unbound reloaded successfully"
    else
        log "Unbound is not running, skipping reload"
    fi
}

rollback_start() {
    log "Rolling back start..."
    remove_unbound_conf
    remove_nft
    remove_routing
}

case "${1:-}" in
start)
    log "Starting Unbound TPROXY..."
    remove_nft
    remove_routing
    remove_unbound_conf
    add_routing
    load_nft
    write_unbound_conf
    if ! validate_unbound; then
        rollback_start
        exit 1
    fi
    reload_unbound
    ;;
stop)
    log "Stopping Unbound TPROXY..."
    remove_nft
    remove_routing
    remove_unbound_conf
    if ! validate_unbound; then
        log "Unbound config invalid after removal!"
        exit 1
    fi
    reload_unbound
    ;;
restart)
    $0 stop
    $0 start
    ;;
*)
    echo "Usage: $0 {start|stop|restart}"
    exit 1
    ;;
esac
