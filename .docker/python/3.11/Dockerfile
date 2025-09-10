# ===================================
# Python 통합 Dockerfile - 여러 Python 앱 지원
# Multi-stage build with security optimizations
# ===================================

ARG PYTHON_VERSION=3.11-slim
ARG BUILD_DATE
ARG VCS_REF

FROM python:${PYTHON_VERSION} AS base

# Labels for metadata
LABEL maintainer="DevOps Team" \
      description="Optimized Python 3.11 with security enhancements" \
      version="1.0" \
      build-date=${BUILD_DATE} \
      vcs-ref=${VCS_REF}

# Install security updates and essential packages
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    curl \
    git \
    libpq-dev \
    libmariadb-dev \
    pkg-config \
    supervisor \
    nginx \
    ca-certificates \
    tini \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    && rm -rf /tmp/* \
    && rm -rf /var/tmp/*

# Python 도구 설치
RUN pip install --no-cache-dir \
    uwsgi \
    poetry \
    pipenv \
    virtualenv

# 작업 디렉토리 설정
WORKDIR /var/www/python

# ===================================
# 개발 스테이지
# ===================================
FROM base AS development

# 개발용 도구 추가
RUN pip install --no-cache-dir \
    debugpy \
    pytest \
    black \
    flake8

# 개발용 설정
COPY uwsgi-dev.ini /etc/uwsgi/uwsgi.ini
COPY supervisord-dev.conf /etc/supervisor/conf.d/supervisord.conf

EXPOSE 8000 8001 8002
CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/supervisord.conf"]

# ===================================
# 프로덕션 빌드 스테이지
# ===================================
FROM base AS builder

# Python 앱들 복사 및 의존성 설치
COPY --chown=www-data:www-data /tmp/python1.example.com /var/www/python/python1.example.com
COPY --chown=www-data:www-data /tmp/python2.example.com /var/www/python/python2.example.com
COPY --chown=www-data:www-data /tmp/python3.example.com /var/www/python/python3.example.com

# 각 Python 앱의 의존성 설치
WORKDIR /var/www/python/python1.example.com
RUN if [ -f "pyproject.toml" ]; then \
        poetry config virtualenvs.create false && \
        poetry install --no-dev --no-interaction; \
    elif [ -f "Pipfile" ]; then \
        pipenv install --system --deploy; \
    else \
        pip install -r requirements.txt; \
    fi

WORKDIR /var/www/python/python2.example.com
RUN if [ -f "pyproject.toml" ]; then \
        poetry config virtualenvs.create false && \
        poetry install --no-dev --no-interaction; \
    elif [ -f "Pipfile" ]; then \
        pipenv install --system --deploy; \
    else \
        pip install -r requirements.txt; \
    fi

WORKDIR /var/www/python/python3.example.com
RUN if [ -f "pyproject.toml" ]; then \
        poetry config virtualenvs.create false && \
        poetry install --no-dev --no-interaction; \
    elif [ -f "Pipfile" ]; then \
        pipenv install --system --deploy; \
    else \
        pip install -r requirements.txt; \
    fi

# ===================================
# 프로덕션 스테이지
# ===================================
FROM base AS production

# 프로덕션용 사용자 생성 (non-root security)
RUN groupadd -r python-app -g 1001 && useradd -r -u 1001 -g python-app -s /bin/bash python-app

# 빌더에서 Python 앱들 복사
COPY --from=builder --chown=python-app:python-app /var/www/python /var/www/python
COPY --from=builder /usr/local/lib/python3.11/site-packages /usr/local/lib/python3.11/site-packages

# 권한 설정 (security hardening)
RUN chown -R python-app:python-app /var/www/python && \
    find /var/www/python -type d -exec chmod 755 {} \; && \
    find /var/www/python -type f -exec chmod 644 {} \;

# uWSGI 및 supervisor 설정
COPY uwsgi.ini /etc/uwsgi/uwsgi.ini
COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf

# 멀티 앱 지원 스크립트
COPY entrypoint-prod.sh /entrypoint.sh
COPY check-python-apps.sh /usr/local/bin/check-python-apps.sh
RUN chmod +x /entrypoint.sh /usr/local/bin/check-python-apps.sh

# 헬스체크 추가
COPY healthcheck.py /var/www/python/healthcheck.py
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python /var/www/python/healthcheck.py

WORKDIR /var/www/python

# Use tini as init system for signal handling
ENTRYPOINT ["/usr/bin/tini", "--"]

# Switch to non-root user for security
USER python-app

EXPOSE 8000

CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/supervisord.conf"]