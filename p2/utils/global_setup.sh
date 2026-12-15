#!/bin/bash
set -e

# Load environment variables from .env file
set -a
source /tmp/.env
set +a

echo "Environment variables loaded."

sudo apt update
# Commented only for faster VM re-creating in dev env, TODO: decomment ASAP
sudo apt update -y

sudo apt install curl ufw htop btop fastfetch -y

# systemctl disable firewalld --now

# Add dns for apps
if grep -q "$SERVER_IP" /etc/hosts; then
    echo "DNS already configured"
else
    echo "$SERVER_IP app1.com" | tee -a /etc/hosts
    echo "$SERVER_IP app2.com" | tee -a /etc/hosts
    echo "$SERVER_IP app3.com" | tee -a /etc/hosts
fi

fastfetch

# sudo reboot