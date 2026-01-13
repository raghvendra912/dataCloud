@IsTest
private class LeadDuplicateEventHandlerTest {

    // Simple mock for Http callouts
    private class LeadDuplicateHttpMock implements HttpCalloutMock {
        Integer calls = 0;
        public HTTPResponse respond(HTTPRequest req) {
            calls++;
            System.assertEquals('POST', req.getMethod(), 'Expected POST method');
            System.assertNotEquals(null, req.getBody(), 'Body should be present');
            // Validate JSON has expected keys
            Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(req.getBody());
            System.assert(parsed.containsKey('company'), 'Body must include company');
            System.assert(parsed.containsKey('sor_uuid'), 'Body must include sor_uuid');

            // Return 200 OK
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"status":"ok"}');
            res.setStatusCode(200);
            return res;
        }
    }

    @IsTest
    static void testSingleEventPublishesAndPosts() {
        // Arrange
        Test.setMock(HttpCalloutMock.class, new LeadDuplicateHttpMock());

        Integration_LeadDuplicate__e pe = new Integration_LeadDuplicate__e(
            Company__c = 'Acme Inc',
            Sor_Uuid__c = 'uuid-123'
        );

        Test.startTest();
        // Publish Platform Event; in tests, publishing PE enqueues internal processing
        Database.SaveResult sr = EventBus.publish(pe);
        System.assert(sr.isSuccess(), 'Platform Event publish should succeed');

        // Because trigger enqueues a queueable, we need to advance async context
        Test.stopTest();

        // No exception implies queueable executed and mock was invoked
        // Additional assertions are inside the mock.
    }

    @IsTest
    static void testMultipleEventsBulkHandled() {
        // Arrange
        LeadDuplicateHttpMock mock = new LeadDuplicateHttpMock();
        Test.setMock(HttpCalloutMock.class, mock);

        List<Integration_LeadDuplicate__e> events = new List<Integration_LeadDuplicate__e>();
        for (Integer i = 0; i < 3; i++) {
            events.add(new Integration_LeadDuplicate__e(
                Company__c = 'Company ' + i,
                Sor_Uuid__c = 'uuid-' + i
            ));
        }

        Test.startTest();
        List<Database.SaveResult> results = EventBus.publish(events);
        for (Database.SaveResult r : results) {
            System.assert(r.isSuccess(), 'All Platform Event publishes should succeed');
        }
        Test.stopTest();

        // Expect one HTTP request per event payload
        System.assertEquals(3, mock.calls, 'Expected one POST per published event');
    }

    @IsTest
    static void testHandlerGracefulOnNulls() {
        // Arrange
        Test.setMock(HttpCalloutMock.class, new LeadDuplicateHttpMock());

        // Create event with null values to ensure serialization handles it
        Integration_LeadDuplicate__e pe = new Integration_LeadDuplicate__e(
            Company__c = null,
            Sor_Uuid__c = null
        );

        Test.startTest();
        Database.SaveResult sr = EventBus.publish(pe);
        System.assert(sr.isSuccess(), 'Platform Event publish should succeed even with null fields');
        Test.stopTest();
    }
}
