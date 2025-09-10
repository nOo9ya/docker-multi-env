# Multi-stage Nginx Dockerfile with security optimizations
ARG NGINX_VERSION=1.25-alpine
ARG BUILD_DATE
ARG VCS_REF

# Build stage - for custom configurations and modules
FROM nginx:${NGINX_VERSION} as builder

# Install build dependencies
RUN apk add --no-cache \
    gcc \
    libc-dev \
    make \
    openssl-dev \
    pcre-dev \
    zlib-dev \
    linux-headers \
    curl \
    gnupg \
    libxslt-dev \
    gd-dev \
    geoip-dev

# Production stage
FROM nginx:${NGINX_VERSION} as production

# Labels for metadata
LABEL maintainer="DevOps Team" \
      description="Optimized Nginx with security enhancements" \
      version="1.0" \
      build-date=${BUILD_DATE} \
      vcs-ref=${VCS_REF}

# Install runtime dependencies and security tools
RUN apk add --no-cache \
    curl \
    ca-certificates \
    tzdata \
    tini \
    shadow \
    && rm -rf /var/cache/apk/*

# Create non-root user
RUN addgroup -g 1001 -S nginx-app \
    && adduser -u 1001 -S nginx-app -G nginx-app

# Create necessary directories with proper permissions
RUN mkdir -p \
    /var/cache/nginx \
    /var/log/nginx \
    /etc/nginx/conf.d \
    /etc/nginx/sites-available \
    /etc/nginx/sites-enabled \
    /etc/nginx/ssl \
    /usr/share/nginx/html \
    /etc/ssl/certs/nginx \
    && chown -R nginx-app:nginx-app \
        /var/cache/nginx \
        /var/log/nginx \
        /etc/nginx/conf.d \
        /etc/nginx/ssl \
        /usr/share/nginx/html \
    && chmod 755 \
        /var/cache/nginx \
        /var/log/nginx \
        /etc/nginx/conf.d \
        /etc/nginx/ssl \
        /usr/share/nginx/html

# Copy custom configuration files (if they exist)
COPY --chown=nginx-app:nginx-app nginx.conf /etc/nginx/nginx.conf 2>/dev/null || echo "nginx.conf not found, using default"
COPY --chown=nginx-app:nginx-app conf.d/ /etc/nginx/conf.d/ 2>/dev/null || echo "conf.d directory not found"
COPY --chown=nginx-app:nginx-app sites-available/ /etc/nginx/sites-available/ 2>/dev/null || echo "sites-available directory not found"
COPY --chown=nginx-app:nginx-app ssl/ /etc/nginx/ssl/ 2>/dev/null || echo "ssl directory not found"

# Copy static files if any
COPY --chown=nginx-app:nginx-app html/ /usr/share/nginx/html/ 2>/dev/null || echo "html directory not found"

# Generate DH parameters if they don't exist (for SSL security)
RUN if [ -f /etc/nginx/ssl/generate-dhparam.sh ]; then \
        chmod +x /etc/nginx/ssl/generate-dhparam.sh && \
        /etc/nginx/ssl/generate-dhparam.sh; \
    fi

# Create PID directory and set permissions
RUN mkdir -p /var/run/nginx \
    && chown nginx-app:nginx-app /var/run/nginx \
    && chmod 755 /var/run/nginx

# Create nginx.conf for non-root operation
RUN sed -i 's/listen       80;/listen       8080;/' /etc/nginx/conf.d/default.conf && \
    sed -i '/user  nginx;/d' /etc/nginx/nginx.conf && \
    sed -i 's,/var/run/nginx.pid,/var/run/nginx/nginx.pid,' /etc/nginx/nginx.conf && \
    sed -i "/^http {/a\    proxy_temp_path /tmp/proxy_temp;\n    client_body_temp_path /tmp/client_temp;\n    fastcgi_temp_path /tmp/fastcgi_temp;\n    uwsgi_temp_path /tmp/uwsgi_temp;\n    scgi_temp_path /tmp/scgi_temp;" /etc/nginx/nginx.conf

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8080/health || curl -f http://localhost:8080/ || exit 1

# Expose port (non-privileged)
EXPOSE 8080

# Switch to non-root user
USER nginx-app

# Use tini as init system
ENTRYPOINT ["/sbin/tini", "--"]

# Start nginx
CMD ["nginx", "-g", "daemon off;"]

# Development stage - with additional debugging tools
FROM production as development

USER root

# Install development tools
RUN apk add --no-cache \
    vim \
    less \
    htop \
    strace \
    tcpdump \
    net-tools \
    && rm -rf /var/cache/apk/*

# Install nginx modules for development
RUN apk add --no-cache nginx-mod-http-headers-more

USER nginx-app

# Override for development
CMD ["nginx", "-g", "daemon off; error_log /var/log/nginx/error.log debug;"]