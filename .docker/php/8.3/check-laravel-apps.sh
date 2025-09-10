#!/bin/bash
# ===================================
# Laravel Applications Health Check & Monitoring Script
# Comprehensive monitoring for multi-app Laravel environment
# ===================================

set -euo pipefail

# Color codes for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m' # No Color

# Configuration
readonly SCRIPT_NAME="check-laravel-apps"
readonly LOG_FILE="/var/log/php/laravel-health.log"
readonly WEB_ROOT="/var/www/html"
readonly HEALTH_CHECK_TIMEOUT=30
readonly MAX_RESPONSE_TIME=5000  # milliseconds

# Laravel applications to monitor
readonly LARAVEL_APPS=(
    "laravel_app1.example.com"
    "laravel_app2.example.com"  
    "laravel_app3.example.com"
)

# Health check endpoints for each app
declare -A APP_ENDPOINTS=(
    ["laravel_app1.example.com"]="http://localhost/health"
    ["laravel_app2.example.com"]="http://localhost/api/health"
    ["laravel_app3.example.com"]="http://localhost/health-check"
)

# Database connections for each app
declare -A APP_DB_CONFIGS=(
    ["laravel_app1.example.com"]="laravel_app1"
    ["laravel_app2.example.com"]="laravel_app2"
    ["laravel_app3.example.com"]="laravel_app3"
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

log_check() {
    echo -e "${CYAN}[CHECK]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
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
    mkdir -p "$(dirname "$LOG_FILE")"
    log_info "Starting $SCRIPT_NAME script..."
}

# Check if Laravel application directory exists and is valid
check_app_structure() {
    local app_path="$1"
    local app_name=$(basename "$app_path")
    
    log_check "Checking Laravel structure for: $app_name"
    
    local required_files=(
        "artisan"
        "composer.json"
        "app/Http/Kernel.php"
        "config/app.php"
    )
    
    local required_dirs=(
        "app"
        "config"
        "storage"
        "bootstrap/cache"
    )
    
    local issues=0
    
    # Check if main directory exists
    if [[ ! -d "$app_path" ]]; then
        log_error "Application directory not found: $app_path"
        return 1
    fi
    
    # Check required files
    for file in "${required_files[@]}"; do
        if [[ ! -f "$app_path/$file" ]]; then
            log_error "Required file missing: $file"
            ((issues++))
        else
            log_info " Found: $file"
        fi
    done
    
    # Check required directories
    for dir in "${required_dirs[@]}"; do
        if [[ ! -d "$app_path/$dir" ]]; then
            log_error "Required directory missing: $dir"
            ((issues++))
        else
            log_info " Found: $dir"
        fi
    done
    
    # Check .env file
    if [[ ! -f "$app_path/.env" ]]; then
        log_warn ".env file not found, checking .env.example"
        if [[ -f "$app_path/.env.example" ]]; then
            log_warn "Consider copying .env.example to .env"
        else
            log_error ".env.example also missing"
            ((issues++))
        fi
    else
        log_info " Found: .env"
    fi
    
    if [[ $issues -eq 0 ]]; then
        log_success "Laravel structure check passed for: $app_name"
        return 0
    else
        log_error "Laravel structure check failed for: $app_name ($issues issues)"
        return 1
    fi
}

# Check file permissions
check_permissions() {
    local app_path="$1"
    local app_name=$(basename "$app_path")
    
    log_check "Checking permissions for: $app_name"
    
    local critical_dirs=(
        "storage"
        "storage/logs"
        "storage/framework/cache"
        "storage/framework/sessions"
        "storage/framework/views"
        "bootstrap/cache"
    )
    
    local issues=0
    
    for dir in "${critical_dirs[@]}"; do
        local full_path="$app_path/$dir"
        if [[ -d "$full_path" ]]; then
            if [[ -w "$full_path" ]]; then
                log_info " Writable: $dir"
            else
                log_error "Not writable: $dir"
                ((issues++))
            fi
        else
            log_warn "Directory missing: $dir"
            ((issues++))
        fi
    done
    
    # Check .env permissions
    if [[ -f "$app_path/.env" ]]; then
        local env_perms=$(stat -c "%a" "$app_path/.env" 2>/dev/null || echo "unknown")
        if [[ "$env_perms" == "640" ]] || [[ "$env_perms" == "600" ]]; then
            log_info " .env permissions secure: $env_perms"
        else
            log_warn ".env permissions: $env_perms (recommend 640 or 600)"
        fi
    fi
    
    if [[ $issues -eq 0 ]]; then
        log_success "Permission check passed for: $app_name"
        return 0
    else
        log_error "Permission check failed for: $app_name ($issues issues)"
        return 1
    fi
}

# Check Composer dependencies
check_composer() {
    local app_path="$1"
    local app_name=$(basename "$app_path")
    
    log_check "Checking Composer for: $app_name"
    
    cd "$app_path"
    
    # Check if vendor directory exists
    if [[ ! -d "vendor" ]]; then
        log_error "Vendor directory not found, running composer install..."
        if command -v composer &> /dev/null; then
            composer install --no-dev --optimize-autoloader
            log_info "Composer install completed"
        else
            log_error "Composer not found"
            return 1
        fi
    else
        log_info " Vendor directory exists"
    fi
    
    # Check if composer.lock exists
    if [[ ! -f "composer.lock" ]]; then
        log_warn "composer.lock not found"
    else
        log_info " composer.lock exists"
    fi
    
    # Check for outdated packages
    if command -v composer &> /dev/null; then
        local outdated_count=$(composer outdated --direct --format=json 2>/dev/null | jq '.installed | length' 2>/dev/null || echo "0")
        if [[ "$outdated_count" -gt 0 ]]; then
            log_warn "$outdated_count outdated packages found"
        else
            log_info " All packages up to date"
        fi
    fi
    
    log_success "Composer check completed for: $app_name"
    return 0
}

# Check Laravel Artisan commands
check_artisan() {
    local app_path="$1"
    local app_name=$(basename "$app_path")
    
    log_check "Checking Artisan for: $app_name"
    
    cd "$app_path"
    
    # Check if artisan is executable
    if [[ ! -x "artisan" ]]; then
        log_error "Artisan is not executable"
        return 1
    fi
    
    # Test basic artisan command
    if timeout 10 php artisan --version >/dev/null 2>&1; then
        local version=$(php artisan --version 2>/dev/null | head -1)
        log_info " Artisan working: $version"
    else
        log_error "Artisan command failed"
        return 1
    fi
    
    # Check if application key is set
    if php artisan tinker --execute="echo config('app.key') ? 'KEY_SET' : 'NO_KEY';" 2>/dev/null | grep -q "KEY_SET"; then
        log_info " Application key is set"
    else
        log_warn "Application key not set, generating..."
        php artisan key:generate --force
        log_info "Application key generated"
    fi
    
    # Check config cache
    if [[ -f "bootstrap/cache/config.php" ]]; then
        log_info " Config cached"
    else
        log_info "Config not cached (normal in development)"
    fi
    
    # Check route cache
    if [[ -f "bootstrap/cache/routes-v7.php" ]]; then
        log_info " Routes cached"
    else
        log_info "Routes not cached (normal in development)"
    fi
    
    log_success "Artisan check completed for: $app_name"
    return 0
}

# Check database connectivity
check_database() {
    local app_path="$1"
    local app_name=$(basename "$app_path")
    
    log_check "Checking database connectivity for: $app_name"
    
    cd "$app_path"
    
    # Test database connection
    if timeout 15 php artisan migrate:status >/dev/null 2>&1; then
        log_info " Database connection successful"
        
        # Check migration status
        local pending_migrations=$(php artisan migrate:status 2>/dev/null | grep -c "Pending" || echo "0")
        if [[ "$pending_migrations" -gt 0 ]]; then
            log_warn "$pending_migrations pending migrations found"
        else
            log_info " All migrations up to date"
        fi
    else
        log_error "Database connection failed"
        return 1
    fi
    
    # Check if queue tables exist (if using database queue)
    if grep -q "QUEUE_CONNECTION=database" .env 2>/dev/null; then
        if php artisan queue:monitor --once >/dev/null 2>&1; then
            log_info " Queue system accessible"
        else
            log_warn "Queue system issues detected"
        fi
    fi
    
    log_success "Database check completed for: $app_name"
    return 0
}

# Check application logs
check_logs() {
    local app_path="$1"
    local app_name=$(basename "$app_path")
    
    log_check "Checking logs for: $app_name"
    
    local log_dir="$app_path/storage/logs"
    local error_count=0
    local warning_count=0
    
    if [[ -d "$log_dir" ]]; then
        # Count recent errors and warnings
        error_count=$(find "$log_dir" -name "*.log" -mtime -1 -exec grep -c "ERROR" {} \; 2>/dev/null | awk '{sum+=$1} END {print sum+0}')
        warning_count=$(find "$log_dir" -name "*.log" -mtime -1 -exec grep -c "WARNING" {} \; 2>/dev/null | awk '{sum+=$1} END {print sum+0}')
        
        if [[ $error_count -gt 0 ]]; then
            log_warn "$error_count errors found in last 24 hours"
        else
            log_info " No recent errors"
        fi
        
        if [[ $warning_count -gt 10 ]]; then
            log_warn "$warning_count warnings found in last 24 hours"
        elif [[ $warning_count -gt 0 ]]; then
            log_info "$warning_count warnings found in last 24 hours"
        else
            log_info " No recent warnings"
        fi
        
        # Check log file sizes
        local large_logs=$(find "$log_dir" -name "*.log" -size +100M 2>/dev/null || true)
        if [[ -n "$large_logs" ]]; then
            log_warn "Large log files detected (>100MB)"
            echo "$large_logs" | while read -r log_file; do
                log_warn "Large log: $(basename "$log_file")"
            done
        else
            log_info " Log file sizes normal"
        fi
    else
        log_error "Log directory not found: $log_dir"
        return 1
    fi
    
    log_success "Log check completed for: $app_name"
    return 0
}

# Check HTTP endpoint health
check_http_endpoint() {
    local app_name="$1"
    local endpoint="${APP_ENDPOINTS[$app_name]:-}"
    
    if [[ -z "$endpoint" ]]; then
        log_warn "No health endpoint configured for: $app_name"
        return 0
    fi
    
    log_check "Checking HTTP endpoint for: $app_name"
    
    # Measure response time
    local start_time=$(date +%s%3N)
    local http_code
    local response_time
    
    if http_code=$(curl -s -o /dev/null -w "%{http_code}" -m "$HEALTH_CHECK_TIMEOUT" "$endpoint"); then
        local end_time=$(date +%s%3N)
        response_time=$((end_time - start_time))
        
        if [[ "$http_code" -eq 200 ]]; then
            if [[ $response_time -le $MAX_RESPONSE_TIME ]]; then
                log_success " HTTP health check passed (${response_time}ms)"
            else
                log_warn "HTTP response slow: ${response_time}ms (>$MAX_RESPONSE_TIME ms)"
            fi
        else
            log_error "HTTP health check failed: HTTP $http_code"
            return 1
        fi
    else
        log_error "HTTP endpoint unreachable: $endpoint"
        return 1
    fi
    
    return 0
}

# Performance metrics check
check_performance() {
    local app_path="$1"
    local app_name=$(basename "$app_path")
    
    log_check "Checking performance metrics for: $app_name"
    
    # Check opcache status if available
    if command -v php &> /dev/null; then
        local opcache_enabled=$(php -m | grep -c "Zend OPcache" || echo "0")
        if [[ "$opcache_enabled" -gt 0 ]]; then
            log_info " OPcache enabled"
        else
            log_warn "OPcache not enabled"
        fi
    fi
    
    # Check memory usage
    local memory_usage=$(free -m | awk 'NR==2{printf "%.1f%%", $3*100/$2 }' 2>/dev/null || echo "unknown")
    log_info "System memory usage: $memory_usage"
    
    # Check disk usage for app directory
    local disk_usage=$(df -h "$app_path" | awk 'NR==2 {print $5}' | sed 's/%//' 2>/dev/null || echo "unknown")
    if [[ "$disk_usage" != "unknown" ]] && [[ "$disk_usage" -gt 80 ]]; then
        log_warn "High disk usage: ${disk_usage}%"
    else
        log_info "Disk usage: ${disk_usage}%"
    fi
    
    log_success "Performance check completed for: $app_name"
    return 0
}

# Generate health report
generate_report() {
    local total_apps=${#LARAVEL_APPS[@]}
    local healthy_apps=0
    local issues_found=0
    
    echo ""
    echo -e "${CYAN}===========================================${NC}"
    echo -e "${CYAN}         Laravel Applications Health Report${NC}"
    echo -e "${CYAN}===========================================${NC}"
    echo ""
    
    for app in "${LARAVEL_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        local app_status="HEALTHY"
        local app_issues=0
        
        echo -e "${YELLOW}Application: $app${NC}"
        echo "----------------------------------------"
        
        # Run all checks
        check_app_structure "$app_path" || { app_status="ISSUES"; ((app_issues++)); }
        check_permissions "$app_path" || { app_status="ISSUES"; ((app_issues++)); }
        check_composer "$app_path" || { app_status="ISSUES"; ((app_issues++)); }
        check_artisan "$app_path" || { app_status="ISSUES"; ((app_issues++)); }
        check_database "$app_path" || { app_status="ISSUES"; ((app_issues++)); }
        check_logs "$app_path" || { app_status="ISSUES"; ((app_issues++)); }
        check_http_endpoint "$app" || { app_status="ISSUES"; ((app_issues++)); }
        check_performance "$app_path" || { app_status="ISSUES"; ((app_issues++)); }
        
        # Summary for this app
        if [[ "$app_status" == "HEALTHY" ]]; then
            echo -e "${GREEN}Status: HEALTHY ${NC}"
            ((healthy_apps++))
        else
            echo -e "${RED}Status: ISSUES ($app_issues checks failed) ${NC}"
            ((issues_found += app_issues))
        fi
        
        echo ""
    done
    
    # Overall summary
    echo -e "${CYAN}===========================================${NC}"
    echo -e "${CYAN}                  Summary${NC}"
    echo -e "${CYAN}===========================================${NC}"
    echo "Total Applications: $total_apps"
    echo "Healthy Applications: $healthy_apps"
    echo "Applications with Issues: $((total_apps - healthy_apps))"
    echo "Total Issues Found: $issues_found"
    echo ""
    
    if [[ $healthy_apps -eq $total_apps ]]; then
        echo -e "${GREEN}<‰ All applications are healthy!${NC}"
        return 0
    else
        echo -e "${YELLOW}   Some applications need attention.${NC}"
        return 1
    fi
}

# Automated fix function
auto_fix() {
    log_info "Running automated fixes..."
    
    for app in "${LARAVEL_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            log_info "Applying fixes for: $app"
            cd "$app_path"
            
            # Fix basic Laravel issues
            php artisan config:clear || true
            php artisan cache:clear || true
            php artisan view:clear || true
            php artisan route:clear || true
            
            # Generate app key if missing
            if ! php artisan tinker --execute="echo config('app.key') ? 'KEY_SET' : 'NO_KEY';" 2>/dev/null | grep -q "KEY_SET"; then
                php artisan key:generate --force
            fi
            
            # Create missing directories
            mkdir -p storage/{app,framework/{cache,sessions,views},logs} bootstrap/cache
            
            # Fix permissions for critical directories
            chmod -R 775 storage bootstrap/cache
            
            log_info "Basic fixes applied for: $app"
        fi
    done
    
    log_success "Automated fixes completed"
}

# Main execution
main() {
    init_logging
    
    case "${1:-check}" in
        "check"|"health")
            generate_report
            ;;
        "fix")
            auto_fix
            ;;
        "monitor")
            log_info "Starting continuous monitoring (press Ctrl+C to stop)..."
            while true; do
                generate_report
                sleep 300  # Check every 5 minutes
            done
            ;;
        "structure")
            for app in "${LARAVEL_APPS[@]}"; do
                check_app_structure "$WEB_ROOT/$app"
            done
            ;;
        "permissions")
            for app in "${LARAVEL_APPS[@]}"; do
                check_permissions "$WEB_ROOT/$app"
            done
            ;;
        "database")
            for app in "${LARAVEL_APPS[@]}"; do
                check_database "$WEB_ROOT/$app"
            done
            ;;
        "help"|"-h"|"--help")
            echo "Usage: $0 [check|fix|monitor|structure|permissions|database|help]"
            echo ""
            echo "Commands:"
            echo "  check       - Run comprehensive health check (default)"
            echo "  fix         - Run automated fixes"
            echo "  monitor     - Continuous monitoring mode"
            echo "  structure   - Check Laravel application structure only"
            echo "  permissions - Check file permissions only"
            echo "  database    - Check database connectivity only"
            echo "  help        - Show this help message"
            exit 0
            ;;
        *)
            log_error "Unknown command: $1"
            echo "Use '$0 help' for usage information"
            exit 1
            ;;
    esac
}

# Execute main function
main "$@"