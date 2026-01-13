/**
 * @description Handler for Integration_LeadDuplicate__e platform events. Enqueues a callout job to POST company and sor_uuid.
 * @group Integrations
 * @author Agentforce
 * @date 2026-01-13
 * @notes
 * - Uses Queueable + Database.AllowsCallouts for async HTTP POST
 * - Uses Named Credential (placeholder) for endpoint. Replace NC_NAME and RELATIVE_PATH with real values.
 * - Bulkified: processes all events from Trigger in a single queueable execution.
 */
public with sharing class LeadDuplicateEventHandler {
    // Structured logging helpers
    private enum LOG_TAG { LDUP }
    private static void logInfo(String msg) {
        System.debug(LoggingLevel.INFO, LOG_TAG.LDUP + ' ' + msg);
    }
    private static void logWarn(String msg) {
        System.debug(LoggingLevel.WARN, LOG_TAG.LDUP + ' ' + msg);
    }
    private static void logError(String msg) {
        System.debug(LoggingLevel.ERROR, LOG_TAG.LDUP + ' ' + msg);
    }

    // Consider moving to Custom Metadata for configurability
    private static final String NC_NAME = 'REPLACE_ME_NAMED_CREDENTIAL'; // TODO: set your Named Credential API Name
    private static final String RELATIVE_PATH = '/lead-duplicate'; // TODO: set relative path if needed, may be '/'

    /**
     * Entry point from trigger. Gathers payloads and enqueues one queueable job.
     */
    public static void handle(List<Integration_LeadDuplicate__e> events) {
        logInfo('[Handler] Enter handle()');
        if (events == null || events.isEmpty()) {
            logWarn('[Handler] No events to process, exiting early');
            return;
        }
        logInfo('[Handler] Events received size=' + events.size());

        // Build payloads for all events
        List<Map<String, Object>> payloads = new List<Map<String, Object>>();
        Integer nullRowCount = 0;
        Integer builtCount = 0;
        for (Integration_LeadDuplicate__e ev : events) {
            // Guard against null event rows (defensive)
            if (ev == null) {
                nullRowCount++;
                continue;
            }

            Map<String, Object> body = new Map<String, Object>();
            body.put('company', ev.Company__c);
            body.put('sor_uuid', ev.Sor_Uuid__c);
            payloads.add(body);
            builtCount++;
        }
        logInfo('[Handler] Payloads built count=' + builtCount + ' | nullRows=' + nullRowCount);

        if (!payloads.isEmpty()) {
            logInfo('[Handler] Enqueuing LeadDuplicateCalloutJob with payloads=' + payloads.size());
            System.enqueueJob(new LeadDuplicateCalloutJob(payloads));
            logInfo('[Handler] Enqueued LeadDuplicateCalloutJob');
        } else {
            logWarn('[Handler] No payloads built, skipping enqueue');
        }
        logInfo('[Handler] Exit handle()');
    }

    /**
     * Queueable job that performs HTTP POST(s) using a Named Credential.
     * One request per payload to keep each event isolated.
     */
    public class LeadDuplicateCalloutJob implements Queueable, Database.AllowsCallouts {

        private final List<Map<String, Object>> payloads;

        public LeadDuplicateCalloutJob(List<Map<String, Object>> payloads) {
            // Deep clone not supported for List<Map<...>> with the deepClone(boolean) signature.
            // Use the no-arg deepClone() which supports sObjects; for Maps, do a manual shallow clone.
            this.payloads = new List<Map<String, Object>>();
            if (payloads != null) {
                for (Map<String, Object> p : payloads) {
                    this.payloads.add(p == null ? null : new Map<String, Object>(p));
                }
            }
        }

        public void execute(QueueableContext qc) {
            logInfo('[Queueable] Enter execute() | payloadCount=' + (payloads == null ? 0 : payloads.size()));

            // Validate configuration
            if (String.isBlank(NC_NAME)) {
                logError('[Queueable] Named Credential not configured (NC_NAME is blank). Aborting.');
                // In production code, consider a Platform Event or logging framework instead of debug
                return;
            }

            Integer successCount = 0;
            Integer errorCount = 0;

            for (Map<String, Object> body : payloads) {
                try {
                    if (body == null) {
                        logWarn('[Queueable] Skipping null payload');
                        continue;
                    }

                    HttpRequest req = new HttpRequest();
                    // Named Credential callout endpoint format: callout:NC_NAME[/relativePath]
                    String endpoint = 'callout:' + NC_NAME + (String.isBlank(RELATIVE_PATH) ? '' : RELATIVE_PATH);
                    req.setEndpoint(endpoint);
                    req.setMethod('POST');
                    req.setHeader('Content-Type', 'application/json; charset=UTF-8');
                    // Serialize body
                    String serialized = JSON.serialize(body);
                    req.setBody(serialized);
                    logInfo('[Queueable] Sending POST | endpoint=' + endpoint + ' | body=' + serialized);

                    Http http = new Http();
                    HTTPResponse res = http.send(req);

                    // Basic non-throwing error handling; adapt as needed
                    Integer statusCode = res.getStatusCode();
                    String respBody = res.getBody();
                    logInfo('[Queueable] Response received | status=' + statusCode + ' | body=' + respBody);

                    if (statusCode < 200 || statusCode >= 300) {
                        errorCount++;
                        logWarn('[Queueable] Non-2xx response | status=' + statusCode);
                    } else {
                        successCount++;
                    }
                } catch (Exception ex) {
                    errorCount++;
                    logError('[Queueable] Exception during callout | type=' + ex.getTypeName()
                        + ' | message=' + ex.getMessage()
                        + ' | stack=' + ex.getStackTraceString());
                }
            }

            logInfo('[Queueable] Exit execute() | successes=' + successCount + ' | errors=' + errorCount);
        }
    }
}
