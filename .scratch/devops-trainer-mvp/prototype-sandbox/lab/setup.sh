#!/bin/sh
# PROTOTYPE Lab: "shrink this image". Seeds a fat single-stage Dockerfile in /lab.
set -e
mkdir -p /lab && cd /lab
cat > main.go <<'EOF'
package main
import "fmt"
func main() { fmt.Println("hello from the lab") }
EOF
cat > go.mod <<'EOF'
module lab
go 1.23
EOF
cat > Dockerfile <<'EOF'
FROM golang:1.23-alpine
WORKDIR /src
COPY . .
RUN go build -o /app .
CMD ["/app"]
EOF
echo "setup: seeded /lab"
