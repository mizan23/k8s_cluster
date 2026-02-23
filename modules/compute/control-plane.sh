#!/bin/bash
set -e

# Disable swap
swapoff -a
sed -i '/ swap / s/^/#/' /etc/fstab

# Kernel modules
modprobe overlay
modprobe br_netfilter

cat <<EOF | tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables = 1
net.ipv4.ip_forward = 1
net.bridge.bridge-nf-call-ip6tables = 1
EOF

sysctl --system

# Install containerd
apt-get update -y
apt-get install -y containerd

mkdir -p /etc/containerd
containerd config default | tee /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml

systemctl restart containerd
systemctl enable containerd

# Install Kubernetes
apt-get install -y apt-transport-https ca-certificates curl

curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.29/deb/Release.key \
| gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.29/deb/ /" | tee /etc/apt/sources.list.d/kubernetes.list

apt-get update -y
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl

# Initialize cluster
kubeadm init --pod-network-cidr=10.244.0.0/16

# Configure kubectl
mkdir -p /home/ubuntu/.kube
cp -i /etc/kubernetes/admin.conf /home/ubuntu/.kube/config
chown ubuntu:ubuntu /home/ubuntu/.kube/config

# Install Flannel
su - ubuntu -c "kubectl apply -f https://raw.githubusercontent.com/flannel-io/flannel/master/Documentation/kube-flannel.yml"

# Generate join command
kubeadm token create --print-join-command > /join.sh

# Install nginx to serve join.sh
apt-get install -y nginx
mkdir -p /var/www/html
mv /join.sh /var/www/html/join.sh
chmod 644 /var/www/html/join.sh

systemctl enable nginx
systemctl restart nginx

# -------------------------
# Serve join script via nginx
# -------------------------
apt-get install -y nginx
mv /join.sh /var/www/html/join.sh
systemctl restart nginx
systemctl enable nginx

cat <<EOF > /home/ubuntu/mizan.pem
-----BEGIN RSA PRIVATE KEY-----
<YOUR PRIVATE KEY CONTENT HERE>
-----END RSA PRIVATE KEY-----
EOF

chmod 600 /home/ubuntu/mizan.pem
chown ubuntu:ubuntu /home/ubuntu/mizan.pem

