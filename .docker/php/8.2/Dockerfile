# ===================================
# PHP-FPM Dockerfile - 여러 Laravel 앱 지원
# ===================================

FROM php:8.2-fpm-alpine AS base

# 시스템 의존성 설치
RUN apk add --no-cache \
    bash \
    curl \
    git \
    zip \
    unzip \
    libpng-dev \
    libjpeg-turbo-dev \
    freetype-dev \
    libxml2-dev \
    libzip-dev \
    oniguruma-dev \
    mysql-client \
    supervisor \
    nginx

# PHP 확장 설치
RUN docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j$(nproc) \
        pdo \
        pdo_mysql \
        mysqli \
        gd \
        xml \
        zip \
        mbstring \
        bcmath \
        opcache \
        intl

# Redis 확장 설치
RUN pecl install redis \
    && docker-php-ext-enable redis

# Composer 설치
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# 작업 디렉토리 설정
WORKDIR /var/www

# ===================================
# 개발 스테이지
# ===================================
FROM base AS development

# Xdebug 설치 (개발용)
RUN pecl install xdebug \
    && docker-php-ext-enable xdebug

# 개발용 PHP 설정
COPY php.ini /usr/local/etc/php/php.ini
COPY php-fpm.conf /usr/local/etc/php-fpm.d/www.conf

# 개발용 스크립트
COPY entrypoint-dev.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 9000
CMD ["/entrypoint.sh"]

# ===================================
# 프로덕션 스테이지
# ===================================
FROM base AS production

# 프로덕션용 사용자 생성
RUN addgroup -g 1000 -S www && \
    adduser -u 1000 -S www -G www

# Laravel 앱들 복사 및 의존성 설치
COPY --chown=www:www /tmp/laravel9-api /var/www/laravel9-api
COPY --chown=www:www /tmp/laravel10-api /var/www/laravel10-api
COPY --chown=www:www /tmp/laravel10-webapp /var/www/laravel10-webapp

# 각 Laravel 앱의 의존성 설치 및 최적화
RUN cd /var/www/laravel9-api && \
    composer install --no-dev --optimize-autoloader --no-interaction && \
    php artisan config:cache && \
    php artisan route:cache && \
    php artisan view:cache && \
    chown -R www:www storage bootstrap/cache

RUN cd /var/www/laravel10-api && \
    composer install --no-dev --optimize-autoloader --no-interaction && \
    php artisan config:cache && \
    php artisan route:cache && \
    php artisan view:cache && \
    chown -R www:www storage bootstrap/cache

RUN cd /var/www/laravel10-webapp && \
    composer install --no-dev --optimize-autoloader --no-interaction && \
    php artisan config:cache && \
    php artisan route:cache && \
    php artisan view:cache && \
    chown -R www:www storage bootstrap/cache

# 권한 설정
RUN chown -R www:www /var/www && \
    find /var/www -type d -exec chmod 755 {} \; && \
    find /var/www -type f -exec chmod 644 {} \; && \
    chmod -R 775 /var/www/*/storage && \
    chmod -R 775 /var/www/*/bootstrap/cache

# 프로덕션용 PHP 설정
COPY php.ini /usr/local/etc/php/php.ini
COPY php-fpm.conf /usr/local/etc/php-fpm.d/www.conf
COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf

# 멀티 앱 지원 스크립트
COPY entrypoint-prod.sh /entrypoint.sh
COPY check-apps.sh /usr/local/bin/check-apps.sh
RUN chmod +x /entrypoint.sh /usr/local/bin/check-apps.sh

# 헬스체크 추가
COPY healthcheck.php /var/www/healthcheck.php
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD php /var/www/healthcheck.php

USER www
EXPOSE 9000

CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/supervisord.conf"]