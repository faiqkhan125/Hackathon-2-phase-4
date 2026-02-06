# Quick validation and testing script for Phase 4C

Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║    Phase 4C: Deployment Validation & Testing Script       ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan

# Function to test endpoint
function Test-Endpoint {
    param(
        [string]$Url,
        [string]$Name,
        [int]$Port
    )
    
    try {
        $response = Invoke-RestMethod -Uri $Url -TimeoutSec 5 -ErrorAction Stop
        Write-Host "  ✓ $Name" -ForegroundColor Green
        Write-Host "    Response: $($response | ConvertTo-Json -Depth 2)" -ForegroundColor Gray
        return $true
    } catch {
        Write-Host "  ✗ $Name - Not responding" -ForegroundColor Red
        Write-Host "    Error: $($_.Exception.Message.Split([Environment]::NewLine)[0])" -ForegroundColor Gray
        return $false
    }
}

Write-Host "`n[CHECK 1] Kubernetes Cluster Status" -ForegroundColor Blue
try {
    $kubeStatus = kubectl cluster-info 2>&1 | Out-String
    if ($kubeStatus -match "running") {
        Write-Host "  ✓ Kubernetes cluster is accessible" -ForegroundColor Green
    }
} catch {
    Write-Host "  ✗ Kubernetes cluster not accessible" -ForegroundColor Red
    exit 1
}

Write-Host "`n[CHECK 2] Deployments & Pods" -ForegroundColor Blue
$deployments = kubectl get deployments -o json | ConvertFrom-Json
$podCount = $deployments.items.Count
Write-Host "  Deployments found: $podCount" -ForegroundColor Cyan

if ($podCount -lt 2) {
    Write-Host "  ⚠ Warning: Expected 2 deployments (backend + frontend)" -ForegroundColor Yellow
}

foreach ($dep in $deployments.items) {
    $name = $dep.metadata.name
    $ready = $dep.status.readyReplicas
    $desired = $dep.spec.replicas
    
    if ($ready -eq $desired -and $ready -gt 0) {
        Write-Host "  ✓ $name ($ready/$desired ready)" -ForegroundColor Green
    } else {
        Write-Host "  ✗ $name ($ready/$desired ready)" -ForegroundColor Red
    }
}

Write-Host "`n[CHECK 3] Pod Status" -ForegroundColor Blue
$pods = kubectl get pods -o json | ConvertFrom-Json

foreach ($pod in $pods.items) {
    $name = $pod.metadata.name
    $phase = $pod.status.phase
    $ready = $pod.status.conditions | Where-Object { $_.type -eq "Ready" } | Select-Object -ExpandProperty status
    
    if ($phase -eq "Running" -and $ready -eq "True") {
        Write-Host "  ✓ $name (Running, Ready)" -ForegroundColor Green
    } elseif ($phase -eq "Running") {
        Write-Host "  ⏳ $name (Running, Not Ready)" -ForegroundColor Yellow
    } else {
        Write-Host "  ✗ $name ($phase)" -ForegroundColor Red
    }
}

Write-Host "`n[CHECK 4] Services" -ForegroundColor Blue
$services = kubectl get svc -o json | ConvertFrom-Json

foreach ($svc in $services.items) {
    $name = $svc.metadata.name
    if ($name -eq "kubernetes") { continue }
    
    $type = $svc.spec.type
    $clusterIp = $svc.spec.clusterIP
    $port = $svc.spec.ports[0].port
    
    Write-Host "  ✓ $name" -ForegroundColor Green
    Write-Host "    Type: $type | ClusterIP: $clusterIp | Port: $port" -ForegroundColor Gray
}

Write-Host "`n[CHECK 5] Secrets" -ForegroundColor Blue
$secrets = kubectl get secrets -o json | ConvertFrom-Json
$todoSecret = $secrets.items | Where-Object { $_.metadata.name -eq "todo-secrets" }

if ($todoSecret) {
    Write-Host "  ✓ Secret 'todo-secrets' exists" -ForegroundColor Green
    $keys = $todoSecret.data.PSObject.Properties | Select-Object -ExpandProperty Name
    Write-Host "    Keys: $($keys -join ', ')" -ForegroundColor Gray
} else {
    Write-Host "  ✗ Secret 'todo-secrets' not found" -ForegroundColor Red
}

Write-Host "`n[CHECK 6] Endpoint Testing" -ForegroundColor Blue
Write-Host "  Setting up port-forwards..." -ForegroundColor Gray

# Start port-forward for backend
$backendJob = Start-Job -ScriptBlock {
    kubectl port-forward svc/todo-backend 8000:8000 2>&1 | Out-Null
}
Start-Sleep -Seconds 2

# Start port-forward for frontend
$frontendJob = Start-Job -ScriptBlock {
    kubectl port-forward svc/todo-frontend 3000:3000 2>&1 | Out-Null
}
Start-Sleep -Seconds 2

Write-Host "  Testing backend endpoints:" -ForegroundColor Cyan
Test-Endpoint -Url "http://localhost:8000/health" -Name "GET /health" | Out-Null
Test-Endpoint -Url "http://localhost:8000/api/ping" -Name "GET /api/ping" | Out-Null

# Test database connection endpoint
try {
    $dbTest = Invoke-RestMethod -Uri "http://localhost:8000/test-db" -TimeoutSec 5 -ErrorAction Stop
    if ($dbTest.status -eq "ok") {
        Write-Host "  ✓ GET /test-db (Database connected)" -ForegroundColor Green
    } else {
        Write-Host "  ✗ GET /test-db (Database not connected)" -ForegroundColor Red
        Write-Host "    Response: $($dbTest | ConvertTo-Json)" -ForegroundColor Gray
    }
} catch {
    Write-Host "  ✗ GET /test-db (Endpoint error)" -ForegroundColor Red
    Write-Host "    Error: $($_.Exception.Message.Split([Environment]::NewLine)[0])" -ForegroundColor Gray
}

Write-Host "`n  Testing frontend:" -ForegroundColor Cyan
try {
    $frontendTest = Invoke-WebRequest -Uri "http://localhost:3000" -TimeoutSec 5 -ErrorAction Stop
    if ($frontendTest.StatusCode -eq 200) {
        Write-Host "  ✓ Frontend is accessible" -ForegroundColor Green
    }
} catch {
    Write-Host "  ✗ Frontend not responding" -ForegroundColor Red
}

# Stop port-forward jobs
Stop-Job -Job $backendJob -ErrorAction SilentlyContinue
Stop-Job -Job $frontendJob -ErrorAction SilentlyContinue
Remove-Job -Job $backendJob -ErrorAction SilentlyContinue
Remove-Job -Job $frontendJob -ErrorAction SilentlyContinue

Write-Host "`n[CHECK 7] Resource Usage" -ForegroundColor Blue
try {
    $topOutput = kubectl top pods 2>&1
    if ($topOutput -match "NAME|CPU") {
        Write-Host "  ✓ Pod resource metrics available" -ForegroundColor Green
        $topOutput | ForEach-Object { Write-Host "    $_" -ForegroundColor Gray }
    } else {
        Write-Host "  ⚠ Metrics server not available" -ForegroundColor Yellow
        Write-Host "    (This is normal on Minikube without metrics-server installed)" -ForegroundColor Gray
    }
} catch {
    Write-Host "  ⚠ Could not retrieve metrics" -ForegroundColor Yellow
}

# Summary
Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║                Validation Complete                         ║" -ForegroundColor Green
Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Green

Write-Host "`n✓ Current Status:" -ForegroundColor Green
$deployments = kubectl get deployments -o json | ConvertFrom-Json
foreach ($dep in $deployments.items) {
    $name = $dep.metadata.name
    $ready = $dep.status.readyReplicas
    $desired = $dep.spec.replicas
    if ($ready -eq $desired) {
        Write-Host "  ✓ $name is fully deployed" -ForegroundColor Green
    }
}

Write-Host "`n📋 Recommended Next Steps:" -ForegroundColor Yellow

Write-Host "`n1. Monitor pod logs:" -ForegroundColor White
Write-Host "   kubectl logs -f deployment/todo-backend" -ForegroundColor Cyan
Write-Host "   kubectl logs -f deployment/todo-frontend" -ForegroundColor Cyan

Write-Host "`n2. Access services (in separate terminals):" -ForegroundColor White
Write-Host "   kubectl port-forward svc/todo-backend 8000:8000" -ForegroundColor Cyan
Write-Host "   kubectl port-forward svc/todo-frontend 3000:3000" -ForegroundColor Cyan

Write-Host "`n3. Open frontend and test:" -ForegroundColor White
Write-Host "   Browser: http://localhost:3000" -ForegroundColor Cyan

Write-Host "`n4. Test API manually:" -ForegroundColor White
Write-Host "   curl http://localhost:8000/api/ping" -ForegroundColor Cyan

Write-Host "`n" -ForegroundColor White
