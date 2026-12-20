#!/bin/bash
set -e
apt-get update
apt-get install -y git curl unzip

curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "/tmp/awscliv2.zip"
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install

curl -sfL https://get.k3s.io | \
  INSTALL_K3S_EXEC="server --node-label workload=application" \
  sh -
  
K3S_TOKEN=$(cat /var/lib/rancher/k3s/server/node-token)
aws ssm put-parameter \
  --name "/quakewatch/k3s/token" \
  --value "$K3S_TOKEN" \
  --type "SecureString" \
  --overwrite \
  --region "eu-central-1"

curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4 | bash

git clone https://github.com/YoadEliahu23/QuakeWatch-Finel-Boss.git
