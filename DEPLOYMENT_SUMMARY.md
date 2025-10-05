# Deployment Summary

**Quick Reference Guide for gRPC + REST Communication POC on Kubernetes**

This document provides a condensed reference for deploying and testing the gRPC-REST POC. For detailed documentation, see [README.md](README.md).

## 🚀 One-Command Deployment

```bash
./scripts/setup.sh && echo "$(minikube ip) grpc.grpc-rest.local" | sudo tee -a /etc/hosts
```

## 📋 Deployment Checklist

### ✅ Prerequisites
- [x] Minikube running (`minikube start`)
- [x] kubectl configured
- [x] Docker daemon accessible
- [x] Scripts have execute permissions (`chmod +x scripts/*.sh`)

### ✅ Core Resources Deployed
- [x] Namespace: `grpc-ns`
- [x] Deployment: `grpc-rest-app` (2 replicas)
- [x] Services: ClusterIP (REST + gRPC) + NodePort
- [x] Ingress: NGINX controller with hostname routing
- [x] Image: `grpc-rest-helloworld:latest` (built locally)

## 🌐 Access Methods Summary

| Protocol | Method | URL/Address | Port | Status |
|----------|--------|-------------|------|---------|
| REST | Ingress | `http://grpc.grpc-rest.local/` | 80 | ✅ Primary |
| REST | NodePort | `http://<minikube-ip>:30080/` | 30080 | ✅ Direct |
| gRPC | NodePort | `<minikube-ip>:30051` | 30051 | ✅ Direct |
| gRPC | Port Forward | `localhost:50051` | 50051 | ✅ Development |

## ⚡ Quick Test Commands

### REST API
```bash
# Via Ingress (requires /etc/hosts entry)
curl http://grpc.grpc-rest.local/health

# Via NodePort (always works)
curl http://$(minikube ip):30080/health
```

### gRPC Service
```bash
# Using Python client
python3 test-grpc-client.py $(minikube ip) 30051 "DevOps"

# Using grpcurl
grpcurl -plaintext -d '{"name": "SRE"}' $(minikube ip):30051 helloworld.Greeter/SayHello
```

## 🛠️ Essential Commands

### Deployment
```bash
# Full setup
./scripts/setup.sh

# Manual steps
eval $(minikube docker-env)
docker build -t grpc-rest-helloworld:latest .
kubectl apply -f k8s/
```

### Monitoring
```bash
# Check status
kubectl get all -n grpc-ns

# View logs
kubectl logs -f -l app=grpc-rest-app -n grpc-ns

# Debug pods
kubectl describe pods -n grpc-ns
```

### Testing
```bash
# Automated tests
./scripts/test-rest.sh
./scripts/test-grpc.sh

# Manual health checks
kubectl get pods -n grpc-ns
kubectl get endpoints -n grpc-ns
```

## 🍎 macOS-Specific Notes

### Required Host Entry
```bash
# Add to /etc/hosts for ingress access
echo "$(minikube ip) grpc.grpc-rest.local" | sudo tee -a /etc/hosts
```

### Common Issues & Quick Fixes
```bash
# Ingress not working
minikube addons disable ingress && minikube addons enable ingress

# Docker build fails
eval $(minikube docker-env)

# Tunnel required for LoadBalancer (if using)
sudo minikube tunnel
```

## 📊 Architecture Overview

```
External → Ingress/NodePort → Services → Pods (Flask:8080 + gRPC:50051)
```

**Key Points:**
- Single Python app serves both protocols
- Ingress handles REST traffic with hostname routing
- NodePort provides direct access to both protocols  
- 2 replicas ensure high availability

## 🔍 Validation Steps

### 1. Pod Health
```bash
kubectl get pods -n grpc-ns
# Expected: 2/2 pods Running

kubectl logs -l app=grpc-rest-app -n grpc-ns --tail=10
# Expected: No errors, both servers started
```

### 2. Service Connectivity
```bash
kubectl get endpoints -n grpc-ns
# Expected: Endpoints populated for both services

kubectl get svc -n grpc-ns
# Expected: ClusterIP and NodePort services ready
```

### 3. Ingress Configuration
```bash
kubectl get ingress -n grpc-ns
# Expected: ADDRESS field populated (Minikube IP)

kubectl describe ingress grpc-rest-ingress -n grpc-ns
# Expected: Backend service correctly configured
```

### 4. End-to-End Tests
```bash
# REST endpoint test
curl -f http://grpc.grpc-rest.local/health
# Expected: {"status": "healthy", "protocol": "REST"}

# gRPC service test
python3 test-grpc-client.py $(minikube ip) 30051 "Test"
# Expected: "Hello, Test! (via gRPC)"
```

## 🚨 Troubleshooting Quick Reference

| Problem | Symptom | Solution |
|---------|---------|----------|
| Image not found | `ErrImagePull` | `eval $(minikube docker-env)` + rebuild |
| Ingress 404 | Browser shows 404 | Check /etc/hosts + ingress addon |
| Connection refused | Network timeout | Verify NodePort service exists |
| Pods pending | Pods stuck in Pending | Check resource limits + node status |

### Debug Commands
```bash
# Complete cluster overview
kubectl get all -A

# Resource usage
kubectl top nodes
kubectl top pods -n grpc-ns

# Event logs
kubectl get events -n grpc-ns --sort-by='.lastTimestamp'

# Ingress controller status
kubectl get pods -n ingress-nginx
```

## 🧹 Cleanup

```bash
# Full cleanup
kubectl delete namespace grpc-ns
sudo sed -i '' '/grpc.grpc-rest.local/d' /etc/hosts

# Optional: Reset Minikube
minikube stop && minikube delete
```

## 📈 Performance Expectations

- **Startup Time**: ~30-60 seconds (depends on image pull)
- **Response Time**: <50ms (local cluster)
- **Concurrent Requests**: 100+ (default Flask threads)
- **Resource Usage**: ~100-200MB RAM per pod

## 📝 Success Indicators

✅ All pods in `Running` state  
✅ Services have populated endpoints  
✅ Ingress shows Minikube IP in ADDRESS  
✅ REST API responds with 200 OK  
✅ gRPC client connects successfully  
✅ Health checks return "healthy"  

## 🔄 Common Development Workflow

```bash
# 1. Make code changes
vim app.py

# 2. Rebuild and update
eval $(minikube docker-env)
docker build -t grpc-rest-helloworld:latest .
kubectl rollout restart deployment/grpc-rest-app -n grpc-ns

# 3. Test changes
./scripts/test-rest.sh
./scripts/test-grpc.sh
```

---

**💡 Pro Tips:**
- Use `kubectl port-forward` for development debugging
- Monitor logs with `kubectl logs -f` during testing
- Scale replicas with `kubectl scale deployment grpc-rest-app --replicas=N -n grpc-ns`
- Use `minikube service list` to see all exposed services

For complete documentation, troubleshooting, and advanced configurations, see [README.md](README.md).