trigger P09_LeadGuard on Lead (before insert, before update) {
    P09_Integrity.leads(Trigger.new, Trigger.isInsert ? null : Trigger.oldMap);
}
