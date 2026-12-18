#!/bin/bash
# Create .env file if it doesn't exist
if [ ! -f .env ]; then
	cp .env.example .env
	if [ $? -ne 0 ]; then
		echo "Failed to create .env file."
		exit 1
	else
		echo ".env file created successfully."
	fi
fi
set -a; source .env; set +a
# Install K3D if not already installed
if [ $(command -v kubectl) ]; then
	echo "K3D already installed";
else
	echo "K3d not installed, installing..."
	curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
	if [ $? -ne 0 ]; then
		echo "Failed to install K3D."
		exit 1
	else
		echo "K3D installed successfully."
	fi
fi

# Check if Helm is installed
if [ $(command -v helm) ]; then
	echo "Helm already installed";
else
	echo "Helm not installed, installing..."
	curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4
	chmod 700 get_helm.sh
	./get_helm.sh
	if [ $? -ne 0 ]; then
		echo "Failed to install Helm."
		exit 1
	else
		echo "Helm installed successfully."
		rm get_helm.sh
	fi
fi

# Create a K3D cluster

echo "Creating K3D cluster $K3D_CLUSTER_NAME..."

k3d cluster create \
  $K3D_CLUSTER_NAME \
  --k3s-arg "--disable=traefik@server:0" \
 -p "9888:8888@loadbalancer" \
 -p "8443:443@loadbalancer"

if [ $? -ne 0 ]; then
	echo "Failed to create K3D cluster $K3D_CLUSTER_NAME."
	exit 1
fi


echo "K3D cluster $K3D_CLUSTER_NAME created successfully."

echo "Creating argoCD namespace and installing ArgoCD..."
# Create a namespace for ArgoCD and install it
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
# kubectl apply ../config/argocd-cm.yaml

echo "Waiting for ArgoCD secrets to be created..."
# Wait for the ArgoCD secrets to be created
while ! kubectl get secret argocd-initial-admin-secret -n argocd &> /dev/null; do
	sleep 1
done
# Retrieve argocd initial admin password
echo "##### ArgoCD initial admin password:"

kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
echo ""

# Wait for the ArgoCD server deployment to be ready
echo "Waiting for ArgoCD server deployment to be ready..."
kubectl wait --for=condition=available --timeout=300s --all deployments -n argocd
kubectl patch svc argocd-server -n argocd -p '{"spec": {"type": "LoadBalancer"}}'

# Create namespace for Gitlab
echo "Creating gitlab namespace"
kubectl create namespace gitlab

if [ $? -ne 0 ]; then
	echo "Failed to create gitlab namespace."
	exit 1
else
	echo "Gitlab namespace created successfully."
fi

# Install Gitlab using Helm lightweight chart
echo "Installing Gitlab using Helm..."
helm repo add gitlab https://charts.gitlab.io/
helm repo update
helm install gitlab gitlab/gitlab \
  --namespace gitlab \
  --set global.hosts.domain=$GITLAB_DOMAIN \
  --set global.hosts.externalIP=$GITLAB_EXTERNAL_IP

if [ $? -ne 0 ]; then
	echo "Failed to install Gitlab."
	exit 1
else
	echo "Gitlab installed successfully."
fi
# Temporarily exit the script to allow Gitlab to initialize
exit

# Create a namespace for auto-deployments
echo "Creating dev namespace and applying application configuration..."
kubectl create namespace dev
kubectl apply -f ../config/application.yaml
# echo "##### Dev namespace and application configuration created."
echo "waiting for playground pod to be ready..."
# Wait for the playground pod to be ready
while ! kubectl get pods -n dev | grep playground | grep Running &> /dev/null; do
	sleep 1
done
kubectl get pods -n dev

# Port forward the playground service to localhost:8888
# kubectl port-forward service/playground 8888:8888 -n dev

