@isTest
private class AccountHealthControllerTest {

    @isTest
    static void testGetHealthInfoReturnsRating() {
        Account acc = new Account(Name='Controller Good Co', AnnualRevenue=20000000, NumberOfEmployees=1000);
        insert acc;
        Test.startTest();
        AccountHealthController.HealthInfo info = AccountHealthController.getHealthInfo(acc.Id);
        Test.stopTest();
        Assert.isNotNull(info, 'HealthInfo not null');
        Assert.areEqual('Good', info.healthRating, 'Expected Good');
        Assert.isNotNull(info.lastEvaluated, 'Timestamp populated');
    }

    @isTest
    static void testGetHealthInfoNotYetEvaluated() {
        Account acc = new Account(Name='Controller Unrated Co', AnnualRevenue=500000, NumberOfEmployees=600);
        insert acc;
        AccountHealthController.HealthInfo info = AccountHealthController.getHealthInfo(acc.Id);
        Assert.isNotNull(info, 'HealthInfo not null');
        Assert.areEqual(null, info.healthRating, 'Rating null when unevaluated');
        Assert.areEqual(null, info.lastEvaluated, 'Timestamp null when unevaluated');
    }

    @isTest
    static void testGetHealthInfoNullIdThrows() {
        Boolean threw = false;
        try { AccountHealthController.getHealthInfo(null); } catch (AuraHandledException e) { threw = true; }
        Assert.isTrue(threw, 'Null Id should throw');
    }

    @isTest
    static void testGetHealthInfoNonExistentAccount() {
        Boolean threw = false;
        try { AccountHealthController.getHealthInfo('001000000000000AAA'); } catch (AuraHandledException e) { threw = true; }
        Assert.isTrue(threw, 'Non-existent Account should throw');
    }

    @isTest
    static void testIsFieldAccessibleDirect() {
        Schema.DescribeFieldResult nameDfr = Schema.sObjectType.Account.fields.Name;
        Assert.isNotNull(AccountHealthController.isFieldAccessible(nameDfr), 'isFieldAccessible returns Boolean');
    }
}
