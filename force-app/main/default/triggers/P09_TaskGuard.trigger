trigger P09_TaskGuard on Task (before insert, before update, before delete, after undelete) {
    List<Task> records=Trigger.isDelete?Trigger.old:Trigger.new;
    for(Task item:records){
        Task prior=Trigger.isInsert?null:Trigger.oldMap==null?null:Trigger.oldMap.get(item.Id);
        Boolean marked=!String.isBlank(item.P09_LeadKey__c) || !String.isBlank(item.P09_RequestKey__c) || !String.isBlank(item.P09_PayloadHash__c) || item.P09_CompletedAt__c!=null || item.P09_Type__c!=null || item.P09_Result__c!=null || item.P09_NextAt__c!=null || item.P09_PolicyVersion__c!=null;
        if(prior!=null){marked=marked || !String.isBlank(prior.P09_LeadKey__c) || !String.isBlank(prior.P09_RequestKey__c);}
        if(!marked){continue;}
        if(Trigger.isInsert && P09_Distribution.permitsTaskInsert(item)){continue;}
        if(Trigger.isDelete && P09_Distribution.permitsTaskDelete(item.Id)){continue;}
        item.addError('El seguimiento completado se registra mediante la acción autorizada y su historial es inmutable. ['+String.valueOf(Trigger.operationType)+':'+(Trigger.isInsert?P09_Distribution.taskInsertMismatch(item):'IMMUTABLE')+']');
    }
}
