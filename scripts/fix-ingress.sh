#!/bin/bash

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

echo "=========================================="
echo "Ingress Troubleshooting & Fix"
echo "=========================================="

MINIKUBE_IP=$(minikube ip)
echo -e "\n${BLUE}Minikube IP: ${GREEN}$MINIKUBE_IP${NC}"

# Check 1: Verify /etc/hosts
echo -e "\n${YELLOW}[1] Checking /etc/hosts${NC}"
if grep -q "grpc-rest.local" /etc/hosts; then
    HOSTS_IP=$(grep "grpc-rest.local" /etc/hosts | awk '{print $1}' | head -n1)
    echo -e "${GREEN}✓ Entry found: $HOSTS_IP grpc-rest.local${NC}"
    
    if [ "$HOSTS_IP" != "$MINIKUBE_IP" ]; then
        echo -e "${RED}✗ WARNING: IP mismatch!${NC}"
        echo -e "  /etc/hosts has: $HOSTS_IP"
        echo -e "  Minikube IP is: $MINIKUBE_IP"
        echo -e "\n${YELLOW}Fixing /etc/hosts...${NC}"
        sudo sed -i.bak "s/.*grpc-rest.local.*/$MINIKUBE_IP grpc-rest.local/" /etc/hosts
        echo -e "${GREEN}✓ Updated /etc/hosts${NC}"
    fi
else
    echo -e "${RED}✗ No entry found${NC}"
    echo -e "${YELLOW}Adding to /etc/hosts...${NC}"
    echo "$MINIKUBE_IP grpc-rest.local" | sudo tee -a /etc/hosts
    echo -e "${GREEN}✓ Added to /etc/hosts${NC}"
fi

# Check 2: Ingress addon
echo -e "\n${YELLOW}[2] Checking Ingress Addon${NC}"
if minikube addons list | grep ingress | grep -q enabled; then
    echo -e "${GREEN}✓ Ingress addon is enabled${NC}"
else
    echo -e "${RED}✗ Ingress addon is disabled${NC}"
    echo -e "${YELLOW}Enabling ingress addon...${NC}"
    minikube addons enable ingress
    echo -e "${GREEN}✓ Ingress addon enabled${NC}"
    echo -e "${YELLOW}Waiting 30 seconds for controller to start...${NC}"
    sleep 30
fi

# Check 3: Ingress Controller Pods
echo -e "\n${YELLOW}[3] Checking Ingress Controller${NC}"
CONTROLLER_STATUS=$(kubectl get pods -n ingress-nginx -l app.kubernetes.io/component=controller 2>/dev/null | grep -c Running || echo "0")

if [ "$CONTROLLER_STATUS" -eq 0 ]; then
    echo -e "${RED}✗ Ingress controller not running${NC}"
    echo -e "${YELLOW}This may take a minute to start...${NC}"
    
    # Wait for controller
    echo -e "${YELLOW}Waiting for ingress controller (up to 2 minutes)...${NC}"
    kubectl wait --namespace ingress-nginx \
      --for=condition=ready pod \
      --selector=app.kubernetes.io/component=controller \
      --timeout=120s 2>/dev/null || true
    
    CONTROLLER_STATUS=$(kubectl get pods -n ingress-nginx -l app.kubernetes.io/component=controller 2>/dev/null | grep -c Running || echo "0")
fi

if [ "$CONTROLLER_STATUS" -gt 0 ]; then
    echo -e "${GREEN}✓ Ingress controller is running${NC}"
    kubectl get pods -n ingress-nginx -l app.kubernetes.io/component=controller
else
    echo -e "${RED}✗ Ingress controller failed to start${NC}"
    echo -e "${YELLOW}Checking controller logs...${NC}"
    kubectl logs -n ingress-nginx -l app.kubernetes.io/component=controller --tail=20
fi

# Check 4: Ingress Resource
echo -e "\n${YELLOW}[4] Checking Ingress Resource${NC}"
if kubectl get ingress grpc-rest-ingress -n grpc-ns &>/dev/null; then
    echo -e "${GREEN}✓ Ingress resource exists${NC}"
    kubectl get ingress grpc-rest-ingress -n grpc-ns
    
    # Check if it has an address
    INGRESS_ADDRESS=$(kubectl get ingress grpc-rest-ingress -n grpc-ns -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "")
    if [ -n "$INGRESS_ADDRESS" ]; then
        echo -e "${GREEN}✓ Ingress has address: $INGRESS_ADDRESS${NC}"
    else
        echo -e "${YELLOW}⚠ Ingress doesn't have an address yet${NC}"
    fi
    
    # Show ingress details
    echo -e "\n${BLUE}Ingress Details:${NC}"
    kubectl describe ingress grpc-rest-ingress -n grpc-ns | grep -A 10 "Rules:\|Backend:"
else
    echo -e "${RED}✗ Ingress resource not found${NC}"
fi

# Check 5: Backend Service
echo -e "\n${YELLOW}[5] Checking Backend Service${NC}"
if kubectl get svc grpc-rest-service-rest -n grpc-ns &>/dev/null; then
    echo -e "${GREEN}✓ Backend service exists${NC}"
    kubectl get svc grpc-rest-service-rest -n grpc-ns
    
    # Check endpoints
    ENDPOINTS=$(kubectl get endpoints grpc-rest-service-rest -n grpc-ns -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null || echo "")
    if [ -n "$ENDPOINTS" ]; then
        echo -e "${GREEN}✓ Service has endpoints: $ENDPOINTS${NC}"
    else
        echo -e "${RED}✗ Service has no endpoints!${NC}"
    fi
else
    echo -e "${RED}✗ Backend service not found${NC}"
fi

# Check 6: Test connectivity to ingress controller
echo -e "\n${YELLOW}[6] Testing Ingress Controller Directly${NC}"
INGRESS_PORT=$(kubectl get svc -n ingress-nginx ingress-nginx-controller -o jsonpath='{.spec.ports[?(@.name=="http")].nodePort}' 2>/dev/null || echo "")

if [ -n "$INGRESS_PORT" ]; then
    echo -e "${BLUE}Ingress NodePort: $INGRESS_PORT${NC}"
    echo -e "${YELLOW}Testing connection to ingress controller...${NC}"
    
    if curl -s --connect-timeout 5 -H "Host: grpc-rest.local" http://$MINIKUBE_IP:$INGRESS_PORT/ > /dev/null 2>&1; then
        echo -e "${GREEN}✓ Ingress controller is responding${NC}"
    else
        echo -e "${RED}✗ Ingress controller not responding${NC}"
    fi
fi

# Check 7: Test direct to service (bypass ingress)
echo -e "\n${YELLOW}[7] Testing Service Directly (Bypass Ingress)${NC}"
POD_NAME=$(kubectl get pods -n grpc-ns -l app=grpc-rest-app -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")

if [ -n "$POD_NAME" ]; then
    echo -e "${BLUE}Testing pod directly via port-forward...${NC}"
    kubectl port-forward -n grpc-ns $POD_NAME 8888:8080 > /dev/null 2>&1 &
    PF_PID=$!
    sleep 2
    
    if curl -s http://localhost:8888/health > /dev/null 2>&1; then
        echo -e "${GREEN}✓ Pod is responding (service is healthy)${NC}"
        RESPONSE=$(curl -s http://localhost:8888/)
        echo -e "${BLUE}Response: $RESPONSE${NC}"
    else
        echo -e "${RED}✗ Pod is not responding${NC}"
    fi
    
    kill $PF_PID 2>/dev/null || true
    sleep 1
fi

# Check 8: Ingress Class
echo -e "\n${YELLOW}[8] Checking Ingress Class${NC}"
kubectl get ingressclass 2>/dev/null || echo "No ingress classes found"

INGRESS_CLASS=$(kubectl get ingress grpc-rest-ingress -n grpc-ns -o jsonpath='{.spec.ingressClassName}' 2>/dev/null || echo "")
if [ -n "$INGRESS_CLASS" ]; then
    echo -e "${BLUE}Ingress uses class: $INGRESS_CLASS${NC}"
    if kubectl get ingressclass $INGRESS_CLASS &>/dev/null; then
        echo -e "${GREEN}✓ IngressClass '$INGRESS_CLASS' exists${NC}"
    else
        echo -e "${RED}✗ IngressClass '$INGRESS_CLASS' not found${NC}"
    fi
fi

# Check 9: Test with curl using Host header
echo -e "\n${YELLOW}[9] Testing Ingress with Host Header${NC}"
if [ -n "$INGRESS_PORT" ]; then
    echo -e "${BLUE}Testing: curl -H 'Host: grpc-rest.local' http://$MINIKUBE_IP:$INGRESS_PORT/${NC}"
    RESPONSE=$(curl -s -H "Host: grpc-rest.local" http://$MINIKUBE_IP:$INGRESS_PORT/ 2>&1 || echo "FAILED")
    
    if [[ "$RESPONSE" == *"Hello from REST API"* ]]; then
        echo -e "${GREEN}✓ Ingress routing is working!${NC}"
        echo -e "${BLUE}Response: $RESPONSE${NC}"
    else
        echo -e "${RED}✗ Ingress routing not working${NC}"
        echo -e "${BLUE}Response: $RESPONSE${NC}"
    fi
fi

# Check 10: Final test with domain
echo -e "\n${YELLOW}[10] Testing with grpc-rest.local${NC}"
echo -e "${BLUE}Testing: curl http://grpc-rest.local/${NC}"

# Try with timeout
RESPONSE=$(curl -s --connect-timeout 10 http://grpc-rest.local/ 2>&1 || echo "FAILED")

if [[ "$RESPONSE" == *"Hello from REST API"* ]]; then
    echo -e "${GREEN}✓✓✓ SUCCESS! Ingress is working!${NC}"
    echo -e "${BLUE}Response: $RESPONSE${NC}"
else
    echo -e "${RED}✗ Still not working via grpc-rest.local${NC}"
    echo -e "${BLUE}Response: $RESPONSE${NC}"
fi

# Summary
echo -e "\n=========================================="
echo -e "${BLUE}Summary & Next Steps${NC}"
echo -e "==========================================\n"

echo -e "${YELLOW}If ingress is still not working, try:${NC}\n"

echo "1. Restart the ingress controller:"
echo "   kubectl delete pods -n ingress-nginx -l app.kubernetes.io/component=controller"
echo ""

echo "2. Recreate the ingress resource:"
echo "   kubectl delete ingress grpc-rest-ingress -n grpc-ns"
echo "   kubectl apply -f k8s/ingress.yaml"
echo ""

echo "3. Check tunnel is running:"
echo "   ps aux | grep 'minikube tunnel'"
echo ""

echo "4. Try accessing via NodePort instead:"
echo "   curl -H 'Host: grpc-rest.local' http://$MINIKUBE_IP:$INGRESS_PORT/"
echo ""

echo "5. Use port-forward as reliable alternative:"
echo "   kubectl port-forward -n grpc-ns svc/grpc-rest-service-rest 8080:80"
echo "   curl http://localhost:8080/"
echo ""

echo -e "${YELLOW}Minikube tunnel must stay running for ingress to work!${NC}"
