#!/bin/bash

# ===================================
# init-letsencrypt.sh - 초기 SSL 인증서 설정
# ===================================

# 도메인 목록 (환경 변수에서 가져옴)
domains=(${DOMAINS//,/ })
email="$EMAIL"
staging=${STAGING:-0}

# Let's Encrypt 서버 URL 설정
if [ $staging != "0" ]; then
  echo "### Using Let's Encrypt staging server ###"
  server="--server https://acme-staging-v02.api.letsencrypt.org/directory"
else
  echo "### Using Let's Encrypt production server ###"
  server=""
fi

# 기존 인증서가 있는지 확인
data_path="/etc/letsencrypt"
if [ -d "$data_path/live/${domains[0]}" ]; then
  echo "### Existing certificate found for ${domains[0]} ###"
  echo "### Certificate will be renewed automatically ###"
  exit 0
fi

echo "### Creating dummy certificate for ${domains[0]} ###"
path="/etc/letsencrypt/live/${domains[0]}"
mkdir -p "$path"
docker run --rm -v /etc/letsencrypt:/etc/letsencrypt \
  -v /var/www/certbot:/var/www/certbot \
  certbot/certbot \
  sh -c "openssl req -x509 -nodes -newkey rsa:2048 -days 1 \
    -keyout '$path/privkey.pem' \
    -out '$path/fullchain.pem' \
    -subj '/CN=localhost'"

echo "### Starting nginx ###"
docker exec nginx_proxy nginx -s reload

echo "### Deleting dummy certificate ###"
rm -Rf "$data_path/live/${domains[0]}"

echo "### Requesting Let's Encrypt certificate for ${domains[0]} ###"

# 도메인 파라미터 구성
domain_args=""
for domain in "${domains[@]}"; do
  domain_args="$domain_args -d $domain"
done

certbot certonly --webroot \
  --webroot-path=/var/www/certbot \
  --email $email \
  --agree-tos \
  --no-eff-email \
  --force-renewal \
  $server \
  $domain_args

echo "### Reloading nginx ###"
docker exec nginx_proxy nginx -s reload