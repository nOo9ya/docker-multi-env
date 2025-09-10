# ===================================
# Certbot 자동 SSL 인증서 관리 Dockerfile
# ===================================

FROM certbot/certbot:latest

# Docker CLI 설치 (Nginx 재시작을 위해)
RUN apk add --no-cache docker-cli curl

# 스크립트 디렉토리 생성
RUN mkdir -p /scripts /etc/letsencrypt/renewal-hooks/deploy

# 초기 설정 스크립트
COPY scripts/init-letsencrypt.sh /scripts/
COPY scripts/certbot-auto-renew.sh /scripts/
COPY renewal-hooks/deploy/reload-nginx.sh /etc/letsencrypt/renewal-hooks/deploy/

# 실행 권한 부여
RUN chmod +x /scripts/*.sh /etc/letsencrypt/renewal-hooks/deploy/*.sh

# 헬스체크 추가
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD certbot certificates --quiet || exit 1

# 기본 명령어 설정
CMD ["/scripts/certbot-auto-renew.sh"]