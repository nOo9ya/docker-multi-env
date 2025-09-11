# Docker Multi-Environment 구축 단계

## 1. 기본 환경 설정

### 필수 환경 파일 생성
```bash
# 개발 환경 변수
cp .env.development.example .env.development

# 프로덕션 환경 변수
cp .env.production.example .env.production
```

### 기본 폴더 구조 확인
```
project-root/
├── .docker/          # Docker 설정 파일들
├── .scripts/          # 운영 스크립트
├── .configs/          # 추가 설정
├── .data/             # 데이터 저장소 (자동 생성)
├── .logs/             # 로그 파일 (자동 생성)
└── apps/              # 애플리케이션 코드 (별도 생성)
```

## 2. 단계별 서비스 시작

### 1단계: 핵심 인프라만 시작
```bash
# 데이터베이스, 캐시만 시작
docker-compose up -d mysql redis

# 상태 확인
docker-compose ps
```

### 2단계: 웹서버 추가
```bash
# Nginx 웹서버 추가
docker-compose up -d nginx

# 브라우저에서 확인: http://localhost
```

### 3단계: 백엔드 서비스 추가
```bash
# PHP/Python 서비스 추가
docker-compose up -d php-fpm python-apps

# 애플리케이션 접속 확인
```

### 4단계: 프론트엔드 추가 (선택)
```bash
# 프론트엔드 서비스 포함
docker-compose --profile frontend up -d
```

## 3. 개발/운영 환경별 실행

### 개발 환경
```bash
# 개발용 설정으로 시작
docker-compose -f docker-compose.yml -f docker-compose.dev.yml up -d

# 또는 Makefile 사용
make dev
```

### 프로덕션 환경
```bash
# SSL 인증서 포함 프로덕션 시작
docker-compose --profile ssl --profile watchtower up -d

# 또는 Makefile 사용
make prod
```

## 4. 일반적인 관리 명령어

### 서비스 상태 확인
```bash
# 모든 서비스 상태
docker-compose ps

# 로그 확인
docker-compose logs -f nginx
```

### 서비스 재시작
```bash
# 특정 서비스 재시작
docker-compose restart nginx

# 전체 재시작
docker-compose restart
```

### 서비스 중지
```bash
# 서비스 중지 (데이터 유지)
docker-compose down

# 완전 삭제 (데이터 포함 - 주의!)
docker-compose down -v
```

## 5. SSL 인증서 설정

### 초기 SSL 설정
```bash
# SSL 설정 스크립트 실행
./.scripts/ssl-setup.sh

# 수동 인증서 발급
docker-compose run --rm certbot certonly --webroot \
  --webroot-path=/var/www/certbot -d your-domain.com
```

## 6. 문제 해결

### 자주 발생하는 문제
1. **포트 충돌**: 다른 서비스가 80/443 포트 사용 중
2. **권한 문제**: 로그/데이터 폴더 권한 확인
3. **메모리 부족**: Docker Desktop 메모리 설정 확인

### 디버깅 명령어
```bash
# 컨테이너 내부 접속
docker-compose exec nginx bash
docker-compose exec php-fpm bash

# 실시간 로그 모니터링
docker-compose logs -f --tail=50
```

## 7. 백업 및 복원

### 데이터 백업
```bash
# 백업 스크립트 실행
./.scripts/backup.sh
```

### 데이터 복원
```bash
# 복원 스크립트 실행
./.scripts/restore.sh backup_file.tar.gz
```

---

이 단계별 가이드를 따라하면 Docker 다중 환경을 쉽게 구축할 수 있습니다!
