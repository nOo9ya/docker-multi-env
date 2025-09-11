#!/bin/bash

# Monitoring Script for Docker Multi-Environment Setup
# Provides system monitoring and alerting capabilities
# Author: DevOps Team

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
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

warning() {
    echo -e "${YELLOW}[WARNING] $1${NC}"
}

# Check service status
check_services() {
    log "Checking Docker services status..."
    
    local services=("nginx" "php-fpm" "python-apps" "mysql" "redis")
    local failed_services=()
    
    for service in "${services[@]}"; do
        if docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" ps "$service" | grep -q "Up"; then
            success "Service $service is running"
        else
            error "Service $service is not running"
            failed_services+=("$service")
        fi
    done
    
    if [[ ${#failed_services[@]} -gt 0 ]]; then
        error "Failed services: ${failed_services[*]}"
        return 1
    fi
    
    success "All services are running"
}

# Check container health
check_container_health() {
    log "Checking container health..."
    
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" ps
    
    success "Container health check completed"
}

# Show logs
show_logs() {
    local service="$1"
    local lines="${2:-50}"
    
    if [[ -z "$service" ]]; then
        log "Showing all service logs (last $lines lines)..."
        docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" logs --tail="$lines"
    else
        log "Showing logs for $service (last $lines lines)..."
        docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" logs --tail="$lines" "$service"
    fi
}

# Print usage
usage() {
    cat << EOF
Docker Multi-Environment Monitoring Script

Usage: $0 [COMMAND] [OPTIONS]

Commands:
    status              Check service status
    health              Check container health
    logs [SERVICE]      Show logs for service or all services
    
Options:
    -h, --help          Show this help message
    -n, --lines N       Number of log lines to show (default: 50)

Examples:
    $0 status           # Check service status
    $0 health           # Check container health
    $0 logs nginx       # Show nginx logs
    $0 logs -n 100      # Show all logs (100 lines)

EOF
}

# Main function
main() {
    local command=""
    local service=""
    local lines=50
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            status)
                command="status"
                shift
                ;;
            health)
                command="health"
                shift
                ;;
            logs)
                command="logs"
                shift
                if [[ $# -gt 0 && ! $1 =~ ^- ]]; then
                    service="$1"
                    shift
                fi
                ;;
            -n|--lines)
                if [[ $# -gt 1 ]]; then
                    lines="$2"
                    shift 2
                else
                    error "Option --lines requires a value"
                    exit 1
                fi
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                error "Unknown command: $1"
                usage
                exit 1
                ;;
        esac
    done
    
    if [[ -z "$command" ]]; then
        error "Command is required"
        usage
        exit 1
    fi
    
    # Execute command
    case $command in
        status)
            check_services
            ;;
        health)
            check_container_health
            ;;
        logs)
            show_logs "$service" "$lines"
            ;;
    esac
    
    success "Monitoring operation completed!"
}

# Run main function
main "$@"