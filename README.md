# Event App Infrastructure

This directory contains the Docker infrastructure for the Event App, including multi-stage builds for both frontend and backend services.

## Architecture

- **Frontend**: Next.js application built as static files and served by nginx
- **Backend**: Go application with health checks and optimized build
- **Reverse Proxy**: nginx handles routing, static files, and API proxying
- **Containerization**: Multi-stage Docker builds for production efficiency

## Quick Start

### Development

```bash
# Start development environment (builds from source)
./dev-start.sh

# Or manually:
docker-compose up --build -d
```

### Production

```bash
# First-time VM setup (run once on new VM)
./setup-production.sh

# Deploy/start production environment (uses GHCR images)
./deploy.sh

# Force deployment without confirmation
./deploy.sh --force

# Or manually:
docker-compose -f docker-compose.prod.yml up -d
```

### Stop Services

```bash
# Stop all containers (detects dev/prod mode automatically)
./stop.sh

# Or manually:
docker-compose down                           # Development
docker-compose -f docker-compose.prod.yml down  # Production
```

## Files Structure

```
event-infra/
├── docker/
│   ├── frontend/
│   │   ├── Dockerfile          # Multi-stage build for Next.js + nginx
│   │   └── nginx.conf          # nginx configuration
│   └── backend/
│       └── Dockerfile          # Multi-stage build for Go application
├── docker-compose.yml          # Development configuration
├── docker-compose.prod.yml     # Production configuration
├── dev-start.sh               # Start development environment
├── deploy.sh                  # Deploy/start production (smart deployment)
├── setup-production.sh        # One-time VM setup for production
├── stop.sh                    # Stop all containers
├── .env.example               # Environment variables template
└── README.md                  # This file
```

## Configuration

### Environment Variables

Copy `.env.example` to `.env.prod` for production and fill in the actual values:

```bash
cp .env.example .env.prod
# Edit .env.prod with your actual configuration
```

### Key Features

- **Multi-stage builds** for optimized image sizes
- **Health checks** for both frontend and backend
- **Logging configuration** with rotation (10MB files, 5 rotations, compressed)
- **Security headers** and rate limiting
- **Static file caching** with appropriate cache headers
- **Non-root user** in backend container for security
- **Volume persistence** for backend data

### nginx Configuration

- Serves Next.js static files from `/usr/share/nginx/html`
- Proxies `/api/*` requests to backend on port 8080
- Implements gzip compression and caching strategies
- Includes security headers and rate limiting
- Handles client-side routing for SPA functionality

### Backend Configuration

- Builds Go application with static linking
- Runs as non-root user for security
- Includes health check endpoint
- Supports configuration via YAML files and environment variables

## Deployment

The infrastructure supports two deployment modes:

1. **Development**: Local builds using source code
2. **Production**: Pre-built images from GitHub Container Registry

### GitHub Actions Integration

Images should be built and pushed to GHCR via GitHub Actions. Update the image names in `docker-compose.prod.yml` to match your repository.

### Health Monitoring

Both services include health checks:
- Frontend: `GET /health`
- Backend: `GET /health`

Services won't be marked as ready until health checks pass.

## Security Considerations

- Backend runs as non-root user
- Security headers implemented in nginx
- Rate limiting on API endpoints
- CORS configuration via environment variables
- No sensitive data in Docker images (use environment variables)

## Scaling

The current setup is optimized for single-server deployment as specified in the infrastructure requirements. For horizontal scaling, consider:

- Load balancer in front of multiple frontend instances
- Database connection pooling for multiple backend instances
- Shared volume storage or external database for persistence