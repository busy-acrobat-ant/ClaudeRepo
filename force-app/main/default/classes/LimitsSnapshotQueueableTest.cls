@IsTest
private class LimitsSnapshotQueueableTest {

    private static final String MOCK_BODY =
        '{"DailyApiRequests":{"Max":15000,"Remaining":14950},' +
        '"DailyBulkApiRequests":{"Max":5000,"Remaining":5000}}';

    private class MockSuccess implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setHeader('Content-Type', 'application/json');
            res.setBody(MOCK_BODY);
            return res;
        }
    }

    private class MockHttpError implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(401);
            res.setStatus('Unauthorized');
            res.setBody('{"errorCode":"INVALID_SESSION_ID","message":"Session expired"}');
            return res;
        }
    }

    @IsTest
    static void testSuccessfulSnapshot() {
        Test.setMock(HttpCalloutMock.class, new MockSuccess());

        Test.startTest();
        System.enqueueJob(new LimitsSnapshotQueueable());
        Test.stopTest();

        List<Limits__c> records = [
            SELECT Limit_Type__c, Max__c, Remaining__c, Used__c, Usage_Percentage__c, Source__c, Status__c, Unique_Key__c
            FROM Limits__c
            ORDER BY Limit_Type__c
        ];
        System.assertEquals(2, records.size(), 'Two limit records should be inserted');

        Limits__c dailyApi = records[0];
        System.assertEquals('DailyApiRequests', dailyApi.Limit_Type__c);
        System.assertEquals(15000, dailyApi.Max__c);
        System.assertEquals(14950, dailyApi.Remaining__c);
        System.assertEquals(50, dailyApi.Used__c);
        System.assertEquals('REST /limits', dailyApi.Source__c);
        System.assertEquals('Success', dailyApi.Status__c);
        System.assert(dailyApi.Unique_Key__c.startsWith('DailyApiRequests_'), 'Unique key should include limit type');

        Limits__c dailyBulk = records[1];
        System.assertEquals(0, dailyBulk.Used__c, 'DailyBulkApiRequests should show 0 used');
    }

    @IsTest
    static void testUpsertIdempotency() {
        Datetime now = Datetime.now();
        String hourKey = now.formatGmt('yyyyMMddHH');

        Limits__c existing = new Limits__c(
            Limit_Type__c = 'DailyApiRequests',
            Unique_Key__c = 'DailyApiRequests_' + hourKey,
            Max__c = 15000,
            Remaining__c = 15000,
            Source__c = 'REST /limits',
            Status__c = 'Success',
            Extraction_Datetime__c = now,
            Extraction_Hour__c = now
        );
        insert existing;

        Test.setMock(HttpCalloutMock.class, new MockSuccess());

        Test.startTest();
        System.enqueueJob(new LimitsSnapshotQueueable());
        Test.stopTest();

        // Should have 2 records: DailyApiRequests (updated) + DailyBulkApiRequests (inserted)
        System.assertEquals(2, [SELECT COUNT() FROM Limits__c], 'Upsert should not duplicate existing record');

        Limits__c updated = [SELECT Remaining__c FROM Limits__c WHERE Limit_Type__c = 'DailyApiRequests' LIMIT 1];
        System.assertEquals(14950, updated.Remaining__c, 'Existing record should be updated with new remaining value');
    }

    @IsTest
    static void testHttpErrorNoRecordsInserted() {
        Test.setMock(HttpCalloutMock.class, new MockHttpError());

        Test.startTest();
        System.enqueueJob(new LimitsSnapshotQueueable());
        Test.stopTest();

        System.assertEquals(0, [SELECT COUNT() FROM Limits__c], 'No records should be inserted on HTTP error');
    }

    @IsTest
    static void testSchedulerEnqueuesJob() {
        Test.setMock(HttpCalloutMock.class, new MockSuccess());

        Test.startTest();
        String jobId = System.schedule('Test Hourly Limits Snapshot', '0 0 * * * ?', new LimitsSnapshotScheduler());
        Test.stopTest();

        System.assertNotEquals(null, jobId, 'Scheduler should return a valid job ID');
    }

    @IsTest
    static void testBuildRecordsSkipsNonObjectEntries() {
        LimitsSnapshotQueueable job = new LimitsSnapshotQueueable();
        Datetime now = Datetime.now();
        // notAnObject is a scalar value — should be skipped gracefully
        String body = '{"ValidLimit":{"Max":100,"Remaining":90},"notAnObject":"skip_me"}';
        String hourKey = now.formatGmt('yyyyMMddHH');

        List<Limits__c> records = job.buildRecords(body, now, now, hourKey);

        System.assertEquals(1, records.size(), 'Scalar entries in the limits map should be skipped');
        System.assertEquals('ValidLimit', records[0].Limit_Type__c);
    }
}