/**
 * Invocable Apex class to call the integration proxy server.
 * Performs a POST to the proxy endpoint which forwards to the target URL,
 * stores the response, and returns normalized data to be persisted in Salesforce.
 *
 * @author Your Name
 */
public with sharing class IntegrationProxyService {

    /**
     * Input parameters for the invocable action.
     */
    public class InputParams {
        @InvocableVariable(required=true)
        public String targetUrl;

        @InvocableVariable(required=false)
        public Map<String, Object> payload;

        @InvocableVariable(required=false)
        public String correlationKey;
    }

    /**
     * Output result from the proxy call.
     */
    public class OutputResult {
        @InvocableVariable
        public Boolean success;

        @InvocableVariable
        public String message;

        @InvocableVariable
        public String proxyId;

        @InvocableVariable
        public Integer responseStatus;

        @InvocableVariable
        public Object responseBody;
    }

    /**
     * Main invocable entry point.
     * Calls the Named Credential endpoint to proxy the request.
     * Creates/updates Integration_Response__c record.
     *
     * @param inputs List of InputParams
     * @return List of OutputResult
     */
    @InvocableMethod(label='Call External API via Proxy')
    public static List<OutputResult> callExternalApi(List<InputParams> inputs) {
        List<OutputResult> results = new List<OutputResult>();

        if (inputs == null || inputs.isEmpty()) {
            OutputResult r = new OutputResult();
            r.success = false;
            r.message = 'No inputs provided';
            results.add(r);
            return results;
        }

        for (InputParams input : inputs) {
            OutputResult result = new OutputResult();

            try {
                // Prepare request body
                Map<String, Object> requestBody = new Map<String, Object>();
                requestBody.put('targetUrl', input.targetUrl);
                requestBody.put('payload', input.payload);
                if (input.correlationKey != null) {
                    requestBody.put('correlationKey', input.correlationKey);
                }

                // Perform callout using Named Credential
                Http http = new Http();
                HttpRequest req = new HttpRequest();
                req.setEndpoint('callout:IntegrationProxy/proxy'); // Named Credential path
                req.setMethod('POST');
                req.setHeader('Content-Type', 'application/json');
                req.setBody(JSON.serialize(requestBody));

                HttpResponse res = http.send(req);

                if (res.getStatusCode() >= 200 && res.getStatusCode() < 300) {
                    Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                    String proxyId = (String) parsed.get('id');
                    Integer responseStatus = (Integer) parsed.get('responseStatus');
                    Object responseBody = parsed.get('responseBody');

                    // Save to Integration_Response__c
                    Integration_Response__c ir = new Integration_Response__c(
                        Target_URL__c = input.targetUrl,
                        Correlation_Key__c = input.correlationKey,
                        Response_Status__c = responseStatus,
                        Response_Body__c = String.valueOf(responseBody),
                        Proxy_Id__c = proxyId
                    );
                    Database.SaveResult sr = Database.insert(ir, false); // User mode

                    if (sr.isSuccess()) {
                        result.success = true;
                        result.message = 'Successfully called external API and stored response';
                        result.proxyId = proxyId;
                        result.responseStatus = responseStatus;
                        result.responseBody = responseBody;
                    } else {
                        result.success = false;
                        result.message = 'Failed to save response to Salesforce: ' + String.join(sr.getErrors().get(0).getMessage(), ', ');
                    }
                } else {
                    result.success = false;
                    result.message = 'External API call failed with status: ' + res.getStatusCode() + ' - ' + res.getBody();
                }
            } catch (Exception e) {
                result.success = false;
                result.message = 'Error during callout: ' + e.getMessage();
            }

            results.add(result);
        }

        return results;
    }
}
