/**
    * LimitsSnapshotQueueable is a Queueable Apex class that retrieves Salesforce org limits via a REST API callout,
    * processes the response, and stores the limits data in a custom object (Limits__c) for historical tracking.
    *
    * The class implements Database.AllowsCallouts to enable HTTP callouts from within the execute method.
    * It uses a Named Credential (MyOrgLimits) to securely manage authentication for the callout.
    *
    * Each record of Limits__c includes details such as the limit type, max value, remaining value, extraction datetime,
    * and a unique key to prevent duplicate records for the same limit type and hour.
    *
    * The class also includes error handling to log any issues encountered during the callout or data processing.
 */


public with sharing class LimitsSnapshotQueueable implements Queueable, Database.AllowsCallouts {

    @TestVisible
    private static final String LIMITS_PATH = '/services/data/v62.0/limits';
    private static final String NAMED_CREDENTIAL = 'callout:MyOrgLimits';
    private static final String SOURCE = 'REST /limits';

    public void execute(QueueableContext ctx) {
        Datetime extractionDatetime = Datetime.now();
        Datetime extractionHour = Datetime.newInstanceGmt(
            extractionDatetime.yearGmt(),
            extractionDatetime.monthGmt(),
            extractionDatetime.dayGmt(),
            extractionDatetime.hourGmt(),
            0, 0
        );
        String hourKey = extractionDatetime.formatGmt('yyyyMMddHH');

        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(NAMED_CREDENTIAL + LIMITS_PATH);
            req.setMethod('GET');
            req.setTimeout(30000);
            req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());

            HttpResponse res = new Http().send(req);

            if (res.getStatusCode() == 200) {
                List<Limits__c> records = buildRecords(res.getBody(), extractionDatetime, extractionHour, hourKey);
                if (!records.isEmpty()) {
                    upsert records Unique_Key__c;
                    LimitsAlertService.checkAndSendAlerts(records);
                }
            } else {
                System.debug(LoggingLevel.ERROR, 'Limits callout HTTP error: ' + res.getStatusCode() + ' ' + res.getStatus());
            }
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'LimitsSnapshotQueueable exception: ' + e.getMessage());
        }
    }

    @TestVisible
    private List<Limits__c> buildRecords(String body, Datetime extractionDatetime, Datetime extractionHour, String hourKey) {
        List<Limits__c> records = new List<Limits__c>();
        Map<String, Object> limitsMap = (Map<String, Object>) JSON.deserializeUntyped(body);

        for (String limitName : limitsMap.keySet()) {
            Object rawEntry = limitsMap.get(limitName);
            if (!(rawEntry instanceof Map<String, Object>)) {
                continue;
            }
            Map<String, Object> limitInfo = (Map<String, Object>) rawEntry;

            Object maxObj = limitInfo.get('Max');
            Object remainingObj = limitInfo.get('Remaining');
            Decimal maxVal = maxObj != null ? Decimal.valueOf(String.valueOf(maxObj)) : 0;
            Decimal remainingVal = remainingObj != null ? Decimal.valueOf(String.valueOf(remainingObj)) : 0;

            Limits__c rec = new Limits__c();
            rec.Limit_Type__c = limitName;
            rec.Extraction_Datetime__c = extractionDatetime;
            rec.Extraction_Hour__c = extractionHour;
            rec.Max__c = maxVal;
            rec.Remaining__c = remainingVal;
            rec.Source__c = SOURCE;
            rec.Status__c = 'Success';
            rec.Raw_Value__c = JSON.serialize(limitInfo);
            rec.Unique_Key__c = limitName + '_' + hourKey;

            records.add(rec);
        }

        return records;
    }
}