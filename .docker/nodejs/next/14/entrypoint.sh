#!/bin/bash
# ===================================
# Next.js 14 Entrypoint Script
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
readonly APP_NAME="nextjs-app"
readonly LOG_DIR="/var/log/nextjs"
readonly PID_FILE="/var/run/nextjs.pid"
readonly HEALTH_CHECK_URL="http://localhost:3000/api/health"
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
    log_info "Initializing Next.js environment..."
    
    # Create necessary directories
    mkdir -p "$LOG_DIR"
    mkdir -p ".next/cache"
    
    # Set default environment variables
    export NODE_ENV="${NODE_ENV:-production}"
    export PORT="${PORT:-3000}"
    export HOSTNAME="${HOSTNAME:-0.0.0.0}"
    export NEXT_TELEMETRY_DISABLED="${NEXT_TELEMETRY_DISABLED:-1}"
    
    log_info "Environment: $NODE_ENV"
    log_info "Host: $HOSTNAME"
    log_info "Port: $PORT"
}

# Check dependencies
check_dependencies() {
    log_info "Checking dependencies..."
    
    # Check if node_modules exists
    if [[ ! -d "node_modules" ]]; then
        log_warn "node_modules not found, installing dependencies..."
        npm ci --only=production
    fi
    
    # Check if .next directory exists for production
    if [[ "$NODE_ENV" == "production" && ! -d ".next" ]]; then
        log_error ".next directory not found. Please build the application first."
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
        # Try multiple health check endpoints
        if curl -f -s "$HEALTH_CHECK_URL" > /dev/null 2>&1 || \
           curl -f -s "http://localhost:$PORT/api/health" > /dev/null 2>&1 || \
           curl -f -s "http://localhost:$PORT/" > /dev/null 2>&1; then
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
    log_info "Starting Next.js in development mode..."
    
    # Install all dependencies (including dev dependencies)
    if [[ ! -d "node_modules" ]]; then
        npm install
    fi
    
    # Clear Next.js cache
    rm -rf .next
    
    # Start development server
    exec npm run dev
}

# Start application in production mode
start_production() {
    log_info "Starting Next.js in production mode..."
    
    # Check if standalone server exists
    if [[ -f "server.js" ]]; then
        log_info "Starting standalone server..."
        exec node server.js
    elif [[ -f ".next/standalone/server.js" ]]; then
        log_info "Starting standalone server from .next/standalone..."
        cd .next/standalone
        exec node server.js
    elif [[ -d ".next" ]]; then
        log_info "Starting with npm start..."
        exec npm start
    else
        log_error "No production build found. Please build the application first."
        exit 1
    fi
}

# Start application with PM2 (for production clustering)
start_pm2() {
    log_info "Starting Next.js with PM2..."
    
    # Check if PM2 is installed
    if ! command -v pm2 &> /dev/null; then
        log_info "PM2 not found, installing..."
        npm install -g pm2
    fi
    
    # Create PM2 ecosystem file if it doesn't exist
    if [[ ! -f "ecosystem.config.js" ]]; then
        cat > ecosystem.config.js << EOF
module.exports = {
  apps: [{
    name: '$APP_NAME',
    script: 'server.js',
    instances: 'max',
    exec_mode: 'cluster',
    env: {
      NODE_ENV: 'production',
      PORT: $PORT
    },
    error_file: '$LOG_DIR/error.log',
    out_file: '$LOG_DIR/out.log',
    log_file: '$LOG_DIR/combined.log',
    time: true
  }]
}
EOF
    fi
    
    # Start with PM2
    exec pm2-runtime start ecosystem.config.js
}

# Export static files
export_static() {
    log_info "Exporting static files..."
    
    # Check if build exists
    if [[ ! -d ".next" ]]; then
        log_info "Building application first..."
        npm run build
    fi
    
    # Export static files
    npm run export || npm run build && npm run start
    
    log_success "Static export completed"
}

# Run database migrations (if applicable)
run_migrations() {
    log_info "Running database migrations..."
    
    # Check for common migration commands
    if npm run --silent | grep -q "migrate"; then
        npm run migrate
    elif npm run --silent | grep -q "db:migrate"; then
        npm run db:migrate
    elif [[ -f "prisma/schema.prisma" ]]; then
        npx prisma migrate deploy
    else
        log_warn "No migration scripts found"
    fi
    
    log_success "Migrations completed"
}

# Seed database (if applicable)
seed_database() {
    log_info "Seeding database..."
    
    # Check for common seed commands
    if npm run --silent | grep -q "seed"; then
        npm run seed
    elif npm run --silent | grep -q "db:seed"; then
        npm run db:seed
    elif [[ -f "prisma/seed.js" ]] || [[ -f "prisma/seed.ts" ]]; then
        npx prisma db seed
    else
        log_warn "No seed scripts found"
    fi
    
    log_success "Database seeding completed"
}

# Performance optimization
optimize_performance() {
    log_info "Applying performance optimizations..."
    
    # Set Node.js performance flags
    export NODE_OPTIONS="--max-old-space-size=4096 --optimize-for-size"
    
    # Clear any existing cache
    rm -rf .next/cache/*
    
    log_success "Performance optimizations applied"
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
        "pm2")
            start_pm2
            ;;
        "build")
            log_info "Building application..."
            npm run build
            log_success "Build completed"
            ;;
        "export")
            export_static
            ;;
        "migrate")
            run_migrations
            ;;
        "seed")
            seed_database
            ;;
        "optimize")
            optimize_performance
            start_production
            ;;
        "test")
            log_info "Running tests..."
            npm run test
            ;;
        "lint")
            log_info "Running linter..."
            npm run lint
            ;;
        "type-check")
            log_info "Running type check..."
            npm run type-check || npm run tsc
            ;;
        *)
            log_error "Unknown mode: $mode"
            log_info "Available modes: dev, production, pm2, build, export, migrate, seed, optimize, test, lint, type-check"
            exit 1
            ;;
    esac
}

# Execute main function with all arguments
main "$@"