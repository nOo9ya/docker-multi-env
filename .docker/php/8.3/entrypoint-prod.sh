#!/bin/bash
set -e

echo "🚀 Starting PHP-FPM server for multiple Laravel apps..."

# 환경 변수 검증
required_vars=(
    "LARAVEL9_DB_NAME"
    "LARAVEL10_API_DB_NAME" 
    "LARAVEL10_WEB_DB_NAME"
    "MYSQL_USER"
    "MYSQL_PASSWORD"
    "REDIS_PASSWORD"
)

for var in "${required_vars[@]}"; do
    if [ -z "${!var}" ]; then
        echo "❌ Error: Required environment variable $var is not set"
        exit 1
    fi
done

# 각 Laravel 앱의 .env 파일 생성
echo "📝 Generating .env files for Laravel apps..."

# Laravel 9 API .env
cat > /var/www/laravel9-api/.env <<EOF
APP_NAME="Laravel 9 API"
APP_ENV=production
APP_KEY=${LARAVEL9_APP_KEY}
APP_DEBUG=false
APP_URL=${LARAVEL9_APP_URL}

DB_CONNECTION=mysql
DB_HOST=mysql
DB_PORT=3306
DB_DATABASE=${LARAVEL9_DB_NAME}
DB_USERNAME=${MYSQL_USER}
DB_PASSWORD=${MYSQL_PASSWORD}

CACHE_DRIVER=redis
SESSION_DRIVER=redis
QUEUE_CONNECTION=redis

REDIS_HOST=redis
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_PORT=6379
REDIS_DB=0

SANCTUM_STATEFUL_DOMAINS=${LARAVEL9_APP_URL}
EOF

# Laravel 10 API .env
cat > /var/www/laravel10-api/.env <<EOF
APP_NAME="Laravel 10 API"
APP_ENV=production
APP_KEY=${LARAVEL10_API_APP_KEY}
APP_DEBUG=false
APP_URL=${LARAVEL10_API_APP_URL}

DB_CONNECTION=mysql
DB_HOST=mysql
DB_PORT=3306
DB_DATABASE=${LARAVEL10_API_DB_NAME}
DB_USERNAME=${MYSQL_USER}
DB_PASSWORD=${MYSQL_PASSWORD}

CACHE_DRIVER=redis
SESSION_DRIVER=redis
QUEUE_CONNECTION=redis

REDIS_HOST=redis
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_PORT=6379
REDIS_DB=1

SANCTUM_STATEFUL_DOMAINS=${LARAVEL10_API_APP_URL}
EOF

# Laravel 10 웹앱 .env
cat > /var/www/laravel10-webapp/.env <<EOF
APP_NAME="Laravel 10 WebApp"
APP_ENV=production
APP_KEY=${LARAVEL10_WEB_APP_KEY}
APP_DEBUG=false
APP_URL=${LARAVEL10_WEB_APP_URL}

DB_CONNECTION=mysql
DB_HOST=mariadb
DB_PORT=3306
DB_DATABASE=${LARAVEL10_WEB_DB_NAME}
DB_USERNAME=${MYSQL_USER}
DB_PASSWORD=${MYSQL_PASSWORD}

CACHE_DRIVER=redis
SESSION_DRIVER=database
QUEUE_CONNECTION=redis

REDIS_HOST=redis
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_PORT=6379
REDIS_DB=2

SESSION_DOMAIN=.${MAIN_DOMAIN}
SESSION_SECURE_COOKIE=true
SESSION_SAME_SITE_COOKIE=lax
EOF

# 데이터베이스 연결 대기
echo "⏳ Waiting for database connection..."
until php -r "
\$pdo = new PDO('mysql:host=mysql;port=3306', '${MYSQL_USER}', '${MYSQL_PASSWORD}');
echo 'Database connected successfully\n';
" 2>/dev/null; do
    echo "Waiting for database..."
    sleep 2
done

# 각 Laravel 앱 마이그레이션 실행
echo "🗄️ Running database migrations..."

cd /var/www/laravel9-api && php artisan migrate --force
cd /var/www/laravel10-api && php artisan migrate --force  
cd /var/www/laravel10-webapp && php artisan migrate --force

# 권한 재설정
echo "🔐 Setting final permissions..."
chown -R www:www /var/www
find /var/www -name "storage" -type d -exec chmod -R 775 {} \;
find /var/www -name "bootstrap/cache" -type d -exec chmod -R 775 {} \;

echo "✅ PHP-FPM server ready for multiple Laravel apps!"

# Supervisord 시작
exec "$@"