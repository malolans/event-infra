#!/bin/bash

# Linode SSH Key Setup Script
# This script sets up SSH key authentication and creates a user on your Linode

set -e  # Exit on any error

# Configuration
SERVER_IP=""
SSH_KEY_PATH="$HOME/.ssh/linode_key"
USERNAME="malolans"
SSH_PORT="2222"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Functions
log() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    exit 1
}

# Check if script arguments are provided
if [ $# -eq 0 ]; then
    echo "Usage: $0 <server-ip>"
    echo "Example: $0 23.92.20.152"
    exit 1
fi

SERVER_IP="$1"

# Verify SSH key exists
if [ ! -f "$SSH_KEY_PATH" ]; then
    error "SSH private key not found at $SSH_KEY_PATH"
fi

if [ ! -f "$SSH_KEY_PATH.pub" ]; then
    error "SSH public key not found at $SSH_KEY_PATH.pub"
fi

log "Starting Linode SSH setup for $USERNAME@$SERVER_IP"

# Get the public key content
PUBLIC_KEY=$(cat "$SSH_KEY_PATH.pub")

if [ -z "$PUBLIC_KEY" ]; then
    error "Public key file is empty"
fi

log "Found SSH public key: ${PUBLIC_KEY:0:50}..."

# Step 1: Copy SSH key to root user and test connection
log "Step 1: Setting up SSH key for root user"

ssh root@$SERVER_IP << EOF
    # Create SSH directory for root
    mkdir -p /root/.ssh
    chmod 700 /root/.ssh
    
    # Add public key
    echo "$PUBLIC_KEY" > /root/.ssh/authorized_keys
    chmod 600 /root/.ssh/authorized_keys
    
    echo "SSH key added to root user"
EOF

# Test root SSH key connection
log "Testing SSH key connection as root..."
ssh -i "$SSH_KEY_PATH" -o BatchMode=yes -o ConnectTimeout=5 root@$SERVER_IP "echo 'SSH key authentication working'" || error "SSH key authentication failed for root"

log "✓ SSH key authentication working for root"

# Step 2: Create user and setup SSH key
log "Step 2: Creating user $USERNAME and setting up SSH access"

ssh -i "$SSH_KEY_PATH" root@$SERVER_IP << EOF
    # Create user if it doesn't exist
    if ! id "$USERNAME" &>/dev/null; then
        adduser --disabled-password --gecos "" $USERNAME
        echo "Created user $USERNAME"
    else
        echo "User $USERNAME already exists"
    fi
    
    # Add user to sudo group
    usermod -aG sudo $USERNAME
    
    # Create SSH directory for user
    mkdir -p /home/$USERNAME/.ssh
    chmod 700 /home/$USERNAME/.ssh
    
    # Copy SSH key to user
    cp /root/.ssh/authorized_keys /home/$USERNAME/.ssh/authorized_keys
    chown -R $USERNAME:$USERNAME /home/$USERNAME/.ssh
    chmod 600 /home/$USERNAME/.ssh/authorized_keys
    
    echo "SSH key configured for user $USERNAME"
EOF

# Test user SSH key connection
log "Testing SSH key connection as $USERNAME..."
ssh -i "$SSH_KEY_PATH" -o BatchMode=yes -o ConnectTimeout=5 $USERNAME@$SERVER_IP "echo 'SSH key authentication working for $USERNAME'" || error "SSH key authentication failed for $USERNAME"

log "✓ SSH key authentication working for $USERNAME"

# Step 3: Configure SSH security
log "Step 3: Configuring SSH security settings"

ssh -i "$SSH_KEY_PATH" $USERNAME@$SERVER_IP << 'EOF'
    # Backup original config
    sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup
    
    # Configure SSH security
    sudo tee /etc/ssh/sshd_config > /dev/null << 'SSHCONFIG'
Include /etc/ssh/sshd_config.d/*.conf

# Security settings
PasswordAuthentication no
PermitEmptyPasswords no
ChallengeResponseAuthentication no
UsePAM no
PermitRootLogin no
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys

# Change port for security
Port 2222

# Only allow specific user
AllowUsers malolans

# Other settings
X11Forwarding yes
PrintMotd no
AcceptEnv LANG LC_*
Subsystem sftp /usr/lib/openssh/sftp-server
SSHCONFIG

    echo "SSH configuration updated"
EOF

# Step 4: Restart SSH service properly
log "Step 4: Restarting SSH service on port $SSH_PORT"

ssh -i "$SSH_KEY_PATH" $USERNAME@$SERVER_IP << EOF
    # Stop and disable SSH socket to avoid port conflicts
    sudo systemctl stop ssh.socket 2>/dev/null || true
    sudo systemctl disable ssh.socket 2>/dev/null || true
    
    # Test SSH configuration
    sudo sshd -t || exit 1
    
    # Restart SSH service
    sudo systemctl stop ssh.service
    sudo systemctl start ssh.service
    sudo systemctl enable ssh.service
    
    # Check if SSH is running on correct port
    sleep 2
    if sudo netstat -tlnp | grep :$SSH_PORT > /dev/null; then
        echo "SSH is now listening on port $SSH_PORT"
    else
        echo "Warning: SSH might not be listening on port $SSH_PORT"
        sudo netstat -tlnp | grep ssh
    fi
EOF

# Step 5: Test final configuration
log "Step 5: Testing final SSH configuration on port $SSH_PORT"

# Wait a moment for SSH to fully restart
sleep 3

# Test connection on new port
if ssh -i "$SSH_KEY_PATH" -p $SSH_PORT -o BatchMode=yes -o ConnectTimeout=10 $USERNAME@$SERVER_IP "echo 'SSH configuration successful'" 2>/dev/null; then
    log "✓ SSH connection successful on port $SSH_PORT"
else
    warn "Could not connect on port $SSH_PORT, SSH might still be on port 22"
    warn "You may need to manually restart the SSH service on the server"
fi

# Step 6: Setup firewall
log "Step 6: Setting up firewall"

ssh -i "$SSH_KEY_PATH" -p $SSH_PORT $USERNAME@$SERVER_IP 2>/dev/null << EOF || ssh -i "$SSH_KEY_PATH" $USERNAME@$SERVER_IP << EOF
    # Setup UFW firewall
    sudo ufw --force reset
    sudo ufw default deny incoming
    sudo ufw default allow outgoing
    sudo ufw allow $SSH_PORT/tcp
    sudo ufw --force enable
    
    echo "Firewall configured"
EOF

# Step 7: Update local SSH config
log "Step 7: Updating local SSH configuration"

SSH_CONFIG="$HOME/.ssh/config"
HOST_ENTRY="linode-nanode"

# Remove existing entry if it exists
if [ -f "$SSH_CONFIG" ]; then
    sed -i.bak "/^Host $HOST_ENTRY$/,/^$/d" "$SSH_CONFIG" 2>/dev/null || true
fi

# Add new entry
cat >> "$SSH_CONFIG" << LOCALCONFIG

Host $HOST_ENTRY
    HostName $SERVER_IP
    User $USERNAME
    Port $SSH_PORT
    IdentityFile $SSH_KEY_PATH
    IdentitiesOnly yes
LOCALCONFIG

chmod 600 "$SSH_CONFIG"

log "✓ Local SSH config updated"

# Final test
log "Final test: Testing connection with 'ssh $HOST_ENTRY'"

if ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST_ENTRY "echo 'Setup complete!'" 2>/dev/null; then
    echo
    echo -e "${GREEN}════════════════════════════════════════${NC}"
    echo -e "${GREEN}         SETUP COMPLETED SUCCESSFULLY!${NC}"
    echo -e "${GREEN}════════════════════════════════════════${NC}"
    echo
    echo "Your Linode is now configured with:"
    echo "• SSH key-only authentication"
    echo "• User: $USERNAME (with sudo access)"
    echo "• SSH Port: $SSH_PORT"
    echo "• Root login: disabled"
    echo "• Password authentication: disabled"
    echo "• Firewall: enabled"
    echo
    echo "Connect using: ssh $HOST_ENTRY"
    echo
else
    warn "Final test failed. You may need to connect manually to troubleshoot:"
    echo "ssh -i $SSH_KEY_PATH -p $SSH_PORT $USERNAME@$SERVER_IP"
    echo "or"
    echo "ssh -i $SSH_KEY_PATH $USERNAME@$SERVER_IP (if still on port 22)"
fi