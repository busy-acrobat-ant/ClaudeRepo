@IsTest
private class LimitAlertConfigControllerTest {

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
    static void testGetAlertsReturnsRecords() {
        List<Limit_Alert__c> alerts = LimitAlertConfigController.getAlerts();

        System.assertEquals(1, alerts.size(), 'One alert should be returned');
        System.assertEquals('DailyApiRequests', alerts[0].Limit_Type__c);
        System.assertEquals(80, alerts[0].Threshold_Percentage__c);
        System.assertEquals('alerts@example.com', alerts[0].Contact_Email__c);
        System.assertEquals(true, alerts[0].Is_Active__c);
    }

    @IsTest
    static void testGetAlertsReturnsEmptyWhenNone() {
        delete [SELECT Id FROM Limit_Alert__c];

        List<Limit_Alert__c> alerts = LimitAlertConfigController.getAlerts();

        System.assertEquals(0, alerts.size(), 'No alerts should be returned when none exist');
    }

    @IsTest
    static void testDeleteAlertRemovesRecord() {
        Id alertId = [SELECT Id FROM Limit_Alert__c LIMIT 1].Id;

        Test.startTest();
        LimitAlertConfigController.deleteAlert(alertId);
        Test.stopTest();

        System.assertEquals(0, [SELECT COUNT() FROM Limit_Alert__c], 'Alert should be deleted');
    }
}
