# Phase 4B: Kubernetes Deployment Guide

## Prerequisites
- Minikube installed and running: `minikube start`
- kubectl configured
- Docker CLI access to Minikube: `minikube docker-env`
- Neon PostgreSQL connection string ready

---

## Step 1: Set Up Kubernetes Secrets

### 1a. Edit `k8s-secrets.yaml` with your actual values:

```bash
# Get your Neon connection string from Neon dashboard
# Format: postgresql+asyncpg://user:password@host:port/dbname

# Generate a strong BETTER_AUTH_SECRET:
openssl rand -base64 32
```

### 1b. Replace placeholders in `k8s-secrets.yaml`:
- `DATABASE_URL`: Your Neon PostgreSQL async connection string
- `better-auth-secret`: Generated random string from above
- `cohere-api-key`: Your Cohere API key (or use placeholder if not needed)

### 1c. Create the secret in Minikube:
```bash
kubectl apply -f k8s-secrets.yaml
```

Verify:
```bash
kubectl get secrets
kubectl describe secret todo-secrets
```

---

## Step 2: Build Docker Images in Minikube

### 2a. Connect to Minikube Docker daemon:
```powershell
# Windows PowerShell
minikube docker-env | Invoke-Expression
```

Or manually set Docker context:
```bash
minikube docker-env
# Then export the environment variables shown
```

### 2b. Build backend image:
```bash
cd backend
docker build -t todo-backend:latest .
cd ..
```

### 2c. Build frontend image:
```bash
cd frontend
docker build -t todo-frontend:latest .
cd ..
```

Verify images are in Minikube:
```bash
minikube image ls | grep todo
```

---

## Step 3: Deploy with Helm

### 3a. Update Helm values if needed (optional):

**Backend image registry:**
```bash
helm install todo-backend charts/todo-backend \
  --set image.repository=todo-backend \
  --set image.pullPolicy=Never
```

**Frontend image registry:**
```bash
helm install todo-frontend charts/todo-frontend \
  --set image.repository=todo-frontend \
  --set image.pullPolicy=Never \
  --set apiUrl=http://todo-backend:8000/api
```

### 3b. One-command deployment:

```bash
# Deploy both services
helm install todo-backend charts/todo-backend \
  --set image.repository=todo-backend \
  --set image.pullPolicy=Never

helm install todo-frontend charts/todo-frontend \
  --set image.repository=todo-frontend \
  --set image.pullPolicy=Never \
  --set apiUrl=http://todo-backend:8000/api
```

---

## Step 4: Verify Deployments

### 4a. Check pods:
```bash
kubectl get pods -o wide

# Watch pod startup
kubectl get pods -w
```

### 4b. Check services:
```bash
kubectl get svc

# Expected output:
# NAME              TYPE        CLUSTER-IP    EXTERNAL-IP   PORT(S)
# todo-backend      ClusterIP   10.x.x.x      <none>        8000/TCP
# todo-frontend     ClusterIP   10.x.x.x      <none>        3000/TCP
```

### 4c. Check logs:
```bash
# Backend logs
kubectl logs deployment/todo-backend -f

# Frontend logs
kubectl logs deployment/todo-frontend -f
```

### 4d. Verify health probes:
```bash
# Port-forward backend
kubectl port-forward svc/todo-backend 8000:8000

# Test health endpoint (in another terminal)
curl http://localhost:8000/health
# Expected: {"status":"ok","project":"Todo API"}

curl http://localhost:8000/api/ping
# Expected: {"message":"pong"}
```

---

## Step 5: Access Services

### 5a. Frontend access:
```bash
# Port-forward frontend
kubectl port-forward svc/todo-frontend 3000:3000

# Open browser: http://localhost:3000
```

### 5b. Backend API access:
```bash
# Port-forward backend
kubectl port-forward svc/todo-backend 8000:8000

# Test API
curl http://localhost:8000/health
curl http://localhost:8000/api/tasks  # Should return 401 without auth
```

### 5c. Open Minikube tunnel (for all services):
```bash
minikube tunnel

# Then services are accessible at their ClusterIP
```

---

## Step 6: Test Chatbot Integration

### 6a. Port-forward both services:
```bash
# Terminal 1: Backend
kubectl port-forward svc/todo-backend 8000:8000

# Terminal 2: Frontend
kubectl port-forward svc/todo-frontend 3000:3000
```

### 6b. Open frontend at http://localhost:3000

### 6c. Test chat:
1. Sign up / Sign in
2. Navigate to chatbot
3. Submit a message to OpenAI Agent
4. Verify HTTP calls reach the backend:
   ```bash
   kubectl logs deployment/todo-backend -f | grep "Incoming Request"
   ```

---

## Troubleshooting

### ImagePullBackOff Error:
- Ensure `imagePullPolicy: Never` is set in helm install
- Verify images exist: `minikube image ls | grep todo`

### Connection refused between frontend and backend:
- Check service DNS: `kubectl exec -it deployment/todo-frontend -- nslookup todo-backend`
- Verify service endpoints: `kubectl get endpoints`

### Pod CrashLoopBackOff:
```bash
kubectl describe pod <pod-name>
kubectl logs <pod-name> --previous
```

### Database connection failed:
- Verify DATABASE_URL secret: `kubectl get secret todo-secrets -o yaml`
- Test Neon connectivity: `kubectl exec -it deployment/todo-backend -- python -c "import asyncpg; print('asyncpg OK')"`

### Logs and debugging:
```bash
# Full pod details
kubectl describe pod <pod-name>

# Real-time logs
kubectl logs -f deployment/todo-backend
kubectl logs -f deployment/todo-frontend

# Exec into pod
kubectl exec -it deployment/todo-backend -- /bin/bash

# Check resource usage
kubectl top pods
```

---

## Cleanup

```bash
# Uninstall Helm releases
helm uninstall todo-backend
helm uninstall todo-frontend

# Delete secret
kubectl delete secret todo-secrets

# Stop Minikube
minikube stop

# Delete Minikube cluster (WARNING: Irreversible)
minikube delete
```

---

## Environment Variables Reference

### Backend (FastAPI)
| Variable | Source | Example |
|----------|--------|---------|
| `DATABASE_URL` | Secret | `postgresql+asyncpg://user:pass@host/db` |
| `BETTER_AUTH_SECRET` | Secret | (32 bytes base64) |
| `BETTER_AUTH_URL` | ConfigMap | `http://todo-frontend:3000` |
| `COHERE_API_KEY` | Secret | (optional, from Cohere) |
| `PROJECT_NAME` | ConfigMap | `Todo API` |

### Frontend (Next.js)
| Variable | Source | Example |
|----------|--------|---------|
| `NEXT_PUBLIC_API_URL` | Deployment | `http://todo-backend:8000/api` |

---

## Next Steps (Phase 4C)
1. Verify all pods are running
2. Test backend → database connectivity
3. Test frontend → backend API communication
4. Test chatbot end-to-end
5. Document any issues or improvements
