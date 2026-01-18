# Demo: Register and Manage MCP Server in API Center
# This script demonstrates the API Center integration

param(
    [string]$ResourceGroup = "rg-mcp-apim",
    [string]$ApiCenterName = "apic-mcp-catalog",
    [string]$Location = "southeastasia"
)

Write-Host "🚀 MCP Server Management with Azure API Center Demo" -ForegroundColor Cyan
Write-Host "====================================================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Get current MCP server info
Write-Host "1️⃣  Getting your deployed MCP Server details..." -ForegroundColor Yellow
$apimName = az apim list -g $ResourceGroup --query "[0].name" -o tsv
$apimUrl = az apim show -g $ResourceGroup -n $apimName --query "gatewayUrl" -o tsv

Write-Host "   APIM Name: $apimName" -ForegroundColor Green
Write-Host "   SSE Endpoint: $apimUrl/mcp/sse" -ForegroundColor Green
Write-Host ""

# Step 2: Check if API Center exists, create if not
Write-Host "2️⃣  Checking API Center..." -ForegroundColor Yellow
$apiCenterExists = az apic show -g $ResourceGroup -n $ApiCenterName 2>$null

if (-not $apiCenterExists) {
    Write-Host "   Creating API Center: $ApiCenterName..." -ForegroundColor Cyan
    az apic create `
        --resource-group $ResourceGroup `
        --name $ApiCenterName `
        --location $Location
    Write-Host "   ✅ API Center created!" -ForegroundColor Green
} else {
    Write-Host "   ✅ API Center already exists" -ForegroundColor Green
}
Write-Host ""

# Step 3: Register the MCP server
Write-Host "3️⃣  Registering MCP Server in API Center..." -ForegroundColor Yellow

# Register the API
az apic api create `
    --resource-group $ResourceGroup `
    --service-name $ApiCenterName `
    --api-id "remote-mcp-apim" `
    --type "rest" `
    --title "Remote MCP APIM Server" `
    --kind "rest" `
    --description "OAuth 2.0 secured MCP server with APIM gateway" `
    --summary "Enterprise MCP server with snippet management" `
    --lifecycle-stage "production" 2>$null

if ($LASTEXITCODE -eq 0) {
    Write-Host "   ✅ MCP Server registered!" -ForegroundColor Green
} else {
    Write-Host "   ℹ️  API already registered or updating..." -ForegroundColor Yellow
}
Write-Host ""

# Step 4: Create a version
Write-Host "4️⃣  Creating API version..." -ForegroundColor Yellow
az apic api version create `
    --resource-group $ResourceGroup `
    --service-name $ApiCenterName `
    --api-id "remote-mcp-apim" `
    --version-id "v1" `
    --title "1.0" `
    --lifecycle-stage "production" 2>$null
Write-Host "   ✅ Version 1.0 created" -ForegroundColor Green
Write-Host ""

# Step 5: Create environment
Write-Host "5️⃣  Creating production environment..." -ForegroundColor Yellow
az apic environment create `
    --resource-group $ResourceGroup `
    --service-name $ApiCenterName `
    --environment-id "production" `
    --title "Production" `
    --kind "production" `
    --description "Production environment in Southeast Asia" 2>$null
Write-Host "   ✅ Environment created" -ForegroundColor Green
Write-Host ""

# Step 6: List all registered APIs
Write-Host "6️⃣  Registered MCP Servers in API Center:" -ForegroundColor Yellow
az apic api list `
    --resource-group $ResourceGroup `
    --service-name $ApiCenterName `
    --output table
Write-Host ""

# Step 7: Show OAuth metadata
Write-Host "7️⃣  Fetching OAuth Server Metadata:" -ForegroundColor Yellow
try {
    $metadata = Invoke-RestMethod -Uri "$apimUrl/.well-known/oauth-authorization-server" -Method Get
    Write-Host "   Authorization Endpoint: $($metadata.authorization_endpoint)" -ForegroundColor Green
    Write-Host "   Token Endpoint: $($metadata.token_endpoint)" -ForegroundColor Green
    Write-Host "   Registration Endpoint: $($metadata.registration_endpoint)" -ForegroundColor Green
    Write-Host "   Supported Flows: $($metadata.grant_types_supported -join ', ')" -ForegroundColor Green
} catch {
    Write-Host "   ⚠️  Could not fetch metadata (server may not be running)" -ForegroundColor Yellow
}
Write-Host ""

# Step 8: Generate connection instructions
Write-Host "8️⃣  Connection Instructions:" -ForegroundColor Yellow
Write-Host ""
Write-Host "   📋 For MCP Inspector:" -ForegroundColor Cyan
Write-Host "   -------------------"
Write-Host "   1. Run: npx @modelcontextprotocol/inspector" -ForegroundColor White
Write-Host "   2. Connection Type: Direct" -ForegroundColor White
Write-Host "   3. Transport: SSE" -ForegroundColor White
Write-Host "   4. URL: $apimUrl/mcp/sse" -ForegroundColor White
Write-Host ""
Write-Host "   📋 For GitHub Copilot (VS Code settings.json):" -ForegroundColor Cyan
Write-Host "   ----------------------------------------------"
Write-Host '   Add to settings.json:' -ForegroundColor White
Write-Host '   { "github.copilot.chat.mcp.servers": {' -ForegroundColor White
Write-Host "       `"remote-mcp-apim`": { `"url`": `"$apimUrl/mcp/sse`" }" -ForegroundColor White  
Write-Host '   }}' -ForegroundColor White
Write-Host ""

# Step 9: Summary
Write-Host "✅ Demo Complete!" -ForegroundColor Green
Write-Host ""
Write-Host "📊 Summary:" -ForegroundColor Cyan
Write-Host "   • MCP Server: $apimUrl/mcp/sse"
Write-Host "   • API Center: $ApiCenterName"
Write-Host "   • Registration: remote-mcp-apim"
Write-Host "   • Tools: hello_mcp, save_snippet, get_snippet"
Write-Host ""
Write-Host "🎯 Next Steps:" -ForegroundColor Cyan
Write-Host "   1. Open Azure Portal → API Center → $ApiCenterName"
Write-Host "   2. View registered APIs and metadata"
Write-Host "   3. Test with MCP Inspector"
Write-Host "   4. Query with: @api-center find MCP servers"
Write-Host ""
