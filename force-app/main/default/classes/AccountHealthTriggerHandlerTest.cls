@isTest
private class AccountHealthTriggerHandlerTest {

    @isTest
    static void testGoodRatingOnInsert() {
        Account acc = new Account(Name='Good Co', AnnualRevenue=20000000, NumberOfEmployees=1000);
        Test.startTest(); insert acc; Test.stopTest();
        Account result = [SELECT Health_Rating__c, Health_Rating_Last_Evaluated__c FROM Account WHERE Id=:acc.Id];
        Assert.areEqual('Good', result.Health_Rating__c, 'Expected Good rating');
        Assert.isNotNull(result.Health_Rating_Last_Evaluated__c, 'Timestamp should be set');
    }

    @isTest
    static void testAverageRatingByRevenue() {
        Account acc = new Account(Name='Average Rev Co', AnnualRevenue=5000000, NumberOfEmployees=10);
        Test.startTest(); insert acc; Test.stopTest();
        Assert.areEqual('Average', [SELECT Health_Rating__c FROM Account WHERE Id=:acc.Id].Health_Rating__c, 'Expected Average by revenue');
    }

    @isTest
    static void testAverageRatingByEmployees() {
        Account acc = new Account(Name='Average Emp Co', AnnualRevenue=500000, NumberOfEmployees=250);
        Test.startTest(); insert acc; Test.stopTest();
        Assert.areEqual('Average', [SELECT Health_Rating__c FROM Account WHERE Id=:acc.Id].Health_Rating__c, 'Expected Average by employees');
    }

    @isTest
    static void testAtRiskRatingAndTaskOnInsert() {
        Account acc = new Account(Name='At Risk Co', AnnualRevenue=500000, NumberOfEmployees=10);
        Test.startTest(); insert acc; Test.stopTest();
        Assert.areEqual('At Risk', [SELECT Health_Rating__c FROM Account WHERE Id=:acc.Id].Health_Rating__c, 'Expected At Risk');
        List<Task> tasks = [SELECT WhatId, ActivityDate FROM Task WHERE WhatId=:acc.Id];
        Assert.areEqual(1, tasks.size(), 'One Task should be created');
        Assert.areEqual(Date.today().addDays(3), tasks[0].ActivityDate, 'Due date today+3');
    }

    @isTest
    static void testTransitionIntoAtRiskCreatesTask() {
        Account acc = new Account(Name='Transition Co', AnnualRevenue=5000000, NumberOfEmployees=200);
        insert acc;
        Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE WhatId=:acc.Id], 'No task on Average insert');
        AccountHealthTriggerHandler.hasRun = false;
        acc.AnnualRevenue = 500000; acc.NumberOfEmployees = 10;
        Test.startTest(); update acc; Test.stopTest();
        Assert.areEqual('At Risk', [SELECT Health_Rating__c FROM Account WHERE Id=:acc.Id].Health_Rating__c, 'Expected At Risk after update');
        Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhatId=:acc.Id], 'One Task on transition');
    }

    @isTest
    static void testNoTaskWhenAlreadyAtRisk() {
        Account acc = new Account(Name='Stay At Risk Co', AnnualRevenue=500000, NumberOfEmployees=10);
        insert acc;
        AccountHealthTriggerHandler.hasRun = false;
        acc.NumberOfEmployees = 50;
        Test.startTest(); update acc; Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhatId=:acc.Id], 'No new Task when already At Risk');
    }

    @isTest
    static void testNoChangeDoesNotReevaluate() {
        Account acc = new Account(Name='No Change Co', AnnualRevenue=20000000, NumberOfEmployees=1000);
        insert acc;
        Datetime firstEval = [SELECT Health_Rating_Last_Evaluated__c FROM Account WHERE Id=:acc.Id].Health_Rating_Last_Evaluated__c;
        AccountHealthTriggerHandler.hasRun = false;
        acc.Description = 'unrelated';
        Test.startTest(); update acc; Test.stopTest();
        Assert.areEqual(firstEval, [SELECT Health_Rating_Last_Evaluated__c FROM Account WHERE Id=:acc.Id].Health_Rating_Last_Evaluated__c, 'Timestamp unchanged');
    }

    @isTest
    static void testBulkInsert() {
        List<Account> accounts = new List<Account>();
        for (Integer i = 0; i < 200; i++) {
            Integer mod = Math.mod(i, 3);
            accounts.add(new Account(Name='Bulk Co '+i,
                AnnualRevenue=(mod==0?20000000:(mod==1?5000000:500000)),
                NumberOfEmployees=(mod==0?1000:(mod==1?10:10))));
        }
        Test.startTest(); insert accounts; Test.stopTest();
        Assert.areEqual(200, [SELECT COUNT() FROM Account WHERE Id IN :accounts AND Health_Rating__c!=null AND Health_Rating_Last_Evaluated__c!=null], 'All 200 evaluated');
        Integer atRiskCount = [SELECT COUNT() FROM Account WHERE Id IN :accounts AND Health_Rating__c='At Risk'];
        Assert.areEqual(atRiskCount, [SELECT COUNT() FROM Task WHERE WhatId IN :accounts], 'One Task per At Risk Account');
    }

    @isTest
    static void testComputeRatingResolvesOverlap() {
        Assert.areEqual('Good', AccountHealthTriggerHandler.computeRating(20000000, 1000), 'Good wins overlap');
        Assert.areEqual(null, AccountHealthTriggerHandler.computeRating(500000, 600), 'Unmatched returns null');
    }

    @isTest
    static void testFlsHelpersDirectly() {
        Schema.DescribeFieldResult ratingDfr = Schema.sObjectType.Account.fields.Health_Rating__c;
        Schema.DescribeFieldResult revenueDfr = Schema.sObjectType.Account.fields.AnnualRevenue;
        Assert.isNotNull(AccountHealthTriggerHandler.isFieldAccessible(ratingDfr), 'isFieldAccessible Health_Rating__c');
        Assert.isNotNull(AccountHealthTriggerHandler.isFieldAccessible(revenueDfr), 'isFieldAccessible AnnualRevenue');
        Assert.isNotNull(AccountHealthTriggerHandler.isFieldUpdateable(ratingDfr), 'isFieldUpdateable Health_Rating__c');
        Assert.isNotNull(AccountHealthTriggerHandler.isFieldUpdateable(revenueDfr), 'isFieldUpdateable AnnualRevenue');
        Assert.isNotNull(AccountHealthTriggerHandler.canReadInputs(), 'canReadInputs');
        Assert.isNotNull(AccountHealthTriggerHandler.canUpdateRatingFields(), 'canUpdateRatingFields');
        Assert.isNotNull(AccountHealthTriggerHandler.canCreateTasks(), 'canCreateTasks');
    }
}
