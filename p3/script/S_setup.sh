#!/bin/bash
# Create .env file if it doesn't exist
if [ ! -f .env ]; then
	cp .env.example .env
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

# Create a K3D cluster

echo "Creating K3D cluster $K3D_CLUSTER_NAME..."

k3d cluster create \
  $K3D_CLUSTER_NAME \
  --k3s-arg "--disable=traefik@server:0" \
 -p "8888:8888@loadbalancer" \
 -p "443:443@loadbalancer"

if [ $? -ne 0 ]; then
	echo "Failed to create K3D cluster $K3D_CLUSTER_NAME."
	exit 1
else
	echo "K3D cluster $K3D_CLUSTER_NAME created successfully."
fi

echo "Creating argoCD namespace and installing ArgoCD..."
# Create a namespace for ArgoCD and install it
kubectl create namespace argocd
if [ $? -ne 0 ]; then
	echo "Failed to create argocd namespace."
	exit 1
else
	echo "argocd namespace created successfully."
fi
echo "Installing ArgoCD..."
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
if [ $? -ne 0 ]; then
	echo "Failed to install ArgoCD."
	exit 1
else
	echo "ArgoCD installed successfully."
fi

echo "Waiting for ArgoCD secrets to be created..."
# Wait for the ArgoCD secrets to be created
while ! kubectl get secret argocd-initial-admin-secret -n argocd &> /dev/null; do
	sleep 1
done
# Retrieve argocd initial admin password
echo "##### ArgoCD initial admin password:"

kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
if [ $? -ne 0 ]; then
	echo "Failed to retrieve ArgoCD initial admin password."
	exit 1
else
	echo ""
fi


# Wait for the ArgoCD server deployment to be ready
echo "Waiting for ArgoCD server deployment to be ready..."
kubectl wait --for=condition=available --timeout=300s --all deployments -n argocd
kubectl patch svc argocd-server -n argocd -p '{"spec": {"type": "LoadBalancer"}}'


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
