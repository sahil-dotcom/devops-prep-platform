#!/bin/sh
set -e
cat > nginx.conf <<'CONF'
events {
    worker_connections 2048;
}

http {
    limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;

    server {
        listen 80;
        location /api/ {
            limit_req zone=api burst=20;
            proxy_pass http://app:8080;
        }
    }
}
CONF
git add nginx.conf
git commit -q --no-edit
