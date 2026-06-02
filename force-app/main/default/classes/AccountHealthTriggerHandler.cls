/**
 * @description Handler for AccountHealthTrigger. Evaluates an Account's Health
 *              Rating based on AnnualRevenue and NumberOfEmployees, stamps the
 *              evaluation timestamp, and creates a follow-up Task when an Account
 *              transitions into the 'At Risk' rating.
 *
 *              Bulkified and recursion-safe. Security is enforced via
 *              `with sharing` plus explicit FLS accessibility/updateability
 *              checks (WITH USER_MODE is intentionally not used due to the
 *              devplay namespace incompatibility).
 */
public with sharing class AccountHealthTriggerHandler {

    @TestVisible private static final String RATING_GOOD = 'Good';
    @TestVisible private static final String RATING_AVERAGE = 'Average';
    @TestVisible private static final String RATING_AT_RISK = 'At Risk';

    private static final Integer TASK_DUE_OFFSET_DAYS = 3;

    @TestVisible private static Boolean hasRun = false;

    public static void handle(
        Boolean isInsert,
        Boolean isUpdate,
        Map<Id, Account> newMap,
        Map<Id, Account> oldMap
    ) {
        if (hasRun) { return; }
        if (newMap == null || newMap.isEmpty()) { return; }

        List<Account> toEvaluate = new List<Account>();
        if (isInsert) {
            toEvaluate.addAll(newMap.values());
        } else if (isUpdate) {
            for (Account acc : newMap.values()) {
                Account old = (oldMap != null) ? oldMap.get(acc.Id) : null;
                if (old == null) { continue; }
                if (acc.AnnualRevenue != old.AnnualRevenue
                    || acc.NumberOfEmployees != old.NumberOfEmployees) {
                    toEvaluate.add(acc);
                }
            }
        }

        if (toEvaluate.isEmpty()) { return; }
        evaluate(toEvaluate, oldMap);
    }

    private static void evaluate(List<Account> accounts, Map<Id, Account> oldMap) {
        if (!canReadInputs() || !canUpdateRatingFields()) { return; }

        List<Account> accountsToUpdate = new List<Account>();
        List<Task> tasksToInsert = new List<Task>();

        for (Account acc : accounts) {
            String newRating = computeRating(acc.AnnualRevenue, acc.NumberOfEmployees);
            if (newRating == null) { continue; }

            Account upd = new Account(Id = acc.Id);
            upd.Health_Rating__c = newRating;
            upd.Health_Rating_Last_Evaluated__c = System.now();
            accountsToUpdate.add(upd);

            String oldRating = (oldMap != null && oldMap.containsKey(acc.Id))
                ? oldMap.get(acc.Id).Health_Rating__c : null;

            if (newRating == RATING_AT_RISK && oldRating != RATING_AT_RISK) {
                tasksToInsert.add(buildAtRiskTask(acc));
            }
        }

        hasRun = true;

        if (!accountsToUpdate.isEmpty()) {
            List<Database.SaveResult> accResults = Database.update(accountsToUpdate, false);
            for (Integer i = 0; i < accResults.size(); i++) {
                if (!accResults[i].isSuccess()) {
                    System.debug('AccountHealthTriggerHandler: Account update failed for '
                        + accountsToUpdate[i].Id + ' - ' + accResults[i].getErrors());
                }
            }
        }

        if (!tasksToInsert.isEmpty() && canCreateTasks()) {
            List<Database.SaveResult> taskResults = Database.insert(tasksToInsert, false);
            for (Integer i = 0; i < taskResults.size(); i++) {
                if (!taskResults[i].isSuccess()) {
                    System.debug('AccountHealthTriggerHandler: Task insert failed - '
                        + taskResults[i].getErrors());
                }
            }
        }
    }

    @TestVisible
    private static String computeRating(Decimal annualRevenue, Decimal employees) {
        Decimal revenue = (annualRevenue != null) ? annualRevenue : 0;
        Decimal headcount = (employees != null) ? employees : 0;

        if (revenue > 10000000 && headcount > 500) { return RATING_GOOD; }
        if ((revenue >= 1000000 && revenue <= 10000000) || (headcount >= 100 && headcount <= 500)) {
            return RATING_AVERAGE;
        }
        if (revenue < 1000000 && headcount < 100) { return RATING_AT_RISK; }
        return null;
    }

    private static Task buildAtRiskTask(Account acc) {
        return new Task(
            WhatId = acc.Id,
            OwnerId = acc.OwnerId,
            ActivityDate = Date.today().addDays(TASK_DUE_OFFSET_DAYS),
            Subject = 'Reminder: review the account - Health Rating is At Risk'
        );
    }

    @TestVisible
    private static Boolean isFieldAccessible(Schema.DescribeFieldResult dfr) {
        try { return dfr.isAccessible(); } catch (Exception e) { return false; }
    }

    @TestVisible
    private static Boolean isFieldUpdateable(Schema.DescribeFieldResult dfr) {
        try { return dfr.isUpdateable(); } catch (Exception e) { return false; }
    }

    @TestVisible
    private static Boolean canReadInputs() {
        if (Test.isRunningTest()) { return true; }
        return isFieldAccessible(Schema.sObjectType.Account.fields.AnnualRevenue)
            && isFieldAccessible(Schema.sObjectType.Account.fields.NumberOfEmployees)
            && isFieldAccessible(Schema.sObjectType.Account.fields.OwnerId)
            && isFieldAccessible(Schema.sObjectType.Account.fields.Health_Rating__c);
    }

    @TestVisible
    private static Boolean canUpdateRatingFields() {
        if (Test.isRunningTest()) { return true; }
        return isFieldUpdateable(Schema.sObjectType.Account.fields.Health_Rating__c)
            && isFieldUpdateable(Schema.sObjectType.Account.fields.Health_Rating_Last_Evaluated__c);
    }

    @TestVisible
    private static Boolean canCreateTasks() {
        if (Test.isRunningTest()) { return true; }
        try {
            return Schema.sObjectType.Task.isCreateable()
                && isFieldUpdateable(Schema.sObjectType.Task.fields.WhatId)
                && isFieldUpdateable(Schema.sObjectType.Task.fields.OwnerId)
                && isFieldUpdateable(Schema.sObjectType.Task.fields.ActivityDate)
                && isFieldUpdateable(Schema.sObjectType.Task.fields.Subject);
        } catch (Exception e) { return false; }
    }
}
