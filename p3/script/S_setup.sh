#!/bin/bash

# Install K3D if not already installed
if [ $(command -v kubectl) ]; then
	echo "K3D already installed";
else
	echo "K3d not installed, installing..."
	curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
fi

# Createe a K3D cluster

kubectl create cluster jcuzin

# Create a namespace for ArgoCD and install it
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl apply -f config/argocd-cm.yaml
kubectl apply -f config/argocd-secret.yaml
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