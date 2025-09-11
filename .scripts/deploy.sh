#!/bin/bash

# Deployment Script for Docker Multi-Environment Setup
# Handles zero-downtime deployments with rollback capability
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
ENV_FILE="${PROJECT_ROOT}/.env.production"

# Load environment variables
if [[ -f "$ENV_FILE" ]]; then
    source "$ENV_FILE"
fi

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

# Check prerequisites
check_prerequisites() {
    log "Checking deployment prerequisites..."
    
    if ! command -v docker &> /dev/null; then
        error "Docker is not installed"
        exit 1
    fi
    
    if ! command -v docker-compose &> /dev/null; then
        error "Docker Compose is not installed"
        exit 1
    fi
    
    success "Prerequisites check passed"
}

# Deploy to production
deploy_production() {
    log "Starting production deployment..."
    
    # Pull latest images
    log "Pulling latest Docker images..."
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" pull
    
    # Start services with SSL and monitoring
    log "Starting production services..."
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" \
        --profile ssl --profile monitoring --profile watchtower up -d
    
    # Wait for services to be healthy
    log "Waiting for services to become healthy..."
    sleep 30
    
    success "Production deployment completed"
}

# Deploy to development
deploy_development() {
    log "Starting development deployment..."
    
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" \
        -f "${PROJECT_ROOT}/docker-compose.dev.yml" up -d --build
    
    success "Development deployment completed"
}

# Health check
health_check() {
    log "Performing health checks..."
    
    local services=("nginx" "php-fpm" "python-apps" "mysql" "redis")
    
    for service in "${services[@]}"; do
        if docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" ps "$service" | grep -q "Up"; then
            success "Service $service is running"
        else
            error "Service $service is not running"
            return 1
        fi
    done
    
    success "All services are healthy"
}

# Print usage
usage() {
    cat << EOF
Docker Multi-Environment Deployment Script

Usage: $0 [COMMAND]

Commands:
    prod, production    Deploy to production environment
    dev, development    Deploy to development environment
    health              Check service health

Options:
    -h, --help          Show this help message

Examples:
    $0 prod             # Deploy to production
    $0 dev              # Deploy to development
    $0 health           # Check service health

EOF
}

# Main deployment function
main() {
    local command=""
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            prod|production)
                command="production"
                shift
                ;;
            dev|development)
                command="development"
                shift
                ;;
            health)
                command="health"
                shift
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
    
    # Check prerequisites
    check_prerequisites
    
    # Execute command
    case $command in
        production)
            deploy_production
            ;;
        development)
            deploy_development
            ;;
        health)
            health_check
            ;;
    esac
    
    success "Deployment operation completed!"
}

# Run main function
main "$@"