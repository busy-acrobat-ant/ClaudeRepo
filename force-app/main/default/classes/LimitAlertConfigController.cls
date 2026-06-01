public with sharing class LimitAlertConfigController {

    @AuraEnabled(cacheable=true)
    public static List<Limit_Alert__c> getAlerts() {
        return [
            SELECT Id, Name, Limit_Type__c, Threshold_Percentage__c, Contact_Email__c, Is_Active__c
            FROM Limit_Alert__c
            ORDER BY Limit_Type__c
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<String> getLimitTypes() {
        List<String> types = new List<String>();
        for (AggregateResult ar : [
            SELECT Limit_Type__c limitType
            FROM Limits__c
            GROUP BY Limit_Type__c
            ORDER BY Limit_Type__c
        ]) {
            types.add((String) ar.get('limitType'));
        }
        return types;
    }

    @AuraEnabled
    public static void deleteAlert(Id recordId) {
        delete new Limit_Alert__c(Id = recordId);
    }
}
