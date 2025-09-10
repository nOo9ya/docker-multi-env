#!/bin/bash
# ===================================
# Nuxt.js 3.8 Entrypoint Script
# Production-ready with health checks and monitoring
# ===================================

set -euo pipefail

# Color codes for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m' # No Color

# Configuration
readonly APP_NAME="nuxt-app"
readonly LOG_DIR="/var/log/nuxt"
readonly PID_FILE="/var/run/nuxt.pid"
readonly HEALTH_CHECK_URL="http://localhost:3000/health"
readonly HEALTH_CHECK_TIMEOUT=30

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${LOG_DIR}/entrypoint.log"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${LOG_DIR}/entrypoint.log"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${LOG_DIR}/entrypoint.log"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${LOG_DIR}/entrypoint.log"
}

# Error handling
handle_error() {
    local exit_code=$?
    local line_number=$1
    log_error "Script failed at line $line_number with exit code $exit_code"
    cleanup
    exit $exit_code
}

# Cleanup function
cleanup() {
    log_info "Cleaning up..."
    if [[ -f "$PID_FILE" ]]; then
        rm -f "$PID_FILE"
    fi
}

# Signal handlers
handle_sigterm() {
    log_info "Received SIGTERM, shutting down gracefully..."
    cleanup
    exit 0
}

handle_sigint() {
    log_info "Received SIGINT, shutting down gracefully..."
    cleanup
    exit 0
}

# Setup signal handlers
trap 'handle_error ${LINENO}' ERR
trap 'handle_sigterm' SIGTERM
trap 'handle_sigint' SIGINT

# Initialize environment
init_environment() {
    log_info "Initializing Nuxt.js environment..."
    
    # Create necessary directories
    mkdir -p "$LOG_DIR"
    
    # Set default environment variables
    export NODE_ENV="${NODE_ENV:-production}"
    export NUXT_HOST="${NUXT_HOST:-0.0.0.0}"
    export NUXT_PORT="${NUXT_PORT:-3000}"
    export NITRO_PORT="${NITRO_PORT:-3000}"
    export NITRO_HOST="${NITRO_HOST:-0.0.0.0}"
    
    log_info "Environment: $NODE_ENV"
    log_info "Host: $NUXT_HOST"
    log_info "Port: $NUXT_PORT"
}

# Check dependencies
check_dependencies() {
    log_info "Checking dependencies..."
    
    # Check if node_modules exists
    if [[ ! -d "node_modules" ]]; then
        log_warn "node_modules not found, installing dependencies..."
        npm ci --only=production
    fi
    
    # Check if .output directory exists for production
    if [[ "$NODE_ENV" == "production" && ! -d ".output" ]]; then
        log_error ".output directory not found. Please build the application first."
        exit 1
    fi
    
    log_success "Dependencies check completed"
}

# Health check function
health_check() {
    local max_attempts=30
    local attempt=1
    
    log_info "Performing health check..."
    
    while [[ $attempt -le $max_attempts ]]; do
        if curl -f -s "$HEALTH_CHECK_URL" > /dev/null 2>&1; then
            log_success "Health check passed"
            return 0
        fi
        
        log_info "Health check attempt $attempt/$max_attempts failed, retrying in 2 seconds..."
        sleep 2
        ((attempt++))
    done
    
    log_error "Health check failed after $max_attempts attempts"
    return 1
}

# Start application in development mode
start_development() {
    log_info "Starting Nuxt.js in development mode..."
    
    # Install all dependencies (including dev dependencies)
    if [[ ! -d "node_modules" ]]; then
        npm install
    fi
    
    # Start development server
    exec npm run dev
}

# Start application in production mode
start_production() {
    log_info "Starting Nuxt.js in production mode..."
    
    # Check if build exists
    if [[ ! -f ".output/server/index.mjs" ]]; then
        log_error "Production build not found. Please build the application first."
        exit 1
    fi
    
    # Start production server
    exec node .output/server/index.mjs
}

# Start application in preview mode
start_preview() {
    log_info "Starting Nuxt.js in preview mode..."
    
    # Build if necessary
    if [[ ! -d ".output" ]]; then
        log_info "Building application for preview..."
        npm run build
    fi
    
    # Start preview server
    exec npm run preview
}

# Generate static files
generate_static() {
    log_info "Generating static files..."
    
    # Generate static files
    npm run generate
    
    log_success "Static files generated successfully"
}

# Main execution
main() {
    log_info "Starting $APP_NAME entrypoint script..."
    
    # Initialize environment
    init_environment
    
    # Check dependencies
    check_dependencies
    
    # Determine execution mode
    local mode="${1:-production}"
    
    case "$mode" in
        "dev"|"development")
            start_development
            ;;
        "prod"|"production")
            start_production
            ;;
        "preview")
            start_preview
            ;;
        "generate")
            generate_static
            ;;
        "build")
            log_info "Building application..."
            npm run build
            log_success "Build completed"
            ;;
        "test")
            log_info "Running tests..."
            npm run test
            ;;
        "lint")
            log_info "Running linter..."
            npm run lint
            ;;
        *)
            log_error "Unknown mode: $mode"
            log_info "Available modes: dev, production, preview, generate, build, test, lint"
            exit 1
            ;;
    esac
}

# Execute main function with all arguments
main "$@"