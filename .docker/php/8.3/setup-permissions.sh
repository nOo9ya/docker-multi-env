#!/bin/bash
# ===================================
# PHP Laravel Applications Permission Setup Script
# Security-focused permission management for multi-app environment
# ===================================

set -euo pipefail

# Color codes for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m' # No Color

# Configuration
readonly SCRIPT_NAME="setup-permissions"
readonly LOG_FILE="/var/log/php/permissions.log"
readonly WEB_ROOT="/var/www/html"
readonly PHP_USER="${PHP_USER:-php-app}"
readonly WEB_GROUP="${WEB_GROUP:-php-app}"

# Laravel applications to process
readonly LARAVEL_APPS=(
    "laravel_app1.example.com"
    "laravel_app2.example.com"
    "laravel_app3.example.com"
)

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Error handling
handle_error() {
    local exit_code=$?
    local line_number=$1
    log_error "Script failed at line $line_number with exit code $exit_code"
    exit $exit_code
}

trap 'handle_error ${LINENO}' ERR

# Initialize logging
init_logging() {
    # Create log directory if it doesn't exist
    mkdir -p "$(dirname "$LOG_FILE")"
    
    # Initialize log file
    log_info "Starting $SCRIPT_NAME script..."
    log_info "User: $(whoami)"
    log_info "Working directory: $(pwd)"
}

# Check if running as root (for initial setup)
check_root_privileges() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root for initial setup"
        exit 1
    fi
}

# Create PHP application user if not exists
setup_php_user() {
    log_info "Setting up PHP application user: $PHP_USER"
    
    # Check if user exists
    if ! id "$PHP_USER" &>/dev/null; then
        log_info "Creating user: $PHP_USER"
        useradd -r -s /bin/bash -d "$WEB_ROOT" -g "$WEB_GROUP" "$PHP_USER"
    else
        log_info "User $PHP_USER already exists"
    fi
    
    # Check if group exists
    if ! getent group "$WEB_GROUP" &>/dev/null; then
        log_info "Creating group: $WEB_GROUP"
        groupadd -r "$WEB_GROUP"
    else
        log_info "Group $WEB_GROUP already exists"
    fi
}

# Set base directory permissions
setup_base_permissions() {
    log_info "Setting up base directory permissions..."
    
    # Create web root if it doesn't exist
    mkdir -p "$WEB_ROOT"
    
    # Set ownership
    chown -R "$PHP_USER:$WEB_GROUP" "$WEB_ROOT"
    
    # Set base permissions
    find "$WEB_ROOT" -type d -exec chmod 755 {} \;
    find "$WEB_ROOT" -type f -exec chmod 644 {} \;
    
    log_success "Base permissions set"
}

# Setup Laravel application permissions
setup_laravel_permissions() {
    local app_path="$1"
    local app_name=$(basename "$app_path")
    
    log_info "Setting up permissions for Laravel app: $app_name"
    
    if [[ ! -d "$app_path" ]]; then
        log_warn "Laravel app directory not found: $app_path"
        return 1
    fi
    
    # Set ownership
    chown -R "$PHP_USER:$WEB_GROUP" "$app_path"
    
    # Set base permissions
    find "$app_path" -type d -exec chmod 755 {} \;
    find "$app_path" -type f -exec chmod 644 {} \;
    
    # Set executable permissions for artisan and other scripts
    if [[ -f "$app_path/artisan" ]]; then
        chmod +x "$app_path/artisan"
        log_info "Set executable permission for artisan"
    fi
    
    # Set writable permissions for storage and cache directories
    local writable_dirs=(
        "storage"
        "storage/app"
        "storage/app/public"
        "storage/framework"
        "storage/framework/cache"
        "storage/framework/cache/data"
        "storage/framework/sessions"
        "storage/framework/views"
        "storage/logs"
        "bootstrap/cache"
    )
    
    for dir in "${writable_dirs[@]}"; do
        local full_path="$app_path/$dir"
        if [[ -d "$full_path" ]]; then
            chmod -R 775 "$full_path"
            chown -R "$PHP_USER:$WEB_GROUP" "$full_path"
            log_info "Set writable permissions for: $dir"
        else
            # Create directory if it doesn't exist
            mkdir -p "$full_path"
            chmod 775 "$full_path"
            chown "$PHP_USER:$WEB_GROUP" "$full_path"
            log_info "Created and set permissions for: $dir"
        fi
    done
    
    # Set secure permissions for sensitive files
    local secure_files=(
        ".env"
        ".env.example"
        "config/database.php"
        "config/app.php"
    )
    
    for file in "${secure_files[@]}"; do
        local full_path="$app_path/$file"
        if [[ -f "$full_path" ]]; then
            chmod 640 "$full_path"
            chown "$PHP_USER:$WEB_GROUP" "$full_path"
            log_info "Set secure permissions for: $file"
        fi
    done
    
    # Set vendor directory permissions
    if [[ -d "$app_path/vendor" ]]; then
        find "$app_path/vendor" -type d -exec chmod 755 {} \;
        find "$app_path/vendor" -type f -exec chmod 644 {} \;
        # Make vendor binaries executable
        find "$app_path/vendor/bin" -type f -exec chmod +x {} \; 2>/dev/null || true
        log_info "Set vendor directory permissions"
    fi
    
    # Set node_modules permissions if exists
    if [[ -d "$app_path/node_modules" ]]; then
        chown -R "$PHP_USER:$WEB_GROUP" "$app_path/node_modules"
        find "$app_path/node_modules" -type d -exec chmod 755 {} \;
        find "$app_path/node_modules" -type f -exec chmod 644 {} \;
        # Make node binaries executable
        find "$app_path/node_modules/.bin" -type f -exec chmod +x {} \; 2>/dev/null || true
        log_info "Set node_modules permissions"
    fi
    
    log_success "Permissions set for Laravel app: $app_name"
}

# Setup log directories
setup_log_permissions() {
    log_info "Setting up log directory permissions..."
    
    local log_dirs=(
        "/var/log/php"
        "/var/log/nginx"
        "/var/log/laravel"
    )
    
    for log_dir in "${log_dirs[@]}"; do
        if [[ ! -d "$log_dir" ]]; then
            mkdir -p "$log_dir"
        fi
        
        chown -R "$PHP_USER:$WEB_GROUP" "$log_dir"
        chmod -R 755 "$log_dir"
        log_info "Set permissions for log directory: $log_dir"
    done
}

# Setup session and cache directories
setup_session_cache_permissions() {
    log_info "Setting up session and cache permissions..."
    
    local temp_dirs=(
        "/tmp/php/sessions"
        "/tmp/php/cache"
        "/var/cache/php"
    )
    
    for temp_dir in "${temp_dirs[@]}"; do
        if [[ ! -d "$temp_dir" ]]; then
            mkdir -p "$temp_dir"
        fi
        
        chown -R "$PHP_USER:$WEB_GROUP" "$temp_dir"
        chmod -R 775 "$temp_dir"
        log_info "Set permissions for temp directory: $temp_dir"
    done
}

# Validate permissions
validate_permissions() {
    local app_path="$1"
    local app_name=$(basename "$app_path")
    
    log_info "Validating permissions for: $app_name"
    
    local validation_failed=false
    
    # Check if storage directories are writable
    local critical_dirs=(
        "$app_path/storage/logs"
        "$app_path/storage/framework/cache"
        "$app_path/bootstrap/cache"
    )
    
    for dir in "${critical_dirs[@]}"; do
        if [[ -d "$dir" ]]; then
            if [[ ! -w "$dir" ]]; then
                log_error "Directory not writable: $dir"
                validation_failed=true
            else
                log_info "Directory writable: $dir"
            fi
        fi
    done
    
    # Check if sensitive files are properly secured
    if [[ -f "$app_path/.env" ]]; then
        local env_perms=$(stat -c "%a" "$app_path/.env")
        if [[ "$env_perms" != "640" ]]; then
            log_warn ".env file permissions: $env_perms (should be 640)"
        else
            log_info ".env file properly secured"
        fi
    fi
    
    if [[ "$validation_failed" == true ]]; then
        log_error "Permission validation failed for: $app_name"
        return 1
    else
        log_success "Permission validation passed for: $app_name"
        return 0
    fi
}

# Fix common permission issues
fix_common_issues() {
    log_info "Fixing common permission issues..."
    
    # Fix SELinux contexts if SELinux is enabled
    if command -v semanage &> /dev/null && getenforce 2>/dev/null | grep -q "Enforcing"; then
        log_info "SELinux detected, setting contexts..."
        setsebool -P httpd_can_network_connect 1
        setsebool -P httpd_can_network_relay 1
        semanage fcontext -a -t httpd_exec_t "$WEB_ROOT/*/artisan" 2>/dev/null || true
        restorecon -R "$WEB_ROOT"
        log_info "SELinux contexts set"
    fi
    
    # Fix ACL if available
    if command -v setfacl &> /dev/null; then
        log_info "Setting up ACLs for better permission management..."
        for app in "${LARAVEL_APPS[@]}"; do
            local app_path="$WEB_ROOT/$app"
            if [[ -d "$app_path" ]]; then
                # Set ACL for storage directories
                setfacl -R -m u:www-data:rwx "$app_path/storage" 2>/dev/null || true
                setfacl -R -m g:$WEB_GROUP:rwx "$app_path/storage" 2>/dev/null || true
                setfacl -R -d -m u:www-data:rwx "$app_path/storage" 2>/dev/null || true
                setfacl -R -d -m g:$WEB_GROUP:rwx "$app_path/storage" 2>/dev/null || true
            fi
        done
        log_info "ACLs configured"
    fi
}

# Main execution function
main() {
    log_info "Starting permission setup process..."
    
    # Initialize logging
    init_logging
    
    # Check root privileges for initial setup
    check_root_privileges
    
    # Setup PHP user and group
    setup_php_user
    
    # Setup base permissions
    setup_base_permissions
    
    # Setup log permissions
    setup_log_permissions
    
    # Setup session and cache permissions
    setup_session_cache_permissions
    
    # Process each Laravel application
    for app in "${LARAVEL_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            setup_laravel_permissions "$app_path"
            validate_permissions "$app_path"
        else
            log_warn "Laravel app directory not found: $app_path"
            # Create placeholder directory structure
            mkdir -p "$app_path"/{storage/{app,framework/{cache,sessions,views},logs},bootstrap/cache}
            setup_laravel_permissions "$app_path"
            log_info "Created placeholder structure for: $app"
        fi
    done
    
    # Fix common permission issues
    fix_common_issues
    
    log_success "Permission setup completed successfully!"
    log_info "Summary:"
    log_info "- PHP User: $PHP_USER"
    log_info "- Web Group: $WEB_GROUP"
    log_info "- Web Root: $WEB_ROOT"
    log_info "- Apps Processed: ${#LARAVEL_APPS[@]}"
    
    # Display final status
    echo ""
    echo -e "${GREEN}===========================================${NC}"
    echo -e "${GREEN}   Permission Setup Completed Successfully${NC}"
    echo -e "${GREEN}===========================================${NC}"
    echo ""
}

# Handle script arguments
case "${1:-setup}" in
    "setup")
        main
        ;;
    "validate")
        init_logging
        for app in "${LARAVEL_APPS[@]}"; do
            local app_path="$WEB_ROOT/$app"
            if [[ -d "$app_path" ]]; then
                validate_permissions "$app_path"
            fi
        done
        ;;
    "fix")
        init_logging
        fix_common_issues
        ;;
    "help"|"-h"|"--help")
        echo "Usage: $0 [setup|validate|fix|help]"
        echo ""
        echo "Commands:"
        echo "  setup    - Run full permission setup (default)"
        echo "  validate - Validate existing permissions"
        echo "  fix      - Fix common permission issues"
        echo "  help     - Show this help message"
        exit 0
        ;;
    *)
        log_error "Unknown command: $1"
        echo "Use '$0 help' for usage information"
        exit 1
        ;;
esac