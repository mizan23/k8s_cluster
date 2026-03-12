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
apt-get install -y kubelet kubeadm
apt-mark hold kubelet kubeadm
systemctl enable kubelet

# -------------------------
# Wait for control plane join script
# -------------------------
echo "Waiting for control plane..."

until nc -z ${control_plane_private_ip} 6443; do
  echo "Waiting for control plane..."
  sleep 10
done


until curl -sf http://${control_plane_private_ip}/join.sh -o /dev/null; do
  sleep 5
done

# -------------------------
# Join cluster
# -------------------------
curl -o /join.sh http://${control_plane_private_ip}/join.sh
chmod +x /join.sh
bash /join.sh