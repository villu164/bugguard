#!/bin/bash
set -e

# Start Docker daemon in the background
dockerd &

# Wait for Docker to be ready
echo "Waiting for Docker to start..."
until docker info >/dev/null 2>&1; do
    sleep 1
done
echo "Docker is ready!"

# Start SSH daemon in the foreground
echo "Starting SSH daemon..."
exec /usr/sbin/sshd -D