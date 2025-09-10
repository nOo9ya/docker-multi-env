#!/bin/bash
# ===================================
# Python Production Entrypoint Script
# Multi-app Python environment with uWSGI and monitoring
# ===================================

set -euo pipefail

# Color codes for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m' # No Color

# Configuration
readonly SCRIPT_NAME="python-production-entrypoint"
readonly LOG_DIR="/var/log/python"
readonly PID_DIR="/var/run/python"
readonly WEB_ROOT="/var/www/python"
readonly UWSGI_CONFIG="/etc/uwsgi/uwsgi.ini"
readonly SUPERVISOR_CONFIG="/etc/supervisor/conf.d/supervisord.conf"

# Python applications
readonly PYTHON_APPS=(
    "python1.example.com"
    "python2.example.com"
    "python3.example.com"
)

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
    
    # Stop supervisor gracefully
    if pgrep supervisord > /dev/null; then
        supervisorctl shutdown || true
    fi
    
    # Remove PID files
    rm -f "$PID_DIR"/*.pid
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
    log_info "Initializing Python production environment..."
    
    # Create necessary directories
    mkdir -p "$LOG_DIR" "$PID_DIR"
    
    # Set environment variables
    export PYTHONPATH="${PYTHONPATH:-$WEB_ROOT}"
    export PYTHONUNBUFFERED=1
    export PYTHONDONTWRITEBYTECODE=1
    export LANG=C.UTF-8
    export LC_ALL=C.UTF-8
    
    log_info "Python path: $PYTHONPATH"
    log_info "Working directory: $(pwd)"
}

# Check Python applications
check_python_apps() {
    log_info "Checking Python applications..."
    
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            log_info " Found Python app: $app"
            
            # Check for common Python files
            if [[ -f "$app_path/wsgi.py" ]] || [[ -f "$app_path/app.py" ]] || [[ -f "$app_path/main.py" ]]; then
                log_info "   Entry point found"
            else
                log_warn "    No obvious entry point (wsgi.py, app.py, main.py)"
            fi
            
            # Check for requirements files
            if [[ -f "$app_path/requirements.txt" ]]; then
                log_info "   requirements.txt found"
            elif [[ -f "$app_path/pyproject.toml" ]]; then
                log_info "   pyproject.toml found"
            elif [[ -f "$app_path/Pipfile" ]]; then
                log_info "   Pipfile found"
            else
                log_warn "    No requirements file found"
            fi
        else
            log_warn "Python app directory not found: $app_path"
            # Create placeholder directory
            mkdir -p "$app_path"
            echo "# Placeholder for $app" > "$app_path/README.md"
        fi
    done
}

# Install dependencies for all apps
install_dependencies() {
    log_info "Installing dependencies for Python applications..."
    
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            log_info "Installing dependencies for: $app"
            cd "$app_path"
            
            # Install based on available files
            if [[ -f "pyproject.toml" ]]; then
                log_info "Using Poetry for $app"
                poetry config virtualenvs.create false
                poetry install --no-dev --no-interaction
            elif [[ -f "Pipfile" ]]; then
                log_info "Using Pipenv for $app"
                pipenv install --system --deploy
            elif [[ -f "requirements.txt" ]]; then
                log_info "Using pip for $app"
                pip install -r requirements.txt --no-cache-dir
            else
                log_warn "No dependency file found for $app"
            fi
        fi
    done
    
    log_success "Dependencies installation completed"
}

# Run database migrations
run_migrations() {
    log_info "Running database migrations..."
    
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            cd "$app_path"
            
            # Django migrations
            if [[ -f "manage.py" ]]; then
                log_info "Running Django migrations for: $app"
                python manage.py migrate --noinput || log_warn "Django migration failed for $app"
            fi
            
            # Flask-Migrate
            if [[ -d "migrations" ]] && command -v flask &> /dev/null; then
                log_info "Running Flask migrations for: $app"
                flask db upgrade || log_warn "Flask migration failed for $app"
            fi
            
            # Alembic migrations
            if [[ -f "alembic.ini" ]]; then
                log_info "Running Alembic migrations for: $app"
                alembic upgrade head || log_warn "Alembic migration failed for $app"
            fi
        fi
    done
    
    log_success "Database migrations completed"
}

# Collect static files
collect_static() {
    log_info "Collecting static files..."
    
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            cd "$app_path"
            
            # Django static files
            if [[ -f "manage.py" ]]; then
                log_info "Collecting Django static files for: $app"
                python manage.py collectstatic --noinput || log_warn "Static collection failed for $app"
            fi
            
            # Flask static files (if using Flask-Assets)
            if [[ -f "app.py" ]] && python -c "import flask_assets" 2>/dev/null; then
                log_info "Building Flask assets for: $app"
                python -c "from app import assets; assets.build()" 2>/dev/null || log_warn "Asset building failed for $app"
            fi
        fi
    done
    
    log_success "Static files collection completed"
}

# Validate configuration
validate_config() {
    log_info "Validating configuration..."
    
    # Check uWSGI configuration
    if [[ -f "$UWSGI_CONFIG" ]]; then
        log_info " uWSGI configuration found"
        if uwsgi --check-static "$UWSGI_CONFIG" 2>/dev/null; then
            log_info " uWSGI configuration valid"
        else
            log_warn "uWSGI configuration validation failed"
        fi
    else
        log_error "uWSGI configuration not found: $UWSGI_CONFIG"
        return 1
    fi
    
    # Check supervisor configuration
    if [[ -f "$SUPERVISOR_CONFIG" ]]; then
        log_info " Supervisor configuration found"
    else
        log_error "Supervisor configuration not found: $SUPERVISOR_CONFIG"
        return 1
    fi
    
    # Test Python imports for each app
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            cd "$app_path"
            
            # Test Django settings
            if [[ -f "manage.py" ]]; then
                log_info "Testing Django configuration for: $app"
                python manage.py check --deploy 2>/dev/null || log_warn "Django check failed for $app"
            fi
            
            # Test Flask app
            if [[ -f "app.py" ]]; then
                log_info "Testing Flask configuration for: $app"
                python -c "from app import app; print('Flask app OK')" 2>/dev/null || log_warn "Flask import failed for $app"
            fi
            
            # Test FastAPI app
            if [[ -f "main.py" ]]; then
                log_info "Testing FastAPI configuration for: $app"
                python -c "from main import app; print('FastAPI app OK')" 2>/dev/null || log_warn "FastAPI import failed for $app"
            fi
        fi
    done
    
    log_success "Configuration validation completed"
}

# Setup logging
setup_logging() {
    log_info "Setting up logging configuration..."
    
    # Create log directories for each app
    for app in "${PYTHON_APPS[@]}"; do
        mkdir -p "$LOG_DIR/$app"
        chmod 755 "$LOG_DIR/$app"
    done
    
    # Setup log rotation if logrotate is available
    if command -v logrotate &> /dev/null; then
        cat > /etc/logrotate.d/python-apps << EOF
$LOG_DIR/*/*.log {
    daily
    missingok
    rotate 14
    compress
    delaycompress
    notifempty
    copytruncate
    sharedscripts
    postrotate
        supervisorctl restart all
    endscript
}
EOF
        log_info "Log rotation configured"
    fi
    
    log_success "Logging setup completed"
}

# Health check function
perform_health_check() {
    log_info "Performing health checks..."
    
    local health_passed=true
    
    # Check if supervisor is running
    if pgrep supervisord > /dev/null; then
        log_info " Supervisor is running"
    else
        log_error " Supervisor is not running"
        health_passed=false
    fi
    
    # Check if uWSGI processes are running
    local uwsgi_count=$(pgrep uwsgi | wc -l)
    if [[ $uwsgi_count -gt 0 ]]; then
        log_info " uWSGI processes running: $uwsgi_count"
    else
        log_warn "No uWSGI processes found"
    fi
    
    # Check application endpoints
    for app in "${PYTHON_APPS[@]}"; do
        local port=$((8000 + $(echo "$app" | grep -o '[0-9]' | head -1)))
        if curl -f -s "http://localhost:$port/health" > /dev/null 2>&1; then
            log_info " Health endpoint responding for $app"
        else
            log_warn "Health endpoint not responding for $app"
        fi
    done
    
    if [[ "$health_passed" == true ]]; then
        log_success "Health check passed"
        return 0
    else
        log_error "Health check failed"
        return 1
    fi
}

# Start production services
start_production() {
    log_info "Starting Python production services..."
    
    # Start supervisor with all services
    exec /usr/bin/supervisord -c "$SUPERVISOR_CONFIG" -n
}

# Optimize performance
optimize_performance() {
    log_info "Applying performance optimizations..."
    
    # Python optimizations
    export PYTHONOPTIMIZE=2
    
    # Precompile Python files
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        if [[ -d "$app_path" ]]; then
            log_info "Precompiling Python files for: $app"
            python -m compileall "$app_path" -q || true
        fi
    done
    
    # Clear Python cache
    find "$WEB_ROOT" -name "__pycache__" -exec rm -rf {} + 2>/dev/null || true
    find "$WEB_ROOT" -name "*.pyc" -delete 2>/dev/null || true
    
    log_success "Performance optimizations applied"
}

# Main execution function
main() {
    log_info "Starting $SCRIPT_NAME..."
    
    # Initialize environment
    init_environment
    
    # Setup logging
    setup_logging
    
    # Check Python applications
    check_python_apps
    
    # Install dependencies
    install_dependencies
    
    # Run database migrations
    run_migrations
    
    # Collect static files
    collect_static
    
    # Validate configuration
    validate_config
    
    # Apply performance optimizations
    optimize_performance
    
    # Perform health check
    perform_health_check
    
    # Start production services
    log_success "All initialization completed, starting production services..."
    start_production
}

# Handle command line arguments
case "${1:-production}" in
    "production"|"prod")
        main
        ;;
    "check")
        init_environment
        setup_logging
        check_python_apps
        validate_config
        perform_health_check
        ;;
    "migrate")
        init_environment
        run_migrations
        ;;
    "static")
        init_environment
        collect_static
        ;;
    "deps"|"dependencies")
        init_environment
        install_dependencies
        ;;
    "optimize")
        init_environment
        optimize_performance
        ;;
    "help"|"-h"|"--help")
        echo "Usage: $0 [production|check|migrate|static|deps|optimize|help]"
        echo ""
        echo "Commands:"
        echo "  production  - Start production services (default)"
        echo "  check       - Run health checks only"
        echo "  migrate     - Run database migrations only"
        echo "  static      - Collect static files only"
        echo "  deps        - Install dependencies only"
        echo "  optimize    - Apply performance optimizations only"
        echo "  help        - Show this help message"
        exit 0
        ;;
    *)
        log_error "Unknown command: $1"
        echo "Use '$0 help' for usage information"
        exit 1
        ;;
esac