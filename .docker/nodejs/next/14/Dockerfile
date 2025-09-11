# ===================================
# Next.js 14 Multi-Stage Production Dockerfile
# Security optimizations and best practices
# ===================================

ARG NODE_VERSION=20-alpine
ARG BUILD_DATE
ARG VCS_REF

# ===================================
# Base Stage - Common configurations
# ===================================
FROM node:${NODE_VERSION} AS base

# Labels for metadata and compliance
LABEL maintainer="DevOps Team <devops@company.com>" \
      description="Optimized Next.js 14 with security enhancements" \
      version="1.0" \
      build-date=${BUILD_DATE} \
      vcs-ref=${VCS_REF} \
      org.opencontainers.image.source="https://github.com/company/docker-multi-env" \
      org.opencontainers.image.documentation="https://github.com/company/docker-multi-env/blob/main/README.md" \
      org.opencontainers.image.licenses="MIT"

# Install security updates and essential packages
RUN apk add --no-cache \
    libc6-compat \
    ca-certificates \
    tini \
    curl \
    dumb-init \
    && apk upgrade --no-cache \
    && rm -rf /var/cache/apk/* \
    && mkdir -p /app

WORKDIR /app

# Create non-root user for security
RUN addgroup --system --gid 1001 nodejs \
    && adduser --system --uid 1001 nextjs --ingroup nodejs

# ===================================
# Dependencies Stage - Package installation
# ===================================
FROM base AS dependencies

# Copy package files for optimal caching
COPY --chown=nextjs:nodejs package*.json yarn.lock* pnpm-lock.yaml* ./

# Install dependencies based on available lockfile
RUN set -eux; \
    if [ -f yarn.lock ]; then \
        yarn --frozen-lockfile --network-timeout 100000 --production=false; \
        yarn cache clean; \
    elif [ -f pnpm-lock.yaml ]; then \
        corepack enable pnpm; \
        pnpm i --frozen-lockfile --prod=false; \
        pnpm store prune; \
    elif [ -f package-lock.json ]; then \
        npm ci --include=dev --prefer-offline --no-audit --no-fund; \
        npm cache clean --force; \
    else \
        echo "No lockfile found. Please add package-lock.json, yarn.lock, or pnpm-lock.yaml" >&2; \
        exit 1; \
    fi

# ===================================
# Development Stage - Development environment
# ===================================
FROM dependencies AS development

# Copy all source files
COPY --chown=nextjs:nodejs . .

# Set development environment variables
ENV NODE_ENV=development \
    NEXT_TELEMETRY_DISABLED=1 \
    PORT=3000

EXPOSE 3000

USER nextjs

# Use entrypoint for better signal handling
ENTRYPOINT ["/usr/bin/dumb-init", "--"]
CMD ["npm", "run", "dev"]

# ===================================
# Builder Stage - Application build
# ===================================
FROM dependencies AS builder

# Copy source code
COPY --chown=nextjs:nodejs . .

# Set build environment
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1

USER nextjs

# Build the application with optimal settings
RUN set -eux; \
    if [ -f yarn.lock ]; then \
        yarn build; \
    elif [ -f pnpm-lock.yaml ]; then \
        corepack enable pnpm; \
        pnpm build; \
    else \
        npm run build; \
    fi

# ===================================
# Production Stage - Optimized runtime
# ===================================
FROM node:${NODE_VERSION} AS production

# Install security updates and runtime dependencies only
RUN apk add --no-cache \
    ca-certificates \
    tini \
    curl \
    dumb-init \
    && apk upgrade --no-cache \
    && rm -rf /var/cache/apk/*

# Create secure non-root user
RUN addgroup --system --gid 1001 nodejs \
    && adduser --system --uid 1001 nextjs --ingroup nodejs

WORKDIR /app

# Set production environment variables
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    PORT=3000 \
    HOSTNAME="0.0.0.0"

# Copy built application from builder stage (minimal surface area)
COPY --from=builder --chown=nextjs:nodejs /app/public ./public

# Copy Next.js build output
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

# Ensure proper permissions and create cache directory
RUN mkdir -p .next/cache && \
    chown -R nextjs:nodejs .next/cache && \
    chmod -R 755 .next/cache

# Health check with multiple fallback endpoints
HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 \
    CMD curl -f http://localhost:${PORT}/api/health || \
        curl -f http://localhost:${PORT}/_next/static || \
        curl -f http://localhost:${PORT}/ || exit 1

# Switch to non-root user
USER nextjs

EXPOSE 3000

# Use tini as init system for proper signal handling
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["node", "server.js"]

# ===================================
# Static Export Stage - Nginx static files
# ===================================
FROM nginx:alpine AS static

# Install security updates
RUN apk add --no-cache \
    ca-certificates \
    tini \
    && apk upgrade --no-cache \
    && rm -rf /var/cache/apk/*

# Copy static export from builder
COPY --from=builder /app/out /usr/share/nginx/html

# Copy nginx configuration
COPY --chown=nginx:nginx .docker/nginx/next-static.conf /etc/nginx/nginx.conf

# Create non-root user for nginx
RUN addgroup -g 1001 -S nginx-static && \
    adduser -u 1001 -S nginx-static -G nginx-static -s /bin/sh

# Set proper ownership and permissions
RUN chown -R nginx-static:nginx-static /usr/share/nginx/html && \
    chown -R nginx-static:nginx-static /var/cache/nginx && \
    chown -R nginx-static:nginx-static /var/log/nginx && \
    chown -R nginx-static:nginx-static /etc/nginx && \
    chmod -R 755 /usr/share/nginx/html

# Health check for static version
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8080/health.html || \
        curl -f http://localhost:8080/ || exit 1

# Use tini as init system
ENTRYPOINT ["/sbin/tini", "--"]

USER nginx-static

EXPOSE 8080

CMD ["nginx", "-g", "daemon off;"]