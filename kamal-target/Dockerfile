FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

# Install SSH, networking tools, and dependencies for Docker
RUN apt-get update && \
    apt-get install -y openssh-server curl iptables iproute2 kmod && \
    rm -rf /var/lib/apt/lists/*

# Install Docker
RUN curl -fsSL https://get.docker.com | sh

# Setup SSH directory
RUN mkdir -p /run/sshd

# Copy custom SSH config and entrypoint script
COPY sshd_kamal.conf /etc/ssh/sshd_config.d/kamal.conf
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Expose SSH (22) and Web (80)
EXPOSE 22 80

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]