# Docker Multi-Environment Project

다중 환경을 지원하는 Docker 기반 웹 애플리케이션 인프라 프로젝트입니다.

## 📁 프로젝트 구조

```
project-root/
├── 🐳 Docker 관련 파일
│   ├── docker-compose.yml                    # 메인 compose 파일
│   ├── docker-compose.dev.yml                # 개발환경 오버라이드
│   ├── .env.development                      # 개발환경 변수
│   └── .env.production                       # 프로덕션환경 변수
│
├── 📋 프로젝트 관리 파일
│   ├── README.md                             # 프로젝트 설명서
│   ├── .gitignore                            # Git 무시 파일
│   └── Makefile                              # 편의 명령어
│
├── 🐳 Docker 설정 파일들
│   └── .docker/
│       ├── nginx/                            # Nginx 웹서버 설정
│       │   ├── Dockerfile                    # Nginx Dockerfile
│       │   ├── nginx.conf                    # 메인 Nginx 설정
│       │   ├── conf.d/                       # Nginx 설정 디렉토리
│       │   │   ├── default.conf              # 기본 설정
│       │   │   ├── ssl.conf                  # SSL 설정
│       │   │   └── gzip.conf                 # 압축 설정
│       │   ├── sites-available/              # 사이트 설정 파일들
│       │   └── sites-enabled/                # 활성화된 사이트 (심링크)
│       │
│       ├── php/                              # PHP 런타임 설정
│       │   ├── 8.2/                          # PHP 8.2 버전
│       │   └── 8.3/                          # PHP 8.3 버전
│       │       ├── Dockerfile                # PHP 8.3 FPM Dockerfile
│       │       ├── php-prod.ini              # 프로덕션 PHP 설정
│       │       ├── php-dev.ini               # 개발용 PHP 설정
│       │       ├── php-fpm-prod.conf         # 프로덕션 PHP-FPM 설정
│       │       ├── php-fpm-dev.conf          # 개발용 PHP-FPM 설정
│       │       ├── xdebug.ini                # Xdebug 설정
│       │       ├── supervisord.conf          # Supervisor 설정
│       │       ├── entrypoint-prod.sh        # 프로덕션 진입점
│       │       ├── entrypoint-dev.sh         # 개발용 진입점
│       │       ├── setup-permissions.sh      # 권한 설정 스크립트
│       │       └── check-laravel-apps.sh     # Laravel 앱 헬스체크
│       │
│       ├── python/                           # Python 런타임 설정
│       │   └── 3.11/                         # Python 3.11 버전
│       │       ├── Dockerfile                # Python 통합 Dockerfile
│       │       ├── uwsgi.ini                 # uWSGI Emperor 설정
│       │       ├── supervisord.conf          # Supervisor 설정
│       │       ├── entrypoint-prod.sh        # 프로덕션 진입점
│       │       ├── entrypoint-dev.sh         # 개발용 진입점
│       │       └── vassals/                  # uWSGI 개별 앱 설정
│       │           ├── python1.example.com.ini    # Django 설정
│       │           ├── python2.example.com.ini    # Flask 설정
│       │           └── python3.example.com.ini    # FastAPI 설정
│       │
│       ├── nodejs/                           # Node.js 런타임 설정
│       │   ├── nuxt/                         # Nuxt.js 설정
│       │   │   └── 3.8/
│       │   │       ├── Dockerfile            # Nuxt.js Dockerfile
│       │   │       └── entrypoint.sh         # 진입점 스크립트
│       │   └── next/                         # Next.js 설정
│       │       └── 14/
│       │           ├── Dockerfile            # Next.js Dockerfile
│       │           └── entrypoint.sh         # 진입점 스크립트
│       │
│       ├── mariadb/                          # MariaDB 데이터베이스 설정
│       │   ├── Dockerfile                    # MariaDB Dockerfile
│       │   └── init/                         # 초기화 스크립트
│       │
│       └── certbot/                          # SSL 인증서 관리
│           ├── Dockerfile                    # Certbot Dockerfile
│           ├── renewal-hooks/                # 갱신 후 스크립트
│           └── scripts/                      # SSL 관리 스크립트
│
├── 💾 데이터 저장소 (런타임 생성, .gitignore에 포함)
│   └── .data/
│       ├── mariadb/                          # MariaDB 데이터
│       ├── redis/                            # Redis 데이터
│       ├── ssl/                              # SSL 인증서
│       │   ├── live/
│       │   ├── archive/
│       │   └── renewal/
│       └── certbot/                          # Certbot 데이터
│           ├── www/                          # Let's Encrypt 챌린지
│           └── logs/                         # Certbot 로그
│
├── 📊 로그 파일 (런타임 생성, .gitignore에 포함)
│   └── .logs/
│       ├── nginx/                            # Nginx 로그
│       ├── php/                              # PHP 로그
│       ├── python/                           # Python 로그
│       └── certbot/                          # Certbot 로그
│
├── 🛠️ 운영 스크립트
│   └── .scripts/
│       ├── docker-commands.sh                # Docker 관리 스크립트
│       ├── update-service.sh                 # 서비스 업데이트 스크립트
│       ├── backup.sh                         # 백업 스크립트
│       ├── restore.sh                        # 복원 스크립트
│       ├── ssl-setup.sh                      # SSL 설정 스크립트
│       ├── monitoring.sh                     # 모니터링 스크립트
│       └── deploy.sh                         # 배포 스크립트
│
└── 📝 설정 파일
    └── .configs/                             # 추가 설정 파일들
        ├── ssl/                              # SSL 관련 설정
        │   ├── ssl-params.conf               # SSL 파라미터
        │   └── options-ssl-nginx.conf        # SSL 옵션
        ├── monitoring/                       # 모니터링 설정
        │   └── prometheus.yml                # Prometheus 설정
        └── backup/                           # 백업 설정
            └── backup-config.yml             # 백업 설정
```

## 🚀 지원하는 서비스

### 백엔드 서비스
- **PHP/Laravel**: Laravel 9, Laravel 10 (API & 웹앱)
- **Python**: Django, Flask, FastAPI
- **데이터베이스**: MariaDB 10.6
- **캐시**: Redis 7

### 프론트엔드 서비스
- **Nuxt.js 3.8**: 메인 프론트엔드 애플리케이션
- **Next.js 14**: 대시보드 및 추가 서비스들

### 인프라 서비스
- **Nginx**: 리버스 프록시 및 웹서버
- **Certbot**: Let's Encrypt SSL 인증서 자동 관리
- **Watchtower**: 컨테이너 자동 업데이트

## ⚙️ 환경 설정

### 필수 파일
프로젝트를 실행하기 전에 다음 환경 변수 파일들을 설정해야 합니다:

- `.env.development` - 개발환경 변수
- `.env.production` - 프로덕션환경 변수

### 환경 변수 예시
```bash
# 메인 도메인
MAIN_DOMAIN=example.com

# 데이터베이스 설정
MYSQL_ROOT_PASSWORD=secure_root_password
MYSQL_USER=app_user
MYSQL_PASSWORD=secure_password

# Redis 설정
REDIS_PASSWORD=secure_redis_password

# SSL 설정
SSL_EMAIL=admin@example.com
SSL_DOMAINS=example.com,api1.example.com,api2.example.com

# 버전 설정
NGINX_VERSION=v1.0
PHP_VERSION=v8.3
PYTHON_VERSION=v3.11
MARIADB_VERSION=v10.6
```

## 🔧 서비스 시작 방법

### 1. 기본 인프라 서비스 시작 (권장)
```bash
# 핵심 서비스만 시작 (Nginx, PHP, Python, DB, Redis)
docker-compose up -d nginx php-fpm python-apps mysql redis

# 상태 확인
docker-compose ps
```

### 2. 개발 환경 시작
```bash
# 개발 환경 오버라이드 적용
docker-compose -f docker-compose.yml -f docker-compose.dev.yml up -d

# 또는 Makefile 사용 (있는 경우)
make dev
```

### 3. 프로덕션 환경 시작
```bash
# SSL 인증서 및 자동 업데이트 포함
docker-compose --profile ssl --profile watchtower up -d

# 또는 Makefile 사용 (있는 경우)
make prod
```

### 4. 프론트엔드 서비스 포함 시작
```bash
# apps 디렉토리 생성 후 프론트엔드 서비스 포함
docker-compose --profile frontend up -d

# 모든 서비스 포함
docker-compose --profile ssl --profile watchtower --profile frontend up -d
```

### 5. 선택적 서비스 시작
```bash
# 특정 서비스만 시작
docker-compose up -d nginx mysql redis

# 서비스 추가
docker-compose up -d php-fpm

# 개별 서비스 재시작
docker-compose restart nginx
```

### SSL 인증서 초기 설정
```bash
# SSL 인증서 초기 발급 (프로덕션 환경)
./.scripts/ssl-setup.sh

# 또는 Certbot 수동 실행
docker-compose run --rm certbot certonly --webroot --webroot-path=/var/www/certbot -d your-domain.com
```

### 서비스 상태 확인 및 관리
```bash
# 모든 서비스 상태 확인
docker-compose ps

# 서비스 로그 확인
docker-compose logs -f nginx
docker-compose logs -f php-fpm
docker-compose logs --tail=100 mysql

# 컨테이너 접속
docker-compose exec nginx bash
docker-compose exec php-fpm bash
docker-compose exec mysql mysql -u root -p

# 서비스 중지
docker-compose down

# 볼륨 포함 완전 삭제 (주의!)
docker-compose down -v
```

### 개발 시 유용한 명령어
```bash
# 특정 서비스 재빌드
docker-compose build nginx
docker-compose up -d --no-deps nginx

# 실시간 로그 모니터링
docker-compose logs -f --tail=50

# 컨테이너 내부에서 명령 실행
docker-compose exec php-fpm php artisan migrate
docker-compose exec python-apps python manage.py migrate
```

## 📝 주요 특징

### 🏗️ 아키텍처
- **마이크로서비스 아키텍처**: 각 애플리케이션이 독립적으로 실행
- **공유 인프라**: 데이터베이스, 캐시, 웹서버 공유
- **환경별 설정**: 개발/프로덕션 환경 분리
- **멀티스테이지 빌드**: Docker 이미지 최적화

### 🔒 보안
- **SSL/TLS**: Let's Encrypt 자동 인증서 관리
- **네트워크 분리**: 애플리케이션과 데이터베이스 네트워크 분리
- **권한 관리**: 컨테이너별 최소 권한 원칙
- **Non-root 사용자**: 모든 서비스에서 보안 강화

### 📊 모니터링
- **헬스체크**: 모든 서비스에 헬스체크 구현
- **로그 관리**: 중앙화된 로그 관리
- **자동 업데이트**: Watchtower를 통한 컨테이너 자동 업데이트
- **성능 최적화**: 캐싱, 압축 등 최적화 적용

### 🚀 DevOps
- **자동화**: 스크립트를 통한 편의 명령어
- **백업/복원**: 자동 백업 및 복원 스크립트
- **모니터링**: 시스템 상태 모니터링 스크립트
- **CI/CD 준비**: 컨테이너 기반 배포 파이프라인

## 📚 디렉토리별 상세 설명

### `.docker/` - Docker 설정
각 서비스별 Dockerfile과 설정 파일들이 버전별로 구성되어 있습니다.

### `.scripts/` - 운영 스크립트
- `docker-commands.sh`: Docker 관련 편의 명령어
- `backup.sh`: 데이터베이스 및 파일 백업
- `ssl-setup.sh`: SSL 인증서 초기 설정
- `monitoring.sh`: 시스템 모니터링

### `.configs/` - 추가 설정
- SSL 파라미터 설정
- 모니터링 설정
- 백업 설정

## 🤝 기여하기

1. 이 저장소를 포크합니다
2. 새로운 기능 브랜치를 생성합니다 (`git checkout -b feature/amazing-feature`)
3. 변경사항을 커밋합니다 (`git commit -m 'Add some amazing feature'`)
4. 브랜치에 푸시합니다 (`git push origin feature/amazing-feature`)
5. Pull Request를 생성합니다

## 📄 라이센스

이 프로젝트는 MIT 라이센스 하에 배포됩니다. 자세한 내용은 `LICENSE` 파일을 참조하세요.

## 🆘 지원

문제가 발생하거나 질문이 있으시면 이슈를 생성해 주세요.