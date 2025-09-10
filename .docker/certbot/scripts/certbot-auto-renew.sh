#!/bin/bash

# ===================================
# certbot-auto-renew.sh - 자동 갱신 스크립트
# ===================================

echo "Starting Certbot auto-renewal service..."

# 초기 인증서 생성 (처음 실행 시)
/scripts/init-letsencrypt.sh

# 무한 루프로 갱신 체크
while :; do
    echo "$(date): Checking for certificate renewal..."
    
    # 인증서 갱신 시도
    certbot renew \
        --webroot \
        --webroot-path=/var/www/certbot \
        --quiet \
        --deploy-hook '/etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh'
    
    renewal_exit_code=$?
    
    if [ $renewal_exit_code -eq 0 ]; then
        echo "$(date): Certificate renewal check completed successfully"
    else
        echo "$(date): Certificate renewal failed with exit code $renewal_exit_code"
    fi
    
    # 12시간 대기
    echo "$(date): Sleeping for 12 hours..."
    sleep 43200 &
    wait $!
done