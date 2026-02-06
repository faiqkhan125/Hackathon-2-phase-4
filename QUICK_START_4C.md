# Phase 4C: Getting Started (5-Minute Quick Start)

## What You Need to Do RIGHT NOW

### 1️⃣ Prepare Your Secrets (2 minutes)

Edit `k8s-secrets.yaml` in the project root with these three values:

**a) DATABASE_URL** - Your Neon PostgreSQL async connection
- Go to: https://console.neon.tech → Your Project → Connection
- Choose "Pooler" and "asyncpg"
- Copy the full string (looks like: `postgresql+asyncpg://user:password@host/db`)

**b) BETTER_AUTH_SECRET** - 32-byte random string
- Run in PowerShell:
  ```powershell
  [Convert]::ToBase64String((1..32 | ForEach-Object { [byte](Get-Random -Minimum 0 -Maximum 255) }))
  ```
- Copy the output

**c) cohere-api-key** (optional)
- Leave as placeholder if you don't have it

Replace placeholders in `k8s-secrets.yaml`:
```yaml
stringData:
  database-url: "postgresql+asyncpg://YOUR_ACTUAL_USER:YOUR_ACTUAL_PASSWORD@YOUR_HOST:5432/YOUR_DB"
  better-auth-secret: "YOUR_BASE64_STRING_HERE"
  cohere-api-key: "placeholder"
```

### 2️⃣ Start Minikube (1 minute)

```powershell
minikube start
```

Wait for it to show "Done!" - takes 30-60 seconds

### 3️⃣ Run Deployment Script (2 minutes)

```powershell
cd c:\Users\OCS\Desktop\Phase 4
.\deploy-phase4c.ps1
```

The script will:
- ✓ Build Docker images
- ✓ Create Kubernetes secret
- ✓ Deploy with Helm
- ✓ Wait for pods
- ✓ Test endpoints

---

## That's It! Now Test It

### Open 3 terminals:

**Terminal 1: Backend**
```bash
kubectl port-forward svc/todo-backend 8000:8000
```

**Terminal 2: Frontend**
```bash
kubectl port-forward svc/todo-frontend 3000:3000
```

**Terminal 3: Test**
```bash
# Test backend
curl http://localhost:8000/health
curl http://localhost:8000/api/ping

# Open browser: http://localhost:3000
```

---

## If Something Goes Wrong

### Issue: Pods not ready?
```bash
kubectl logs -f deployment/todo-backend
```
Check the error and refer to PHASE_4C_GUIDE.md

### Issue: Database connection error?
- Verify DATABASE_URL in `k8s-secrets.yaml`
- Check format: `postgresql+asyncpg://user:password@host:5432/db`
- Verify Neon database is running

### Issue: Frontend can't reach backend?
```bash
kubectl exec -it deployment/todo-frontend -- \
  nslookup todo-backend
```

---

## Success Criteria ✅

You're done when:
- [ ] Both services show "deployed" (run `helm list`)
- [ ] Both pods show "1/1 Ready" (run `kubectl get pods`)
- [ ] `curl http://localhost:8000/health` returns `{"status":"ok",...}`
- [ ] `http://localhost:3000` loads in browser

---

## Full Checklists & Guides

- **Detailed Phase 4C Guide:** [PHASE_4C_GUIDE.md](PHASE_4C_GUIDE.md)
- **Checklist:** [PHASE_4C_CHECKLIST.md](PHASE_4C_CHECKLIST.md)
- **Troubleshooting:** See PHASE_4C_GUIDE.md → Troubleshooting Guide

---

## Key Commands Reference

```bash
# Check status
helm list                                    # Helm releases
kubectl get pods                             # Pod status
kubectl get svc                              # Services

# Logs and debugging
kubectl logs -f deployment/todo-backend
kubectl describe pod <pod-name>
kubectl exec -it deployment/todo-backend -- /bin/bash

# Port forward
kubectl port-forward svc/todo-backend 8000:8000
kubectl port-forward svc/todo-frontend 3000:3000

# Cleanup
helm uninstall todo-backend todo-frontend
kubectl delete secret todo-secrets
minikube stop
```

---

🚀 **Ready? Run:** `.\deploy-phase4c.ps1`

📖 **Need help?** Read [PHASE_4C_GUIDE.md](PHASE_4C_GUIDE.md)
