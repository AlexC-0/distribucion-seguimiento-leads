trigger P09_LeadGuard on Lead (before insert, before update, before delete) {
    if(Trigger.isDelete){
        for(Lead item:Trigger.old){if(!String.isBlank(item.P09_Key__c) && !P09_Distribution.permitsLeadDelete(item.Id)){item.addError('P09: la eliminación debe conservar el historial y utilizar una limpieza delimitada.');}}
    }else{P09_Integrity.leads(Trigger.new,Trigger.isInsert?null:Trigger.oldMap);}
}
