public without sharing class P09_Integrity {
    public static void leads(List<Lead> incoming, Map<Id, Lead> previous) {
        for (Lead lead : incoming) {
            Lead prior = previous == null ? null : previous.get(lead.Id);
            if (String.isBlank(lead.P09_Key__c) && (prior == null || String.isBlank(prior.P09_Key__c))) { continue; }
            if (prior == null) {
                if (!FeatureManagement.checkPermission('P09_Process')) { lead.addError('P09: falta permiso para crear leads del proyecto.'); }
                if (!lead.P09_Key__c.startsWith('P09-')) { lead.addError('P09: la clave debe comenzar por P09-.'); }
                for (String field : P09_Distribution.protectedFields()) {
                    if (field != 'OwnerId' && field != 'P09_Key__c' && lead.get(field) != null && !(field=='P09_ExternalMismatch__c' && lead.get(field)==false)) { lead.addError('P09: no se puede inicializar un campo de control.'); }
                }
            } else {
                for (String field : P09_Distribution.protectedFields()) {
                    if (lead.get(field) != prior.get(field) && !P09_Distribution.permits(lead.Id, field, lead.get(field))) {
                        lead.addError('P09: ' + field + ' se modifica únicamente mediante las acciones controladas.');
                    }
                }
                if (!P09_Distribution.permits(lead.Id, 'OwnerId', lead.OwnerId) &&
                    (lead.P09_Territory__c != prior.P09_Territory__c || lead.P09_Specialty__c != prior.P09_Specialty__c || lead.P09_Closed__c != prior.P09_Closed__c) &&
                    !FeatureManagement.checkPermission('P09_Process')) { lead.addError('P09: sin permiso para modificar criterios o cierre.'); }
            }
        }
    }
    public static void commercials(List<P09_Commercial__c> incoming) {
        for (P09_Commercial__c setting : incoming) {
            if (!FeatureManagement.checkPermission('P09_Admin')) { setting.addError('P09: habilitación reservada a administración.'); }
            if (setting.User__c == null || setting.UserKey__c != String.valueOf(setting.User__c)) { setting.addError('P09: usuario y clave única deben corresponder.'); }
        }
    }
}
