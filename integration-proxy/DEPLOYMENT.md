# Deployment Guide

## 1. Deploy Server to Render (or Heroku/Free Cloud)

### Option A: Render (Recommended for Free Tier)
1. Fork or clone this repository
2. Push to GitHub
3. Go to [Render](https://dashboard.render.com/)
4. Click "New" → "Web Service"
5. Connect your GitHub repo
6. Set Build Command: `npm install`
7. Set Start Command: `npm start`
8. Set Environment Variables:
   - `API_KEY`: Generate a secure random key (e.g., `openssl rand -hex 32`)
   - `LOG_LEVEL`: `info` or `debug`
9. Deploy

### Option B: Heroku (Alternative)
1. Install [Heroku CLI](https://devcenter.heroku.com/articles/heroku-cli)
2. Login: `heroku login`
3. Create app: `heroku create your-app-name`
4. Set config vars:
   ```bash
   heroku config:set API_KEY=your-secure-key-here
   heroku config:set LOG_LEVEL=info
   ```
5. Deploy: `git push heroku main`

## 2. Configure Salesforce Metadata

### A. Deploy Custom Object and Fields
Deploy via SFDX or Workbench:
```bash
sfdx force:source:deploy -p force-app/main/default/objects/Integration_Response__c
```

### B. Deploy Apex Classes
```bash
sfdx force:source:deploy -p force-app/main/default/classes/IntegrationProxyService.cls
sfdx force:source:deploy -p force-app/main/default/classes/IntegrationProxyServiceTest.cls
```

### C. Deploy Named Credentials
Update the endpoint URL in `force-app/main/default/namedCredentials/IntegrationProxy.namedCredential-meta.xml`:
- Change `https://your-integration-proxy.onrender.com` to your actual Render URL (e.g., `https://my-integration-proxy.onrender.com`)

Then deploy:
```bash
sfdx force:source:deploy -p force-app/main/default/externalCredentials/IntegrationProxy.externalCredential-meta.xml
sfdx force:source:deploy -p force-app/main/default/namedCredentials/IntegrationProxy.namedCredential-meta.xml
```

## 3. Test the Integration

### A. Test via Developer Console
1. Open Developer Console
2. Open Execute Anonymous window
3. Paste and run:
```apex
List<IntegrationProxyService.InputParams> inputs = new List<IntegrationProxyService.InputParams>();
IntegrationProxyService.InputParams input = new IntegrationProxyService.InputParams();
input.targetUrl = 'https://httpbin.org/post';
input.payload = new Map<String, Object>{'hello' => 'world'};
input.correlationKey = 'test-123';
inputs.add(input);

List<IntegrationProxyService.OutputResult> results = IntegrationProxyService.callExternalApi(inputs);
System.debug(results);
```

### B. Test via Flow
1. Edit your existing `duplicate_lead_check.flow-meta.xml`
2. Add a "Flow Action" element
3. Select "Call External API via Proxy" from the list
4. Configure inputs:
   - Target URL: `https://httpbin.org/post`
   - Payload: `{ "hello": "world" }`
   - Correlation Key: `lead-001`
5. Add a "Screen" or "Assignment" element to inspect the result
6. Save and activate the flow

## 4. Monitor and Debug

### Server Logs
- On Render: Go to Dashboard → Logs
- On Heroku: `heroku logs --tail`

### Salesforce Logs
- View in Developer Console under "Logs"
- Check for any `HttpCalloutMock` errors if testing locally

### Stored Responses
- Query in Salesforce:
```sql
SELECT Id, Correlation_Key__c, Target_URL__c, Response_Status__c, Proxy_Id__c FROM Integration_Response__c ORDER BY CreatedDate DESC LIMIT 10
```

## 5. Troubleshooting

### Common Issues
- **401 Unauthorized**: Double-check `API_KEY` in `.env` vs Named Credential parameter
- **500 Internal Server Error**: Check server logs for runtime errors
- **Callout Exception**: Ensure Named Credential is configured correctly and endpoint is accessible
- **No Records Saved**: Check `Integration_Response__c` field permissions and sharing settings

### Validation Steps
1. Confirm server is reachable from Salesforce
2. Validate Named Credential status in Setup → Named Credentials
3. Ensure Apex class has proper permissions
4. Check that `Integration_Response__c` has correct field access for the running user
