# ===================================
# Nuxt.js 최적화 멀티 스테이지 Dockerfile
# Security optimizations and best practices
# ===================================

ARG NODE_VERSION=18-alpine
ARG BUILD_DATE
ARG VCS_REF

# 베이스 Node.js 이미지
FROM node:${NODE_VERSION} AS base

# Labels for metadata
LABEL maintainer="DevOps Team" \
      description="Optimized Nuxt.js 3.8 with security enhancements" \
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
# 의존성 설치 스테이지
# ===================================
FROM base AS dependencies
COPY package.json yarn.lock* package-lock.json* pnpm-lock.yaml* ./
RUN \
  if [ -f yarn.lock ]; then yarn --frozen-lockfile; \
  elif [ -f package-lock.json ]; then npm ci; \
  elif [ -f pnpm-lock.yaml ]; then yarn global add pnpm && pnpm i --frozen-lockfile; \
  else echo "Lockfile not found." && exit 1; \
  fi

# ===================================
# 개발 환경
# ===================================
FROM base AS development
COPY --from=dependencies /app/node_modules ./node_modules
COPY . .

EXPOSE 3000
ENV NUXT_HOST=0.0.0.0
ENV NUXT_PORT=3000

CMD ["npm", "run", "dev"]

# ===================================
# 빌드 스테이지
# ===================================
FROM dependencies AS builder
COPY . .

# 환경별 설정
ARG NODE_ENV=production
ENV NODE_ENV=$NODE_ENV

# 빌드 실행
RUN npm run build

# ===================================
# 프로덕션 환경
# ===================================
FROM node:${NODE_VERSION} AS production

# Install security updates and runtime dependencies
RUN apk add --no-cache \
    ca-certificates \
    tini \
    curl \
    && rm -rf /var/cache/apk/*

# 보안 설정: 비특권 사용자 생성
RUN addgroup --system --gid 1001 nodejs \
    && adduser --system --uid 1001 nuxtjs --ingroup nodejs

WORKDIR /app

# 필요한 파일만 복사 (security: minimal surface area)
COPY --from=builder --chown=nuxtjs:nodejs /app/package.json ./
COPY --from=builder --chown=nuxtjs:nodejs /app/.output ./.output

# 헬스체크 추가
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:3000/health || curl -f http://localhost:3000/ || exit 1

# Use tini as init system for signal handling
ENTRYPOINT ["/sbin/tini", "--"]

# Switch to non-root user
USER nuxtjs

EXPOSE 3000

ENV NUXT_HOST=0.0.0.0
ENV NUXT_PORT=3000
ENV NODE_ENV=production

CMD ["node", ".output/server/index.mjs"]