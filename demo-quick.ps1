# Quick Demo: Register MCP Server in API Center

param(
    [string]$ResourceGroup = "rg-mcp-apim",
    [string]$ApiCenterName = "apic-mcp-catalog",
    [string]$Location = "southeastasia"
)

Write-Host "`n=== MCP Server Management with Azure API Center Demo ===" -ForegroundColor Cyan

# Step 1: Get MCP server info
Write-Host "`n[1] Getting MCP Server details..." -ForegroundColor Yellow
$apimName = az apim list -g $ResourceGroup --query "[0].name" -o tsv
$apimUrl = az apim show -g $ResourceGroup -n $apimName --query "gatewayUrl" -o tsv
Write-Host "    APIM: $apimName" -ForegroundColor Green
Write-Host "    URL: $apimUrl/mcp/sse" -ForegroundColor Green

# Step 2: Create API Center if needed
Write-Host "`n[2] Checking API Center..." -ForegroundColor Yellow
$exists = az apic show -g $ResourceGroup -n $ApiCenterName --query "id" -o tsv 2>$null
if (-not $exists) {
    Write-Host "    Creating API Center..." -ForegroundColor Cyan
    az apic create -g $ResourceGroup -n $ApiCenterName -l $Location | Out-Null
    Write-Host "    Created!" -ForegroundColor Green
} else {
    Write-Host "    Already exists" -ForegroundColor Green
}

# Step 3: Register MCP Server
Write-Host "`n[3] Registering MCP Server..." -ForegroundColor Yellow
az apic api create `
    -g $ResourceGroup `
    -n $ApiCenterName `
    --api-id "remote-mcp-apim" `
    --type "rest" `
    --title "Remote MCP APIM Server" `
    --description "OAuth-secured MCP server" 2>$null

if ($LASTEXITCODE -eq 0) {
    Write-Host "    Registered successfully!" -ForegroundColor Green
} else {
    Write-Host "    Already registered" -ForegroundColor Yellow
}

# Step 4: Create version
Write-Host "`n[4] Creating version..." -ForegroundColor Yellow
az apic api version create `
    -g $ResourceGroup `
    -n $ApiCenterName `
    --api-id "remote-mcp-apim" `
    --version-id "v1" `
    --title "1.0" 2>$null
Write-Host "    Version 1.0 created" -ForegroundColor Green

# Step 5: Create environment
Write-Host "`n[5] Creating environment..." -ForegroundColor Yellow
az apic environment create `
    -g $ResourceGroup `
    -n $ApiCenterName `
    --environment-id "production" `
    --title "Production" `
    --kind "production" 2>$null
Write-Host "    Production environment ready" -ForegroundColor Green

# Step 6: List APIs
Write-Host "`n[6] Registered APIs:" -ForegroundColor Yellow
az apic api list -g $ResourceGroup -n $ApiCenterName -o table

# Step 7: Show OAuth metadata
Write-Host "`n[7] OAuth Configuration:" -ForegroundColor Yellow
try {
    $meta = Invoke-RestMethod "$apimUrl/.well-known/oauth-authorization-server"
    Write-Host "    Authorization: $($meta.authorization_endpoint)" -ForegroundColor Green
    Write-Host "    Token: $($meta.token_endpoint)" -ForegroundColor Green
    Write-Host "    Registration: $($meta.registration_endpoint)" -ForegroundColor Green
} catch {
    Write-Host "    (Metadata endpoint not responding)" -ForegroundColor Yellow
}

# Step 8: Connection info
Write-Host "`n[8] Connection Instructions:" -ForegroundColor Cyan
Write-Host "    For MCP Inspector:" -ForegroundColor White
Write-Host "      npx @modelcontextprotocol/inspector" -ForegroundColor Gray
Write-Host "      URL: $apimUrl/mcp/sse" -ForegroundColor Gray
Write-Host ""
Write-Host "    Azure Portal:" -ForegroundColor White  
Write-Host "      https://portal.azure.com/#view/Microsoft_Azure_ApiCenter" -ForegroundColor Gray
Write-Host ""

Write-Host "=== Demo Complete! ===" -ForegroundColor Green
Write-Host ""
