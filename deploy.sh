#!/bin/bash

# Production deployment script - handles both initial setup and updates
set -e

# Parse command line arguments
FORCE_DEPLOY=false
if [[ "$1" == "--force" || "$1" == "-f" ]]; then
    FORCE_DEPLOY=true
fi

echo "🚀 Starting Event App in Production Mode..."

# Check if Docker is running
if ! docker info > /dev/null 2>&1; then
    echo "❌ Docker is not running. Please start Docker first."
    exit 1
fi

# Ensure production data directory exists
echo "📁 Ensuring production data directory exists..."
sudo mkdir -p /var/lib/event-app/data
sudo chown -R 65534:65534 /var/lib/event-app/data  # nobody user from container

# Check if .env.prod exists
if [ ! -f ".env.prod" ]; then
    echo "❌ .env.prod file not found!"
    echo "📝 Please copy .env.example to .env.prod and configure it:"
    echo "   cp .env.example .env.prod"
    echo "   # Edit .env.prod with your production values"
    exit 1
fi

# Check if services are already running
SERVICES_RUNNING=$(docker-compose -f docker-compose.prod.yml ps -q | wc -l | tr -d ' ')

if [ "$SERVICES_RUNNING" -gt 0 ] && [ "$FORCE_DEPLOY" = false ]; then
    echo "⚠️  Production services are already running!"
    echo "🔄 This will perform a deployment (update) with the latest images."
    echo "� Data will be preserved, but there will be brief downtime."
    echo ""
    read -p "Continue with deployment? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "❌ Deployment cancelled."
        exit 0
    fi
fi

# Pull latest images
echo "�📥 Pulling latest images from GitHub Container Registry..."
docker-compose -f docker-compose.prod.yml pull

# Deploy strategy based on current state
if [ "$SERVICES_RUNNING" -gt 0 ]; then
    echo "🔄 Performing rolling deployment..."
    echo "📦 Stopping existing containers..."
    docker-compose -f docker-compose.prod.yml down
else
    echo "🆕 First-time production setup..."
fi

# Start services
echo "📦 Starting production containers..."
docker-compose -f docker-compose.prod.yml up -d

# Wait for services to be ready
echo "⏳ Waiting for services to start..."
sleep 20

# Check service health with retries
echo "🔍 Checking service health..."
RETRY_COUNT=0
MAX_RETRIES=6

while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
    # Check if containers are running
    if ! docker-compose -f docker-compose.prod.yml ps | grep -q "Up"; then
        echo "❌ Containers are not running"
        docker-compose -f docker-compose.prod.yml logs --tail=20
        exit 1
    fi
    
    # Check backend health endpoint
    if curl -f -s http://localhost/health > /dev/null 2>&1; then
        echo "✅ Production environment is running!"
        echo ""
        echo "🌐 Application: http://localhost"
        echo "🔧 Backend API: http://localhost/api"
        echo "💚 Health check: http://localhost/health"
        echo ""
        echo "📊 To view logs: docker-compose -f docker-compose.prod.yml logs -f"
        echo "🛑 To stop: ./stop.sh"
        echo "🔄 To redeploy: ./deploy.sh --force"
        
        # Clean up old images
        echo ""
        echo "🧹 Cleaning up old Docker images..."
        docker image prune -f
        
        echo "🎉 Deployment completed successfully!"
        exit 0
    else
        RETRY_COUNT=$((RETRY_COUNT + 1))
        echo "⏳ Waiting for health checks... (attempt $RETRY_COUNT/$MAX_RETRIES)"
        sleep 15
    fi
done

# If we get here, health checks failed
echo "❌ Deployment failed! Services are not healthy after $((MAX_RETRIES * 15)) seconds."
echo "🔍 Checking logs for issues..."
docker-compose -f docker-compose.prod.yml logs --tail=50
echo ""
echo "🔄 Check status with: docker-compose -f docker-compose.prod.yml ps"
echo "📋 View all logs: docker-compose -f docker-compose.prod.yml logs -f"
exit 1