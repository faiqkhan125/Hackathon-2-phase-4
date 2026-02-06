# Phase 4C: Minikube Deployment & Testing

## Overview
Phase 4C automates the entire deployment process: building Docker images in Minikube, creating Kubernetes secrets, deploying with Helm, and verifying all services are running.

---

## Prerequisites Checklist
- [ ] Minikube installed and running (`minikube start`)
- [ ] kubectl configured and accessible
- [ ] Helm 3+ installed
- [ ] Docker CLI available on your system
- [ ] `k8s-secrets.yaml` edited with real values (see below)

---

## Step 0: Prepare Your Secrets

### Important: Edit `k8s-secrets.yaml` BEFORE running deployment!

#### 1. Get your Neon PostgreSQL connection string:
1. Go to Neon Dashboard: https://console.neon.tech
2. Select your project → Connection string
3. Choose "Pooler" and "asyncpg" driver
4. Copy the full connection string (format: `postgresql+asyncpg://user:password@host/dbname`)

#### 2. Generate a strong BETTER_AUTH_SECRET:
```bash
# On Linux/macOS:
openssl rand -base64 32

# On Windows (if you have Git Bash or WSL):
openssl rand -base64 32

# Alternatively, use PowerShell:
[Convert]::ToBase64String((1..32 | ForEach-Object { [byte](Get-Random -Minimum 0 -Maximum 255) }))

# Or online: https://www.base64encode.org/ (generate random text first)
```

#### 3. Edit `k8s-secrets.yaml`:
```yaml
stringData:
  database-url: "postgresql+asyncpg://YOUR_USER:YOUR_PASSWORD@YOUR_HOST:5432/YOUR_DB"
  better-auth-secret: "YOUR_BASE64_STRING_HERE"
  cohere-api-key: "optional_or_placeholder"
```

---

## Step 1: Run Automated Deployment

### Option A: Full Automated Deployment (Recommended)
```powershell
# From project root directory
.\deploy-phase4c.ps1
```

The script will:
1. ✓ Check all prerequisites
2. ✓ Configure Docker for Minikube
3. ✓ Build both Docker images
4. ✓ Create Kubernetes secrets
5. ✓ Deploy with Helm
6. ✓ Wait for pods to be ready
7. ✓ Test health endpoints

### Option B: Manual Step-by-Step

#### 1a. Connect Docker to Minikube:
```powershell
# Windows PowerShell
minikube docker-env | Invoke-Expression

# Or get the environment setup command:
minikube docker-env
# Then manually export the shown variables
```

#### 1b. Build backend image:
```bash
cd backend
docker build -t todo-backend:latest .
cd ..
```

#### 1c. Build frontend image:
```bash
cd frontend
docker build -t todo-frontend:latest .
cd ..
```

#### 1d. Verify images in Minikube:
```bash
minikube image ls | grep todo
```
Output should show both images.

#### 1e. Create Kubernetes secret:
```bash
# First, edit k8s-secrets.yaml with real values!
kubectl apply -f k8s-secrets.yaml
```

#### 1f. Deploy with Helm:
```bash
# Backend
helm install todo-backend charts/todo-backend \
  --set image.repository=todo-backend \
  --set image.pullPolicy=Never

# Frontend
helm install todo-frontend charts/todo-frontend \
  --set image.repository=todo-frontend \
  --set image.pullPolicy=Never \
  --set apiUrl="http://todo-backend:8000/api"
```

---

## Step 2: Verify Deployments

### Check Helm releases:
```bash
helm list

# Expected output:
# NAME              NAMESPACE  REVISION  UPDATED  STATUS    CHART
# todo-backend      default    1         ...      deployed  todo-backend-0.1.0
# todo-frontend     default    1         ...      deployed  todo-frontend-0.1.0
```

### Check Kubernetes services:
```bash
kubectl get svc

# Expected output:
# NAME              TYPE        CLUSTER-IP    EXTERNAL-IP   PORT(S)
# kubernetes        ClusterIP   10.96.0.1     <none>        443/TCP
# todo-backend      ClusterIP   10.x.x.x      <none>        8000/TCP
# todo-frontend     ClusterIP   10.x.x.x      <none>        3000/TCP
```

### Check pod status:
```bash
# Real-time pod monitoring
kubectl get pods -w

# Pod details
kubectl get pods -o wide

# Expected: Both pods should be Running and Ready (1/1)
```

### Wait for pods to be ready:
```bash
# Poll until ready
kubectl rollout status deployment/todo-backend
kubectl rollout status deployment/todo-frontend
```

---

## Step 3: Access Services

### Port-forward Backend:
```bash
# Terminal 1
kubectl port-forward svc/todo-backend 8000:8000

# In another terminal, test endpoints:
curl http://localhost:8000/health
curl http://localhost:8000/api/ping
curl http://localhost:8000/test-db
```

Expected responses:
```json
// /health
{"status":"ok","project":"Todo API"}

// /api/ping
{"message":"pong"}

// /test-db
{"status":"ok","db":"connected"}
```

### Port-forward Frontend:
```bash
# Terminal 2
kubectl port-forward svc/todo-frontend 3000:3000

# Open browser: http://localhost:3000
```

### Access via Minikube tunnel (all services at once):
```bash
minikube tunnel

# Then services accessible at their internal IPs
# (useful if port-forward doesn't work)
```

---

## Step 4: Test Chatbot End-to-End

### 1. Sign Up
- Open http://localhost:3000
- Click "Sign Up"
- Create account with email and password

### 2. Verify Backend Connection
- Dashboard should load tasks (empty if no tasks created)
- Check browser console (F12) for any API errors
- In terminal, check backend logs:
  ```bash
  kubectl logs -f deployment/todo-backend | grep "Incoming Request"
  ```

### 3. Navigate to Chatbot
- Look for "Chatbot" tab or section in frontend
- Messages should integrate with OpenAI Agents

### 4. Test Chat Message
- Type message for todo management (e.g., "Add a task to buy groceries")
- OpenAI Agent should:
  1. Receive message
  2. Parse natural language
  3. Call appropriate MCP tool
  4. Return result to user

### 5. Verify In Logs
```bash
# Backend logs should show:
# 1. Incoming POST request to /api/chat
# 2. Tool execution (if applicable)
# 3. Response sent

kubectl logs -f deployment/todo-backend
```

---

## Troubleshooting Guide

### ImagePullBackOff Error

**Problem**: Pods stuck with "ImagePullBackOff"

**Solution**:
```bash
# Verify images are in Minikube
minikube image ls

# Ensure imagePullPolicy is Never
helm list
kubectl get deployment -o yaml | grep imagePullPolicy

# If not set, upgrade Helm release:
helm upgrade todo-backend charts/todo-backend \
  --set image.repository=todo-backend \
  --set image.pullPolicy=Never
```

### CrashLoopBackOff Error

**Problem**: Pods keep restarting

**Solution**:
```bash
# Get pod name
kubectl get pods

# Describe pod for error details
kubectl describe pod todo-backend-xxxxx

# Check logs
kubectl logs todo-backend-xxxxx
kubectl logs todo-backend-xxxxx --previous

# Common causes:
# 1. Database connection failed → Check DATABASE_URL secret
# 2. Missing env variables → kubectl get secret todo-secrets -o yaml
# 3. Port already in use → kubectl port-forward might help
```

### Database Connection Failed

**Problem**: Backend logs show "database connection error"

**Solution**:
```bash
# Verify secret contains correct values
kubectl get secret todo-secrets -o yaml

# Test database connectivity from pod
kubectl exec -it deployment/todo-backend -- python -c "
import asyncio
import asyncpg
import os

async def test_db():
    db_url = os.getenv('DATABASE_URL')
    print(f'Connecting to: {db_url[:50]}...')
    try:
        conn = await asyncpg.connect(db_url)
        result = await conn.fetchval('SELECT 1')
        print(f'✓ Connected! Result: {result}')
        await conn.close()
    except Exception as e:
        print(f'✗ Failed: {e}')

asyncio.run(test_db())
"

# Common issues:
# 1. Wrong connection string format (must have +asyncpg)
# 2. Neon database not accessible from Minikube
# 3. Firewall blocking connection
```

### Frontend Can't Reach Backend

**Problem**: Frontend shows API errors, CORS issues

**Solution**:
```bash
# Check if backend service is accessible
kubectl exec -it deployment/todo-frontend -- nslookup todo-backend

# Test from frontend pod
kubectl exec -it deployment/todo-frontend -- wget -O - http://todo-backend:8000/health

# Verify CORS settings in backend
kubectl logs deployment/todo-backend | grep "CORS\|allow_origin"

# If CORS is an issue, update backend config
```

### Pods Not Ready (Liveness/Readiness Probe Failed)

**Problem**: Pods show "0/1" in ready state

**Solution**:
```bash
# Check probe failures
kubectl describe pod todo-backend-xxxxx | grep -A 5 "Readiness\|Liveness"

# Check if health endpoint exists
kubectl exec -it deployment/todo-backend -- curl http://localhost:8000/health

# Check probe timeout/delay settings
# In deployment template, increase initialDelaySeconds if app takes time to start
```

### Port-Forward Not Working

**Problem**: Port-forward hangs or refuses connection

**Solution**:
```bash
# Kill existing port-forward processes
Get-Process | Where-Object { $_.ProcessName -match "kubectl" } | Stop-Process

# Try again with verbose output
kubectl port-forward svc/todo-backend 8000:8000 -v=5

# Use Minikube tunnel instead
minikube tunnel

# Or expose service with NodePort
kubectl patch svc todo-backend -p '{"spec":{"type":"NodePort"}}'
minikube service todo-backend
```

### Check All Resources

```bash
# Complete system overview
kubectl get all

# Pod resource usage
kubectl top pods

# Node resource usage
kubectl top nodes

# Get all events
kubectl get events --sort-by='.lastTimestamp'
```

---

## Useful Commands Reference

```bash
# Monitoring
kubectl get pods -w                          # Watch pods
kubectl logs -f deployment/todo-backend      # Follow backend logs
kubectl logs -f deployment/todo-frontend     # Follow frontend logs

# Debugging
kubectl describe pod <pod-name>              # Detailed pod info
kubectl exec -it <pod-name> -- /bin/bash    # Shell into pod
kubectl port-forward svc/<service> 8000:8000 # Local port access

# Helm Management
helm list                                    # List releases
helm status todo-backend                     # Release status
helm upgrade todo-backend charts/todo-backend # Update release
helm rollback todo-backend                   # Rollback to previous
helm uninstall todo-backend                  # Uninstall release

# Kubernetes Info
kubectl get svc                              # Services
kubectl get secret                           # Secrets
kubectl get configmap                        # ConfigMaps
kubectl get endpoints                        # Service endpoints

# Cleanup
helm uninstall todo-backend todo-frontend
kubectl delete secret todo-secrets
minikube stop
minikube delete
```

---

## Deployment Checklist

- [ ] Minikube running: `minikube status`
- [ ] k8s-secrets.yaml edited with real values
- [ ] Docker images built: `minikube image ls | grep todo`
- [ ] Secret created: `kubectl get secret todo-secrets`
- [ ] Helm releases deployed: `helm list`
- [ ] Pods ready: `kubectl get pods` (should be 2/2 Running)
- [ ] Services created: `kubectl get svc`
- [ ] Backend health check passing: `curl http://localhost:8000/health`
- [ ] Frontend accessible: `http://localhost:3000`
- [ ] Chatbot endpoint responding

---

## What's Next?

✅ Phase 4C Complete when:
- Both pods are Running and Ready
- Backend responds to health checks
- Frontend loads in browser
- Basic chatbot integration works

🎯 Optional improvements (Phase 4D):
- Set up Ingress for better access
- Add monitoring with Prometheus/Grafana
- Configure persistent volumes for database
- Set up CI/CD pipeline
- Performance optimization
