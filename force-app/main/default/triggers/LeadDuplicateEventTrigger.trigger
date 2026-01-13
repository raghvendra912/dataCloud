/**
 * @description Platform Event trigger for Integration_LeadDuplicate__e.
 *              Delegates processing to LeadDuplicateEventHandler to perform async HTTP POST via Queueable.
 * @notes
 * - Bulk-safe: forwards entire Trigger.new collection to handler in one call.
 * - No DML/SOQL in loop; no callouts directly in trigger context.
 */
trigger LeadDuplicateEventTrigger on Integration_LeadDuplicate__e (after insert) {
    // LOG: Trigger entry and context
    System.debug(LoggingLevel.INFO, 'LDUP [Trigger] Enter LeadDuplicateEventTrigger after insert'
        + ' | size=' + (Trigger.new == null ? 0 : Trigger.new.size())
        + ' | isAfter=' + Trigger.isAfter
        + ' | isInsert=' + Trigger.isInsert);

    if (Trigger.isAfter && Trigger.isInsert) {
        // LOG: Before delegating to handler
        System.debug(LoggingLevel.INFO, 'LDUP [Trigger] Delegating to LeadDuplicateEventHandler.handle');
        LeadDuplicateEventHandler.handle((List<Integration_LeadDuplicate__e>) Trigger.new);
        // LOG: After delegating to handler
        System.debug(LoggingLevel.INFO, 'LDUP [Trigger] Returned from LeadDuplicateEventHandler.handle');
    } else {
        // LOG: Context not matched (defensive)
        System.debug(LoggingLevel.INFO, 'LDUP [Trigger] Skipped - context did not match after insert');
    }

    // LOG: Trigger exit
    System.debug(LoggingLevel.INFO, 'LDUP [Trigger] Exit LeadDuplicateEventTrigger');
}
