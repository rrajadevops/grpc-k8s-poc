#!/bin/bash

# Test REST API endpoints

echo "=========================================="
echo "Testing REST API Endpoints"
echo "=========================================="

# Get Minikube IP
MINIKUBE_IP=$(minikube ip)
BASE_URL="http://grpc-rest.local"

echo ""
echo "Testing via Ingress (make sure you've added grpc-rest.local to /etc/hosts)"
echo ""

echo "1. Testing root endpoint (/):"
curl -s $BASE_URL/ | jq '.'
echo ""

echo "2. Testing health endpoint (/health):"
curl -s $BASE_URL/health | jq '.'
echo ""

echo "3. Testing greet endpoint (/greet/Kubernetes):"
curl -s $BASE_URL/greet/Kubernetes | jq '.'
echo ""

echo "=========================================="
echo "Testing via Direct Service (ClusterIP)"
echo "=========================================="

# Get service ClusterIP
SERVICE_IP=$(kubectl get svc grpc-rest-service-rest -n grpc-ns -o jsonpath='{.spec.clusterIP}')
echo "Service ClusterIP: $SERVICE_IP"
echo ""

# Port forward for direct access
echo "Starting port-forward to test direct service access..."
echo "Access REST API at http://localhost:8080"
echo ""
kubectl port-forward -n grpc-ns svc/grpc-rest-service-rest 8080:80 &
PF_PID=$!

sleep 3

echo "Testing via port-forward:"
curl -s http://localhost:8080/ | jq '.'
echo ""

# Cleanup
kill $PF_PID 2>/dev/null

echo "=========================================="
echo "REST API Tests Completed"
echo "=========================================="
