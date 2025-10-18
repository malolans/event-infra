#!/bin/bash

# Production VM setup script
set -e

echo "🏗️  Setting up production environment on VM..."

# Create application directories
echo "📁 Creating application directories..."
sudo mkdir -p /var/lib/event-app/data
sudo mkdir -p /var/lib/event-app/config
sudo mkdir -p /var/log/event-app

# Set proper ownership (nobody user UID:GID 65534:65534)
echo "🔐 Setting directory permissions..."
sudo chown -R 65534:65534 /var/lib/event-app
sudo chmod -R 755 /var/lib/event-app

# Create log directory with docker group access
sudo chown -R root:docker /var/log/event-app
sudo chmod -R 775 /var/log/event-app

echo "✅ Production directories created:"
echo "   📁 Data: /var/lib/event-app/data"
echo "   📁 Config: /var/lib/event-app/config"  
echo "   📁 Logs: /var/log/event-app"
echo ""
echo "📝 Next steps:"
echo "   1. Copy your .env.prod file to this directory"
echo "   2. Configuration is handled via environment variables (.env.prod)"
echo "   3. Run: ./deploy.sh"
echo ""
echo "💡 Note: Config files are baked into the Docker image and"
echo "   production settings come from environment variables."