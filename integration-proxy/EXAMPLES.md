# Requests and Testing Examples

Replace placeholders:
- BASE=https://<your-service>.onrender.com
- APIKEY=<your-shared-api-key>
- TARGET=https://httpbin.org/post (example upstream)

## cURL

Health:
curl -sS "$BASE/health"

Successful proxy call:
curl -sS -X POST "$BASE/proxy" ^
  -H "Content-Type: application/json" ^
  -H "X-API-Key: %APIKEY%" ^
  -d "{\"targetUrl\": \"%TARGET%\", \"payload\": {\"hello\": \"world\"}, \"correlationKey\": \"lead-001\"}"

Get stored response by id:
curl -sS -H "X-API-Key: %APIKEY%" "$BASE/responses/<id-from-previous-response>"

Windows PowerShell (escaping):
$body = @{
  targetUrl = "$TARGET"
  payload = @{ hello = "world" }
  correlationKey = "lead-001"
} | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$BASE/proxy" -Headers @{ "X-API-Key" = "$APIKEY" } -ContentType "application/json" -Body $body

## Postman

- Create a collection "Integration Proxy"
- Variables: baseUrl, apiKey, targetUrl
- Requests:
  - GET {{baseUrl}}/health
  - POST {{baseUrl}}/proxy
    - Headers: X-API-Key: {{apiKey}}
    - Body (raw JSON):
      {
        "targetUrl": "{{targetUrl}}",
        "payload": { "hello": "world" },
        "correlationKey": "lead-001"
      }
  - GET {{baseUrl}}/responses/{{id}}

## Salesforce Named Credential Call Example (raw HTTP)

Endpoint:
- Named Credential URL: {{baseUrl}}
- Resource path: /proxy

Headers injected via External Credential:
- X-API-Key: {{apiKey}}

Body:
{
  "targetUrl": "https://httpbin.org/post",
  "payload": { "hello": "world" },
  "correlationKey": "lead-001"
}

Expected response example:
{
  "id": "e8f3a7b4-8c50-4a94-9e06-0a9df0b8f2c3",
  "responseStatus": 200,
  "responseBody": {
    "...": "Upstream response body"
  }
}
