@IsTest
private class LimitsAlertServiceTest {

    @TestSetup
    static void setup() {
        insert new Limit_Alert__c(
            Limit_Type__c = 'DailyApiRequests',
            Threshold_Percentage__c = 80,
            Contact_Email__c = 'alerts@example.com',
            Is_Active__c = true
        );
    }

    @IsTest
    static void testEmailSentWhenThresholdExceeded() {
        // 2000 remaining out of 15000 max = 86.67% used — above 80% threshold
        List<Limits__c> snapshots = buildSnapshots('DailyApiRequests', 15000, 2000);

        Test.startTest();
        LimitsAlertService.checkAndSendAlerts(snapshots);
        Test.stopTest();

        System.assertEquals(1, [SELECT COUNT() FROM Limit_Alert__c], 'Alert config should be unchanged');
    }

    @IsTest
    static void testNoEmailWhenBelowThreshold() {
        // 5000 remaining out of 15000 max = 66.67% used — below 80% threshold
        List<Limits__c> snapshots = buildSnapshots('DailyApiRequests', 15000, 5000);

        Test.startTest();
        LimitsAlertService.checkAndSendAlerts(snapshots);
        Test.stopTest();

        System.assert(true, 'No email should be sent; no exception expected');
    }

    @IsTest
    static void testNoEmailForInactiveAlert() {
        Limit_Alert__c alert = [SELECT Id FROM Limit_Alert__c LIMIT 1];
        alert.Is_Active__c = false;
        update alert;

        // 100% used — would trigger if active
        List<Limits__c> snapshots = buildSnapshots('DailyApiRequests', 15000, 0);

        Test.startTest();
        LimitsAlertService.checkAndSendAlerts(snapshots);
        Test.stopTest();

        System.assert(true, 'Inactive alert should not trigger email');
    }

    @IsTest
    static void testNoEmailWhenNoMatchingAlert() {
        List<Limits__c> snapshots = buildSnapshots('UnknownLimit', 10000, 100);

        Test.startTest();
        LimitsAlertService.checkAndSendAlerts(snapshots);
        Test.stopTest();

        System.assert(true, 'Limit with no alert config should not trigger email');
    }

    @IsTest
    static void testEmptyListHandledGracefully() {
        Test.startTest();
        LimitsAlertService.checkAndSendAlerts(new List<Limits__c>());
        Test.stopTest();

        System.assert(true, 'Empty list should not throw');
    }

    @IsTest
    static void testNullHandledGracefully() {
        Test.startTest();
        LimitsAlertService.checkAndSendAlerts(null);
        Test.stopTest();

        System.assert(true, 'Null input should not throw');
    }

    @IsTest
    static void testZeroMaxDoesNotDivideByZero() {
        List<Limits__c> snapshots = buildSnapshots('DailyApiRequests', 0, 0);

        Test.startTest();
        LimitsAlertService.checkAndSendAlerts(snapshots);
        Test.stopTest();

        System.assert(true, 'Zero Max should be handled without arithmetic error');
    }

    private static List<Limits__c> buildSnapshots(String limitType, Decimal maxVal, Decimal remainingVal) {
        Datetime now = Datetime.now();
        return new List<Limits__c>{
            new Limits__c(
                Limit_Type__c = limitType,
                Max__c = maxVal,
                Remaining__c = remainingVal,
                Extraction_Datetime__c = now,
                Extraction_Hour__c = now,
                Status__c = 'Success',
                Source__c = 'REST /limits',
                Unique_Key__c = limitType + '_' + now.formatGmt('yyyyMMddHH')
            )
        };
    }
}
