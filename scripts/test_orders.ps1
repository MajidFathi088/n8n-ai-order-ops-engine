param(
    [string]$BaseUrl = "http://localhost:5678/webhook-test/v1/orders",
    [string]$Secret  = "dev-order-ops-secret-2026"
)

$headers = @{ "X-Webhook-Secret" = $Secret }

Write-Host "`n=== Test 1: Unauthorized request (expect 403 Forbidden) ===" -ForegroundColor Cyan
$validOrder = @{
    order_id       = "ORD-2026-1001"
    customer_name  = "Sara Karimi"
    customer_email = "sara.karimi@example.com"
    product_id     = 1
    quantity       = 2
} | ConvertTo-Json

try {
    Invoke-RestMethod -Uri $BaseUrl -Method Post -ContentType "application/json" -Body $validOrder | Out-Host
} catch {
    Write-Host "Rejected as expected: $($_.Exception.Message)" -ForegroundColor Green
}

Write-Host "`n=== Test 2: Valid order (expect 200 OK Ack-First) ===" -ForegroundColor Cyan
Read-Host "Press Enter after clicking 'Listen for test event' in n8n (if using webhook-test)"
try {
    Invoke-RestMethod -Uri $BaseUrl -Method Post -ContentType "application/json" -Headers $headers -Body $validOrder | Out-Host
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host "`n=== Test 3: Duplicate retry of ORD-2026-1001 (expect Upsert idempotency: still 1 row) ===" -ForegroundColor Cyan
Read-Host "Press Enter after re-arming listener (if using webhook-test)"
try {
    Invoke-RestMethod -Uri $BaseUrl -Method Post -ContentType "application/json" -Headers $headers -Body $validOrder | Out-Host
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host "`n=== Test 4: Silent-failure order (quantity = -3; expect validation / DLQ) ===" -ForegroundColor Cyan
Read-Host "Press Enter after re-arming listener (if using webhook-test)"
$badOrder = @{
    order_id       = "ORD-2026-1002"
    customer_name  = "Bad Quantity Test"
    customer_email = "test.invalid@example.com"
    product_id     = 1
    quantity       = -3
} | ConvertTo-Json

try {
    Invoke-RestMethod -Uri $BaseUrl -Method Post -ContentType "application/json" -Headers $headers -Body $badOrder | Out-Host
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Yellow
}
