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
fi

# Create a K3D cluster

k3d cluster create $K3D_CLUSTER_NAME -p "8888:8888@loadbalancer" -p "8443:443@loadbalancer"

# Create a namespace for ArgoCD and install it
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl apply -f ../config/argocd-cm.yaml
# Update the ArgoCD admin password (fonctionne pas encore)
sh ACD_update_passwd.sh


# kubectl apply -f config/argocd-secret.yaml
# Port forward the ArgoCD API server to localhost:8080
# kubectl port-forward svc/argocd-server -n argocd 8080:443

# Retrieve argocd initial admin password
# kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d



# Create a namespace for auto-deployments
kubectl create namespace dev
kubectl apply -f config/application.yaml
kubectl get pods -n dev

# Port forward the playground service to localhost:8888
# kubectl port-forward service/playground 8888:8888 -n dev