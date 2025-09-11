#!/bin/bash

# ===================================
# Docker Compose 관리 스크립트 (Make 대체)
# ===================================

set -e

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

# 로그 함수
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_header() {
    echo -e "${PURPLE}================================${NC}"
    echo -e "${PURPLE} $1${NC}"
    echo -e "${PURPLE}================================${NC}"
}

# 도움말 함수
show_help() {
    log_header "🐳 Docker Compose 멀티 서비스 관리 명령어"
    echo ""
    echo "사용법: $0 <command> [options]"
    echo ""
    echo "📋 기본 명령어:"
    echo "  init                  - 초기 설정 (디렉토리 생성 + 빌드 + 실행)"
    echo "  init-dev              - 개발환경 초기 설정"
    echo "  init-prod             - 프로덕션환경 초기 설정"
    echo "  build                 - 모든 서비스 이미지 빌드"
    echo "  up                    - 프로덕션 환경으로 서비스 시작"
    echo "  up-dev                - 개발 환경으로 서비스 시작"
    echo "  up-prod               - 프로덕션 환경으로 서비스 시작 (SSL 포함)"
    echo "  down                  - 모든 서비스 중지 및 제거"
    echo "  down-dev              - 개발환경 서비스 중지"
    echo "  restart               - 모든 서비스 재시작"
    echo "  status                - 서비스 상태 확인"
    echo ""
    echo "🔧 개별 서비스 관리:"
    echo "  update-api1           - api1.example.com (Laravel 9) 업데이트"
    echo "  update-api2           - api2.example.com (Laravel 10 API) 업데이트"
    echo "  update-admin          - admin.example.com (Laravel 웹앱) 업데이트"
    echo "  update-python         - Python 앱들 업데이트"
    echo "  update-app            - app.example.com (Nuxt.js) 업데이트"
    echo "  update-dashboard      - dashboard.example.com (Next.js) 업데이트"
    echo "  rollback <service>    - 특정 서비스 롤백"
    echo ""
    echo "📊 모니터링 및 로그:"
    echo "  logs [service]        - 로그 확인 (서비스명 생략시 전체)"
    echo "  logs-dev [service]    - 개발환경 로그 확인"
    echo "  health                - 헬스체크 상태 확인"
    echo "  monitor               - 실시간 모니터링"
    echo "  resources             - 리소스 사용량 확인"
    echo ""
    echo "🔒 SSL 관리:"
    echo "  ssl-setup             - SSL 인증서 초기 설정"
    echo "  ssl-renew             - SSL 인증서 갱신"
    echo "  ssl-status            - SSL 인증서 상태 확인"
    echo ""
    echo "💾 백업 및 복원:"
    echo "  backup                - 전체 데이터 백업"
    echo "  backup-db             - 데이터베이스만 백업"
    echo "  restore               - 백업 데이터 복원"
    echo ""
    echo "🧹 정리 작업:"
    echo "  clean                 - 미사용 이미지 및 볼륨 정리"
    echo "  clean-all             - 모든 Docker 리소스 정리"
    echo "  prune                 - 시스템 전체 정리"
    echo ""
    echo "🔄 환경 전환:"
    echo "  switch-dev            - 개발환경으로 전환"
    echo "  switch-prod           - 프로덕션환경으로 전환"
    echo ""
    echo "예시:"
    echo "  $0 init-dev           # 개발환경 초기 설정"
    echo "  $0 up-dev             # 개발 환경 시작"
    echo "  $0 up-prod            # 프로덕션 환경 시작 (SSL 포함)"
    echo "  $0 update-api1        # api1.example.com만 업데이트"
    echo "  $0 logs-dev nginx     # 개발환경 Nginx 로그만 보기"
    echo "  $0 switch-prod        # 프로덕션환경으로 전환"
}                - 개발 환경으로 서비스 시작"
    echo "  down                  - 모든 서비스 중지 및 제거"
    echo "  restart               - 모든 서비스 재시작"
    echo "  status                - 서비스 상태 확인"
    echo ""
    echo "🔧 개별 서비스 관리:"
    echo "  update-laravel        - Laravel 서비스 업데이트"
    echo "  update-nuxt           - Nuxt.js 서비스 업데이트"
    echo "  update-nextjs         - Next.js 서비스 업데이트"
    echo "  update-python         - Python API 서비스 업데이트"
    echo "  rollback <service>    - 특정 서비스 롤백"
    echo ""
    echo "📊 모니터링 및 로그:"
    echo "  logs [service]        - 로그 확인 (서비스명 생략시 전체)"
    echo "  health                - 헬스체크 상태 확인"
    echo "  monitor               - 실시간 모니터링"
    echo ""
    echo "🔒 SSL 관리:"
    echo "  ssl-setup             - SSL 인증서 초기 설정"
    echo "  ssl-renew             - SSL 인증서 갱신"
    echo "  ssl-status            - SSL 인증서 상태 확인"
    echo ""
    echo "💾 백업 및 복원:"
    echo "  backup                - 전체 데이터 백업"
    echo "  backup-db             - 데이터베이스만 백업"
    echo "  restore               - 백업 데이터 복원"
    echo ""
    echo "🧹 정리 작업:"
    echo "  clean                 - 미사용 이미지 및 볼륨 정리"
    echo "  clean-all             - 모든 Docker 리소스 정리"
    echo "  prune                 - 시스템 전체 정리"
    echo ""
    echo "예시:"
    echo "  $0 init               # 초기 설정"
    echo "  $0 up-dev             # 개발 환경 시작"
    echo "  $0 update-nuxt        # Nuxt 서비스만 업데이트"
    echo "  $0 logs nginx         # Nginx 로그만 보기"
    echo "  $0 rollback nuxt-app  # Nuxt 서비스 롤백"
}

# 환경 확인
check_env() {
    if [ ! -f .env ]; then
        log_error ".env 파일이 없습니다. .env.example을 복사하여 설정해주세요."
        exit 1
    fi
    source .env
}

# 필수 디렉토리 생성
create_dirs() {
    log_info "📁 필수 디렉토리 생성 중..."
    mkdir -p data/{mysql,postgres,redis,laravel/storage,python/uploads,ssl,certbot/www}
    mkdir -p logs/{nginx,laravel,python-api,certbot}
    chmod 755 data/mysql data/postgres data/redis
    chmod 777 data/laravel/storage data/python/uploads
    log_success "디렉토리 생성 완료"
}

# Docker Compose 파일 설정
get_compose_files() {
    local env=${1:-prod}
    if [ "$env" = "dev" ]; then
        echo "-f docker-compose.yml -f docker-compose.dev.yml"
    else
        echo "-f docker-compose.yml -f docker-compose.prod.yml"
    fi
}

# 명령어 실행 함수들
cmd_init() {
    log_header "🎉 초기 설정 시작"
    check_env
    create_dirs
    cmd_build
    cmd_up
    sleep 30
    cmd_ssl_setup
    log_success "🎊 초기 설정 완료! 서비스가 실행 중입니다."
}

cmd_build() {
    log_header "🔨 모든 서비스 이미지 빌드 중"
    check_env
    create_dirs
    docker-compose -f docker-compose.yml build --parallel
    log_success "빌드 완료"
}

cmd_up() {
    log_header "🚀 프로덕션 환경으로 서비스 시작 중"
    check_env
    create_dirs
    docker-compose $(get_compose_files prod) up -d
    log_success "모든 서비스가 시작되었습니다"
    cmd_status
}

cmd_up_dev() {
    log_header "🛠️ 개발 환경으로 서비스 시작 중"
    check_env
    create_dirs
    docker-compose $(get_compose_files dev) up -d
    log_success "개발 환경이 시작되었습니다"
    cmd_status
}

cmd_down() {
    log_header "⏹️ 모든 서비스 중지 중"
    docker-compose -f docker-compose.yml down
    log_success "모든 서비스가 중지되었습니다"
}

cmd_restart() {
    log_header "🔄 모든 서비스 재시작 중"
    docker-compose -f docker-compose.yml restart
    log_success "모든 서비스가 재시작되었습니다"
}

cmd_status() {
    log_header "📊 서비스 상태"
    echo "📋 컨테이너 상태:"
    docker-compose ps
    echo ""
    echo "💾 볼륨 상태:"
    docker-compose volumes ls 2>/dev/null || echo "볼륨 정보를 가져올 수 없습니다."
    echo ""
    echo "🌐 네트워크 상태:"
    docker network ls | grep $(basename $(pwd)) || echo "프로젝트 네트워크를 찾을 수 없습니다."
}

cmd_health() {
    log_header "🏥 헬스체크 상태 확인 중"
    local services=("laravel-app" "python-api" "nuxt-app" "nextjs-app")
    
    for service in "${services[@]}"; do
        log_info "Checking $service..."
        if docker-compose exec -T "$service" curl -f http://localhost:$(docker-compose port "$service" 2>/dev/null | cut -d: -f2)/health 2>/dev/null; then
            log_success "$service 헬스체크 통과"
        else
            log_warning "$service 헬스체크 실패 또는 서비스 미실행"
        fi
    done
}

cmd_logs() {
    local service=${1:-}
    if [ -n "$service" ]; then
        log_info "$service 로그 확인 중..."
        docker-compose logs -f --tail=100 "$service"
    else
        log_info "전체 서비스 로그 확인 중..."
        docker-compose logs -f --tail=100
    fi
}

cmd_monitor() {
    log_header "📈 실시간 모니터링 시작"
    log_info "Ctrl+C로 종료할 수 있습니다."
    while true; do
        clear
        echo "=== Docker Compose 상태 ==="
        docker-compose ps
        echo ""
        echo "=== 리소스 사용량 ==="
        docker stats --no-stream
        echo ""
        echo "$(date) - 5초 후 새로고침..."
        sleep 5
    done
}

# 개별 서비스 업데이트
cmd_update_service() {
    local service=$1
    log_header "🔧 $service 서비스 업데이트"
    
    if [ -f ./scripts/update-service.sh ]; then
        ./scripts/update-service.sh "$service"
    else
        log_warning "update-service.sh 스크립트를 찾을 수 없습니다. 기본 업데이트 수행..."
        docker-compose build --no-cache "$service"
        docker-compose up -d --no-deps "$service"
        log_success "$service 업데이트 완료"
    fi
}

# SSL 관리 함수들
cmd_ssl_setup() {
    log_header "🔒 SSL 인증서 초기 설정 중"
    check_env
    if docker-compose ps certbot | grep -q "Up"; then
        docker-compose exec certbot /scripts/init-letsencrypt.sh
        log_success "SSL 설정 완료"
    else
        log_error "Certbot 컨테이너가 실행되지 않았습니다. 먼저 서비스를 시작해주세요."
    fi
}

cmd_ssl_renew() {
    log_header "🔄 SSL 인증서 갱신 중"
    docker-compose exec certbot certbot renew --webroot --webroot-path=/var/www/certbot
    log_success "SSL 갱신 완료"
}

cmd_ssl_status() {
    log_header "📜 SSL 인증서 상태"
    docker-compose exec certbot certbot certificates
}

# 백업 관리
cmd_backup() {
    log_header "💾 전체 데이터 백업 중"
    if [ -f ./scripts/backup.sh ]; then
        ./scripts/backup.sh
    else
        log_warning "backup.sh 스크립트를 찾을 수 없습니다. 수동 백업 수행..."
        local backup_dir="backups/$(date +%Y%m%d_%H%M%S)"
        mkdir -p "$backup_dir"
        
        # 데이터 폴더 백업
        tar -czf "$backup_dir/data_backup.tar.gz" data/
        
        # 데이터베이스 덤프
        docker-compose exec mysql mysqldump -u root -p"$MYSQL_ROOT_PASSWORD" --all-databases > "$backup_dir/mysql_dump.sql"
        docker-compose exec postgres pg_dumpall -U "$POSTGRES_USER" > "$backup_dir/postgres_dump.sql"
        
        log_success "백업 완료: $backup_dir"
    fi
}

# 정리 작업
cmd_clean() {
    log_header "🧹 미사용 이미지 및 볼륨 정리 중"
    docker system prune -f
    docker volume prune -f
    log_success "정리 완료"
}

cmd_clean_all() {
    log_header "🗑️ 모든 Docker 리소스 정리 중"
    docker-compose down -v --remove-orphans
    docker system prune -a -f
    docker volume prune -f
    log_success "전체 정리 완료"
}

cmd_prune() {
    log_header "🧽 시스템 전체 정리 중"
    docker system prune -a -f --volumes
    log_success "시스템 정리 완료"
}

# 메인 명령어 처리
case "${1:-help}" in
    help|--help|-h)
        show_help
        ;;
    init)
        cmd_init_dev  # 기본적으로 개발환경으로 초기화
        ;;
    init-dev)
        cmd_init_dev
        ;;
    init-prod)
        cmd_init_prod
        ;;
    build)
        cmd_build
        ;;
    up)
        cmd_up
        ;;
    up-dev)
        cmd_up_dev
        ;;
    up-prod)
        cmd_up_prod
        ;;
    down)
        cmd_down
        ;;
    down-dev)
        cmd_down_dev
        ;;
    restart)
        cmd_restart
        ;;
    status)
        cmd_status
        ;;
    health)
        cmd_health
        ;;
    logs)
        cmd_logs "$2"
        ;;
    logs-dev)
        cmd_logs_dev "$2"
        ;;
    monitor)
        cmd_monitor
        ;;
    resources)
        cmd_resources
        ;;
    update-api1)
        cmd_update_api1
        ;;
    update-api2)
        cmd_update_api2
        ;;
    update-admin)
        cmd_update_admin
        ;;
    update-python)
        cmd_update_python
        ;;
    update-app)
        cmd_update_app
        ;;
    update-dashboard)
        cmd_update_dashboard
        ;;
    update-nginx)
        cmd_update_service "nginx"
        ;;
    switch-dev)
        cmd_switch_dev
        ;;
    switch-prod)
        cmd_switch_prod
        ;;
    rollback)
        if [ -z "$2" ]; then
            log_error "서비스명을 지정해주세요. 예: $0 rollback nuxt-app"
            exit 1
        fi
        if [ -f ./scripts/update-service.sh ]; then
            ./scripts/update-service.sh "$2" --rollback
        else
            log_error "rollback 기능을 사용하려면 update-service.sh 스크립트가 필요합니다."
        fi
        ;;
    ssl-setup)
        cmd_ssl_setup
        ;;
    ssl-renew)
        cmd_ssl_renew
        ;;
    ssl-status)
        cmd_ssl_status
        ;;
    backup)
        cmd_backup
        ;;
    backup-db)
        cmd_backup --db-only
        ;;
    restore)
        log_info "복원 기능은 restore.sh 스크립트를 확인해주세요."
        ;;
    clean)
        cmd_clean
        ;;
    clean-all)
        cmd_clean_all
        ;;
    prune)
        cmd_prune
        ;;
    *)
        log_error "알 수 없는 명령어: $1"
        echo ""
        show_help
        exit 1
        ;;
esac