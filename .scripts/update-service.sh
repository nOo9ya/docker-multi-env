#!/bin/bash

# Service Update Script for Docker Multi-Environment Setup
# Updates individual services with zero-downtime deployment
# Author: DevOps Team

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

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

# Update specific service
update_service() {
    local service="$1"
    
    log "Updating service: $service"
    
    # Pull latest image
    log "Pulling latest image for $service..."
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" pull "$service"
    
    # Recreate and start the service
    log "Recreating service $service..."
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" up -d --no-deps "$service"
    
    success "Service $service updated successfully"
}

# Restart service
restart_service() {
    local service="$1"
    
    log "Restarting service: $service"
    
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" restart "$service"
    
    success "Service $service restarted successfully"
}

# Print usage
usage() {
    cat << EOF
Docker Multi-Environment Service Update Script

Usage: $0 COMMAND SERVICE

Commands:
    update SERVICE      Update service with latest image
    restart SERVICE     Restart service

Available Services:
    nginx, php-fpm, python-apps, mysql, redis, certbot

Examples:
    $0 update nginx     # Update nginx service
    $0 restart php-fpm  # Restart PHP-FPM service

EOF
}

# Main function
main() {
    local command=""
    local service=""
    
    # Parse command line arguments
    case "${1:-}" in
        update)
            command="update"
            service="${2:-}"
            ;;
        restart)
            command="restart"
            service="${2:-}"
            ;;
        -h|--help|"")
            usage
            exit 0
            ;;
        *)
            error "Unknown command: $1"
            usage
            exit 1
            ;;
    esac
    
    if [[ -z "$service" ]]; then
        error "Service name is required"
        usage
        exit 1
    fi
    
    # Execute command
    case $command in
        update)
            update_service "$service"
            ;;
        restart)
            restart_service "$service"
            ;;
    esac
    
    success "Service operation completed!"
}

# Run main function
main "$@"