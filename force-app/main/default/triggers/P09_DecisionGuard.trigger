trigger P09_DecisionGuard on P09_Decision__c (before insert, before update, before delete, after undelete) {
    if (Trigger.isInsert) {
        for (P09_Decision__c item : Trigger.new) { if (!P09_Distribution.permitsHistoryInsert()) { item.addError('P09: historial reservado al procesamiento controlado.'); } }
    } else if (Trigger.isDelete) {
        for (P09_Decision__c item : Trigger.old) { if (!P09_Distribution.permitsHistoryDelete(item.Id)) { item.addError('P09: historial inmutable.'); } }
    } else {
        for (P09_Decision__c item : Trigger.new) { item.addError('P09: historial inmutable.'); }
    }
}
