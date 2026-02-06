# Phase 4C: Quick Start Checklist

## ✅ Pre-Deployment Checklist

### Environment Setup
- [ ] Minikube is installed
  ```powershell
  minikube version
  ```
- [ ] Minikube is running
  ```powershell
  minikube status
  # Should show: minikube: Running
  ```
- [ ] kubectl is configured
  ```powershell
  kubectl cluster-info
  ```
- [ ] Helm is installed
  ```powershell
  helm version --short
  ```
- [ ] Docker CLI is available
  ```powershell
  docker version --client
  ```

### Configuration Files Ready
- [ ] `k8s-secrets.yaml` exists in project root
- [ ] `charts/todo-backend/` Helm chart exists
- [ ] `charts/todo-frontend/` Helm chart exists
- [ ] `frontend/` has Dockerfile
- [ ] `backend/` has Dockerfile

### Secrets Configuration (CRITICAL!)
- [ ] Neon PostgreSQL connection string ready
  - Format: `postgresql+asyncpg://user:password@host:5432/dbname`
  - Get from: https://console.neon.tech → Your Project → Connection string
  - Must include `+asyncpg` driver
  
- [ ] BETTER_AUTH_SECRET generated
  ```powershell
  # Generate 32-byte base64 string:
  [Convert]::ToBase64String((1..32 | ForEach-Object { [byte](Get-Random -Minimum 0 -Maximum 255) }))
  ```

- [ ] `k8s-secrets.yaml` updated with actual values:
  ```yaml
  database-url: "postgresql+asyncpg://YOUR_USER:YOUR_PASSWORD@YOUR_HOST:5432/YOUR_DB"
  better-auth-secret: "YOUR_GENERATED_STRING_HERE"
  cohere-api-key: "placeholder_or_your_key"
  ```

---

## 🚀 Deployment Steps

### Step 1: Run Automated Deployment
```powershell
cd c:\Users\OCS\Desktop\Phase 4
.\deploy-phase4c.ps1
```

**What the script does:**
- ✓ Checks all prerequisites
- ✓ Configures Docker for Minikube
- ✓ Builds backend image
- ✓ Builds frontend image
- ✓ Creates Kubernetes secret
- ✓ Deploys both services with Helm
- ✓ Waits for pods to be ready
- ✓ Tests health endpoints

**Expected time:** 3-5 minutes

---

## ✔️ Post-Deployment Validation

### Step 2: Verify Deployment Success
```powershell
.\validate-deployment.ps1
```

**Checks performed:**
- Cluster status
- Deployment count
- Pod readiness
- Service creation
- Secret availability
- Endpoint responsiveness
- Resource usage

### Step 3: Manual Verification

#### Check Helm releases:
```bash
helm list

# Should show:
# NAME              STATUS  
# todo-backend      deployed
# todo-frontend     deployed
```

#### Check pods:
```bash
kubectl get pods -o wide

# Should show (both Running & Ready 1/1):
# NAME                              READY   STATUS
# todo-backend-xxxxx                1/1     Running
# todo-frontend-xxxxx               1/1     Running
```

#### Check services:
```bash
kubectl get svc

# Should show (both with ClusterIP):
# NAME              TYPE        CLUSTER-IP
# todo-backend      ClusterIP   10.x.x.x
# todo-frontend     ClusterIP   10.x.x.x
```

---

## 🧪 Testing

### Terminal 1: Port-forward Backend
```bash
kubectl port-forward svc/todo-backend 8000:8000
```

### Terminal 2: Test Backend Health (from new terminal)
```bash
curl http://localhost:8000/health
# Expected: {"status":"ok","project":"Todo API"}

curl http://localhost:8000/api/ping
# Expected: {"message":"pong"}

curl http://localhost:8000/test-db
# Expected: {"status":"ok","db":"connected"} or error if DB unreachable
```

### Terminal 3: Port-forward Frontend
```bash
kubectl port-forward svc/todo-frontend 3000:3000
```

### Terminal 4: Access Frontend
```
Open browser: http://localhost:3000
```

### Chatbot Test
1. Sign up at http://localhost:3000
2. Navigate to Chatbot tab
3. Send test message
4. Check backend logs:
   ```bash
   kubectl logs -f deployment/todo-backend | grep "Incoming Request"
   ```

---

## 🔧 Troubleshooting Quick Reference

### Problem: ImagePullBackOff
```bash
# Check images in Minikube
minikube image ls | grep todo

# If not present, rebuild:
docker build -t todo-backend:latest backend/
docker build -t todo-frontend:latest frontend/
```

### Problem: CrashLoopBackOff
```bash
# Check pod logs
kubectl logs deployment/todo-backend

# Describe pod for details
kubectl describe pod todo-backend-xxxxx

# Check previous logs
kubectl logs deployment/todo-backend --previous
```

### Problem: Database Connection Error
```bash
# Verify secret
kubectl get secret todo-secrets -o yaml | grep database-url

# Check if DATABASE_URL format is correct:
# ✓ postgresql+asyncpg://user:pass@host:5432/db
# ✗ postgresql://... (missing +asyncpg)
```

### Problem: Frontend Can't Reach Backend
```bash
# Test DNS resolution from frontend pod
kubectl exec -it deployment/todo-frontend -- nslookup todo-backend

# Test HTTP connectivity
kubectl exec -it deployment/todo-frontend -- wget -O - http://todo-backend:8000/health
```

### Problem: Pods Not Ready (Readiness Probe Failing)
```bash
# Check probe timeout
kubectl get deployment todo-backend -o yaml | grep -A 10 "readinessProbe"

# Test health endpoint directly
kubectl exec -it deployment/todo-backend -- curl http://localhost:8000/health

# Check if backend needs more startup time
# Update initialDelaySeconds in deployment if needed
```

---

## 📊 Deployment Checklist

After running scripts, verify:

| Item | Status | Check Command |
|------|--------|---------------|
| Minikube running | [ ] | `minikube status` |
| kubectl connected | [ ] | `kubectl cluster-info` |
| Docker in Minikube | [ ] | `docker ps` |
| Images built | [ ] | `minikube image ls \| grep todo` |
| Secret created | [ ] | `kubectl get secret todo-secrets` |
| Backend deployed | [ ] | `helm list \| grep todo-backend` |
| Frontend deployed | [ ] | `helm list \| grep todo-frontend` |
| Pods running | [ ] | `kubectl get pods` |
| Services created | [ ] | `kubectl get svc \| grep todo` |
| Health check | [ ] | `curl http://localhost:8000/health` |
| API ping | [ ] | `curl http://localhost:8000/api/ping` |
| DB test | [ ] | `curl http://localhost:8000/test-db` |
| Frontend loads | [ ] | Browser: `http://localhost:3000` |

---

## 🧹 Cleanup Commands

### Stop port-forwards:
```bash
# Kill all kubectl port-forward processes
Get-Process | Where-Object { $_.ProcessName -match "kubectl" } | Stop-Process

# Or manually Ctrl+C in each terminal
```

### Uninstall Helm releases:
```bash
helm uninstall todo-backend
helm uninstall todo-frontend
```

### Delete Kubernetes secret:
```bash
kubectl delete secret todo-secrets
```

### Stop Minikube:
```bash
minikube stop
```

### Delete Minikube (complete cleanup):
```bash
minikube delete
```

---

## 📚 Additional Resources

### Documentation
- [PHASE_4C_GUIDE.md](PHASE_4C_GUIDE.md) - Detailed deployment guide
- [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) - Comprehensive reference

### Useful Commands
```bash
# Monitor
kubectl get pods -w
kubectl logs -f deployment/todo-backend

# Debug
kubectl describe pod <pod-name>
kubectl exec -it <pod-name> -- /bin/bash
kubectl port-forward svc/<service> 8000:8000

# Helm
helm list
helm status todo-backend
helm upgrade todo-backend charts/todo-backend
helm rollback todo-backend
```

---

## 🎯 Definition of Done (Phase 4C Complete)

Phase 4C is complete when:
- ✅ Both Docker images built successfully
- ✅ Kubernetes secret `todo-secrets` created
- ✅ Both Helm releases deployed (`helm list`)
- ✅ Both pods running and ready (`kubectl get pods` shows 1/1 Ready)
- ✅ Backend health check responds (`curl http://localhost:8000/health`)
- ✅ Frontend accessible (`http://localhost:3000`)
- ✅ Database connection working (`curl http://localhost:8000/test-db`)
- ✅ Chatbot endpoint responding to messages

---

## 📋 Example: Complete Successful Run

```
✓ Minikube running
✓ Docker context configured
✓ docker build: todo-backend:latest (Built in 45s)
✓ docker build: todo-frontend:latest (Built in 1m 23s)
✓ kubectl apply: Secret todo-secrets created
✓ helm install: todo-backend deployed
✓ helm install: todo-frontend deployed
✓ Waiting for pods...
  ✓ todo-backend-xxxxx (Running, Ready)
  ✓ todo-frontend-xxxxx (Running, Ready)
✓ Health check: 200 OK
✓ API ping: 200 OK
✓ Frontend: 200 OK

Ready for testing!
```

---

⏱️ **Estimated Total Time:** 
- Prerequisites: 5 min
- Secrets setup: 2 min
- Deployment script: 5 min
- Validation: 2 min
- Manual testing: 10 min
- **Total: ~25 minutes**

🚀 **Next Steps After Phase 4C:**
- Test chatbot end-to-end
- Run security validation
- Performance load testing
- Document into IMPLEMENTATION_LOG.md
- Proceed to Phase 4D (optional enhancements)
