public with sharing class LimitsAlertService {

    public static void checkAndSendAlerts(List<Limits__c> snapshots) {
        if (snapshots == null || snapshots.isEmpty()) {
            return;
        }

        Map<String, Limit_Alert__c> alertByLimitType = new Map<String, Limit_Alert__c>();
        for (Limit_Alert__c alert : [
            SELECT Limit_Type__c, Threshold_Percentage__c, Contact_Email__c
            FROM Limit_Alert__c
            WHERE Is_Active__c = true
        ]) {
            alertByLimitType.put(alert.Limit_Type__c, alert);
        }

        if (alertByLimitType.isEmpty()) {
            return;
        }

        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        for (Limits__c snap : snapshots) {
            Limit_Alert__c alert = alertByLimitType.get(snap.Limit_Type__c);
            if (alert == null || String.isBlank(alert.Contact_Email__c)) {
                continue;
            }

            Decimal maxVal = snap.Max__c != null ? snap.Max__c : 0;
            Decimal remainingVal = snap.Remaining__c != null ? snap.Remaining__c : 0;
            Decimal usagePct = maxVal > 0
                ? ((maxVal - remainingVal) / maxVal * 100).setScale(2)
                : 0;

            if (usagePct >= alert.Threshold_Percentage__c) {
                Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
                email.setToAddresses(new List<String>{ alert.Contact_Email__c });
                email.setSubject('[Limit Alert] ' + snap.Limit_Type__c + ' at ' + usagePct + '%');
                email.setPlainTextBody(
                    'Limit Alert Notification\n\n' +
                    'Limit: ' + snap.Limit_Type__c + '\n' +
                    'Current Usage: ' + usagePct + '%\n' +
                    'Configured Threshold: ' + alert.Threshold_Percentage__c + '%\n\n' +
                    'Max: ' + maxVal + '\n' +
                    'Used: ' + (maxVal - remainingVal) + '\n' +
                    'Remaining: ' + remainingVal
                );
                emails.add(email);
            }
        }

        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
        }
    }
}
