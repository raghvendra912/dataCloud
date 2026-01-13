# Integration Proxy Server (Node/Express)

Small proxy service to accept Salesforce requests, perform outbound POSTs to target URLs, persist normalized responses into a local JSON file, and return the result. Secured via an API key header. Suitable for free cloud hosts (Render/Heroku-like).

Endpoints:
- POST /proxy
  - Body:
    {
      "targetUrl": "https://api.example.com/endpoint",
      "payload": { ...any JSON... },
      "correlationKey": "optional-string"
    }
  - Returns:
    {
      "id": "uuid",
      "responseStatus": 200,
      "responseBody": {... or string ...}
    }

- GET /responses/:id
  - Returns stored record by id

- GET /health
  - Returns { status: "ok" }

Auth:
- Header: X-API-Key: <YOUR_API_KEY>

Persistence:
- File-based JSON store integration-proxy/data/responses.json
  - Note: Free dynos may reset ephemeral storage on redeploy; for production use a managed DB.

Environment variables:
- PORT: server port (default 3000)
- API_KEY: shared API key required in X-API-Key header
- LOG_LEVEL: info | debug | error (optional)

Local run:
- npm install
- npm start

Deployment (Render example):
- Create a new Web Service from this repo folder
- Build Command: npm install
- Start Command: npm start
- Set Environment Variables:
  - API_KEY: a long random secret
  - LOG_LEVEL: info

Salesforce Setup (high-level):
1) Create External Credential (Header-Based)
   - Authentication Protocol: Custom Header
   - Parameter Name: X-API-Key
   - Parameter Value: (store secret here)
2) Create Named Credential using the External Credential
   - URL: https://<your-render-service>.onrender.com
   - Allow callouts
3) Apex Invocable class calls Named Credential: /proxy
   - Sends targetUrl, payload, correlationKey
   - Receives id, status, body
   - Upserts Integration_Response__c with fields:
     - Correlation_Key__c (Text)
     - Target_URL__c (Url/Text)
     - Response_Status__c (Number)
     - Response_Body__c (Long Text Area)
     - Proxy_Id__c (Text)
4) Use Invocable in Flow/Trigger.
