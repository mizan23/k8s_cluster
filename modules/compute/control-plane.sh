#!/bin/bash
set -e

# -------------------------
# Disable swap
# -------------------------
swapoff -a
sed -i '/ swap / s/^/#/' /etc/fstab

# -------------------------
# Load kernel modules (persistent)
# -------------------------
cat <<EOF | tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF

modprobe overlay
modprobe br_netfilter

# -------------------------
# Sysctl settings
# -------------------------
cat <<EOF | tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables=1
net.bridge.bridge-nf-call-ip6tables=1
net.ipv4.ip_forward=1
EOF

sysctl --system

# -------------------------
# Install containerd
# -------------------------
apt-get update -y
apt-get install -y containerd curl gnupg apt-transport-https ca-certificates

mkdir -p /etc/containerd
containerd config default | tee /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml

systemctl restart containerd
systemctl enable containerd

# -------------------------
# Install Kubernetes
# -------------------------
mkdir -p /etc/apt/keyrings

curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.29/deb/Release.key \
| gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.29/deb/ /" \
| tee /etc/apt/sources.list.d/kubernetes.list

apt-get update -y
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl
systemctl enable kubelet

# -------------------------
# Initialize cluster
# -------------------------
kubeadm init \
  --pod-network-cidr=192.168.0.0/16 \
  --apiserver-advertise-address=$(hostname -i)

# -------------------------
# Configure kubectl
# -------------------------
mkdir -p /home/ubuntu/.kube
cp /etc/kubernetes/admin.conf /home/ubuntu/.kube/config
chown ubuntu:ubuntu /home/ubuntu/.kube/config

export KUBECONFIG=/etc/kubernetes/admin.conf

# -------------------------
# Wait for API server
# -------------------------
until kubectl get nodes; do
  sleep 5
done


# Install Calico operator and custom resources
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/tigera-operator.yaml

# Download custom resources manifest
curl https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/custom-resources.yaml -O

# Apply Calico configuration
kubectl create -f custom-resources.yaml


# Wait for calico-system namespace
until kubectl get ns calico-system >/dev/null 2>&1; do
  sleep 5
done

# Wait for calico-node pods to be ready
until kubectl get pods -n calico-system | grep calico-node | grep 1/1; do
  sleep 5
done


# Generate join command

JOIN_CMD=$(kubeadm token create --print-join-command)

apt-get install -y nginx
mkdir -p /var/www/html
echo "${JOIN_CMD}" > /var/www/html/join.sh
chmod 644 /var/www/html/join.sh

systemctl enable nginx
systemctl restart nginx