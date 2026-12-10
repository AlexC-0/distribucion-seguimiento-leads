trigger P09_CommercialGuard on P09_Commercial__c (before insert, before update, before delete, after undelete) {
    if (Trigger.isDelete) {
        if (!FeatureManagement.checkPermission('P09_Admin')) { for (P09_Commercial__c item : Trigger.old) { item.addError('Eliminar habilitaciones comerciales requiere permiso de administración.'); } }
    } else { P09_Integrity.commercials(Trigger.new); }
}
