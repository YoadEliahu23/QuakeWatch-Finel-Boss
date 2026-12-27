
#!/bin/bash
set -eo pipefail

# Configuration
K3S_VERSION="v1.37.4+k3s1"
ARGOCD_VERSION="v3.6.7"
HELM_VERSION="v4.3.3"
AWS_REGION="eu-central-1"
REPO_DIR="/opt/QuakeWatch"
REPO_URL="https://github.com/YoadEliahu23/QuakeWatch-Finel-Boss.git"

# Install dependencies
echo "Installing dependencies"

apt-get update
apt-get install -y git curl unzip

# Node readiness function
wait_for_node() {
    local workload="$1"
    local retries=0
    local max_retries=30

    echo "Waiting for node with workload=$workload"

    until kubectl wait node \
        -l "workload=$workload" \
        --for=condition=Ready \
        --timeout=10s; do

        retries=$((retries + 1))

        echo "Node workload=$workload isn't ready yet"
        echo "Failed attempt: $retries/$max_retries"

        if [ "$retries" -ge "$max_retries" ]; then
            echo "ERROR: Node workload=$workload failed to become ready"
            exit 1
        fi

        sleep 10
    done

    echo "SUCCESS: Node workload=$workload is ready"
}

# Install AWS CLI
echo "Installing AWS CLI"

curl -fsSL \
    "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" \
    -o "/tmp/awscliv2.zip"

unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install

# Install K3s server
echo "Installing K3s server"

curl -sfL https://get.k3s.io | \
    INSTALL_K3S_VERSION="$K3S_VERSION" \
    INSTALL_K3S_EXEC="server --node-label workload=application" \
    sh -

# Store K3s token in AWS SSM
echo "Storing K3s token in AWS SSM"

IMDS_TOKEN=$(curl -fsS -X PUT \
    "http://169.254.169.254/latest/api/token" \
    -H "X-aws-ec2-metadata-token-ttl-seconds: 60")

INSTANCE_ID=$(curl -fsS \
    -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" \
    "http://169.254.169.254/latest/meta-data/instance-id")

K3S_TOKEN=$(cat /var/lib/rancher/k3s/server/node-token)

aws ssm put-parameter \
    --name "/quakewatch/k3s/token/$INSTANCE_ID" \
    --value "$K3S_TOKEN" \
    --type "SecureString" \
    --overwrite \
    --region "$AWS_REGION"

unset K3S_TOKEN IMDS_TOKEN

# Install Helm
echo "Installing Helm $HELM_VERSION"

curl -fsSL \
    https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4 \
    | bash -s -- --version "$HELM_VERSION"

# Wait for both Kubernetes nodes
wait_for_node application
wait_for_node monitoring

echo "All required nodes are ready!"

# Clone GitHub repository
echo "Cloning QuakeWatch repository"

git clone "$REPO_URL" "$REPO_DIR"

# Install Argo CD
echo "Installing Argo CD $ARGOCD_VERSION"

kubectl create namespace argocd \
    --dry-run=client -o yaml \
    | kubectl apply -f -

kubectl apply --server-side -n argocd \
    -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"

# Wait for Argo CD CRDs
echo "Waiting for Argo CD CRDs"

kubectl wait --for=condition=Established \
    crd/applications.argoproj.io \
    crd/applicationsets.argoproj.io \
    crd/appprojects.argoproj.io \
    --timeout=120s

# Wait for Argo CD deployments
echo "Waiting for Argo CD deployments"

kubectl wait --for=condition=Available \
    deployment --all \
    -n argocd \
    --timeout=300s

# Wait for Argo CD application controller
echo "Waiting for Argo CD application controller"

kubectl rollout status \
    statefulset/argocd-application-controller \
    -n argocd \
    --timeout=300s

echo "Argo CD is ready!"

# Retrieve credentials from AWS SSM
echo "Retrieving credentials from AWS SSM"

get_parameter() {
    aws ssm get-parameter \
        --name "$1" \
        --with-decryption \
        --region "$AWS_REGION" \
        --query "Parameter.Value" \
        --output text
}

DB_PASSWORD=$(get_parameter "/quakewatch/database/password")
POSTGRES_PASSWORD=$(get_parameter "/quakewatch/database/postgres-password")
HASH_PEPPER=$(get_parameter "/quakewatch/application/hash-pepper")

echo "Credentials retrieved successfully"

# Create Kubernetes Secrets
echo "Creating Kubernetes Secrets"

kubectl create namespace database \
    --dry-run=client -o yaml \
    | kubectl apply -f -

kubectl create secret generic quakewatch-secret \
    -n default \
    --from-literal=DB_PASSWORD="$DB_PASSWORD" \
    --from-literal=HASH_PEPPER="$HASH_PEPPER" \
    --dry-run=client -o yaml \
    | kubectl apply --server-side -f -

kubectl create secret generic quakewatch-postgresql-secret \
    -n database \
    --from-literal=password="$DB_PASSWORD" \
    --from-literal=postgres-password="$POSTGRES_PASSWORD" \
    --dry-run=client -o yaml \
    | kubectl apply --server-side -f -

unset DB_PASSWORD POSTGRES_PASSWORD HASH_PEPPER

echo "Kubernetes Secrets created successfully"

# Bootstrap Argo CD Applications
echo "Bootstrapping Argo CD Applications"

cd "$REPO_DIR"

# Configure Bitnami OCI repository
kubectl apply -f argocd/bitnami-repo.yaml

# Deploy PostgreSQL and monitoring
kubectl apply -f argocd/database.yaml
kubectl apply -f argocd/monitoring.yaml

# Wait for PostgreSQL StatefulSet creation
echo "Waiting for PostgreSQL StatefulSet creation"

retries=0

until kubectl get statefulset quakewatch-db-postgresql \
    -n database >/dev/null 2>&1; do

    retries=$((retries + 1))

    if [ "$retries" -ge 60 ]; then
        echo "ERROR: PostgreSQL StatefulSet was not created"
        exit 1
    fi

    sleep 10
done

# Wait for PostgreSQL readiness
echo "Waiting for PostgreSQL readiness"

kubectl rollout status \
    statefulset/quakewatch-db-postgresql \
    -n database \
    --timeout=600s

# Deploy QuakeWatch
echo "Deploying QuakeWatch"

kubectl apply -f argocd/application.yaml

echo "Argo CD Applications created successfully"
echo "QuakeWatch infrastructure bootstrap completed!"
