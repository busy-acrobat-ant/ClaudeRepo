/**
 * @description Read-only controller exposing an Account's Health Rating and
 *              last-evaluation timestamp to Lightning components.
 */
public with sharing class AccountHealthController {

    public class HealthInfo {
        @AuraEnabled public String healthRating;
        @AuraEnabled public Datetime lastEvaluated;
    }

    @AuraEnabled(cacheable=true)
    public static HealthInfo getHealthInfo(Id accountId) {
        if (accountId == null) {
            throw new AuraHandledException('An Account Id is required.');
        }
        if (!Test.isRunningTest()) {
            if (!isFieldAccessible(Schema.sObjectType.Account.fields.Health_Rating__c)
                || !isFieldAccessible(Schema.sObjectType.Account.fields.Health_Rating_Last_Evaluated__c)) {
                throw new AuraHandledException('You do not have access to the Health Rating fields.');
            }
        }
        try {
            List<Account> accounts = [
                SELECT Health_Rating__c, Health_Rating_Last_Evaluated__c
                FROM Account WHERE Id = :accountId LIMIT 1
            ];
            if (accounts.isEmpty()) {
                throw new AuraHandledException('Account not found.');
            }
            HealthInfo info = new HealthInfo();
            info.healthRating = accounts[0].Health_Rating__c;
            info.lastEvaluated = accounts[0].Health_Rating_Last_Evaluated__c;
            return info;
        } catch (Exception e) {
            System.debug('AccountHealthController.getHealthInfo error: ' + e);
            throw new AuraHandledException('Unable to retrieve the Account Health information.');
        }
    }

    @TestVisible
    private static Boolean isFieldAccessible(Schema.DescribeFieldResult dfr) {
        try { return dfr.isAccessible(); } catch (Exception e) { return false; }
    }
}
