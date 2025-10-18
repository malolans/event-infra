# Multi-stage build for Go application
FROM golang:1.24.3-alpine AS builder

WORKDIR /app

# Copy go mod files first (better layer caching)
COPY event-app/go.mod event-app/go.sum ./
RUN go mod download

# Copy source code
COPY event-app/ ./

# Build the application with maximum optimization
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build \
    -ldflags='-w -s -extldflags "-static"' \
    -trimpath \
    -tags netgo \
    -a \
    -installsuffix cgo \
    -o main ./cmd/event-app/

# Ultra-minimal production stage
FROM scratch

# Copy CA certificates from builder stage
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/

# Copy only the binary and required files
COPY --from=builder /app/main /main
COPY --from=builder /app/config/ /config/
COPY --from=builder /app/migrations/ /migrations/

# Create minimal passwd for non-root user
COPY --from=builder /etc/passwd /etc/passwd

# Run as non-root user (use nobody user from builder)
USER 65534:65534

EXPOSE 8080

# No health check possible with scratch (no shell)
# Health checks should be handled by Docker Compose/Kubernetes

CMD ["/main"]