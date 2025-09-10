# ===================================
# sites-available/laravel10-webapp.conf
# Laravel 10 웹앱 (admin.example.com)
# ===================================

server {
    listen 443 ssl http2;
    server_name admin.example.com;
    
    root /var/www/laravel10-webapp/public;
    index index.php;
    
    # SSL 설정
    ssl_certificate /etc/nginx/ssl/live/admin.example.com/fullchain.pem;
    ssl_certificate_key /etc/nginx/ssl/live/admin.example.com/privkey.pem;
    
    # 정적 파일 캐싱
    location ~* \.(css|js|jpg|jpeg|png|gif|ico|svg|woff|woff2|ttf|eot)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        try_files $uri =404;
    }
    
    # Laravel 웹앱 라우팅
    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }
    
    # PHP-FPM 처리 (Laravel 10 웹앱)
    location ~ \.php$ {
        fastcgi_pass php-fpm:9000;
        fastcgi_index index.php;
        fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
        fastcgi_param APP_ENV production;
        fastcgi_param APP_KEY "${LARAVEL10_WEB_APP_KEY}";
        fastcgi_param DB_DATABASE "${LARAVEL10_WEB_DB_NAME}";
        include fastcgi_params;
    }
    
    # 웹앱 Rate Limiting (관대한 설정)
    location /admin/ {
        limit_req zone=general burst=20 nodelay;
        try_files $uri $uri/ /index.php?$query_string;
    }
    
    # 보안 헤더 (웹앱용)
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    
    # 로그
    access_log /var/log/nginx/laravel10-webapp.access.log;
    error_log /var/log/nginx/laravel10-webapp.error.log;
}