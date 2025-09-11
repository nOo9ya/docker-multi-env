#!/bin/bash

# Restore Script for Docker Multi-Environment Setup
# Restores from backup archives created by backup.sh
# Author: DevOps Team

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Logging functions
log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

error() {
    echo -e "${RED}[ERROR] $1${NC}" >&2
}

success() {
    echo -e "${GREEN}[SUCCESS] $1${NC}"
}

# Check if backup file exists
check_backup_file() {
    local backup_file="$1"
    
    if [[ ! -f "$backup_file" ]]; then
        error "Backup file not found: $backup_file"
        exit 1
    fi
    
    success "Backup file validated: $backup_file"
}

# Extract backup archive
extract_backup() {
    local backup_file="$1"
    local extract_dir="$2"
    
    log "Extracting backup archive..."
    
    mkdir -p "$extract_dir"
    tar -xzf "$backup_file" -C "$extract_dir" --strip-components=1
    
    if [[ $? -eq 0 ]]; then
        success "Backup extracted to: $extract_dir"
    else
        error "Failed to extract backup archive"
        return 1
    fi
}

# Restore databases
restore_databases() {
    local backup_dir="$1"
    local db_backup_dir="${backup_dir}/databases"
    
    if [[ ! -d "$db_backup_dir" ]]; then
        log "No database backups found in archive"
        return 0
    fi
    
    log "Starting database restoration..."
    
    # Restore each database
    for sql_file in "$db_backup_dir"/*.sql; do
        if [[ -f "$sql_file" ]]; then
            local db_name=$(basename "$sql_file" .sql)
            log "Restoring database: $db_name"
            
            docker exec -i mariadb_server mysql -u root -p"${MYSQL_ROOT_PASSWORD}" < "$sql_file"
            
            if [[ $? -eq 0 ]]; then
                success "Database $db_name restored successfully"
            else
                error "Failed to restore database $db_name"
                return 1
            fi
        fi
    done
    
    success "All databases restored successfully"
}

# Print usage
usage() {
    cat << EOF
Docker Multi-Environment Restore Script

Usage: $0 <backup_file> [OPTIONS]

Arguments:
    backup_file         Path to backup archive (.tar.gz)

Options:
    --databases-only    Restore only databases
    -h, --help          Show this help message

Examples:
    $0 backup_20231201_143022.tar.gz
    $0 backup_20231201_143022.tar.gz --databases-only

EOF
}

# Main restore function
main() {
    local backup_file=""
    local databases_only=false
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --databases-only)
                databases_only=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                backup_file="$1"
                shift
                ;;
        esac
    done
    
    if [[ -z "$backup_file" ]]; then
        error "Backup file is required"
        usage
        exit 1
    fi
    
    log "Starting restore process..."
    
    # Pre-flight checks
    check_backup_file "$backup_file"
    
    # Extract backup
    local temp_dir
    temp_dir=$(mktemp -d)
    trap "rm -rf '$temp_dir'" EXIT
    
    extract_backup "$backup_file" "$temp_dir"
    
    # Restore based on options
    restore_databases "$temp_dir"
    
    success "Restore process completed successfully!"
}

# Run main function
main "$@"