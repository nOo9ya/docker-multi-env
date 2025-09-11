#!/bin/bash

# Comprehensive Health Check Script for Docker Multi-Environment
# Monitors all services and provides detailed health status
# Author: DevOps Team
# Version: 1.0

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
TIMEOUT=10

# Health check results
HEALTHY_SERVICES=()
UNHEALTHY_SERVICES=()
WARNING_SERVICES=()

# Logging functions
log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

success() {
    echo -e "${GREEN}[✓] $1${NC}"
    HEALTHY_SERVICES+=("$1")
}

warning() {
    echo -e "${YELLOW}[!] $1${NC}"
    WARNING_SERVICES+=("$1")
}

error() {
    echo -e "${RED}[✗] $1${NC}"
    UNHEALTHY_SERVICES+=("$1")
}

# Check if service is running
check_container_status() {
    local container_name="$1"
    local service_name="$2"
    
    if docker ps --format "table {{.Names}}" | grep -q "^${container_name}$"; then
        local health_status=$(docker inspect --format='{{.State.Health.Status}}' "$container_name" 2>/dev/null || echo "no-healthcheck")
        
        case "$health_status" in
            "healthy")
                success "$service_name: Container running and healthy"
                return 0
                ;;
            "unhealthy")
                error "$service_name: Container running but unhealthy"
                return 1
                ;;
            "starting")
                warning "$service_name: Container starting, health check in progress"
                return 0
                ;;
            "no-healthcheck")
                if [ "$(docker inspect --format='{{.State.Status}}' "$container_name")" = "running" ]; then
                    warning "$service_name: Container running (no health check configured)"
                    return 0
                else
                    error "$service_name: Container not running"
                    return 1
                fi
                ;;
            *)
                warning "$service_name: Unknown health status: $health_status"
                return 0
                ;;
        esac
    else
        error "$service_name: Container not found or not running"
        return 1
    fi
}

# Check HTTP endpoint
check_http_endpoint() {
    local url="$1"
    local service_name="$2"
    local expected_code="${3:-200}"
    
    local response_code
    if response_code=$(curl -s -o /dev/null -w "%{http_code}" --max-time "$TIMEOUT" "$url" 2>/dev/null); then
        if [ "$response_code" = "$expected_code" ]; then
            success "$service_name: HTTP endpoint accessible (${response_code})"
            return 0
        else
            warning "$service_name: HTTP endpoint returned ${response_code} (expected ${expected_code})"
            return 1
        fi
    else
        error "$service_name: HTTP endpoint not accessible"
        return 1
    fi
}

# Check TCP port
check_tcp_port() {
    local host="$1"
    local port="$2"
    local service_name="$3"
    
    if timeout "$TIMEOUT" bash -c "</dev/tcp/$host/$port" 2>/dev/null; then
        success "$service_name: TCP port $port accessible"
        return 0
    else
        error "$service_name: TCP port $port not accessible"
        return 1
    fi
}

# Check database connectivity
check_database() {
    local db_container="$1"
    local db_user="$2"
    local db_password="$3"
    local service_name="$4"
    
    if docker exec "$db_container" mysql -u "$db_user" -p"$db_password" -e "SELECT 1" >/dev/null 2>&1; then
        success "$service_name: Database connection successful"
        return 0
    else
        error "$service_name: Database connection failed"
        return 1
    fi
}

# Check Redis connectivity
check_redis() {
    local redis_container="$1"
    local redis_password="$2"
    local service_name="$3"
    
    if docker exec "$redis_container" redis-cli -a "$redis_password" ping >/dev/null 2>&1; then
        success "$service_name: Redis connection successful"
        return 0
    else
        error "$service_name: Redis connection failed"
        return 1
    fi
}

# Check disk space
check_disk_space() {
    local path="$1"
    local threshold="${2:-85}"
    local service_name="$3"
    
    local usage
    if [ -d "$path" ]; then
        usage=$(df "$path" | awk 'NR==2 {print $5}' | sed 's/%//')
        if [ "$usage" -lt "$threshold" ]; then
            success "$service_name: Disk usage ${usage}% (threshold: ${threshold}%)"
            return 0
        else
            warning "$service_name: High disk usage ${usage}% (threshold: ${threshold}%)"
            return 1
        fi
    else
        warning "$service_name: Path $path not found"
        return 1
    fi
}

# Check log file sizes
check_log_sizes() {
    local log_dir="${PROJECT_ROOT}/.logs"
    local max_size_mb="${1:-100}"
    
    if [ -d "$log_dir" ]; then
        local large_logs
        large_logs=$(find "$log_dir" -type f -name "*.log" -size +${max_size_mb}M 2>/dev/null | head -5)
        
        if [ -z "$large_logs" ]; then
            success "Log files: All log files under ${max_size_mb}MB"
        else
            warning "Log files: Found large log files (>${max_size_mb}MB):"
            echo "$large_logs" | while read -r logfile; do
                local size=$(du -h "$logfile" | cut -f1)
                echo "  - $logfile ($size)"
            done
        fi
    else
        warning "Log files: Log directory not found"
    fi
}

# Main health check function
main_health_check() {
    log "Starting comprehensive health check..."
    echo
    
    # Load environment variables if available
    if [ -f "${PROJECT_ROOT}/.env" ]; then
        source "${PROJECT_ROOT}/.env"
    fi
    
    # Core Infrastructure Checks
    log "=== Core Infrastructure ==="
    check_container_status "nginx_webserver" "Nginx Web Server"
    check_container_status "mariadb_server" "MariaDB Database"
    check_container_status "redis_cache_server" "Redis Cache"
    echo
    
    # Application Service Checks
    log "=== Application Services ==="
    check_container_status "php_fpm_server" "PHP-FPM Server"
    check_container_status "python_apps_server" "Python Applications"
    echo
    
    # Frontend Service Checks (if enabled)
    log "=== Frontend Services ==="
    if docker ps --format "table {{.Names}}" | grep -q "nuxt_frontend"; then
        check_container_status "nuxt_frontend" "Nuxt Frontend"
    else
        warning "Nuxt Frontend: Not running (may be disabled)"
    fi
    
    if docker ps --format "table {{.Names}}" | grep -q "nextjs_frontend"; then
        check_container_status "nextjs_frontend" "Next.js Frontend"
    else
        warning "Next.js Frontend: Not running (may be disabled)"
    fi
    echo
    
    # HTTP Endpoint Checks
    log "=== HTTP Endpoints ==="
    if command -v curl >/dev/null 2>&1; then
        check_http_endpoint "http://localhost:80" "Nginx HTTP"
        check_http_endpoint "http://localhost:8080" "Development HTTP" 200
    else
        warning "HTTP checks skipped: curl not available"
    fi
    echo
    
    # Database Connectivity
    log "=== Database Connectivity ==="
    if [ -n "${MYSQL_USER:-}" ] && [ -n "${MYSQL_PASSWORD:-}" ]; then
        check_database "mariadb_server" "$MYSQL_USER" "$MYSQL_PASSWORD" "MariaDB"
    else
        warning "MariaDB: Credentials not found in environment"
    fi
    
    if [ -n "${REDIS_PASSWORD:-}" ]; then
        check_redis "redis_cache_server" "$REDIS_PASSWORD" "Redis"
    else
        warning "Redis: Password not found in environment"
    fi
    echo
    
    # Monitoring Services
    log "=== Monitoring Services ==="
    if docker ps --format "table {{.Names}}" | grep -q "prometheus_monitoring"; then
        check_container_status "prometheus_monitoring" "Prometheus"
        check_http_endpoint "http://localhost:9090" "Prometheus Web UI"
    else
        warning "Prometheus: Not running (may be disabled)"
    fi
    
    if docker ps --format "table {{.Names}}" | grep -q "grafana_dashboard"; then
        check_container_status "grafana_dashboard" "Grafana"
        check_http_endpoint "http://localhost:3000" "Grafana Web UI"
    else
        warning "Grafana: Not running (may be disabled)"
    fi
    echo
    
    # SSL and Security
    log "=== SSL and Security ==="
    if docker ps --format "table {{.Names}}" | grep -q "certbot_ssl"; then
        check_container_status "certbot_ssl" "Certbot SSL"
    else
        warning "Certbot: Not running (may be disabled)"
    fi
    echo
    
    # System Resource Checks
    log "=== System Resources ==="
    check_disk_space "${PROJECT_ROOT}/.data" 85 "Data Directory"
    check_disk_space "${PROJECT_ROOT}/.logs" 90 "Logs Directory"
    check_log_sizes 100
    echo
    
    # Summary
    log "=== Health Check Summary ==="
    echo -e "${GREEN}Healthy services: ${#HEALTHY_SERVICES[@]}${NC}"
    echo -e "${YELLOW}Services with warnings: ${#WARNING_SERVICES[@]}${NC}"
    echo -e "${RED}Unhealthy services: ${#UNHEALTHY_SERVICES[@]}${NC}"
    
    if [ ${#UNHEALTHY_SERVICES[@]} -gt 0 ]; then
        echo
        echo -e "${RED}Unhealthy services:${NC}"
        printf '%s\n' "${UNHEALTHY_SERVICES[@]}"
        exit 1
    elif [ ${#WARNING_SERVICES[@]} -gt 0 ]; then
        echo
        echo -e "${YELLOW}Services with warnings:${NC}"
        printf '%s\n' "${WARNING_SERVICES[@]}"
        exit 2
    else
        echo
        success "All systems operational!"
        exit 0
    fi
}

# Parse command line arguments
case "${1:-}" in
    --help|-h)
        cat << EOF
Docker Multi-Environment Health Check Script

Usage: $0 [OPTIONS]

Options:
    --timeout SECONDS   Set timeout for checks (default: 10)
    --quiet            Only show errors and warnings
    --json             Output results in JSON format
    -h, --help         Show this help message

Exit Codes:
    0 - All services healthy
    1 - One or more services unhealthy
    2 - Some services have warnings

Examples:
    $0                 # Run full health check
    $0 --timeout 30    # Use 30-second timeout
    $0 --quiet         # Minimal output

EOF
        exit 0
        ;;
    --timeout)
        TIMEOUT="$2"
        shift 2
        ;;
    --quiet)
        # Implement quiet mode if needed
        shift
        ;;
    --json)
        # Implement JSON output if needed
        shift
        ;;
esac

# Run main health check
main_health_check "$@"