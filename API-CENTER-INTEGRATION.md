# Managing MCP Servers with Azure API Center

This guide demonstrates how to register and manage your MCP server in Azure API Center, enabling centralized governance and discovery across your organization.

## Overview

Azure API Center provides a centralized inventory for all APIs and MCP servers in your organization. By registering your MCP server, you enable:

- **Centralized Discovery**: Teams can find available MCP servers through a searchable catalog
- **Governance**: Track versions, lifecycle stages, and deployments
- **Documentation**: Maintain comprehensive API documentation
- **MCP Inspector Integration**: Query registered servers using natural language

## Architecture: Your MCP Server + API Center

```mermaid
graph TB
    subgraph YourDeployment["Your MCP Server (This Project)"]
        APIM[APIM Gateway<br/>OAuth + SSE]
        Func[Azure Functions<br/>MCP Tools]
        APIM --> Func
    end
    
    subgraph APICenter["Azure API Center"]
        Registry[API Inventory]
        Metadata[Server Metadata<br/>Endpoints, Auth]
        Discovery[MCP Discovery Tool]
    end
    
    subgraph Clients["AI Clients & Developers"]
        Dev[Developers]
        AI[AI Agents]
        Inspector[MCP Inspector]
    end
    
    YourDeployment -.Register.-> Registry
    Registry --> Metadata
    Dev -->|Search/Discover| Discovery
    Discovery --> Metadata
    Dev -->|Connect| APIM
    AI -->|Use Tools| APIM
    Inspector -->|Query Catalog| Discovery
    Inspector -->|Connect| APIM
    
    style APICenter fill:#FFB900,color:#000
    style YourDeployment fill:#0078D4,color:#fff
    style Clients fill:#50E6FF,color:#000
```

## Prerequisites

1. **Azure API Center** deployed in your subscription
2. **Your MCP Server** deployed (completed `azd up`)
3. **Azure CLI** installed and authenticated

## Step 1: Create API Center (if not exists)

```bash
# Set variables
RESOURCE_GROUP="rg-mcp-apim"
API_CENTER_NAME="apic-mcp-catalog"
LOCATION="southeastasia"

# Create API Center
az apic create \
  --resource-group $RESOURCE_GROUP \
  --name $API_CENTER_NAME \
  --location $LOCATION
```

## Step 2: Register Your MCP Server Manually

### Option A: Using Azure Portal

1. Navigate to your API Center in Azure Portal
2. Go to **APIs** → **+ Register API**
3. Choose **Register manually**
4. Fill in the details:

**Basic Information:**
```yaml
API Title: Remote MCP APIM Server
API Type: REST API
Kind: MCP Server
Description: OAuth-secured MCP server with Azure APIM gateway
```

**Version Information:**
```yaml
Version Name: v1
Version Title: Version 1.0
Lifecycle Stage: Production
```

**Deployment Information:**
```yaml
Deployment Title: Production
Environment: Production
Server URL: https://<your-apim-name>.azure-api.net/mcp/sse
```

**Authentication:**
```yaml
Type: OAuth 2.0
Authorization URL: https://<your-apim-name>.azure-api.net/authorize
Token URL: https://<your-apim-name>.azure-api.net/token
Metadata URL: https://<your-apim-name>.azure-api.net/.well-known/oauth-authorization-server
```

### Option B: Using Azure CLI

```bash
# Get your APIM gateway URL
APIM_URL=$(az apim show \
  --resource-group rg-mcp-apim \
  --name $(az apim list -g rg-mcp-apim --query "[0].name" -o tsv) \
  --query "gatewayUrl" -o tsv)

# Register the API
az apic api register \
  --resource-group $RESOURCE_GROUP \
  --service-name $API_CENTER_NAME \
  --api-location '{
    "name": "remote-mcp-apim",
    "title": "Remote MCP APIM Server",
    "kind": "rest",
    "description": "OAuth 2.0 secured MCP server with snippet management tools",
    "summary": "Enterprise MCP server hosted on Azure Functions with APIM gateway",
    "lifecycleStage": "production",
    "termsOfService": {
      "url": "https://example.com/terms"
    },
    "externalDocumentation": [
      {
        "title": "GitHub Repository",
        "url": "https://github.com/your-org/remote-mcp-apim"
      }
    ],
    "contacts": [
      {
        "name": "MCP Admin",
        "email": "admin@example.com"
      }
    ]
  }'
```

### Option C: Using Bicep (Infrastructure as Code)

Create `infra/api-center.bicep`:

```bicep
param apiCenterName string
param location string = resourceGroup().location
param apimGatewayUrl string
param mcpServerName string = 'remote-mcp-apim'

resource apiCenter 'Microsoft.ApiCenter/services@2024-03-01' existing = {
  name: apiCenterName
}

resource mcpApi 'Microsoft.ApiCenter/services/workspaces/apis@2024-03-01' = {
  parent: apiCenter::defaultWorkspace
  name: mcpServerName
  properties: {
    title: 'Remote MCP APIM Server'
    kind: 'rest'
    description: 'OAuth 2.0 secured MCP server with Azure APIM gateway'
    summary: 'Enterprise MCP server with snippet management tools'
    lifecycleStage: 'production'
    externalDocumentation: [
      {
        title: 'Architecture Documentation'
        url: '${apimGatewayUrl}/docs'
      }
    ]
    customProperties: {
      'mcp-protocol-version': '2024-11-05'
      'authentication-type': 'oauth2-pkce'
      'transport': 'sse'
    }
  }
}

resource mcpVersion 'Microsoft.ApiCenter/services/workspaces/apis/versions@2024-03-01' = {
  parent: mcpApi
  name: 'v1'
  properties: {
    title: '1.0'
    lifecycleStage: 'production'
  }
}

resource mcpDefinition 'Microsoft.ApiCenter/services/workspaces/apis/versions/definitions@2024-03-01' = {
  parent: mcpVersion
  name: 'openapi'
  properties: {
    title: 'MCP Server OpenAPI'
    description: 'OpenAPI specification for the MCP server endpoints'
  }
}

resource mcpDeployment 'Microsoft.ApiCenter/services/workspaces/apis/deployments@2024-03-01' = {
  parent: mcpApi
  name: 'production'
  properties: {
    title: 'Production Deployment'
    description: 'Production deployment in Southeast Asia'
    environmentId: '${apiCenter.id}/workspaces/default/environments/production'
    definitionId: mcpDefinition.id
    server: {
      runtimeUri: [
        '${apimGatewayUrl}/mcp/sse'
      ]
    }
    customProperties: {
      'oauth-metadata': '${apimGatewayUrl}/.well-known/oauth-authorization-server'
      'registration-endpoint': '${apimGatewayUrl}/register'
    }
  }
}

output apiId string = mcpApi.id
output deploymentUrl string = '${apimGatewayUrl}/mcp/sse'
```

Deploy it:

```bash
az deployment group create \
  --resource-group $RESOURCE_GROUP \
  --template-file infra/api-center.bicep \
  --parameters \
    apiCenterName=$API_CENTER_NAME \
    apimGatewayUrl=$APIM_URL
```

## Step 3: Add MCP Server Metadata

Enhance your registration with MCP-specific metadata:

```bash
# Get the API ID
API_ID=$(az apic api list \
  --resource-group $RESOURCE_GROUP \
  --service-name $API_CENTER_NAME \
  --query "[?name=='remote-mcp-apim'].name" -o tsv)

# Add custom metadata
az apic api update \
  --resource-group $RESOURCE_GROUP \
  --service-name $API_CENTER_NAME \
  --api-id $API_ID \
  --custom-properties '{
    "mcp-protocol-version": "2024-11-05",
    "authentication-type": "oauth2-pkce",
    "transport-type": "sse",
    "tools": [
      {
        "name": "hello_mcp",
        "description": "Simple greeting tool"
      },
      {
        "name": "save_snippet",
        "description": "Save text snippets to Azure Blob Storage"
      },
      {
        "name": "get_snippet",
        "description": "Retrieve saved snippets"
      }
    ]
  }'
```

## Step 4: Test Discovery with MCP Inspector

Now you can discover your registered MCP server using the API Center MCP server tool:

### Install API Center MCP Server

Add to your VS Code settings:

```json
{
  "github.copilot.chat.mcp.servers": {
    "api-center": {
      "command": "npx",
      "args": [
        "-y",
        "@azure/api-center-mcp-server",
        "--subscription-id", "YOUR_SUBSCRIPTION_ID",
        "--resource-group", "rg-mcp-apim",
        "--service-name", "apic-mcp-catalog"
      ]
    }
  }
}
```

### Query Your MCP Server

Open GitHub Copilot and ask:

```
@api-center find MCP servers with OAuth authentication
@api-center show me servers that handle snippets
@api-center what tools are available in the remote-mcp-apim server?
```

## Step 5: Export OpenAPI Specification

Generate an OpenAPI spec for your MCP server endpoints:

```bash
# Create OpenAPI spec file
cat > mcp-server-openapi.yaml << EOF
openapi: 3.1.0
info:
  title: Remote MCP APIM Server
  version: 1.0.0
  description: OAuth-secured MCP server with Azure APIM gateway
  contact:
    name: MCP Admin
    email: admin@example.com

servers:
  - url: ${APIM_URL}
    description: Production server

paths:
  /mcp/sse:
    get:
      summary: MCP SSE Connection
      description: Server-Sent Events endpoint for MCP protocol
      security:
        - oauth2: []
      responses:
        '200':
          description: SSE stream established
          content:
            text/event-stream:
              schema:
                type: string

  /.well-known/oauth-authorization-server:
    get:
      summary: OAuth Metadata
      description: RFC 8414 OAuth authorization server metadata
      responses:
        '200':
          description: OAuth server metadata
          content:
            application/json:
              schema:
                type: object

  /register:
    post:
      summary: Dynamic Client Registration
      description: Register a new OAuth client
      requestBody:
        content:
          application/json:
            schema:
              type: object
              properties:
                client_name:
                  type: string
                redirect_uris:
                  type: array
                  items:
                    type: string
      responses:
        '200':
          description: Client registered
          content:
            application/json:
              schema:
                type: object
                properties:
                  client_id:
                    type: string

components:
  securitySchemes:
    oauth2:
      type: oauth2
      flows:
        authorizationCode:
          authorizationUrl: ${APIM_URL}/authorize
          tokenUrl: ${APIM_URL}/token
          scopes:
            openid: OpenID Connect scope
EOF

# Import to API Center
az apic api definition import \
  --resource-group $RESOURCE_GROUP \
  --service-name $API_CENTER_NAME \
  --api-id $API_ID \
  --version-id v1 \
  --definition-id openapi \
  --file-name mcp-server-openapi.yaml \
  --format OpenAPI
```

## Step 6: Demonstrate Management Features

### View Registered APIs

```bash
# List all registered MCP servers
az apic api list \
  --resource-group $RESOURCE_GROUP \
  --service-name $API_CENTER_NAME \
  --query "[?contains(title, 'MCP')].{Name:name, Title:title, Stage:lifecycleStage}" \
  --output table
```

### Update Lifecycle Stage

```bash
# Move to different stages: design, development, testing, production, deprecated
az apic api update \
  --resource-group $RESOURCE_GROUP \
  --service-name $API_CENTER_NAME \
  --api-id $API_ID \
  --lifecycle-stage production
```

### Add Environments

```bash
# Create environments
az apic environment create \
  --resource-group $RESOURCE_GROUP \
  --service-name $API_CENTER_NAME \
  --environment-id dev \
  --title "Development" \
  --kind "development"

az apic environment create \
  --resource-group $RESOURCE_GROUP \
  --service-name $API_CENTER_NAME \
  --environment-id prod \
  --title "Production" \
  --kind "production"
```

### Track Deployments

```bash
# List deployments
az apic api deployment list \
  --resource-group $RESOURCE_GROUP \
  --service-name $API_CENTER_NAME \
  --api-id $API_ID \
  --output table
```

## Demo Script: Show API Center Management

Here's a complete demo script to showcase the integration:

```bash
#!/bin/bash

echo "🚀 MCP Server Management with Azure API Center Demo"
echo "=================================================="
echo ""

# 1. Show current MCP server deployment
echo "1️⃣ Current MCP Server Deployment:"
az apim show -g rg-mcp-apim -n $(az apim list -g rg-mcp-apim --query "[0].name" -o tsv) \
  --query "{Name:name, URL:gatewayUrl, Location:location}" -o table
echo ""

# 2. Register in API Center
echo "2️⃣ Registering MCP Server in API Center..."
APIM_URL=$(az apim show -g rg-mcp-apim -n $(az apim list -g rg-mcp-apim --query "[0].name" -o tsv) --query "gatewayUrl" -o tsv)
echo "   Server URL: $APIM_URL/mcp/sse"
# (Registration commands here)
echo ""

# 3. Verify registration
echo "3️⃣ Registered MCP Servers in API Center:"
az apic api list -g rg-mcp-apim -n apic-mcp-catalog \
  --query "[].{Name:title, Stage:lifecycleStage, Kind:kind}" -o table
echo ""

# 4. Show OAuth metadata
echo "4️⃣ OAuth Server Metadata:"
curl -s "$APIM_URL/.well-known/oauth-authorization-server" | jq .
echo ""

# 5. Show available tools
echo "5️⃣ Available MCP Tools:"
echo "   • hello_mcp - Simple greeting"
echo "   • save_snippet - Save text to blob storage"
echo "   • get_snippet - Retrieve saved snippets"
echo ""

# 6. Test discovery
echo "6️⃣ Test with MCP Inspector:"
echo "   URL: http://localhost:6274"
echo "   Connect to: $APIM_URL/mcp/sse"
echo ""

echo "✅ Demo complete!"
```

## Benefits of API Center Integration

### For Developers
- **Discoverability**: Find MCP servers using natural language queries
- **Documentation**: Access comprehensive API documentation
- **Versioning**: Track different versions and their changes
- **Environments**: See dev, staging, and production deployments

### For Platform Teams
- **Governance**: Centralized control over API lifecycle
- **Compliance**: Track which MCP servers are in use
- **Analytics**: Monitor API usage and adoption
- **Deprecation**: Manage sunset of old versions

### For Security Teams
- **Visibility**: See all MCP servers and their authentication methods
- **Audit**: Track who accesses which servers
- **Policy Enforcement**: Apply consistent security policies

## Next Steps

1. **Enable Analytics**: Configure Application Insights integration
2. **Add More Metadata**: Document each MCP tool in detail
3. **Create API Collection**: Group related MCP servers
4. **Set Up Alerts**: Monitor server health and usage
5. **Integrate with CI/CD**: Automate registration on deployment

## Resources

- [Azure API Center Documentation](https://learn.microsoft.com/azure/api-center/)
- [MCP Specification](https://modelcontextprotocol.io/)
- [Your MCP Server Architecture](./ARCHITECTURE.md)
