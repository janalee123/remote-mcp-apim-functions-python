# Exposing MCP Servers through Azure API Management

This guide explains how to expose your MCP (Model Context Protocol) server through Azure API Management, enabling secure, authenticated access for MCP clients like GitHub Copilot, Claude Desktop, and MCP Inspector.

## Overview

```
┌─────────────────────┐     ┌─────────────────────────────────┐     ┌─────────────────────┐
│   MCP Client        │────▶│   Azure API Management          │────▶│  Azure Functions    │
│   (Copilot, Claude) │     │   - OAuth endpoints             │     │  (MCP Server)       │
│                     │◀────│   - MCP endpoints               │◀────│                     │
└─────────────────────┘     └─────────────────────────────────┘     └─────────────────────┘
```

**Key Point**: Azure Functions with MCP triggers expose endpoints at `/runtime/webhooks/mcp/*`, not standard HTTP routes. APIM proxies to these webhook endpoints.

---

## Prerequisites

- Azure API Management instance (BasicV2 or higher recommended)
- Azure Function App with MCP extension installed
- Microsoft Entra ID tenant (for OAuth authentication)

---

## Step 1: Understand the MCP Webhook Endpoints

When you deploy an Azure Function with MCP triggers, the runtime exposes:

| Endpoint | Method | Purpose |
|----------|--------|---------|
| `/runtime/webhooks/mcp/sse` | GET | Server-Sent Events for real-time communication |
| `/runtime/webhooks/mcp/message` | POST | Handle MCP protocol messages |

These are **NOT** standard HTTP-triggered functions - they're part of the MCP extension.

---

## Step 2: Create the MCP API in APIM

### Option A: Using APIM MCP Servers Feature (Easiest - Portal)

Azure API Management now has **native MCP Server support** in the portal:

1. Go to **API Management** → **MCP Servers** (in the left menu)
2. Click **+ Add** to create a new MCP Server
3. Configure:
   - **Name**: `mcp-servers` (or your preferred name)
   - **Backend URL**: `https://<your-function-app>.azurewebsites.net/runtime/webhooks/mcp`
4. Go to **Tools** tab
5. Select which API operations to expose as MCP tools:
   - ✅ MCP Message Endpoint (`POST /message`)
   - ✅ MCP SSE Endpoint (`GET /sse`)
   - ✅ MCP Test Message Endpoint (`POST /test-message`) - optional for debugging

This native feature automatically:
- Configures the SSE and message endpoints
- Exposes operations as callable tools for AI agents and LLMs
- Handles the MCP protocol routing

### Option B: Using Bicep (Infrastructure as Code)

For automated deployments and GitOps workflows, use Bicep templates:

Create `mcp-api.bicep`:

```bicep
@description('The name of the API Management service')
param apimServiceName string

@description('The name of the Function App hosting the MCP endpoints')
param functionAppName string

// Get reference to existing resources
resource apimService 'Microsoft.ApiManagement/service@2023-05-01-preview' existing = {
  name: apimServiceName
}

resource functionApp 'Microsoft.Web/sites@2023-12-01' existing = {
  name: functionAppName
}

// Store the function key in APIM as a named value
resource functionHostKeyNamedValue 'Microsoft.ApiManagement/service/namedValues@2023-05-01-preview' = {
  parent: apimService
  name: 'function-host-key'
  properties: {
    displayName: 'function-host-key'
    secret: true
    value: listKeys('${functionApp.id}/host/default', functionApp.apiVersion).masterKey
  }
}

// Create the MCP API
resource mcpApi 'Microsoft.ApiManagement/service/apis@2023-05-01-preview' = {
  parent: apimService
  name: 'mcp'
  properties: {
    displayName: 'MCP API'
    description: 'Model Context Protocol API endpoints'
    subscriptionRequired: false
    path: 'mcp'
    protocols: ['https']
    serviceUrl: 'https://${functionApp.properties.defaultHostName}/runtime/webhooks/mcp'
  }
}

// SSE endpoint
resource mcpSseOperation 'Microsoft.ApiManagement/service/apis/operations@2023-05-01-preview' = {
  parent: mcpApi
  name: 'mcp-sse'
  properties: {
    displayName: 'MCP SSE Endpoint'
    method: 'GET'
    urlTemplate: '/sse'
    description: 'Server-Sent Events endpoint for MCP Server'
  }
}

// Message endpoint
resource mcpMessageOperation 'Microsoft.ApiManagement/service/apis/operations@2023-05-01-preview' = {
  parent: mcpApi
  name: 'mcp-message'
  properties: {
    displayName: 'MCP Message Endpoint'
    method: 'POST'
    urlTemplate: '/message'
    description: 'Message endpoint for MCP Server'
  }
}
```

### Option B: Using Azure Portal

1. Go to **API Management** → **APIs** → **+ Add API**
2. Select **Blank API** (not "Import Azure Functions")
3. Configure:
   - **Display name**: MCP API
   - **Name**: mcp
   - **Web service URL**: `https://<your-function-app>.azurewebsites.net/runtime/webhooks/mcp`
   - **API URL suffix**: `mcp`
4. Add operations manually:
   - `GET /sse` - SSE Endpoint
   - `POST /message` - Message Endpoint

---

## Step 3: Configure the MCP API Policy

Apply this policy at the API level to secure all MCP operations:

### Basic Policy (Function Key Only)

For simple scenarios without OAuth:

```xml
<policies>
    <inbound>
        <base />
        <!-- Add CORS for MCP Inspector -->
        <cors allow-credentials="true">
            <allowed-origins>
                <origin>http://localhost:6274</origin>
                <origin>http://127.0.0.1:6274</origin>
            </allowed-origins>
            <allowed-methods>
                <method>GET</method>
                <method>POST</method>
                <method>OPTIONS</method>
            </allowed-methods>
            <allowed-headers>
                <header>*</header>
            </allowed-headers>
        </cors>
        <!-- Inject the function key -->
        <set-header name="x-functions-key" exists-action="override">
            <value>{{function-host-key}}</value>
        </set-header>
    </inbound>
    <backend>
        <base />
    </backend>
    <outbound>
        <base />
    </outbound>
</policies>
```

### Full Policy (With OAuth + Encrypted Session Keys)

For production with full MCP authorization spec compliance:

```xml
<policies>
    <inbound>
        <base />
        <!-- CORS for MCP Inspector -->
        <cors allow-credentials="true">
            <allowed-origins>
                <origin>http://localhost:6274</origin>
                <origin>http://127.0.0.1:6274</origin>
            </allowed-origins>
            <allowed-methods>
                <method>GET</method>
                <method>POST</method>
                <method>OPTIONS</method>
            </allowed-methods>
            <allowed-headers>
                <header>*</header>
            </allowed-headers>
            <expose-headers>
                <header>*</header>
            </expose-headers>
        </cors>
        
        <!-- Require Authorization header -->
        <check-header name="Authorization" 
                      failed-check-httpcode="401" 
                      failed-check-error-message="Not authorized" 
                      ignore-case="false" />
        
        <!-- Decrypt the session key -->
        <set-variable name="IV" value="{{EncryptionIV}}" />
        <set-variable name="key" value="{{EncryptionKey}}" />
        <set-variable name="decryptedSessionKey" value="@{
            string authHeader = context.Request.Headers.GetValueOrDefault("Authorization");
            string encryptedSessionKey = authHeader.StartsWith("Bearer ") 
                ? authHeader.Substring(7) 
                : authHeader;
            
            byte[] IV = Convert.FromBase64String((string)context.Variables["IV"]);
            byte[] key = Convert.FromBase64String((string)context.Variables["key"]);
            byte[] encryptedBytes = Convert.FromBase64String(encryptedSessionKey);
            byte[] decryptedBytes = encryptedBytes.Decrypt("Aes", key, IV);
            
            return Encoding.UTF8.GetString(decryptedBytes);
        }" />
        
        <!-- Look up the cached access token -->
        <cache-lookup-value 
            key="@($"EntraToken-{context.Variables.GetValueOrDefault("decryptedSessionKey")}")" 
            variable-name="accessToken" />
        
        <!-- Return 401 if no valid token -->
        <choose>
            <when condition="@(context.Variables.GetValueOrDefault("accessToken") == null)">
                <return-response>
                    <set-status code="401" reason="Unauthorized" />
                    <set-header name="WWW-Authenticate" exists-action="override">
                        <value>Bearer realm="{{APIMGatewayURL}}", resource="{{APIMGatewayURL}}/.well-known/oauth-protected-resource"</value>
                    </set-header>
                </return-response>
            </when>
        </choose>
        
        <!-- Inject function key for backend auth -->
        <set-header name="x-functions-key" exists-action="override">
            <value>{{function-host-key}}</value>
        </set-header>
    </inbound>
    <backend>
        <base />
    </backend>
    <outbound>
        <base />
    </outbound>
    <on-error>
        <base />
    </on-error>
</policies>
```

---

## Step 4: Required Named Values

Create these Named Values in APIM:

| Named Value | Secret | Description |
|-------------|--------|-------------|
| `function-host-key` | Yes | Master key from your Function App |
| `EncryptionKey` | Yes | Base64-encoded 32-byte AES key |
| `EncryptionIV` | Yes | Base64-encoded 16-byte AES IV |
| `APIMGatewayURL` | No | Your APIM gateway URL (e.g., `https://myapim.azure-api.net`) |

### Generate Encryption Keys (PowerShell)

```powershell
# Generate 32-byte key (AES-256)
$key = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($key)
$keyBase64 = [Convert]::ToBase64String($key)
Write-Host "EncryptionKey: $keyBase64"

# Generate 16-byte IV
$iv = New-Object byte[] 16
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($iv)
$ivBase64 = [Convert]::ToBase64String($iv)
Write-Host "EncryptionIV: $ivBase64"
```

---

## Step 5: Test Your Setup

### Using MCP Inspector

```powershell
npx @modelcontextprotocol/inspector
```

1. Set **Transport type**: `SSE`
2. Set **URL**: `https://<your-apim>.azure-api.net/mcp/sse`
3. Click **Connect**
4. Navigate to **Tools** → **List Tools** → Select a tool → **Run Tool**

### Using curl (Basic Test)

```bash
# Test SSE endpoint (will stream events)
curl -N "https://<your-apim>.azure-api.net/mcp/sse" \
  -H "Authorization: Bearer <your-session-token>"
```

---

## Architecture Decision: Why Not Import Azure Functions?

**Problem**: APIM's "Import Azure Functions" feature only detects HTTP-triggered functions. MCP uses special `mcpToolTrigger` bindings that expose webhook endpoints.

**Solution**: Manually create the API definition pointing to `/runtime/webhooks/mcp/*`.

---

## Troubleshooting

### "Don't see an Azure Function?"
Your functions use MCP triggers, not HTTP triggers. Use manual API creation as shown above.

### 401 Unauthorized
1. Check if `function-host-key` Named Value is set correctly
2. Verify your Authorization header contains a valid session token
3. Check APIM cache for expired tokens

### CORS Errors
Ensure the CORS policy includes your client's origin (e.g., `http://localhost:6274` for MCP Inspector).

### SSE Connection Drops
- Check APIM timeout settings (SSE requires long-lived connections)
- Verify Function App isn't scaling to zero during connection

---

## Related Files in This Project

| File | Purpose |
|------|---------|
| [infra/app/apim-mcp/mcp-api.bicep](infra/app/apim-mcp/mcp-api.bicep) | Bicep template for MCP API |
| [infra/app/apim-mcp/mcp-api.policy.xml](infra/app/apim-mcp/mcp-api.policy.xml) | Full MCP API policy |
| [infra/app/apim-oauth/oauth.bicep](infra/app/apim-oauth/oauth.bicep) | OAuth API for authentication |
| [src/function_app.py](src/function_app.py) | MCP tool implementations |

---

## Next Steps

- Add the [OAuth API](infra/app/apim-oauth/) for full MCP authorization spec compliance
- Configure [Application Insights](infra/core/monitor/) for audit logging
- Enable [VNet integration](infra/app/vnet.bicep) for network isolation
