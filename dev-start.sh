#!/bin/bash

# Development startup script
set -e

echo "🚀 Starting Event App in Development Mode..."

# Check if Docker is running
if ! docker info > /dev/null 2>&1; then
    echo "❌ Docker is not running. Please start Docker first."
    exit 1
fi

# Build and start services
echo "📦 Building and starting containers..."
docker-compose up --build -d

# Wait for services to be ready
echo "⏳ Waiting for services to start..."
sleep 10

# Check service health
echo "🔍 Checking service status..."

# Wait a bit for services to start
sleep 15

# Check if containers are running and backend health endpoint
if docker-compose ps | grep -q "Up" && curl -f -s http://localhost/health > /dev/null 2>&1; then
    echo "✅ Development environment is running!"
    echo ""
    echo "🌐 Frontend: http://localhost"
    echo "🔧 Backend API: http://localhost/api"
    echo "💚 Health check: http://localhost/health"
    echo ""
    echo "📊 To view logs: docker-compose logs -f"
    echo "🛑 To stop: ./stop.sh"
elif docker-compose ps | grep -q "Up"; then
    echo "⚠️  Containers are running but backend health check failed"
    echo "🔍 Backend might still be starting up..."
    echo "🌐 Try: http://localhost/health in a few moments"
    echo "📊 Check logs: docker-compose logs -f backend"
else
    echo "❌ Some services failed to start. Checking logs..."
    docker-compose logs
    exit 1
fi