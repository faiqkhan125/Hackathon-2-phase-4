# Phase 4C: From Build to Deployment Verification
# Complete automated deployment with testing

# Prerequisites Check
Write-Host "╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║      Phase 4C: Minikube Build & Deployment Script         ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan

Write-Host "`n[STEP 1] Checking prerequisites..." -ForegroundColor Blue

# Check if Minikube is running
Write-Host "  Checking Minikube status..." -ForegroundColor Gray
$minStatus = minikube status 2>&1 | Out-String
if ($minStatus -match "Running") {
    Write-Host "  ✓ Minikube is running" -ForegroundColor Green
} else {
    Write-Host "  ✗ Minikube is not running!" -ForegroundColor Red
    Write-Host "  Start Minikube: minikube start" -ForegroundColor Yellow
    exit 1
}

# Check kubectl
Write-Host "  Checking kubectl..." -ForegroundColor Gray
kubectl version --client --short *>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "  ✓ kubectl is available" -ForegroundColor Green
} else {
    Write-Host "  ✗ kubectl not found" -ForegroundColor Red
    exit 1
}

# Check helm
Write-Host "  Checking helm..." -ForegroundColor Gray
helm version --short *>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "  ✓ helm is available" -ForegroundColor Green
} else {
    Write-Host "  ✗ helm not found" -ForegroundColor Red
    exit 1
}

Write-Host "  ✓ All prerequisites satisfied" -ForegroundColor Green

# Configure Docker to use Minikube
Write-Host "`n[STEP 2] Configuring Docker for Minikube..." -ForegroundColor Blue
Write-Host "  Setting Docker daemon context..." -ForegroundColor Gray

# Get Minikube docker-env
$dockerEnv = minikube docker-env | Out-String
$dockerEnv = $dockerEnv -replace "export ", "" -replace "`"", ""

# Parse and set environment variables
foreach ($line in $dockerEnv -split "`n") {
    if ($line -match "^(\w+)=(.+)$") {
        $var = $matches[1]
        $val = $matches[2]
        if ($var -and $val) {
            Set-Item -Path "Env:\$var" -Value $val
            Write-Host "    $var=$val" -ForegroundColor Gray
        }
    }
}

Write-Host "  ✓ Docker context set to Minikube" -ForegroundColor Green

# Verify Docker connection
Write-Host "  Verifying Docker connection..." -ForegroundColor Gray
docker ps *>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "  ✓ Docker is accessible in Minikube" -ForegroundColor Green
} else {
    Write-Host "  ✗ Cannot access Docker in Minikube" -ForegroundColor Red
    exit 1
}

# Build Docker images
Write-Host "`n[STEP 3] Building Docker images in Minikube..." -ForegroundColor Blue

Write-Host "  Building backend image (todo-backend:latest)..." -ForegroundColor Cyan
Push-Location backend
docker build -t todo-backend:latest . 2>&1 | ForEach-Object {
    if ($_ -match "Successfully tagged|Successfully built") {
        Write-Host "    ✓ $_" -ForegroundColor Green
    } elseif ($_ -match "ERROR|error") {
        Write-Host "    ✗ $_" -ForegroundColor Red
    }
}
if ($LASTEXITCODE -ne 0) {
    Write-Host "  ✗ Backend build failed!" -ForegroundColor Red
    Pop-Location
    exit 1
}
Pop-Location
Write-Host "  ✓ Backend image built successfully" -ForegroundColor Green

Write-Host "  Building frontend image (todo-frontend:latest)..." -ForegroundColor Cyan
Push-Location frontend
docker build -t todo-frontend:latest . 2>&1 | ForEach-Object {
    if ($_ -match "Successfully tagged|Successfully built") {
        Write-Host "    ✓ $_" -ForegroundColor Green
    } elseif ($_ -match "ERROR|error") {
        Write-Host "    ✗ $_" -ForegroundColor Red
    }
}
if ($LASTEXITCODE -ne 0) {
    Write-Host "  ✗ Frontend build failed!" -ForegroundColor Red
    Pop-Location
    exit 1
}
Pop-Location
Write-Host "  ✓ Frontend image built successfully" -ForegroundColor Green

# Verify images in Minikube
Write-Host "  Verifying images in Minikube..." -ForegroundColor Gray
$images = minikube image ls
if ($images -match "todo-backend" -and $images -match "todo-frontend") {
    Write-Host "  ✓ Both images available in Minikube" -ForegroundColor Green
    Write-Host "    Images:" -ForegroundColor Gray
    $images | Select-String "todo-" | ForEach-Object { Write-Host "      $_" -ForegroundColor Gray }
} else {
    Write-Host "  ⚠ Warning: Images might not be visible in Minikube" -ForegroundColor Yellow
}

# Create Kubernetes secrets
Write-Host "`n[STEP 4] Setting up Kubernetes secrets..." -ForegroundColor Blue

Write-Host "  ⚠️  CRITICAL: Update k8s-secrets.yaml with real values!" -ForegroundColor Yellow
Write-Host "  Required values:" -ForegroundColor Cyan
Write-Host "    1. DATABASE_URL - Neon PostgreSQL async connection string" -ForegroundColor White
Write-Host "    2. better-auth-secret - Run: openssl rand -base64 32" -ForegroundColor White
Write-Host "       (or on Windows: https://www.base64encode.org/ with random text)" -ForegroundColor White
Write-Host "    3. cohere-api-key - (optional, use placeholder if not needed)" -ForegroundColor White

$proceed = Read-Host "`n  Continue with secret creation? (yes/no)"
if ($proceed -ne "yes") {
    Write-Host "  Aborted. Please update k8s-secrets.yaml and run this script again." -ForegroundColor Yellow
    exit 0
}

# Check if secret values are still placeholders
$secretContent = Get-Content k8s-secrets.yaml -Raw
if ($secretContent -match "USER:PASSWORD|GENERATE_WITH_" -and $secretContent -notmatch "postgresql\+asyncpg://[^:]+:[^@]+@") {
    Write-Host "  ⚠ WARNING: k8s-secrets.yaml still contains placeholder values!" -ForegroundColor Red
    $confirm = Read-Host "  Do you want to continue anyway? (yes/no)"
    if ($confirm -ne "yes") {
        Write-Host "  Aborted. Please update k8s-secrets.yaml with real values." -ForegroundColor Yellow
        exit 0
    }
}

Write-Host "  Creating Kubernetes secret 'todo-secrets'..." -ForegroundColor Gray
kubectl apply -f k8s-secrets.yaml
if ($LASTEXITCODE -eq 0) {
    Write-Host "  ✓ Secret created successfully" -ForegroundColor Green
    kubectl get secret todo-secrets -o jsonpath="{.data}" | Out-String | Write-Host -ForegroundColor Gray
} else {
    Write-Host "  ✗ Failed to create secret!" -ForegroundColor Red
    exit 1
}

# Deploy with Helm
Write-Host "`n[STEP 5] Deploying services with Helm..." -ForegroundColor Blue

Write-Host "  Deploying todo-backend..." -ForegroundColor Cyan
helm install todo-backend charts/todo-backend `
  --set image.repository=todo-backend `
  --set image.pullPolicy=Never `
  --set image.tag=latest 2>&1 | ForEach-Object {
    if ($_ -match "NAME:|NAMESPACE:|STATUS:|deployed") {
        Write-Host "    $_" -ForegroundColor Green
    } elseif ($_ -match "Error|error") {
        Write-Host "    ✗ $_" -ForegroundColor Red
    }
}
if ($LASTEXITCODE -ne 0) {
    Write-Host "  ✗ Backend deployment failed!" -ForegroundColor Red
    exit 1
}
Write-Host "  ✓ Backend deployed" -ForegroundColor Green

Write-Host "  Deploying todo-frontend..." -ForegroundColor Cyan
helm install todo-frontend charts/todo-frontend `
  --set image.repository=todo-frontend `
  --set image.pullPolicy=Never `
  --set image.tag=latest `
  --set apiUrl="http://todo-backend:8000/api" 2>&1 | ForEach-Object {
    if ($_ -match "NAME:|NAMESPACE:|STATUS:|deployed") {
        Write-Host "    $_" -ForegroundColor Green
    } elseif ($_ -match "Error|error") {
        Write-Host "    ✗ $_" -ForegroundColor Red
    }
}
if ($LASTEXITCODE -ne 0) {
    Write-Host "  ✗ Frontend deployment failed!" -ForegroundColor Red
    exit 1
}
Write-Host "  ✓ Frontend deployed" -ForegroundColor Green

# Verify Deployments
Write-Host "`n[STEP 6] Verifying deployments..." -ForegroundColor Blue

Write-Host "  Helm releases:" -ForegroundColor Gray
helm list | Format-Table | Out-String | Write-Host -ForegroundColor Gray

Write-Host "  Kubernetes services:" -ForegroundColor Gray
kubectl get svc | Format-Table | Out-String | Write-Host -ForegroundColor Gray

Write-Host "  Waiting for pods to be ready (this may take 1-2 minutes)..." -ForegroundColor Gray
$attempt = 0
$maxAttempts = 30
$allReady = $false

while ($attempt -lt $maxAttempts -and -not $allReady) {
    $pods = kubectl get pods -o json | ConvertFrom-Json
    $allReady = $true
    
    foreach ($pod in $pods.items) {
        $name = $pod.metadata.name
        $ready = $pod.status.conditions | Where-Object { $_.type -eq "Ready" } | Select-Object -ExpandProperty status
        $running = $pod.status.phase -eq "Running"
        
        if ($ready -ne "True" -or -not $running) {
            $allReady = $false
            Write-Host "    ⏳ $name (Ready: $ready, Phase: $pod.status.phase)" -ForegroundColor Yellow
        } else {
            Write-Host "    ✓ $name (Ready)" -ForegroundColor Green
        }
    }
    
    if (-not $allReady) {
        Start-Sleep -Seconds 2
        $attempt++
    }
}

if (-not $allReady) {
    Write-Host "  ⚠ Not all pods are ready yet. Check logs:" -ForegroundColor Yellow
    Write-Host "    kubectl logs -f deployment/todo-backend" -ForegroundColor Cyan
    Write-Host "    kubectl logs -f deployment/todo-frontend" -ForegroundColor Cyan
} else {
    Write-Host "  ✓ All pods are ready!" -ForegroundColor Green
}

Write-Host "`n  Pod details:" -ForegroundColor Gray
kubectl get pods -o wide | Format-Table | Out-String | Write-Host -ForegroundColor Gray

# Test connectivity
Write-Host "`n[STEP 7] Testing service connectivity..." -ForegroundColor Blue

Write-Host "  Testing backend health endpoint..." -ForegroundColor Cyan
Write-Host "  Establishing port-forward to backend..." -ForegroundColor Gray

# Start background port-forward
$portForwardJob = Start-Job -ScriptBlock {
    param($namespace)
    kubectl port-forward -n $namespace svc/todo-backend 8000:8000 2>&1
} -ArgumentList "default"

Start-Sleep -Seconds 2

# Test health endpoint
$healthTest = $null
try {
    $healthTest = Invoke-RestMethod -Uri "http://localhost:8000/health" -ErrorAction Stop
    Write-Host "  ✓ Backend health check passed:" -ForegroundColor Green
    Write-Host "    $($healthTest | ConvertTo-Json)" -ForegroundColor Gray
} catch {
    Write-Host "  ⚠ Backend not responding yet. It may still be starting." -ForegroundColor Yellow
    Write-Host "    Error: $($_.Exception.Message)" -ForegroundColor Gray
}

# Test ping endpoint
try {
    $pingTest = Invoke-RestMethod -Uri "http://localhost:8000/api/ping" -ErrorAction Stop
    Write-Host "  ✓ Backend ping endpoint passed:" -ForegroundColor Green
    Write-Host "    $($pingTest | ConvertTo-Json)" -ForegroundColor Gray
} catch {
    Write-Host "  ⚠ Ping endpoint not responding yet." -ForegroundColor Yellow
}

# Stop port-forward
Stop-Job -Job $portForwardJob -ErrorAction SilentlyContinue
Remove-Job -Job $portForwardJob -ErrorAction SilentlyContinue

# Summary
Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║              Phase 4C: Deployment Summary                  ║" -ForegroundColor Green
Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Green

Write-Host "`n✓ Deployment Status:" -ForegroundColor Green
helm list | Format-Table | Out-String | Write-Host -ForegroundColor Cyan

Write-Host "`n✓ Pod Status:" -ForegroundColor Green
kubectl get pods -o wide | Format-Table | Out-String | Write-Host -ForegroundColor Cyan

Write-Host "`n📋 Next Steps:" -ForegroundColor Yellow

Write-Host "`n1️⃣  Monitor pod logs (for debugging):" -ForegroundColor White
Write-Host "   kubectl logs -f deployment/todo-backend" -ForegroundColor Cyan
Write-Host "   kubectl logs -f deployment/todo-frontend" -ForegroundColor Cyan

Write-Host "`n2️⃣  Port-forward to access services:" -ForegroundColor White
Write-Host "   # Terminal 1: Backend" -ForegroundColor Gray
Write-Host "   kubectl port-forward svc/todo-backend 8000:8000" -ForegroundColor Cyan
Write-Host ""
Write-Host "   # Terminal 2: Frontend" -ForegroundColor Gray
Write-Host "   kubectl port-forward svc/todo-frontend 3000:3000" -ForegroundColor Cyan

Write-Host "`n3️⃣  Test backend endpoints:" -ForegroundColor White
Write-Host "   curl http://localhost:8000/health" -ForegroundColor Cyan
Write-Host "   curl http://localhost:8000/api/ping" -ForegroundColor Cyan
Write-Host "   curl http://localhost:8000/test-db" -ForegroundColor Cyan

Write-Host "`n4️⃣  Access frontend in browser:" -ForegroundColor White
Write-Host "   http://localhost:3000" -ForegroundColor Cyan

Write-Host "`n5️⃣  Test chatbot end-to-end:" -ForegroundColor White
Write-Host "   1. Sign up at http://localhost:3000" -ForegroundColor Gray
Write-Host "   2. Navigate to Chatbot tab" -ForegroundColor Gray
Write-Host "   3. Send a message to test OpenAI Agent integration" -ForegroundColor Gray

Write-Host "`n6️⃣  Check resource usage:" -ForegroundColor White
Write-Host "   kubectl top pods" -ForegroundColor Cyan

Write-Host "`n⚠️  Troubleshooting:" -ForegroundColor Yellow
Write-Host "   Pod CrashLoopBackOff?" -ForegroundColor Gray
Write-Host "     kubectl describe pod <pod-name>" -ForegroundColor Cyan
Write-Host "     kubectl logs <pod-name> --previous" -ForegroundColor Cyan
Write-Host ""
Write-Host "   Database connection error?" -ForegroundColor Gray
Write-Host "     kubectl get secret todo-secrets -o yaml" -ForegroundColor Cyan
Write-Host "     Verify DATABASE_URL is correct and Neon is accessible" -ForegroundColor Gray
Write-Host ""
Write-Host "   Frontend can't reach backend?" -ForegroundColor Gray
Write-Host "     kubectl exec -it deployment/todo-frontend -- nslookup todo-backend" -ForegroundColor Cyan

Write-Host "`n🧹 Cleanup (when done):" -ForegroundColor Cyan
Write-Host "   helm uninstall todo-backend todo-frontend" -ForegroundColor Cyan
Write-Host "   kubectl delete secret todo-secrets" -ForegroundColor Cyan
Write-Host "   minikube stop" -ForegroundColor Cyan

Write-Host "`n" -ForegroundColor White
