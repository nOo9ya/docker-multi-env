#!/bin/bash

# Comprehensive Backup Script for Docker Multi-Environment Setup
# Backs up databases, application files, configurations, and SSL certificates
# Author: DevOps Team
# Version: 1.0

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
ENV_FILE="${PROJECT_ROOT}/.env.production"

# Load environment variables
if [[ -f "$ENV_FILE" ]]; then
    source "$ENV_FILE"
else
    echo -e "${RED}Error: Environment file not found at $ENV_FILE${NC}"
    exit 1
fi

# Default backup configuration
BACKUP_ROOT="${PROJECT_ROOT}/.data/backups"
BACKUP_DATE=$(date +"%Y%m%d_%H%M%S")
BACKUP_NAME="backup_${BACKUP_DATE}"
BACKUP_DIR="${BACKUP_ROOT}/${BACKUP_NAME}"
RETENTION_DAYS=${BACKUP_RETENTION_DAYS:-7}
COMPRESSION_LEVEL=${BACKUP_COMPRESSION_LEVEL:-6}

# MySQL/MariaDB configuration
DB_ROOT_PASSWORD=${MYSQL_ROOT_PASSWORD}
DB_USER=${MYSQL_USER}
DB_PASSWORD=${MYSQL_PASSWORD}
DB_CONTAINER="mariadb_server"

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

warning() {
    echo -e "${YELLOW}[WARNING] $1${NC}"
}

# Check if Docker is available
check_docker() {
    if ! command -v docker &> /dev/null; then
        error "Docker is not installed"
        exit 1
    fi
    
    if ! docker ps &> /dev/null; then
        error "Cannot connect to Docker daemon"
        exit 1
    fi
    
    success "Docker is available"
}

# Create backup directory structure
prepare_backup_directory() {
    log "Creating backup directory: $BACKUP_DIR"
    
    mkdir -p "$BACKUP_DIR"/{databases,applications,configs,ssl,logs}
    
    success "Backup directory structure created"
}

# Backup all databases
backup_databases() {
    log "Starting database backup..."
    
    local db_backup_dir="${BACKUP_DIR}/databases"
    
    # Check if MariaDB container is running
    if ! docker ps --format "table {{.Names}}" | grep -q "$DB_CONTAINER"; then
        warning "MariaDB container is not running. Skipping database backup."
        return 0
    fi
    
    # Get list of databases
    local databases
    databases=$(docker exec "$DB_CONTAINER" mysql -u root -p"$DB_ROOT_PASSWORD" -e "SHOW DATABASES;" | grep -v -E "(Database|information_schema|performance_schema|mysql|sys)")
    
    if [[ -z "$databases" ]]; then
        warning "No databases found to backup"
        return 0
    fi
    
    # Backup each database
    for db in $databases; do
        log "Backing up database: $db"
        
        docker exec "$DB_CONTAINER" mysqldump \
            -u root \
            -p"$DB_ROOT_PASSWORD" \
            --single-transaction \
            --routines \
            --triggers \
            --events \
            --hex-blob \
            --add-drop-database \
            --databases "$db" > "${db_backup_dir}/${db}.sql"
        
        if [[ $? -eq 0 ]]; then
            success "Database $db backed up successfully"
        else
            error "Failed to backup database $db"
            return 1
        fi
    done
    
    success "All databases backed up successfully"
}

# Backup application files
backup_applications() {
    log "Starting application files backup..."
    
    local app_backup_dir="${BACKUP_DIR}/applications"
    
    if [[ -d "${PROJECT_ROOT}/apps" ]]; then
        log "Backing up application files..."
        cp -r "${PROJECT_ROOT}/apps" "$app_backup_dir/"
        success "Application files backed up"
    else
        warning "Applications directory not found"
    fi
    
    # Backup shared storage
    if [[ -d "${PROJECT_ROOT}/.data/storage" ]]; then
        log "Backing up shared storage..."
        cp -r "${PROJECT_ROOT}/.data/storage" "${app_backup_dir}/shared_storage"
        success "Shared storage backed up"
    fi
}

# Backup configurations
backup_configurations() {
    log "Starting configuration backup..."
    
    local config_backup_dir="${BACKUP_DIR}/configs"
    
    # Docker configurations
    if [[ -d "${PROJECT_ROOT}/.docker" ]]; then
        cp -r "${PROJECT_ROOT}/.docker" "$config_backup_dir/"
        log "Docker configurations backed up"
    fi
    
    # Additional configurations
    if [[ -d "${PROJECT_ROOT}/.configs" ]]; then
        cp -r "${PROJECT_ROOT}/.configs" "$config_backup_dir/"
        log "Additional configurations backed up"
    fi
    
    # Environment files
    local env_files=(
        ".env.development"
        ".env.production"
        "docker-compose.yml"
        "docker-compose.dev.yml"
        "Makefile"
    )
    
    for env_file in "${env_files[@]}"; do
        if [[ -f "${PROJECT_ROOT}/${env_file}" ]]; then
            cp "${PROJECT_ROOT}/${env_file}" "$config_backup_dir/"
            log "Copied $env_file"
        fi
    done
    
    success "Configurations backed up"
}

# Backup SSL certificates
backup_ssl() {
    log "Starting SSL certificates backup..."
    
    local ssl_backup_dir="${BACKUP_DIR}/ssl"
    
    if [[ -d "${PROJECT_ROOT}/.data/ssl" ]]; then
        cp -r "${PROJECT_ROOT}/.data/ssl" "$ssl_backup_dir/"
        success "SSL certificates backed up"
    else
        warning "SSL certificates directory not found"
    fi
}

# Create backup metadata
create_backup_metadata() {
    log "Creating backup metadata..."
    
    local metadata_file="${BACKUP_DIR}/backup_metadata.json"
    
    cat > "$metadata_file" << EOF
{
    "backup_name": "$BACKUP_NAME",
    "backup_date": "$BACKUP_DATE",
    "backup_timestamp": $(date +%s),
    "project_root": "$PROJECT_ROOT",
    "environment": "${NODE_ENV:-production}",
    "version": "1.0",
    "backup_size": "$(du -sh "$BACKUP_DIR" | cut -f1)"
}
EOF
    
    success "Backup metadata created"
}

# Compress backup
compress_backup() {
    log "Compressing backup archive..."
    
    local compressed_file="${BACKUP_ROOT}/${BACKUP_NAME}.tar.gz"
    
    cd "$BACKUP_ROOT"
    tar -czf "$compressed_file" "$BACKUP_NAME"
    
    if [[ $? -eq 0 ]]; then
        # Remove uncompressed backup directory
        rm -rf "$BACKUP_DIR"
        success "Backup compressed successfully: $compressed_file"
        echo "Backup file: $compressed_file"
        echo "Backup size: $(du -sh "$compressed_file" | cut -f1)"
    else
        error "Failed to compress backup"
        return 1
    fi
}

# Cleanup old backups
cleanup_old_backups() {
    log "Cleaning up old backups (keeping last $RETENTION_DAYS days)..."
    
    find "$BACKUP_ROOT" -name "backup_*.tar.gz" -mtime +$RETENTION_DAYS -delete
    
    local remaining_backups
    remaining_backups=$(find "$BACKUP_ROOT" -name "backup_*.tar.gz" | wc -l)
    
    success "Old backups cleaned up. Remaining backups: $remaining_backups"
}

# Print usage
usage() {
    cat << EOF
Docker Multi-Environment Backup Script

Usage: $0 [OPTIONS]

Options:
    --databases-only    Backup only databases
    --apps-only         Backup only application files
    --configs-only      Backup only configurations
    --ssl-only          Backup only SSL certificates
    --no-compress       Skip compression
    -h, --help          Show this help message

Examples:
    $0                      # Full backup
    $0 --databases-only     # Backup only databases
    $0 --no-compress        # Full backup without compression

EOF
}

# Main backup function
main() {
    local databases_only=false
    local apps_only=false
    local configs_only=false
    local ssl_only=false
    local no_compress=false
    local full_backup=true
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --databases-only)
                databases_only=true
                full_backup=false
                shift
                ;;
            --apps-only)
                apps_only=true
                full_backup=false
                shift
                ;;
            --configs-only)
                configs_only=true
                full_backup=false
                shift
                ;;
            --ssl-only)
                ssl_only=true
                full_backup=false
                shift
                ;;
            --no-compress)
                no_compress=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
    
    log "Starting backup process..."
    
    # Pre-flight checks
    check_docker
    prepare_backup_directory
    
    # Perform backup based on options
    if [[ "$full_backup" == true ]]; then
        backup_databases
        backup_applications
        backup_configurations
        backup_ssl
    else
        if [[ "$databases_only" == true ]]; then
            backup_databases
        fi
        if [[ "$apps_only" == true ]]; then
            backup_applications
        fi
        if [[ "$configs_only" == true ]]; then
            backup_configurations
        fi
        if [[ "$ssl_only" == true ]]; then
            backup_ssl
        fi
    fi
    
    # Create metadata
    create_backup_metadata
    
    # Compress if requested
    if [[ "$no_compress" == false ]]; then
        compress_backup
    fi
    
    # Cleanup old backups
    cleanup_old_backups
    
    success "Backup process completed successfully!"
}

# Run main function
main "$@"