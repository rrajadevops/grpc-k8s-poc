# gRPC + REST Communication POC on Kubernetes

![Python](https://img.shields.io/badge/python-v3.11+-blue.svg)
![Kubernetes](https://img.shields.io/badge/kubernetes-1.24+-blue.svg)
![gRPC](https://img.shields.io/badge/gRPC-1.59+-green.svg)
![License](https://img.shields.io/badge/license-MIT-blue.svg)

A comprehensive proof-of-concept demonstrating **dual-protocol communication** (gRPC + REST) in Kubernetes using Python. This project showcases how to run both protocols simultaneously in a single container, with proper service exposure and routing.

## 🚀 Key Features

- **Dual Protocol Support**: Single Python application serving both REST (Flask) and gRPC
- **Kubernetes Native**: Full K8s deployment with proper service exposure
- **Multiple Access Methods**: Ingress, NodePort, and ClusterIP services
- **Mac/Minikube Optimized**: Tested and documented for macOS development
- **Production Ready**: Health checks, proper logging, and error handling
- **gRPC Reflection**: Enabled for easy service discovery

## 📋 Table of Contents

- [Architecture](#architecture)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Testing](#testing)
- [API Documentation](#api-documentation)
- [Deployment Options](#deployment-options)
- [Mac-Specific Considerations](#mac-specific-considerations)
- [Troubleshooting](#troubleshooting)
- [Advanced Usage](#advanced-usage)
- [Contributing](#contributing)

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    External Access                      │
│                                                         │
│  REST API                          gRPC Service        │
│  http://grpc.grpc-rest.local/      minikube-ip:30051   │
│           │                               │             │
└───────────┼───────────────────────────────┼─────────────┘
            │                               │
            ▼                               ▼
┌─────────────────────────────────────────────────────────┐
│                 Kubernetes Cluster                      │
│                      (Minikube)                         │
│                                                         │
│  ┌─────────────────┐    ┌─────────────────────────┐   │
│  │ NGINX Ingress   │    │    NodePort Service     │   │
│  │    Controller   │    │   REST: 30080           │   │
│  │                 │    │   gRPC: 30051           │   │
│  └─────────┬───────┘    └──────────┬──────────────┘   │
│            │                       │                   │
│  ┌─────────┴───────────────────────┴─────────────────┐ │
│  │              grpc-rest-app                        │ │
│  │           (2 replicas)                            │ │
│  │                                                   │ │
│  │  ┌─────────────┐      ┌─────────────┐            │ │
│  │  │   Pod 1     │      │   Pod 2     │            │ │
│  │  │             │      │             │            │ │
│  │  │ Flask :8080 │      │ Flask :8080 │            │ │
│  │  │ gRPC :50051 │      │ gRPC :50051 │            │ │
│  │  └─────────────┘      └─────────────┘            │ │
│  └───────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

## 📦 Prerequisites

- **Minikube** (tested on v1.32+)
- **kubectl** (compatible with your K8s version)
- **Docker** (for building images)
- **Python 3.11+** (for local testing)
- **curl** and **jq** (for REST testing)
- **grpcurl** (optional, for gRPC testing)

### Installation Commands

```bash
# macOS
brew install minikube kubectl grpcurl jq

# Verify installations
minikube version
kubectl version --client
```

## 🚀 Quick Start

### 1. Clone and Setup

```bash
git clone <your-repo-url>
cd grpc-rest-poc
```

### 2. Automated Deployment

```bash
# One-command setup
chmod +x scripts/setup.sh
./scripts/setup.sh
```

This script automatically:
- ✅ Starts Minikube (if not running)
- ✅ Configures Docker environment
- ✅ Builds the application image
- ✅ Creates Kubernetes namespace
- ✅ Enables Ingress addon
- ✅ Deploys all resources
- ✅ Waits for pods to be ready

### 3. Configure Host Resolution

**For Ingress access (macOS):**

```bash
# Get Minikube IP
MINIKUBE_IP=$(minikube ip)

# Add to /etc/hosts
sudo bash -c "echo '$MINIKUBE_IP grpc.grpc-rest.local' >> /etc/hosts"
```

### 4. Verify Deployment

```bash
kubectl get all -n grpc-ns
```

Expected output:
```
NAME                                 READY   STATUS    RESTARTS   AGE
pod/grpc-rest-app-xxxxxxxxx-xxxxx    1/1     Running   0          30s
pod/grpc-rest-app-xxxxxxxxx-xxxxx    1/1     Running   0          30s

NAME                                TYPE        CLUSTER-IP      PORT(S)
service/grpc-rest-service-grpc      ClusterIP   10.xxx.xxx.xxx  50051/TCP
service/grpc-rest-service-rest      ClusterIP   10.xxx.xxx.xxx  80/TCP
service/grpc-rest-nodeport          NodePort    10.xxx.xxx.xxx  8080:30080/TCP,50051:30051/TCP

NAME                            READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/grpc-rest-app   2/2     2            2           30s
```

## 🧪 Testing

### REST API Testing

#### Via Ingress (Recommended)
```bash
# Quick test
curl http://grpc.grpc-rest.local/

# All endpoints
curl http://grpc.grpc-rest.local/health
curl http://grpc.grpc-rest.local/greet/Kubernetes
```

#### Via NodePort
```bash
MINIKUBE_IP=$(minikube ip)
curl http://$MINIKUBE_IP:30080/
curl http://$MINIKUBE_IP:30080/health
curl http://$MINIKUBE_IP:30080/greet/World
```

#### Automated Testing
```bash
./scripts/test-rest.sh
```

### gRPC Testing

#### Using Python Client
```bash
# Via NodePort (easiest)
python3 test-grpc-client.py $(minikube ip) 30051 "Kubernetes"

# Via Port Forward
kubectl port-forward -n grpc-ns svc/grpc-rest-service-grpc 50051:50051 &
python3 test-grpc-client.py localhost 50051 "World"
```

#### Using grpcurl
```bash
# List services
grpcurl -plaintext $(minikube ip):30051 list

# Call SayHello method
grpcurl -plaintext -d '{"name": "SRE"}' $(minikube ip):30051 helloworld.Greeter/SayHello
```

#### Automated Testing
```bash
./scripts/test-grpc.sh
```

## 📚 API Documentation

### REST Endpoints

| Method | Endpoint | Description | Response |
|--------|----------|-------------|----------|
| GET | `/` | Service info | `{"message": "Hello from REST API!", "service": "gRPC-REST POC", "protocol": "HTTP/REST"}` |
| GET | `/health` | Health check | `{"status": "healthy", "protocol": "REST"}` |
| GET | `/greet/{name}` | Personalized greeting | `{"message": "Hello, {name}!", "protocol": "REST"}` |

### gRPC Methods

| Method | Request | Response | Description |
|--------|---------|----------|-------------|
| `SayHello` | `HelloRequest` | `HelloReply` | Returns greeting message |
| `SayHelloAgain` | `HelloRequest` | `HelloReply` | Returns another greeting |

### Protocol Buffers Schema

```protobuf
syntax = "proto3";

package helloworld;

service Greeter {
  rpc SayHello (HelloRequest) returns (HelloReply) {}
  rpc SayHelloAgain (HelloRequest) returns (HelloReply) {}
}

message HelloRequest {
  string name = 1;
}

message HelloReply {
  string message = 1;
}
```

## 🎛️ Deployment Options

### Method 1: Ingress (HTTP/REST only)
- **URL**: `http://grpc.grpc-rest.local/`
- **Port**: 80
- **Use Case**: Web browser access, HTTP clients

### Method 2: NodePort (Both protocols)
- **REST**: `http://<minikube-ip>:30080/`
- **gRPC**: `<minikube-ip>:30051`
- **Use Case**: Direct access, testing, CI/CD

### Method 3: Port Forward (Both protocols)
```bash
# REST
kubectl port-forward -n grpc-ns svc/grpc-rest-service-rest 8080:80

# gRPC
kubectl port-forward -n grpc-ns svc/grpc-rest-service-grpc 50051:50051
```

## 🍎 Mac-Specific Considerations

### Common macOS/Minikube Issues and Solutions

#### 1. Ingress Controller Issues
```bash
# If ingress isn't working
minikube addons disable ingress
minikube addons enable ingress

# Wait for ingress controller
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=300s
```

#### 2. Docker Environment
```bash
# Always ensure using Minikube's Docker
eval $(minikube docker-env)

# Verify
docker ps | grep k8s
```

#### 3. Host Resolution
```bash
# Alternative method for /etc/hosts
echo "$(minikube ip) grpc.grpc-rest.local" | sudo tee -a /etc/hosts
```

#### 4. Minikube Tunnel (if needed)
```bash
# For LoadBalancer services
sudo minikube tunnel
```

#### 5. Resource Limitations
```bash
# Start Minikube with more resources
minikube start --memory=4096 --cpus=2
```

## 🛠️ Troubleshooting

### Quick Diagnostics

```bash
# Check cluster status
minikube status
kubectl get nodes

# Check pod status
kubectl get pods -n grpc-ns
kubectl describe pods -n grpc-ns

# Check services
kubectl get svc -n grpc-ns
kubectl get endpoints -n grpc-ns

# Check ingress
kubectl get ingress -n grpc-ns
kubectl describe ingress -n grpc-ns
```

### Common Issues

| Issue | Symptoms | Solution |
|-------|----------|----------|
| Image not found | `ErrImagePull` | Run `eval $(minikube docker-env)` before building |
| Ingress 404 | Can't access via hostname | Check ingress controller, verify /etc/hosts |
| Connection refused | Network timeouts | Verify NodePort is correctly exposed |
| DNS resolution | `nslookup` fails | Add entry to /etc/hosts file |

### Log Analysis

```bash
# Application logs
kubectl logs -f -l app=grpc-rest-app -n grpc-ns

# Ingress controller logs
kubectl logs -n ingress-nginx -l app.kubernetes.io/name=ingress-nginx

# Events
kubectl get events -n grpc-ns --sort-by='.lastTimestamp'
```

## 📊 Advanced Usage

### Scaling

```bash
# Scale replicas
kubectl scale deployment grpc-rest-app --replicas=5 -n grpc-ns

# Watch scaling
kubectl get pods -w -n grpc-ns
```

### Resource Monitoring

```bash
# Resource usage
kubectl top pods -n grpc-ns
kubectl top nodes

# Resource requests/limits
kubectl describe deployment grpc-rest-app -n grpc-ns
```

### Performance Testing

```bash
# REST API load test
curl -w "@curl-format.txt" -o /dev/null http://grpc.grpc-rest.local/

# gRPC load test with ghz
ghz --insecure --proto helloworld.proto --call helloworld.Greeter/SayHello \
  -d '{"name":"LoadTest"}' -c 10 -n 1000 $(minikube ip):30051
```

### Service Mesh Integration

Ready for Istio/Linkerd integration:
- Service labels configured
- Health checks implemented
- Metrics endpoints available

## 📁 Project Structure

```
grpc-rest-poc/
├── README.md                    # This file
├── DEPLOYMENT_SUMMARY.md        # Quick reference guide
├── app.py                       # Main Python application
├── helloworld.proto             # Protocol Buffers definition
├── requirements.txt             # Python dependencies
├── Dockerfile                   # Container image
├── test-grpc-client.py          # Python gRPC client
├── .dockerignore                # Docker ignore patterns
├── scripts/
│   ├── setup.sh                 # Automated deployment
│   ├── test-rest.sh             # REST API tests
│   ├── test-grpc.sh             # gRPC tests
│   └── fix-ingress.sh           # Ingress troubleshooting
└── k8s/
    ├── deployment.yaml          # Kubernetes Deployment
    ├── service-rest.yaml        # REST Service (ClusterIP)
    ├── service-grpc.yaml        # gRPC Service (ClusterIP)
    ├── service-nodeport.yaml    # NodePort Service
    └── ingress.yaml             # Ingress Configuration
```

## 🧹 Cleanup

```bash
# Remove all resources
kubectl delete namespace grpc-ns

# Remove host entry
sudo sed -i '' '/grpc.grpc-rest.local/d' /etc/hosts

# Stop Minikube (optional)
minikube stop

# Delete Minikube cluster (optional)
minikube delete
```

## 🛣️ Next Steps

- [ ] **TLS/SSL**: Implement HTTPS with cert-manager
- [ ] **Authentication**: Add JWT/OAuth2 middleware
- [ ] **Observability**: Integrate Prometheus + Grafana
- [ ] **Service Mesh**: Deploy with Istio for advanced traffic management
- [ ] **CI/CD**: GitHub Actions for automated testing and deployment
- [ ] **Helm Charts**: Package as Helm chart for easy deployment
- [ ] **Multi-environment**: Staging and production configurations

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🔗 References

- [gRPC Documentation](https://grpc.io/docs/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Minikube Documentation](https://minikube.sigs.k8s.io/docs/)
- [NGINX Ingress Controller](https://kubernetes.github.io/ingress-nginx/)
- [Protocol Buffers](https://developers.google.com/protocol-buffers)

---

**Built with ❤️ for the DevOps/SRE community**

*If you find this project helpful, please give it a ⭐ and share it with your network!*