# ===================================
# Next.js 14 \T @ §Lt¿ Dockerfile
# Security optimizations and best practices
# ===================================

ARG NODE_VERSION=20-alpine
ARG BUILD_DATE
ARG VCS_REF

# †t§ Node.js t¯¿
FROM node:${NODE_VERSION} AS base

# Labels for metadata
LABEL maintainer="DevOps Team" \
      description="Optimized Next.js 14 with security enhancements" \
      version="1.0" \
      build-date=${BUILD_DATE} \
      vcs-ref=${VCS_REF}

# Install security updates and essential packages
RUN apk add --no-cache \
    libc6-compat \
    ca-certificates \
    tini \
    && rm -rf /var/cache/apk/*

WORKDIR /app

# ===================================
# Xt1 $X §Lt¿
# ===================================
FROM base AS dependencies

# Copy package files for better caching
COPY package.json yarn.lock* package-lock.json* pnpm-lock.yaml* ./

# Install dependencies based on lockfile
RUN \
  if [ -f yarn.lock ]; then \
    yarn --frozen-lockfile --network-timeout 1000000; \
  elif [ -f package-lock.json ]; then \
    npm ci --only=production --omit=dev; \
  elif [ -f pnpm-lock.yaml ]; then \
    npm install -g pnpm && pnpm i --frozen-lockfile --prod; \
  else \
    echo "No lockfile found. Please add package-lock.json, yarn.lock, or pnpm-lock.yaml" && exit 1; \
  fi

# ===================================
#  XΩ
# ===================================
FROM base AS development

# Copy dependencies
COPY --from=dependencies /app/node_modules ./node_modules
COPY . .

# Install development dependencies
RUN \
  if [ -f yarn.lock ]; then \
    yarn --frozen-lockfile; \
  elif [ -f package-lock.json ]; then \
    npm ci; \
  elif [ -f pnpm-lock.yaml ]; then \
    npm install -g pnpm && pnpm i --frozen-lockfile; \
  fi

EXPOSE 3000

ENV NODE_ENV=development
ENV NEXT_TELEMETRY_DISABLED=1

CMD ["npm", "run", "dev"]

# ===================================
# L‹ §Lt¿
# ===================================
FROM base AS builder

# Copy dependencies from dependencies stage
COPY --from=dependencies /app/node_modules ./node_modules
COPY . .

# Set environment for build
ARG NODE_ENV=production
ENV NODE_ENV=$NODE_ENV
ENV NEXT_TELEMETRY_DISABLED=1

# Build the application
RUN npm run build

# ===================================
# \UX XΩ
# ===================================
FROM node:${NODE_VERSION} AS production

# Install security updates and runtime dependencies
RUN apk add --no-cache \
    ca-certificates \
    tini \
    curl \
    && rm -rf /var/cache/apk/*

# ÙH $: Dπå ¨©ê ›1
RUN addgroup --system --gid 1001 nodejs \
    && adduser --system --uid 1001 nextjs --ingroup nodejs

WORKDIR /app

# Set environment variables
ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

# Copy necessary files from builder (minimal surface area)
COPY --from=builder --chown=nextjs:nodejs /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

# Create necessary directories
RUN mkdir -p .next/cache \
    && chown nextjs:nodejs .next/cache

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:3000/health || curl -f http://localhost:3000/ || exit 1

# Use tini as init system for signal handling
ENTRYPOINT ["/sbin/tini", "--"]

# Switch to non-root user
USER nextjs

EXPOSE 3000

ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

CMD ["node", "server.js"]

# ===================================
# Static Export §Lt¿ ( ›)
# ===================================
FROM nginx:alpine AS static

# Install security updates
RUN apk add --no-cache \
    ca-certificates \
    tini \
    && rm -rf /var/cache/apk/*

# Copy static files from builder
COPY --from=builder /app/out /usr/share/nginx/html

# Copy custom nginx config
COPY nginx.conf /etc/nginx/nginx.conf

# Create non-root user for nginx
RUN addgroup -g 1001 -S nginx-app \
    && adduser -u 1001 -S nginx-app -G nginx-app

# Set proper permissions
RUN chown -R nginx-app:nginx-app /usr/share/nginx/html \
    && chown -R nginx-app:nginx-app /var/cache/nginx \
    && chown -R nginx-app:nginx-app /var/log/nginx \
    && chown nginx-app:nginx-app /var/run

# Health check for static version
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8080/ || exit 1

# Use tini as init system
ENTRYPOINT ["/sbin/tini", "--"]

USER nginx-app

EXPOSE 8080

CMD ["nginx", "-g", "daemon off;"]