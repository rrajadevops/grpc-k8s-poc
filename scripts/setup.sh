#!/bin/bash

set -e

echo "=========================================="
echo "gRPC + REST POC Setup Script"
echo "=========================================="

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if minikube is running
echo -e "\n${YELLOW}[1/8] Checking Minikube status...${NC}"
if ! minikube status > /dev/null 2>&1; then
    echo "Minikube is not running. Starting Minikube..."
    minikube start
else
    echo -e "${GREEN}✓ Minikube is running${NC}"
fi

# Point Docker to Minikube's Docker daemon
echo -e "\n${YELLOW}[2/8] Configuring Docker to use Minikube's daemon...${NC}"
eval $(minikube docker-env)
echo -e "${GREEN}✓ Docker configured${NC}"

# Build the Docker image
echo -e "\n${YELLOW}[3/8] Building Docker image...${NC}"
docker build -t grpc-rest-helloworld:latest .
echo -e "${GREEN}✓ Docker image built successfully${NC}"

# Create namespace
echo -e "\n${YELLOW}[4/8] Creating namespace 'grpc-ns'...${NC}"
kubectl create namespace grpc-ns --dry-run=client -o yaml | kubectl apply -f -
echo -e "${GREEN}✓ Namespace created/verified${NC}"

# Enable Ingress addon
echo -e "\n${YELLOW}[5/8] Enabling Ingress addon...${NC}"
minikube addons enable ingress
echo -e "${GREEN}✓ Ingress addon enabled${NC}"

# Deploy application
echo -e "\n${YELLOW}[6/8] Deploying application to Kubernetes...${NC}"
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service-rest.yaml
kubectl apply -f k8s/service-grpc.yaml
kubectl apply -f k8s/ingress.yaml
echo -e "${GREEN}✓ Application deployed${NC}"

# Wait for deployment to be ready
echo -e "\n${YELLOW}[7/8] Waiting for pods to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app=grpc-rest-app -n grpc-ns --timeout=120s
echo -e "${GREEN}✓ Pods are ready${NC}"

# Get Minikube IP
MINIKUBE_IP=$(minikube ip)

# Display deployment info
echo -e "\n${YELLOW}[8/8] Deployment Information${NC}"
echo "=========================================="
echo -e "${GREEN}✓ Setup completed successfully!${NC}"
echo ""
echo "Minikube IP: $MINIKUBE_IP"
echo ""
echo "Add this line to your /etc/hosts file:"
echo "$MINIKUBE_IP grpc-rest.local"
echo ""
echo "Testing URLs:"
echo "  REST API (via Ingress): http://grpc-rest.local/"
echo "  REST API Health: http://grpc-rest.local/health"
echo "  REST API Greet: http://grpc-rest.local/greet/YourName"
echo ""
echo "For gRPC testing, use NodePort:"
GRPC_PORT=$(kubectl get svc grpc-rest-service-grpc -n grpc-ns -o jsonpath='{.spec.ports[0].nodePort}')
echo "  gRPC Port: Run 'minikube service grpc-rest-service-grpc -n grpc-ns --url' to get the URL"
echo ""
echo "Useful commands:"
echo "  kubectl get pods -n grpc-ns"
echo "  kubectl get svc -n grpc-ns"
echo "  kubectl get ingress -n grpc-ns"
echo "  kubectl logs -f <pod-name> -n grpc-ns"
echo "  minikube tunnel (run in separate terminal for LoadBalancer services)"
echo ""
echo "=========================================="
