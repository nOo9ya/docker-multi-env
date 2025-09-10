# Multi-stage PHP 8.3 Dockerfile with security optimizations
ARG PHP_VERSION=8.3-fpm-alpine
ARG BUILD_DATE
ARG VCS_REF

# Composer stage - for dependency management
FROM composer:2 as composer

# Node.js stage - for asset compilation
FROM node:18-alpine as node

WORKDIR /app
# Copy package files for caching
COPY package*.json ./
RUN npm ci --only=production && npm cache clean --force

# PHP Extensions Builder stage
FROM php:${PHP_VERSION} as php-extensions

# Install build dependencies
RUN apk add --no-cache --virtual .build-deps \
    $PHPIZE_DEPS \
    freetype-dev \
    libjpeg-turbo-dev \
    libpng-dev \
    libwebp-dev \
    libxpm-dev \
    libzip-dev \
    icu-dev \
    postgresql-dev \
    libxml2-dev \
    oniguruma-dev \
    autoconf \
    g++ \
    make \
    linux-headers

# Install PHP extensions
RUN docker-php-ext-configure gd \
        --with-freetype \
        --with-jpeg \
        --with-webp \
        --with-xpm \
    && docker-php-ext-install -j$(nproc) \
        gd \
        zip \
        intl \
        pdo \
        pdo_mysql \
        pdo_pgsql \
        mysqli \
        opcache \
        exif \
        bcmath \
        soap \
        sockets \
        pcntl \
        mbstring \
        xml \
        xmlwriter \
        simplexml

# Install Redis extension
RUN pecl install redis \
    && docker-php-ext-enable redis

# Install APCu extension
RUN pecl install apcu \
    && docker-php-ext-enable apcu

# Production stage
FROM php:${PHP_VERSION} as production

# Labels for metadata
LABEL maintainer="DevOps Team" \
      description="Optimized PHP 8.3 FPM with security enhancements" \
      version="1.0" \
      build-date=${BUILD_DATE} \
      vcs-ref=${VCS_REF}

# Install runtime dependencies
RUN apk add --no-cache \
    freetype \
    libjpeg-turbo \
    libpng \
    libwebp \
    libxpm \
    libzip \
    icu \
    postgresql-libs \
    libxml2 \
    oniguruma \
    curl \
    ca-certificates \
    tzdata \
    tini \
    shadow \
    dcron \
    supervisor \
    && rm -rf /var/cache/apk/*

# Copy PHP extensions from builder
COPY --from=php-extensions /usr/local/lib/php/extensions/ /usr/local/lib/php/extensions/
COPY --from=php-extensions /usr/local/etc/php/conf.d/ /usr/local/etc/php/conf.d/

# Create non-root user
RUN addgroup -g 1000 -S php-app \
    && adduser -u 1000 -S php-app -G php-app -s /bin/sh

# Create necessary directories
RUN mkdir -p \
    /var/www/html \
    /var/log/php \
    /var/run/php \
    /tmp/php/sessions \
    && chown -R php-app:php-app \
        /var/www/html \
        /var/log/php \
        /var/run/php \
        /tmp/php \
    && chmod 755 \
        /var/www/html \
        /var/log/php \
        /var/run/php \
        /tmp/php

# Copy Composer from official image
COPY --from=composer /usr/bin/composer /usr/bin/composer

# Copy Node.js if needed (optional)
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/bin/npm /usr/local/bin/npm

# Copy PHP configuration files
COPY php.ini /usr/local/etc/php/php.ini
COPY php-fpm.conf /usr/local/etc/php-fpm.conf
COPY www.conf /usr/local/etc/php-fpm.d/www.conf

# Copy supervisor configuration
COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf

# Set working directory
WORKDIR /var/www/html

# Copy application files
COPY --chown=php-app:php-app . .

# Install Composer dependencies
RUN composer install --no-dev --optimize-autoloader --no-interaction --no-progress

# Set proper permissions
RUN chown -R php-app:php-app /var/www/html \
    && chmod -R 755 /var/www/html \
    && chmod -R 775 storage bootstrap/cache 2>/dev/null || true

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD php -v || exit 1

# Expose port
EXPOSE 9000

# Switch to non-root user
USER php-app

# Use tini as init system
ENTRYPOINT ["/sbin/tini", "--"]

# Start PHP-FPM
CMD ["php-fpm", "--nodaemonize"]

# Development stage
FROM production as development

USER root

# Install Xdebug and development tools
RUN apk add --no-cache --virtual .dev-deps \
    $PHPIZE_DEPS \
    && pecl install xdebug \
    && docker-php-ext-enable xdebug \
    && apk del .dev-deps

# Install additional development tools
RUN apk add --no-cache \
    vim \
    less \
    htop \
    strace \
    git \
    && rm -rf /var/cache/apk/*

# Copy Xdebug configuration
COPY xdebug.ini /usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini

# Install Composer with dev dependencies
RUN composer install --optimize-autoloader --no-interaction --no-progress

USER php-app

# Laravel/Symfony specific stage
FROM production as laravel

USER root

# Install Laravel specific dependencies
RUN apk add --no-cache \
    nginx \
    && rm -rf /var/cache/apk/*

# Copy Laravel specific configurations
COPY laravel-nginx.conf /etc/nginx/http.d/default.conf
COPY laravel-supervisor.conf /etc/supervisor/conf.d/laravel.conf

# Create Laravel specific directories
RUN mkdir -p /var/www/html/storage/logs \
    && mkdir -p /var/www/html/storage/framework/cache \
    && mkdir -p /var/www/html/storage/framework/sessions \
    && mkdir -p /var/www/html/storage/framework/views \
    && chown -R php-app:php-app /var/www/html/storage \
    && chmod -R 775 /var/www/html/storage

USER php-app

# Laravel optimization
RUN php artisan config:cache 2>/dev/null || true \
    && php artisan route:cache 2>/dev/null || true \
    && php artisan view:cache 2>/dev/null || true

# Start supervisor for Laravel
CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/laravel.conf"]