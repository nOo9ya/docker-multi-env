<?php
// 멀티 Laravel 앱 헬스체크

$apps = [
    'laravel9-api' => '/var/www/laravel9-api',
    'laravel10-api' => '/var/www/laravel10-api',
    'laravel10-webapp' => '/var/www/laravel10-webapp'
];

$results = [];
$allHealthy = true;

foreach ($apps as $name => $path) {
    try {
        // Laravel 앱 부트스트랩
        require_once $path . '/bootstrap/app.php';

        // 데이터베이스 연결 테스트
        $pdo = new PDO(
            "mysql:host=mysql;dbname=" . getenv('DB_DATABASE'),
            getenv('MYSQL_USER'),
            getenv('MYSQL_PASSWORD')
        );

        // Redis 연결 테스트
        $redis = new Redis();
        $redis->connect('redis', 6379);
        $redis->auth(getenv('REDIS_PASSWORD'));
        $redis->ping();

        $results[$name] = 'healthy';
    } catch (Exception $e) {
        $results[$name] = 'unhealthy: ' . $e->getMessage();
        $allHealthy = false;
    }
}

// 결과 출력
if ($allHealthy) {
    http_response_code(200);
    echo json_encode(['status' => 'healthy', 'apps' => $results]);
} else {
    http_response_code(503);
    echo json_encode(['status' => 'unhealthy', 'apps' => $results]);
}
