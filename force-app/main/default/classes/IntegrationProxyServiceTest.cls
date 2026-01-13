/**
 * Test class for IntegrationProxyService.
 * Uses HttpCalloutMock to simulate server responses.
 */
@isTest
public class IntegrationProxyServiceTest {

    @isTest
    static void testCallExternalApi_Success() {
        Test.startTest();

        // Setup mock
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        // Prepare input
        IntegrationProxyService.InputParams input = new IntegrationProxyService.InputParams();
        input.targetUrl = 'https://httpbin.org/post';
        input.payload = new Map<String, Object>{'key' => 'value'};
        input.correlationKey = 'test-correlation-123';

        List<IntegrationProxyService.InputParams> inputs = new List<IntegrationProxyService.InputParams>{input};

        // Execute
        List<IntegrationProxyService.OutputResult> results = IntegrationProxyService.callExternalApi(inputs);

        Test.stopTest();

        // Verify
        System.assertNotEquals(null, results);
        System.assertEquals(1, results.size());

        IntegrationProxyService.OutputResult result = results[0];
        System.assert(result.success, 'Expected success');
        System.assert(result.message.contains('Successfully'), 'Expected success message');
        System.assert(result.proxyId != null && result.proxyId.length() > 0, 'Expected proxy ID');
        System.assertEquals(200, result.responseStatus, 'Expected status 200');
        System.assert(result.responseBody != null, 'Expected response body');
    }

    @isTest
    static void testCallExternalApi_Failure() {
        Test.startTest();

        // Setup mock for failure
        Test.setMock(HttpCalloutMock.class, new MockErrorResponseGenerator());

        // Prepare input
        IntegrationProxyService.InputParams input = new IntegrationProxyService.InputParams();
        input.targetUrl = 'https://httpbin.org/post';
        input.payload = new Map<String, Object>{'key' => 'value'};

        List<IntegrationProxyService.InputParams> inputs = new List<IntegrationProxyService.InputParams>{input};

        // Execute
        List<IntegrationProxyService.OutputResult> results = IntegrationProxyService.callExternalApi(inputs);

        Test.stopTest();

        // Verify
        System.assertNotEquals(null, results);
        System.assertEquals(1, results.size());

        IntegrationProxyService.OutputResult result = results[0];
        System.assertFalse(result.success, 'Expected failure');
        System.assert(result.message.contains('failed'), 'Expected failure message');
    }

    @isTest
    static void testCallExternalApi_NoInputs() {
        Test.startTest();

        List<IntegrationProxyService.InputParams> inputs = new List<IntegrationProxyService.InputParams>();

        // Execute
        List<IntegrationProxyService.OutputResult> results = IntegrationProxyService.callExternalApi(inputs);

        Test.stopTest();

        // Verify
        System.assertNotEquals(null, results);
        System.assertEquals(1, results.size());

        IntegrationProxyService.OutputResult result = results[0];
        System.assertFalse(result.success, 'Expected failure for no inputs');
        System.assert(result.message.contains('No inputs'), 'Expected no inputs message');
    }

    // Mock implementation for successful response
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"id":"test-id-123","responseStatus":200,"responseBody":{"success":true}}');
            return res;
        }
    }

    // Mock implementation for error response
    private class MockErrorResponseGenerator implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"error":"Internal Server Error"}');
            return res;
        }
    }
}
