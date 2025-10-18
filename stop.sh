#!/bin/bash

# Stop script for both development and production
set -e

echo "🛑 Stopping Event App containers..."

# Check which mode is running and stop accordingly
if docker-compose -f docker-compose.prod.yml ps | grep -q "Up"; then
    echo "📦 Stopping production containers..."
    docker-compose -f docker-compose.prod.yml down
    echo "✅ Production containers stopped."
elif docker-compose ps | grep -q "Up"; then
    echo "📦 Stopping development containers..."
    docker-compose down
    echo "✅ Development containers stopped."
else
    echo "ℹ️  No containers are currently running."
fi

echo ""
echo "🧹 To clean up unused images, run: docker image prune"
echo "🗑️  To remove volumes (⚠️  this will delete data), run: docker-compose down -v"