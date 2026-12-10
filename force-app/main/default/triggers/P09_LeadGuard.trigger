trigger P09_LeadGuard on Lead (before insert, before update, before delete) {
    if(Trigger.isDelete){
        for(Lead item:Trigger.old){if(!String.isBlank(item.P09_Key__c) && !P09_Distribution.permitsLeadDelete(item.Id)){item.addError('La eliminación del lead requiere una limpieza delimitada que proteja su historial.');}}
    }else{P09_Integrity.leads(Trigger.new,Trigger.isInsert?null:Trigger.oldMap);}
}
