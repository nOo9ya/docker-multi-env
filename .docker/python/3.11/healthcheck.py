#!/usr/bin/env python3
import socket
import sys
import time

def check_uwsgi_socket(socket_path):
    """uWSGI 소켓 연결 확인"""
    try:
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.connect(socket_path)
        sock.close()
        return True
    except Exception:
        return False

def main():
    """메인 헬스체크 함수"""
    sockets = [
        '/var/run/uwsgi/python1.example.com.sock',
        '/var/run/uwsgi/python2.example.com.sock', 
        '/var/run/uwsgi/python3.example.com.sock'
    ]
    
    healthy_count = 0
    
    for socket_path in sockets:
        if check_uwsgi_socket(socket_path):
            healthy_count += 1
            print(f"✅ {socket_path} - healthy")
        else:
            print(f"❌ {socket_path} - unhealthy")
    
    # 최소 2개 이상 정상이면 OK
    if healthy_count >= 2:
        print(f"🎉 Python apps health check passed ({healthy_count}/{len(sockets)})")
        sys.exit(0)
    else:
        print(f"💥 Python apps health check failed ({healthy_count}/{len(sockets)})")
        sys.exit(1)

if __name__ == "__main__":
    main()