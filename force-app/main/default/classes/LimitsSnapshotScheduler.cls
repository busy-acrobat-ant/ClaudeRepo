public with sharing class LimitsSnapshotScheduler implements Schedulable {
    public void execute(SchedulableContext ctx) {
        System.enqueueJob(new LimitsSnapshotQueueable());
    }
}