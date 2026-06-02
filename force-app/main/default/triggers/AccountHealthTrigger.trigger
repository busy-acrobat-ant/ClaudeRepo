/**
 * @description Trigger on Account that delegates Health Rating evaluation
 *              to AccountHealthTriggerHandler (one trigger per object pattern).
 */
trigger AccountHealthTrigger on Account (after insert, after update) {
    AccountHealthTriggerHandler.handle(
        Trigger.isInsert,
        Trigger.isUpdate,
        Trigger.newMap,
        Trigger.oldMap
    );
}
