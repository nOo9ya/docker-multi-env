#!/bin/bash

# SSL Certificate Setup and Management Script
# Handles Let's Encrypt certificate generation and renewal for multi-domain setup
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

# Default values
STAGING=${SSL_STAGING:-1}  # Use staging by default for safety
EMAIL=${SSL_EMAIL:-"admin@example.com"}
DOMAINS=${SSL_DOMAINS:-"example.com"}
WEBROOT_PATH="/var/www/certbot"
CERT_PATH="/etc/letsencrypt"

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

# Check Docker and Docker Compose
check_docker() {
    log "Checking Docker installation..."
    
    if ! command -v docker &> /dev/null; then
        error "Docker is not installed"
        exit 1
    fi
    
    if ! command -v docker-compose &> /dev/null; then
        error "Docker Compose is not installed"
        exit 1
    fi
    
    if ! docker ps &> /dev/null; then
        error "Cannot connect to Docker daemon. Make sure Docker is running and you have permissions."
        exit 1
    fi
    
    success "Docker is installed and accessible"
}

# Validate domain format
validate_domains() {
    log "Validating domain format..."
    
    IFS=',' read -ra DOMAIN_ARRAY <<< "$DOMAINS"
    
    for domain in "${DOMAIN_ARRAY[@]}"; do
        domain=$(echo "$domain" | xargs)
        if [[ ! $domain =~ ^[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?)*$ ]]; then
            error "Invalid domain format: $domain"
            exit 1
        fi
    done
    
    success "Domain validation passed"
}

# Create necessary directories
prepare_directories() {
    log "Creating necessary directories..."
    
    local dirs=(
        "${PROJECT_ROOT}/.data/certbot/www"
        "${PROJECT_ROOT}/.data/certbot/logs"
        "${PROJECT_ROOT}/.data/ssl"
    )
    
    for dir in "${dirs[@]}"; do
        mkdir -p "$dir"
        log "Created directory: $dir"
    done
    
    success "Directories created"
}

# Start nginx service if not running
ensure_nginx_running() {
    log "Ensuring Nginx is running for certificate validation..."
    
    if ! docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" ps nginx | grep -q "Up"; then
        log "Starting Nginx service..."
        docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" up -d nginx
        sleep 10
    fi
    
    success "Nginx is running"
}

# Generate certificate for a single domain
generate_certificate() {
    local domain="$1"
    local staging_flag=""
    
    if [[ "$STAGING" == "1" ]]; then
        staging_flag="--staging"
        warning "Using Let's Encrypt staging environment"
    else
        log "Using Let's Encrypt production environment"
    fi
    
    log "Generating certificate for domain: $domain"
    
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" run --rm certbot \
        certonly \
        --webroot \
        --webroot-path="$WEBROOT_PATH" \
        --email "$EMAIL" \
        --agree-tos \
        --no-eff-email \
        --force-renewal \
        $staging_flag \
        -d "$domain"
    
    if [[ $? -eq 0 ]]; then
        success "Certificate generated for $domain"
    else
        error "Failed to generate certificate for $domain"
        return 1
    fi
}

# Generate certificates for all domains
generate_all_certificates() {
    log "Starting certificate generation for all domains..."
    
    IFS=',' read -ra DOMAIN_ARRAY <<< "$DOMAINS"
    local failed_domains=()
    
    for domain in "${DOMAIN_ARRAY[@]}"; do
        domain=$(echo "$domain" | xargs)
        
        if ! generate_certificate "$domain"; then
            failed_domains+=("$domain")
        fi
    done
    
    if [[ ${#failed_domains[@]} -eq 0 ]]; then
        success "All certificates generated successfully"
    else
        error "Failed to generate certificates for: ${failed_domains[*]}"
        return 1
    fi
}

# Test certificate renewal
test_renewal() {
    log "Testing certificate renewal..."
    
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" run --rm certbot \
        renew --dry-run
    
    if [[ $? -eq 0 ]]; then
        success "Certificate renewal test passed"
    else
        error "Certificate renewal test failed"
        return 1
    fi
}

# Restart nginx to load new certificates
restart_nginx() {
    log "Restarting Nginx to load new certificates..."
    
    docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" restart nginx
    
    if [[ $? -eq 0 ]]; then
        success "Nginx restarted successfully"
    else
        error "Failed to restart Nginx"
        return 1
    fi
}

# Print usage information
usage() {
    cat << EOF
SSL Certificate Setup Script

Usage: $0 [OPTIONS]

Options:
    -s, --staging       Use Let's Encrypt staging environment (default)
    -p, --production    Use Let's Encrypt production environment
    -r, --renew-only    Only renew existing certificates
    -t, --test-only     Only test renewal without generating new certificates
    -h, --help          Show this help message

Environment Variables:
    SSL_DOMAINS         Comma-separated list of domains
    SSL_EMAIL           Email for Let's Encrypt notifications
    SSL_STAGING         Set to 0 for production, 1 for staging

Examples:
    $0 --staging                    # Generate staging certificates
    $0 --production                 # Generate production certificates
    $0 --renew-only                 # Renew existing certificates
    $0 --test-only                  # Test renewal process

EOF
}

# Main execution
main() {
    local renew_only=false
    local test_only=false
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -s|--staging)
                STAGING=1
                shift
                ;;
            -p|--production)
                STAGING=0
                shift
                ;;
            -r|--renew-only)
                renew_only=true
                shift
                ;;
            -t|--test-only)
                test_only=true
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
    
    log "Starting SSL certificate setup..."
    
    # Perform pre-checks
    check_docker
    validate_domains
    prepare_directories
    
    # Execute based on options
    if [[ "$test_only" == true ]]; then
        test_renewal
    elif [[ "$renew_only" == true ]]; then
        log "Renewing existing certificates..."
        docker-compose -f "${PROJECT_ROOT}/docker-compose.yml" run --rm certbot renew
        restart_nginx
    else
        ensure_nginx_running
        generate_all_certificates
        restart_nginx
        test_renewal
    fi
    
    success "SSL certificate setup completed successfully!"
}

# Run main function with all arguments
main "$@"