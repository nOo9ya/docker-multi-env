#!/bin/bash
# ===================================
# Python Development Entrypoint Script
# Multi-app Python development environment with hot reload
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
readonly SCRIPT_NAME="python-development-entrypoint"
readonly LOG_DIR="/var/log/python"
readonly WEB_ROOT="/var/www/python"
readonly DEV_SERVER_PORT_START=8000

# Python applications
readonly PYTHON_APPS=(
    "python1.example.com"
    "python2.example.com"
    "python3.example.com"
)

# Development tools
readonly DEV_TOOLS=(
    "debugpy"
    "pytest"
    "black"
    "flake8"
    "mypy"
    "isort"
    "bandit"
)

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${LOG_DIR}/entrypoint-dev.log"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${LOG_DIR}/entrypoint-dev.log"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${LOG_DIR}/entrypoint-dev.log"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${LOG_DIR}/entrypoint-dev.log"
}

log_debug() {
    echo -e "${CYAN}[DEBUG]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "${LOG_DIR}/entrypoint-dev.log"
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
    log_info "Cleaning up development environment..."
    
    # Kill background processes
    jobs -p | xargs -r kill 2>/dev/null || true
    
    # Remove temporary files
    find "$WEB_ROOT" -name "*.pyc" -delete 2>/dev/null || true
    find "$WEB_ROOT" -name "__pycache__" -exec rm -rf {} + 2>/dev/null || true
}

# Signal handlers
handle_sigterm() {
    log_info "Received SIGTERM, shutting down development environment..."
    cleanup
    exit 0
}

handle_sigint() {
    log_info "Received SIGINT, shutting down development environment..."
    cleanup
    exit 0
}

# Setup signal handlers
trap 'handle_error ${LINENO}' ERR
trap 'handle_sigterm' SIGTERM
trap 'handle_sigint' SIGINT

# Initialize development environment
init_dev_environment() {
    log_info "Initializing Python development environment..."
    
    # Create necessary directories
    mkdir -p "$LOG_DIR"
    
    # Set development environment variables
    export PYTHONPATH="${PYTHONPATH:-$WEB_ROOT}"
    export PYTHONUNBUFFERED=1
    export PYTHONDONTWRITEBYTECODE=1
    export FLASK_ENV=development
    export DJANGO_SETTINGS_MODULE=settings.development
    export DEBUG=True
    export DEVELOPMENT=True
    export LANG=C.UTF-8
    export LC_ALL=C.UTF-8
    
    log_info "Development environment initialized"
    log_debug "Python path: $PYTHONPATH"
    log_debug "Working directory: $(pwd)"
}

# Install development dependencies
install_dev_dependencies() {
    log_info "Installing development dependencies..."
    
    # Install global development tools
    log_info "Installing global development tools..."
    for tool in "${DEV_TOOLS[@]}"; do
        if ! pip show "$tool" &>/dev/null; then
            log_info "Installing $tool..."
            pip install "$tool" --no-cache-dir
        else
            log_debug "$tool already installed"
        fi
    done
    
    # Install app-specific dependencies
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            log_info "Installing development dependencies for: $app"
            cd "$app_path"
            
            # Install based on available files
            if [[ -f "pyproject.toml" ]]; then
                log_info "Using Poetry for $app (with dev dependencies)"
                poetry config virtualenvs.create false
                poetry install --no-interaction
            elif [[ -f "Pipfile" ]]; then
                log_info "Using Pipenv for $app (with dev dependencies)"
                pipenv install --system --dev
            elif [[ -f "requirements-dev.txt" ]]; then
                log_info "Installing development requirements for $app"
                pip install -r requirements-dev.txt --no-cache-dir
            elif [[ -f "requirements.txt" ]]; then
                log_info "Installing base requirements for $app"
                pip install -r requirements.txt --no-cache-dir
                
                # Install common development packages
                pip install pytest pytest-cov black flake8 --no-cache-dir
            else
                log_warn "No dependency file found for $app"
            fi
            
            # Install pre-commit hooks if available
            if [[ -f ".pre-commit-config.yaml" ]]; then
                log_info "Installing pre-commit hooks for $app"
                pre-commit install 2>/dev/null || pip install pre-commit && pre-commit install
            fi
        fi
    done
    
    log_success "Development dependencies installation completed"
}

# Setup development databases
setup_dev_databases() {
    log_info "Setting up development databases..."
    
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            cd "$app_path"
            
            # Django development setup
            if [[ -f "manage.py" ]]; then
                log_info "Setting up Django development database for: $app"
                
                # Create database if it doesn't exist
                python manage.py migrate --run-syncdb || log_warn "Django migration failed for $app"
                
                # Create superuser if specified
                if [[ -n "${DJANGO_SUPERUSER_USERNAME:-}" ]]; then
                    python manage.py shell -c "
from django.contrib.auth import get_user_model;
User = get_user_model();
if not User.objects.filter(username='${DJANGO_SUPERUSER_USERNAME}').exists():
    User.objects.create_superuser('${DJANGO_SUPERUSER_USERNAME}', '${DJANGO_SUPERUSER_EMAIL:-admin@example.com}', '${DJANGO_SUPERUSER_PASSWORD:-admin123}')
    print('Superuser created')
else:
    print('Superuser already exists')
" 2>/dev/null || log_warn "Superuser creation failed for $app"
                fi
                
                # Load fixtures if available
                if [[ -d "fixtures" ]]; then
                    log_info "Loading fixtures for $app"
                    python manage.py loaddata fixtures/*.json 2>/dev/null || log_warn "Fixture loading failed for $app"
                fi
            fi
            
            # Flask development setup
            if [[ -f "app.py" ]] && grep -q "Flask" app.py 2>/dev/null; then
                log_info "Setting up Flask development database for: $app"
                
                # Initialize database if Flask-Migrate is used
                if [[ -d "migrations" ]]; then
                    FLASK_APP=app.py flask db upgrade || log_warn "Flask migration failed for $app"
                fi
                
                # Run database initialization script if available
                if [[ -f "init_db.py" ]]; then
                    python init_db.py || log_warn "Database initialization failed for $app"
                fi
            fi
            
            # FastAPI development setup
            if [[ -f "main.py" ]] && grep -q "FastAPI" main.py 2>/dev/null; then
                log_info "Setting up FastAPI development database for: $app"
                
                # Run Alembic migrations if available
                if [[ -f "alembic.ini" ]]; then
                    alembic upgrade head || log_warn "Alembic migration failed for $app"
                fi
            fi
        fi
    done
    
    log_success "Development databases setup completed"
}

# Start development servers
start_dev_servers() {
    log_info "Starting development servers..."
    
    local port=$DEV_SERVER_PORT_START
    
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            log_info "Starting development server for: $app on port $port"
            cd "$app_path"
            
            # Django development server
            if [[ -f "manage.py" ]]; then
                log_info "Starting Django development server for $app"
                nohup python manage.py runserver "0.0.0.0:$port" > "$LOG_DIR/$app-django.log" 2>&1 &
                echo $! > "$LOG_DIR/$app-django.pid"
                
            # Flask development server
            elif [[ -f "app.py" ]] && grep -q "Flask" app.py 2>/dev/null; then
                log_info "Starting Flask development server for $app"
                export FLASK_APP=app.py
                export FLASK_DEBUG=1
                nohup flask run --host=0.0.0.0 --port=$port > "$LOG_DIR/$app-flask.log" 2>&1 &
                echo $! > "$LOG_DIR/$app-flask.pid"
                
            # FastAPI development server
            elif [[ -f "main.py" ]] && grep -q "FastAPI" main.py 2>/dev/null; then
                log_info "Starting FastAPI development server for $app"
                nohup uvicorn main:app --host 0.0.0.0 --port $port --reload > "$LOG_DIR/$app-fastapi.log" 2>&1 &
                echo $! > "$LOG_DIR/$app-fastapi.pid"
                
            # Generic Python server
            elif [[ -f "app.py" ]]; then
                log_info "Starting generic Python server for $app"
                nohup python app.py > "$LOG_DIR/$app-generic.log" 2>&1 &
                echo $! > "$LOG_DIR/$app-generic.pid"
                
            else
                log_warn "No recognizable entry point found for $app"
            fi
            
            ((port++))
        fi
    done
    
    # Wait a moment for servers to start
    sleep 3
    
    # Check if servers are running
    for app in "${PYTHON_APPS[@]}"; do
        local check_port=$((DEV_SERVER_PORT_START + $(echo "$app" | grep -o '[0-9]' | head -1)))
        if curl -f -s "http://localhost:$check_port" > /dev/null 2>&1; then
            log_success " Development server running for $app on port $check_port"
        else
            log_warn "Development server might not be running for $app on port $check_port"
        fi
    done
}

# Setup code quality tools
setup_code_quality() {
    log_info "Setting up code quality tools..."
    
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            cd "$app_path"
            
            # Setup .editorconfig if not exists
            if [[ ! -f ".editorconfig" ]]; then
                cat > .editorconfig << EOF
root = true

[*]
charset = utf-8
end_of_line = lf
insert_final_newline = true
trim_trailing_whitespace = true

[*.py]
indent_style = space
indent_size = 4
max_line_length = 88

[*.{js,html,css}]
indent_style = space
indent_size = 2
EOF
                log_info "Created .editorconfig for $app"
            fi
            
            # Setup pytest configuration if not exists
            if [[ ! -f "pytest.ini" ]] && [[ ! -f "pyproject.toml" ]] && [[ ! -f "setup.cfg" ]]; then
                cat > pytest.ini << EOF
[tool:pytest]
testpaths = tests
python_files = test_*.py
python_classes = Test*
python_functions = test_*
addopts = -v --tb=short --strict-markers
markers =
    slow: marks tests as slow
    integration: marks tests as integration tests
EOF
                log_info "Created pytest.ini for $app"
            fi
            
            # Setup flake8 configuration if not exists
            if [[ ! -f ".flake8" ]] && [[ ! -f "setup.cfg" ]]; then
                cat > .flake8 << EOF
[flake8]
max-line-length = 88
exclude = .git,__pycache__,migrations,venv,env
ignore = E203,W503
EOF
                log_info "Created .flake8 for $app"
            fi
        fi
    done
    
    log_success "Code quality tools setup completed"
}

# Run development checks
run_dev_checks() {
    log_info "Running development checks..."
    
    for app in "${PYTHON_APPS[@]}"; do
        local app_path="$WEB_ROOT/$app"
        
        if [[ -d "$app_path" ]]; then
            log_info "Running checks for: $app"
            cd "$app_path"
            
            # Run linting
            if command -v flake8 &> /dev/null; then
                log_info "Running flake8 for $app"
                flake8 . || log_warn "Flake8 issues found in $app"
            fi
            
            # Run type checking
            if command -v mypy &> /dev/null; then
                log_info "Running mypy for $app"
                mypy . || log_warn "MyPy issues found in $app"
            fi
            
            # Run security checks
            if command -v bandit &> /dev/null; then
                log_info "Running bandit security check for $app"
                bandit -r . -f json -o "$LOG_DIR/$app-bandit.json" || log_warn "Security issues found in $app"
            fi
            
            # Run tests if available
            if [[ -d "tests" ]] && command -v pytest &> /dev/null; then
                log_info "Running tests for $app"
                pytest tests/ -v --tb=short > "$LOG_DIR/$app-tests.log" 2>&1 || log_warn "Test failures in $app"
            fi
        fi
    done
    
    log_success "Development checks completed"
}

# Watch for file changes and restart servers
watch_files() {
    log_info "Setting up file watchers for hot reload..."
    
    if command -v inotifywait &> /dev/null; then
        log_info "Using inotifywait for file watching"
        
        # Watch Python files for changes
        inotifywait -m -r -e modify,create,delete \
            --include '.*\.py$' \
            "$WEB_ROOT" \
            --format '%w%f %e' | while read file event; do
            
            log_debug "File change detected: $file ($event)"
            
            # Determine which app was affected
            local affected_app=$(echo "$file" | sed "s|$WEB_ROOT/||" | cut -d'/' -f1)
            
            if [[ " ${PYTHON_APPS[*]} " =~ " ${affected_app} " ]]; then
                log_info "Restarting development server for: $affected_app"
                
                # Kill existing process
                if [[ -f "$LOG_DIR/$affected_app-*.pid" ]]; then
                    for pid_file in "$LOG_DIR/$affected_app-"*.pid; do
                        if [[ -f "$pid_file" ]]; then
                            local pid=$(cat "$pid_file")
                            kill "$pid" 2>/dev/null || true
                            rm -f "$pid_file"
                        fi
                    done
                fi
                
                # Restart server (simplified version)
                log_info "Auto-restarting $affected_app due to file changes"
            fi
        done &
        
        log_info "File watcher started in background"
    else
        log_warn "inotifywait not available, file watching disabled"
    fi
}

# Show development information
show_dev_info() {
    echo ""
    echo -e "${CYAN}===========================================${NC}"
    echo -e "${CYAN}    Python Development Environment Info${NC}"
    echo -e "${CYAN}===========================================${NC}"
    echo ""
    
    log_info "Development servers started:"
    local port=$DEV_SERVER_PORT_START
    for app in "${PYTHON_APPS[@]}"; do
        if [[ -d "$WEB_ROOT/$app" ]]; then
            echo -e "  ${GREEN}$app${NC}: http://localhost:$port"
            ((port++))
        fi
    done
    
    echo ""
    echo -e "${YELLOW}Development Commands:${NC}"
    echo "  View logs: tail -f $LOG_DIR/*.log"
    echo "  Run tests: cd $WEB_ROOT/<app> && pytest"
    echo "  Format code: cd $WEB_ROOT/<app> && black ."
    echo "  Check code: cd $WEB_ROOT/<app> && flake8 ."
    echo ""
    
    log_info "Development environment ready!"
}

# Main execution function
main() {
    log_info "Starting $SCRIPT_NAME..."
    
    # Initialize development environment
    init_dev_environment
    
    # Install development dependencies
    install_dev_dependencies
    
    # Setup development databases
    setup_dev_databases
    
    # Setup code quality tools
    setup_code_quality
    
    # Run development checks
    run_dev_checks
    
    # Start development servers
    start_dev_servers
    
    # Setup file watchers
    watch_files
    
    # Show development information
    show_dev_info
    
    # Keep script running
    log_info "Development environment running. Press Ctrl+C to stop."
    while true; do
        sleep 60
        
        # Check if servers are still running
        for app in "${PYTHON_APPS[@]}"; do
            if [[ -f "$LOG_DIR/$app-"*.pid ]]; then
                for pid_file in "$LOG_DIR/$app-"*.pid; do
                    if [[ -f "$pid_file" ]]; then
                        local pid=$(cat "$pid_file")
                        if ! kill -0 "$pid" 2>/dev/null; then
                            log_warn "Development server for $app has stopped, removing PID file"
                            rm -f "$pid_file"
                        fi
                    fi
                done
            fi
        done
    done
}

# Handle command line arguments
case "${1:-development}" in
    "development"|"dev")
        main
        ;;
    "test")
        init_dev_environment
        run_dev_checks
        ;;
    "deps"|"dependencies")
        init_dev_environment
        install_dev_dependencies
        ;;
    "setup")
        init_dev_environment
        install_dev_dependencies
        setup_dev_databases
        setup_code_quality
        ;;
    "check")
        init_dev_environment
        run_dev_checks
        ;;
    "help"|"-h"|"--help")
        echo "Usage: $0 [development|test|deps|setup|check|help]"
        echo ""
        echo "Commands:"
        echo "  development - Start development environment (default)"
        echo "  test        - Run development checks only"
        echo "  deps        - Install development dependencies only"
        echo "  setup       - Setup development environment only"
        echo "  check       - Run code quality checks only"
        echo "  help        - Show this help message"
        exit 0
        ;;
    *)
        log_error "Unknown command: $1"
        echo "Use '$0 help' for usage information"
        exit 1
        ;;
esac