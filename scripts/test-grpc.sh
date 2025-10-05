#!/bin/bash

echo "=========================================="
echo "Testing gRPC Endpoint"
echo "=========================================="

# Get Minikube IP
MINIKUBE_IP=$(minikube ip)

echo ""
echo "Setting up gRPC client test environment..."
echo ""

# Generate gRPC Python files locally
python3 -m grpc_tools.protoc -I. --python_out=. --grpc_python_out=. helloworld.proto

echo "Starting port-forward for gRPC service..."
kubectl port-forward -n grpc-ns svc/grpc-rest-service-grpc 50051:50051 &
PF_PID=$!

sleep 3

echo ""
echo "Testing gRPC with Python client:"
echo "----------------------------------------"
python3 test-grpc-client.py localhost 50051 "Kubernetes"

echo ""
echo "Testing gRPC with grpcurl (if installed):"
echo "----------------------------------------"
if command -v grpcurl &> /dev/null; then
    grpcurl -plaintext -d '{"name": "Kubernetes"}' localhost:50051 helloworld.Greeter/SayHello
else
    echo "grpcurl not installed. Install with: brew install grpcurl (Mac) or download from GitHub"
fi

# Cleanup
kill $PF_PID 2>/dev/null

echo ""
echo "=========================================="
echo "gRPC Tests Completed"
echo "=========================================="
