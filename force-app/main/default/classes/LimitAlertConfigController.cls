public with sharing class LimitAlertConfigController {

    @AuraEnabled(cacheable=true)
    public static List<Limit_Alert__c> getAlerts() {
        return [
            SELECT Id, Name, Limit_Type__c, Threshold_Percentage__c, Contact_Email__c, Is_Active__c
            FROM Limit_Alert__c
            ORDER BY Limit_Type__c
            WITH USER_MODE
        ];
    }

    @AuraEnabled
    public static void deleteAlert(Id recordId) {
        delete as user new Limit_Alert__c(Id = recordId);
    }
}
