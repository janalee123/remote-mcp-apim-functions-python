# MCP APIM Architecture Diagram

This file contains Mermaid diagrams for the Remote MCP Server with Azure APIM architecture.

## Detailed System Architecture

```mermaid
graph TB
    subgraph Client["🖥️ Client Applications"]
        A[GitHub Copilot]
        B[Claude Desktop]
        C[MCP Inspector]
    end
    
    subgraph Gateway["☁️ Azure API Management - AI Gateway"]
        direction TB
        subgraph OAuth["OAuth 2.0 API"]
            D[GET /.well-known/oauth-authorization-server<br/>Discovery Metadata]
            E[POST /register<br/>Dynamic Client Registration]
            F[GET /authorize<br/>Authorization Request]
            G[GET /consent<br/>User Consent Page]
            H[POST /token<br/>Token Exchange]
            I[GET /callback<br/>OAuth Callback]
        end
        
        subgraph MCP["MCP Protocol API"]
            J[GET /mcp/sse<br/>Server-Sent Events]
            K[POST /mcp/message<br/>MCP Messages]
        end
    end
    
    subgraph Security["🔐 Authentication & Security"]
        L[Microsoft Entra ID<br/>OAuth Provider]
        M[APIM Cache<br/>Session Storage]
        N[AES-256 Encryption<br/>Token Protection]
    end
    
    subgraph Backend["⚡ Azure Functions - Flex Consumption"]
        O[hello_mcp<br/>Tool]
        P[save_snippet<br/>Tool]
        Q[get_snippet<br/>Tool]
    end
    
    subgraph Data["💾 Data Layer"]
        R[(Azure Blob Storage<br/>snippets container)]
        S[Application Insights<br/>Monitoring]
    end
    
    subgraph Identity["🔑 Managed Identity"]
        T[User-Assigned Identity<br/>Service-to-Service Auth]
    end
    
    A & B & C -->|1. Discover OAuth| D
    A & B & C -->|2. Register Client| E
    E -->|Store client_id| M
    
    A & B & C -->|3. Start OAuth Flow| F
    F -->|Redirect to IdP| L
    L -->|Auth Code| I
    I -->|Process callback| H
    
    F -->|Check consent| G
    G -->|User approves| H
    
    H -->|Exchange code| L
    L -->|Access Token| H
    H -->|Encrypt & cache| N
    N -->|Store token| M
    
    A & B & C -->|4. Connect with<br/>Encrypted Session Key| J
    J -->|Decrypt & validate| N
    N -->|Lookup token| M
    
    J -->|Authenticated request| O & P & Q
    K -->|Authenticated request| O & P & Q
    
    O & P & Q -->|Use identity| T
    T -->|Access blob| R
    
    O & P & Q -->|Telemetry| S
    
    P -->|Write snippet| R
    Q -->|Read snippet| R
    
    style Gateway fill:#0078D4,color:#fff,stroke:#005a9e,stroke-width:3px
    style Backend fill:#00BCF2,color:#000,stroke:#0099bc,stroke-width:2px
    style Security fill:#FFB900,color:#000,stroke:#d39d00,stroke-width:2px
    style Data fill:#68217A,color:#fff,stroke:#521e5f,stroke-width:2px
    style Client fill:#50E6FF,color:#000,stroke:#00b7c3,stroke-width:2px
    style Identity fill:#7FBA00,color:#000,stroke:#5e8700,stroke-width:2px
    
    classDef oauthNode fill:#fff,stroke:#0078D4,stroke-width:2px
    classDef mcpNode fill:#fff,stroke:#00BCF2,stroke-width:2px
    class D,E,F,G,H,I oauthNode
    class J,K mcpNode
```

## System Architecture (Simplified)

```mermaid
graph TB
    subgraph Client["🖥️ MCP Client Layer"]
        A[GitHub Copilot<br/>Claude Desktop<br/>MCP Inspector]
    end
    
    subgraph APIM["☁️ Azure API Management - AI Gateway"]
        direction TB
        B[OAuth 2.0 Endpoints]
        C[POST /register<br/>Dynamic Registration]
        D[GET /authorize<br/>User Authorization]
        E[POST /token<br/>Token Exchange]
        F[GET /consent<br/>User Consent]
        G[GET /mcp/sse<br/>SSE Endpoint]
        
        B --- C
        B --- D
        B --- E
        B --- F
    end
    
    subgraph Auth["🔐 Authentication Layer"]
        H[Microsoft Entra ID]
        I[(CosmosDB<br/>Client Registry)]
    end
    
    subgraph Backend["⚡ Azure Functions - Python"]
        J[hello_mcp]
        K[save_snippet]
        L[get_snippet]
    end
    
    subgraph Storage["💾 Data Layer"]
        M[(Azure Blob Storage<br/>snippets container)]
    end
    
    A -->|1. Discover OAuth| B
    A -->|2. Register Client| C
    C -->|Store Client| I
    A -->|3. Authorize| D
    D -->|Redirect| H
    H -->|Auth Code| E
    A -->|4. Connect SSE| G
    G -->|Proxy MCP| J
    G -->|Proxy MCP| K
    G -->|Proxy MCP| L
    K -->|Write| M
    L -->|Read| M
    
    style APIM fill:#0078D4,color:#fff,stroke:#005a9e
    style Backend fill:#00BCF2,color:#000,stroke:#0099bc
    style Auth fill:#FFB900,color:#000,stroke:#d39d00
    style Storage fill:#68217A,color:#fff,stroke:#521e5f
    style Client fill:#50E6FF,color:#000,stroke:#00b7c3
```

## OAuth 2.0 Authentication Flow

```mermaid
sequenceDiagram
    participant Client as MCP Client
    participant APIM as APIM Gateway
    participant Entra as Entra ID
    participant Cosmos as CosmosDB
    participant Functions as Azure Functions

    Client->>APIM: 1. POST /register
    APIM->>APIM: Generate client_id
    APIM->>Cosmos: Store client registration
    APIM-->>Client: Return client_id

    Client->>APIM: 2. GET /authorize?client_id=...&code_challenge=...
    APIM->>Entra: Redirect to Microsoft login
    Entra-->>APIM: Return auth code
    
    APIM->>Client: 3. Redirect to /consent
    Client->>APIM: 4. POST /consent (approve)
    
    APIM->>APIM: 5. Encrypt session token (AES-256)
    APIM-->>Client: 6. Redirect with encrypted token

    Client->>APIM: 7. GET /mcp/sse + Bearer token
    APIM->>APIM: Decrypt & validate token
    APIM->>Functions: 8. Forward MCP request
    Functions-->>APIM: 9. MCP response
    APIM-->>Client: 10. Stream via SSE
```

## Component Deployment

```mermaid
graph LR
    subgraph Azure["Azure Cloud"]
        subgraph RG["Resource Group: rg-mcp-apim"]
            APIM[APIM<br/>apim-xxxxx]
            Func[Functions<br/>func-api-xxxxx]
            Cosmos[(CosmosDB<br/>cosmos-xxxxx)]
            Blob[(Storage<br/>stxxxxx)]
            AI[App Insights<br/>appi-xxxxx]
        end
        
        Entra[Entra ID<br/>OAuth Provider]
    end
    
    APIM --> Func
    APIM --> Entra
    APIM --> Cosmos
    Func --> Blob
    Func --> AI
    
    style APIM fill:#0078D4,color:#fff
    style Func fill:#00BCF2,color:#000
    style Cosmos fill:#68217A,color:#fff
    style Blob fill:#68217A,color:#fff
```

## Data Flow - Save Snippet

```mermaid
flowchart LR
    A[MCP Client] -->|1. Call save_snippet| B[APIM Gateway]
    B -->|2. Validate token| B
    B -->|3. Forward request| C[Azure Function]
    C -->|4. Execute save_snippet| C
    C -->|5. Write blob| D[(Blob Storage)]
    D -->|6. Confirm| C
    C -->|7. Return success| B
    B -->|8. Stream response| A
    
    style A fill:#50E6FF,color:#000
    style B fill:#0078D4,color:#fff
    style C fill:#00BCF2,color:#000
    style D fill:#68217A,color:#fff
```

## Security Layers

```mermaid
graph TB
    subgraph Security["🔒 Security Architecture"]
        A[OAuth 2.0 + PKCE]
        B[Dynamic Client Registration]
        C[AES-256 Token Encryption]
        D[Managed Identity]
        E[CORS Policies]
        F[HTTPS Only]
    end
    
    A --> G[User Authentication]
    B --> H[Zero Trust]
    C --> I[Session Security]
    D --> J[No Credential Storage]
    E --> K[Browser Safety]
    F --> L[Transport Security]
    
    style Security fill:#68217A,color:#fff
```
