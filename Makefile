#!/bin/bash

# ===================================
# 환경별 Docker Compose 실행 가이드
# ===================================

# 색상 정의
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${BLUE}🐳 Docker Compose 환경별 실행 가이드${NC}"
echo ""

# ===================================
# 1. 개발환경 실행
# ===================================

echo -e "${GREEN}📋 1. 개발환경 (Development) 실행${NC}"
echo ""
echo "🔧 개발환경 특징:"
echo "  - Hot reload 지원 (실시간 코드 반영)"
echo "  - 디버깅 도구 포함 (Xdebug, 개발용 DB 관리 툴)"
echo "  - 모든 포트 외부 노출"
echo "  - SSL 비활성화"
echo ""

echo -e "${YELLOW}명령어:${NC}"
echo ""

# 환경 변수 파일 복사
echo "# 1. 개발용 환경 변수 설정"
echo "cp .env.development .env"
echo ""

# 개발환경 시작
echo "# 2. 개발환경 전체 시작"
echo "docker-compose -f docker-compose.yml -f docker-compose.dev.yml up -d"
echo ""

# 개발환경 빌드 포함 시작
echo "# 3. 빌드 포함 개발환경 시작"
echo "docker-compose -f docker-compose.yml -f docker-compose.dev.yml up -d --build"
echo ""

# 특정 서비스만 시작 (개발용)
echo "# 4. 특정 서비스만 시작 (개발용)"
echo "docker-compose -f docker-compose.yml -f docker-compose.dev.yml up -d nginx php-fpm mysql redis"
echo ""

# 로그 확인 (개발용)
echo "# 5. 로그 확인"
echo "docker-compose -f docker-compose.yml -f docker-compose.dev.yml logs -f"
echo ""

# 개발용 서비스 중지
echo "# 6. 개발환경 중지"
echo "docker-compose -f docker-compose.yml -f docker-compose.dev.yml down"
echo ""

echo -e "${BLUE}🌐 개발환경 접속 URL:${NC}"
echo "  • 메인 사이트: http://localhost:8080"
echo "  • PHP-FPM 직접: http://localhost:9000"
echo "  • Python 앱: http://localhost:8000"
echo "  • Nuxt 앱: http://localhost:3000"
echo "  • Next.js 앱: http://localhost:3001"
echo "  • phpMyAdmin: http://localhost:8083"
echo "  • Adminer: http://localhost:8082"
echo "  • Redis Commander: http://localhost:8081"
echo "  • MailHog: http://localhost:8025"
echo ""

# ===================================
# 2. 프로덕션 환경 실행
# ===================================

echo -e "${GREEN}📋 2. 프로덕션 환경 (Production) 실행${NC}"
echo ""
echo "🚀 프로덕션 환경 특징:"
echo "  - 최적화된 이미지 사용"
echo "  - SSL 인증서 자동 관리"
echo "  - 모니터링 및 자동 업데이트"
echo "  - 보안 강화"
echo ""

echo -e "${YELLOW}명령어:${NC}"
echo ""

# 환경 변수 파일 설정
echo "# 1. 프로덕션용 환경 변수 설정"
echo "cp .env.production .env"
echo "# 또는"
echo "mv .env.example .env"
echo "# .env 파일 수정하여 실제 값 입력"
echo ""

# 필수 디렉토리 생성
echo "# 2. 필수 디렉토리 생성"
echo "mkdir -p data/{mysql,redis,storage,ssl,certbot/www}"
echo "mkdir -p logs/{nginx,php,python,certbot}"
echo "chmod 755 data/mysql data/redis"
echo "chmod 777 data/storage"
echo ""

# 프로덕션 환경 시작 (SSL 포함)
echo "# 3. 프로덕션 환경 전체 시작 (SSL 포함)"
echo "docker-compose --profile ssl --profile watchtower up -d"
echo ""

# 프로덕션 환경 시작 (SSL 제외)
echo "# 4. 프로덕션 환경 시작 (SSL 제외)"
echo "docker-compose up -d"
echo ""

# 프로덕션 빌드 포함 시작
echo "# 5. 빌드 포함 프로덕션 시작"
echo "docker-compose up -d --build"
echo ""

# SSL 인증서 초기 설정
echo "# 6. SSL 인증서 초기 설정 (최초 1회)"
echo "docker-compose --profile ssl up -d certbot"
echo "docker-compose exec certbot /scripts/init-letsencrypt.sh"
echo ""

# 프로덕션 서비스 중지
echo "# 7. 프로덕션 환경 중지"
echo "docker-compose --profile ssl --profile watchtower down"
echo ""

echo -e "${BLUE}🌐 프로덕션 환경 접속 URL:${NC}"
echo "  • API 1: https://api1.example.com"
echo "  • API 2: https://api2.example.com"
echo "  • 관리자: https://admin.example.com"
echo "  • 앱: https://app.example.com"
echo "  • 대시보드: https://dashboard.example.com"
echo "  • Python 1: https://python1.example.com"
echo "  • Python 2: https://python2.example.com"
echo "  • Python 3: https://python3.example.com"
echo ""

# ===================================
# 3. 유용한 관리 명령어
# ===================================

echo -e "${GREEN}📋 3. 유용한 관리 명령어${NC}"
echo ""

echo "# 컨테이너 상태 확인"
echo "docker-compose ps"
echo ""

echo "# 리소스 사용량 확인"
echo "docker stats"
echo ""

echo "# 특정 서비스 재시작"
echo "docker-compose restart nginx"
echo "docker-compose restart php-fpm"
echo ""

echo "# 특정 서비스 로그 확인"
echo "docker-compose logs -f nginx"
echo "docker-compose logs -f php-fpm"
echo ""

echo "# 컨테이너 내부 접속"
echo "docker-compose exec php-fpm bash"
echo "docker-compose exec mysql mysql -u root -p"
echo ""

echo "# Laravel 명령어 실행"
echo "docker-compose exec php-fpm php /var/www/api1.example.com/artisan migrate"
echo "docker-compose exec php-fpm php /var/www/admin.example.com/artisan queue:work"
echo ""

echo "# 데이터베이스 백업"
echo "docker-compose exec mysql mysqldump -u root -p --all-databases > backup.sql"
echo ""

echo "# 개발/프로덕션 환경 전환"
echo "# 개발 → 프로덕션"
echo "docker-compose -f docker-compose.yml -f docker-compose.dev.yml down"
echo "cp .env.production .env"
echo "docker-compose up -d"
echo ""
echo "# 프로덕션 → 개발"
echo "docker-compose down"
echo "cp .env.development .env"
echo "docker-compose -f docker-compose.yml -f docker-compose.dev.yml up -d"
echo ""

# ===================================
# 4. 트러블슈팅
# ===================================

echo -e "${GREEN}📋 4. 트러블슈팅${NC}"
echo ""

echo "# 포트 충돌 해결"
echo "sudo lsof -i :80    # 80 포트 사용 프로세스 확인"
echo "sudo lsof -i :3306  # MySQL 포트 사용 프로세스 확인"
echo ""

echo "# 권한 문제 해결"
echo "sudo chown -R \$USER:docker ./data"
echo "sudo chmod -R 755 ./data"
echo ""

echo "# 볼륨 정리"
echo "docker-compose down -v  # 볼륨 포함 삭제"
echo "docker volume prune     # 미사용 볼륨 정리"
echo ""

echo "# 이미지 정리"
echo "docker-compose down --rmi all  # 이미지 포함 삭제"
echo "docker system prune -a         # 전체 정리"
echo ""

echo "# 환경 변수 디버깅"
echo "docker-compose config           # 설정 확인"
echo "docker-compose exec php-fpm env # 환경 변수 확인"
echo ""

# ===================================
# 5. 성능 최적화 팁
# ===================================

echo -e "${GREEN}📋 5. 성능 최적화 팁${NC}"
echo ""

echo "# OPcache 상태 확인"
echo "docker-compose exec php-fpm php -i | grep opcache"
echo ""

echo "# Redis 메모리 사용량 확인"
echo "docker-compose exec redis redis-cli -a \$REDIS_PASSWORD info memory"
echo ""

echo "# MySQL 성능 확인"
echo "docker-compose exec mysql mysql -u root -p -e 'SHOW PROCESSLIST;'"
echo ""

echo "# Nginx 액세스 로그 분석"
echo "docker-compose exec nginx tail -f /var/log/nginx/access.log"
echo ""

echo "# 컨테이너별 리소스 제한 설정 (docker-compose.yml에서)"
echo "# deploy:"
echo "#   resources:"
echo "#     limits:"
echo "#       memory: 512M"
echo "#       cpus: '0.5'"
echo ""

echo -e "${RED}⚠️ 주의사항:${NC}"
echo "  • 프로덕션 환경에서는 반드시 .env.production 사용"
echo "  • SSL 인증서는 도메인이 실제로 해당 서버를 가리킬 때만 발급 가능"
echo "  • 개발환경에서는 포트 충돌에 주의"
echo "  • 정기적으로 로그 파일 크기 확인 및 정리"
echo ""

echo -e "${GREEN}✅ 완료! 위 명령어들을 참고하여 환경에 맞게 실행하세요.${NC}"