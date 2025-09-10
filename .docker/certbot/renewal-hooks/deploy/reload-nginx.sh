#!/bin/bash

# ===================================
# reload-nginx.sh - Nginx 재시작 스크립트
# ===================================

echo "$(date): SSL certificate updated, reloading Nginx..."

# Nginx 설정 테스트
if docker exec nginx_proxy nginx -t; then
    # 설정이 올바르면 Nginx 재시작
    docker exec nginx_proxy nginx -s reload
    echo "$(date): Nginx reloaded successfully"
    
    # Slack 알림 (선택사항)
    if [ -n "$SLACK_WEBHOOK_URL" ]; then
        curl -X POST -H 'Content-type: application/json' \
            --data '{"text":"🔒 SSL Certificate renewed and Nginx reloaded successfully"}' \
            $SLACK_WEBHOOK_URL
    fi
else
    echo "$(date): Nginx configuration test failed, not reloading"
    
    # Slack 에러 알림 (선택사항)
    if [ -n "$SLACK_WEBHOOK_URL" ]; then
        curl -X POST -H 'Content-type: application/json' \
            --data '{"text":"❌ SSL Certificate renewal failed - Nginx configuration error"}' \
            $SLACK_WEBHOOK_URL
    fi
    exit 1
fi