# Phase 4B: Quick Kubernetes Deployment Script (Windows PowerShell)
# Usage: .\deploy.ps1

Write-Host "=== Phase 4B: Todo App Kubernetes Deployment ===" -ForegroundColor Green

# Step 1: Verify prerequisites
Write-Host "`n[1/5] Checking prerequisites..." -ForegroundColor Blue
$checks = @("minikube", "kubectl", "docker", "helm")
foreach ($cmd in $checks) {
    if (Get-Command $cmd -ErrorAction SilentlyContinue) {
        Write-Host "  ✓ $cmd found" -ForegroundColor Green
    } else {
        Write-Host "  ✗ $cmd NOT found" -ForegroundColor Red
        exit 1
    }
}

# Step 2: Set Docker context to Minikube
Write-Host "`n[2/5] Configuring Minikube Docker context..." -ForegroundColor Blue
try {
    # Get Minikube Docker env and apply it
    $dockerEnv = minikube docker-env | Out-String
    if ($dockerEnv -match "export DOCKER_HOST=tcp://") {
        Invoke-Expression ($dockerEnv -replace "export", "`$env:")
        Write-Host "  ✓ Docker context set to Minikube" -ForegroundColor Green
    }
} catch {
    Write-Host "  ⚠ Could not auto-set Docker context. Trying manual approach..." -ForegroundColor Yellow
    Write-Host "  Run: & minikube -p minikube docker-env | Invoke-Expression"
}

# Step 3: Build Docker images
Write-Host "`n[3/5] Building Docker images..." -ForegroundColor Blue

Write-Host "  Building backend image..." -ForegroundColor Cyan
Push-Location backend
docker build -t todo-backend:latest .
if ($LASTEXITCODE -ne 0) { Write-Host "  ✗ Backend build failed" -ForegroundColor Red; exit 1 }
Write-Host "  ✓ Backend image built" -ForegroundColor Green
Pop-Location

Write-Host "  Building frontend image..." -ForegroundColor Cyan
Push-Location frontend
docker build -t todo-frontend:latest .
if ($LASTEXITCODE -ne 0) { Write-Host "  ✗ Frontend build failed" -ForegroundColor Red; exit 1 }
Write-Host "  ✓ Frontend image built" -ForegroundColor Green
Pop-Location

Write-Host "  ✓ Images built successfully" -ForegroundColor Green
minikube image ls | Select-String "todo-" | ForEach-Object { Write-Host "    $_" }

# Step 4: Create Kubernetes secrets
Write-Host "`n[4/5] Creating Kubernetes secrets..." -ForegroundColor Blue
Write-Host "  ⚠ IMPORTANT: Edit k8s-secrets.yaml with your actual values BEFORE proceeding!" -ForegroundColor Yellow
Write-Host "  Edit required for:" -ForegroundColor Cyan
Write-Host "    - DATABASE_URL (Neon PostgreSQL connection string)" -ForegroundColor Cyan
Write-Host "    - better-auth-secret (run: openssl rand -base64 32)" -ForegroundColor Cyan
Write-Host "    - cohere-api-key (if using AI features)" -ForegroundColor Cyan

$confirm = Read-Host "  Have you updated k8s-secrets.yaml? (y/n)"
if ($confirm -ne "y") {
    Write-Host "  Aborted. Please update k8s-secrets.yaml and try again." -ForegroundColor Yellow
    exit 1
}

kubectl apply -f k8s-secrets.yaml
if ($LASTEXITCODE -ne 0) { Write-Host "  ✗ Secret creation failed" -ForegroundColor Red; exit 1 }
Write-Host "  ✓ Kubernetes secret 'todo-secrets' created" -ForegroundColor Green

# Step 5: Deploy with Helm
Write-Host "`n[5/5] Deploying with Helm..." -ForegroundColor Blue

Write-Host "  Installing todo-backend chart..." -ForegroundColor Cyan
helm install todo-backend charts/todo-backend `
  --set image.repository=todo-backend `
  --set image.pullPolicy=Never
if ($LASTEXITCODE -ne 0) { Write-Host "  ✗ Backend deployment failed" -ForegroundColor Red; exit 1 }
Write-Host "  ✓ Backend deployed" -ForegroundColor Green

Write-Host "  Installing todo-frontend chart..." -ForegroundColor Cyan
helm install todo-frontend charts/todo-frontend `
  --set image.repository=todo-frontend `
  --set image.pullPolicy=Never `
  --set apiUrl="http://todo-backend:8000/api"
if ($LASTEXITCODE -ne 0) { Write-Host "  ✗ Frontend deployment failed" -ForegroundColor Red; exit 1 }
Write-Host "  ✓ Frontend deployed" -ForegroundColor Green

# Summary
Write-Host "`n=== Deployment Complete! ===" -ForegroundColor Green
Write-Host "`nServices:" -ForegroundColor Cyan
kubectl get svc

Write-Host "`nPods:" -ForegroundColor Cyan
kubectl get pods

Write-Host "`n=== Next Steps ===" -ForegroundColor Green
Write-Host "1. Wait for pods to be Ready:" -ForegroundColor Yellow
Write-Host "   kubectl get pods -w" -ForegroundColor Cyan
Write-Host ""
Write-Host "2. Port-forward and test backend:" -ForegroundColor Yellow
Write-Host "   kubectl port-forward svc/todo-backend 8000:8000" -ForegroundColor Cyan
Write-Host "   curl http://localhost:8000/health" -ForegroundColor Cyan
Write-Host ""
Write-Host "3. Port-forward and test frontend:" -ForegroundColor Yellow
Write-Host "   kubectl port-forward svc/todo-frontend 3000:3000" -ForegroundColor Cyan
Write-Host "   # Open browser to http://localhost:3000" -ForegroundColor Cyan
Write-Host ""
Write-Host "4. Check logs:" -ForegroundColor Yellow
Write-Host "   kubectl logs -f deployment/todo-backend" -ForegroundColor Cyan
Write-Host "   kubectl logs -f deployment/todo-frontend" -ForegroundColor Cyan
Write-Host ""
Write-Host "5. Cleanup (if needed):" -ForegroundColor Yellow
Write-Host "   helm uninstall todo-backend todo-frontend" -ForegroundColor Cyan
Write-Host "   kubectl delete secret todo-secrets" -ForegroundColor Cyan
