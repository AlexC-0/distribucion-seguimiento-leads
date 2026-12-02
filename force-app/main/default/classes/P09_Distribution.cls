public without sharing class P09_Distribution {
    public class Failure extends Exception {}
    @TestVisible private static Map<Id, Map<String, Object>> expected = new Map<Id, Map<String, Object>>();
    private static Set<Id> removableDecisions = new Set<Id>();
    private static Boolean writingHistory = false;
    private static Boolean running = false;
    public static List<String> protectedFields() { return new List<String>{
        'OwnerId','P09_Key__c','P09_Situation__c','P09_Incident__c','P09_Reason__c',
        'P09_Candidate__c','P09_ControlledOwner__c','P09_EvaluatedTerritory__c',
        'P09_EvaluatedSpecialty__c','P09_ConfigVersion__c','P09_AssignedAt__c',
        'P09_AcceptedAt__c','P09_LastDecisionKey__c','P09_Revision__c'
    }; }
    public static Boolean permits(Id leadId, String field, Object value) {
        return expected.containsKey(leadId) && expected.get(leadId).get(field) == value;
    }
    public static Boolean permitsHistoryInsert() { return writingHistory; }
    public static Boolean permitsHistoryDelete(Id decisionId) { return removableDecisions.contains(decisionId); }
    public static void authorize() {
        if (!FeatureManagement.checkPermission('P09_Process') || !Lead.SObjectType.getDescribe().isUpdateable()) {
            throw new Failure('P09: sin permiso de procesamiento o edición de Lead.');
        }
        if (!Lead.P09_Territory__c.getDescribe().isAccessible() || !Lead.P09_Specialty__c.getDescribe().isAccessible()) {
            throw new Failure('P09: falta acceso de lectura a los criterios.');
        }
    }
    public static Map<Id, String> process(List<Id> requested) {
        authorize();
        if (running) { throw new Failure('P09: procesamiento recursivo no permitido.'); }
        if (requested == null || requested.isEmpty() || requested.size() > 200 || requested.contains(null)) {
            throw new Failure('P09: indique entre 1 y 200 identificadores de Lead.');
        }
        Set<Id> ids = new Set<Id>(requested);
        if (ids.size() != requested.size()) { throw new Failure('P09: identificadores duplicados.'); }
        Savepoint checkpoint = Database.setSavepoint();
        running = true;
        try {
            return distribute(ids);
        } catch (Exception problem) {
            Database.rollback(checkpoint);
            throw problem;
        } finally {
            expected.clear(); writingHistory = false; running = false;
        }
    }
    private static Map<Id, String> distribute(Set<Id> ids) {
        // Locks are held through ownership changes and audit insertion.
        List<Lead> locked = [SELECT Id, OwnerId, Status, IsConverted, P09_Key__c,
            P09_Territory__c, P09_Specialty__c, P09_Closed__c, P09_Situation__c,
            P09_Incident__c, P09_Reason__c, P09_Candidate__c, P09_ControlledOwner__c,
            P09_EvaluatedTerritory__c, P09_EvaluatedSpecialty__c, P09_ConfigVersion__c,
            P09_AssignedAt__c, P09_AcceptedAt__c, P09_LastDecisionKey__c, P09_Revision__c
            FROM Lead WHERE Id IN :ids FOR UPDATE];
        List<Lead> visible = [SELECT Id, OwnerId, Status, IsConverted, P09_Closed__c, P09_Key__c, P09_Territory__c, P09_Specialty__c,
            P09_Situation__c, P09_Incident__c, P09_Reason__c, P09_Candidate__c,
            P09_ControlledOwner__c, P09_EvaluatedTerritory__c, P09_EvaluatedSpecialty__c,
            P09_ConfigVersion__c, P09_AssignedAt__c, P09_AcceptedAt__c, P09_LastDecisionKey__c, P09_Revision__c
            FROM Lead WHERE Id IN :ids WITH USER_MODE];
        if (visible.size() != ids.size()) { throw new Failure('P09: lead inexistente o sin acceso.'); }
        Set<Id> editable = new Set<Id>();
        for (UserRecordAccess access : [SELECT RecordId, HasEditAccess FROM UserRecordAccess WHERE UserId = :UserInfo.getUserId() AND RecordId IN :ids]) {
            if (!access.HasEditAccess) { throw new Failure('P09: falta acceso de edición a un lead.'); }
            editable.add(access.RecordId);
        }
        if (editable.size() != ids.size()) { throw new Failure('P09: no se pudo verificar el acceso de edición.'); }
        Map<Id, Group> queues = new Map<Id, Group>([SELECT Id, DeveloperName FROM Group WHERE Type = 'Queue' AND DeveloperName IN ('P09_Team_A','P09_Team_B','P09_Incidents')]);
        Id incidents;
        for (Group queue : queues.values()) { if (queue.DeveloperName == 'P09_Incidents') { incidents = queue.Id; } }
        if (queues.size() != 3 || incidents == null) { throw new Failure('P09: faltan las colas de instalación.'); }
        List<AssignmentRule> rules = [SELECT Id, Name FROM AssignmentRule WHERE SobjectType = 'Lead' AND Name = 'P09_Distribution'];
        if (rules.size() != 1 && routeFixture == null) { throw new Failure('P09: falta la regla propia de distribución.'); }
        P09_Policy__mdt policy = P09_Policy__mdt.getInstance('Default');
        if (policy == null || String.isBlank(policy.Version__c)) { throw new Failure('P09: falta la política versionada.'); }
        Set<String> closedStatuses = new Set<String>();
        if (!String.isBlank(policy.ClosedStatuses__c)) { closedStatuses.addAll(policy.ClosedStatuses__c.split(';')); }
        Map<Id, Lead> original = new Map<Id, Lead>();
        List<Lead> unresolved = new List<Lead>();
        Map<Id, String> summaries = new Map<Id, String>();
        for (Lead lead : locked) {
            original.put(lead.Id, lead.clone(true, false, false, false));
            if (String.isBlank(lead.P09_Key__c)) { throw new Failure('P09: el lote contiene un lead ajeno al proyecto.'); }
            if (lead.IsConverted || lead.P09_Closed__c || closedStatuses.contains(lead.Status)) {
                summaries.put(lead.Id, 'EXCLUDED: lead cerrado o convertido.'); continue;
            }
            validate(lead);
            if (lead.P09_AssignedAt__c == null && (lead.P09_ControlledOwner__c == null || String.valueOf(lead.OwnerId) == lead.P09_ControlledOwner__c)) {
                unresolved.add(new Lead(Id=lead.Id));
            }
        }
        if (!unresolved.isEmpty()) {
            if (routeFixture != null) {
                routeFixture.route(unresolved, original, queues);
                writeControlled(unresolved, original, null);
            } else {
                Database.DMLOptions options = silentOptions();
                options.assignmentRuleHeader.assignmentRuleId = rules[0].Id;
                writeControlled(unresolved, original, options);
            }
        }
        Map<Id, Lead> effective = new Map<Id, Lead>([SELECT Id, OwnerId FROM Lead WHERE Id IN :ids]);
        Map<Id, Set<Id>> eligible = P09_Eligibility.members(queues.keySet());
        Map<Id, Id> plannedOwners = new Map<Id, Id>();
        for (Lead item : locked) { plannedOwners.put(item.Id, item.OwnerId); }
        List<Lead> patches = new List<Lead>();
        List<P09_Decision__c> events = new List<P09_Decision__c>();
        Map<Id, String> signatures = new Map<Id, String>();
        Datetime nowValue = System.now();
        for (Lead lead : locked) {
            if (summaries.containsKey(lead.Id)) { continue; }
            Lead prior = original.get(lead.Id);
            Id finalOwner = effective.get(lead.Id).OwnerId;
            Lead patch = new Lead(Id=lead.Id);
            String result, reason, candidate = prior.P09_Candidate__c, criterion = 'CONSERVACION';
            Boolean existing = prior.P09_AssignedAt__c != null;
            Boolean ownerChanged = prior.P09_ControlledOwner__c != null && String.valueOf(prior.OwnerId) != prior.P09_ControlledOwner__c;
            if (existing || ownerChanged) {
                Boolean eligibleOwner = false;
                if (queues.containsKey(finalOwner) && finalOwner != incidents) { eligibleOwner = !eligible.get(finalOwner).isEmpty(); }
                else if (candidate != null) {
                    for (Group queue : queues.values()) {
                        if (queue.DeveloperName == candidate && eligible.get(queue.Id).contains(finalOwner)) { eligibleOwner = true; }
                    }
                }
                Boolean changedData = prior.P09_Territory__c != prior.P09_EvaluatedTerritory__c || prior.P09_Specialty__c != prior.P09_EvaluatedSpecialty__c;
                if (ownerChanged || !eligibleOwner || changedData) {
                    result = 'REVIEW';
                    reason = ownerChanged ? 'Propietario distinto de la última asignación controlada.' : (!eligibleOwner ? 'Propietario o equipo sin elegibilidad vigente.' : 'Datos distintos de los evaluados originalmente.');
                    patch.P09_Incident__c = ownerChanged ? 'OWNER_MISMATCH' : (!eligibleOwner ? 'ELIGIBILITY' : 'DATA_CHANGED');
                    // Distribution state and original assignment dates remain intact.
                    if (ownerChanged) { patch.P09_AcceptedAt__c = null; }
                } else {
                    summaries.put(lead.Id, 'PRESERVED: asignación existente conservada.');
                    if (String.isBlank(prior.P09_Incident__c)) { continue; }
                    result = 'PRESERVED'; reason = 'Revisión resuelta; asignación conservada.'; patch.P09_Incident__c = null;
                }
            } else {
                if (!queues.containsKey(finalOwner)) { throw new Failure('P09: una automatización dejó un propietario ajeno a las colas previstas.'); }
                candidate = finalOwner == incidents ? null : queues.get(finalOwner).DeveloperName;
                criterion = candidate == null ? 'SIN_COINCIDENCIA' : 'REGLA:' + candidate;
                patch.P09_ControlledOwner__c = String.valueOf(finalOwner);
                patch.P09_EvaluatedTerritory__c = prior.P09_Territory__c;
                patch.P09_EvaluatedSpecialty__c = prior.P09_Specialty__c;
                patch.P09_ConfigVersion__c = policy.Version__c;
                if (candidate == null || eligible.get(finalOwner).isEmpty()) {
                    finalOwner = incidents;
                    patch.OwnerId = incidents;
                    patch.P09_ControlledOwner__c = String.valueOf(incidents);
                    result = 'PENDING'; reason = candidate == null ? 'Combinación válida sin regla coincidente.' : 'Equipo identificado sin comerciales elegibles.';
                    patch.P09_Incident__c = candidate == null ? 'NO_MATCH' : 'NO_ELIGIBLE';
                    patch.P09_Situation__c = 'PENDING';
                } else {
                    result = 'QUEUED'; reason = 'Distribuido a cola; pendiente de aceptación expresa.';
                    patch.P09_Situation__c = 'QUEUED'; patch.P09_Incident__c = null;
                    patch.P09_AssignedAt__c = nowValue;
                }
                patch.P09_Candidate__c = candidate;
            }
            plannedOwners.put(lead.Id, finalOwner);
            String version = existing ? prior.P09_ConfigVersion__c : policy.Version__c;
            String eventKey = EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(JSON.serialize(new List<String>{
                String.valueOf(lead.Id),result,reason,prior.P09_Territory__c,prior.P09_Specialty__c,
                version,candidate,String.valueOf(finalOwner)
            }))));
            if (eventKey == prior.P09_LastDecisionKey__c) {
                // The rule may have temporarily moved a pending lead to its unavailable team.
                // Restore the final incident owner even when no new event is necessary.
                if (effective.get(lead.Id).OwnerId != finalOwner) { patches.add(patch); }
                summaries.put(lead.Id, result + ': ' + reason); continue;
            }
            patch.P09_Reason__c = reason;
            patch.P09_LastDecisionKey__c = eventKey;
            patch.P09_Revision__c = (prior.P09_Revision__c == null ? 0 : prior.P09_Revision__c) + 1;
            patches.add(patch);
            signatures.put(lead.Id, eventKey);
            events.add(new P09_Decision__c(Lead__c=lead.Id, Operation__c=existing || ownerChanged ? 'RECONCILE' : 'DISTRIBUTE',
                OccurredAt__c=nowValue, Actor__c=UserInfo.getUserId(), Criterion__c=criterion,
                Values__c=prior.P09_Territory__c + '|' + prior.P09_Specialty__c, ConfigVersion__c=version,
                Candidate__c=candidate, PreviousOwner__c=String.valueOf(prior.OwnerId), FinalOwner__c=String.valueOf(finalOwner),
                Result__c=result, Reason__c=reason, EventKey__c=String.valueOf(lead.Id) + ':' + String.valueOf(patch.P09_Revision__c)));
            summaries.put(lead.Id, result + ': ' + reason);
        }
        if (!patches.isEmpty()) { writeControlled(patches, original, silentOptions()); }
        Map<Id, Lead> finalRecords = new Map<Id, Lead>([SELECT Id, OwnerId, P09_LastDecisionKey__c, P09_Territory__c, P09_Specialty__c FROM Lead WHERE Id IN :ids]);
        for (Lead actual : finalRecords.values()) {
            Lead prior = original.get(actual.Id);
            if (actual.OwnerId != plannedOwners.get(actual.Id) || actual.P09_Territory__c != prior.P09_Territory__c || actual.P09_Specialty__c != prior.P09_Specialty__c) {
                throw new Failure('P09: propietario o criterios alterados por otra automatización; se revierte el lote.');
            }
        }
        for (P09_Decision__c event : events) {
            if (String.valueOf(finalRecords.get(event.Lead__c).OwnerId) != event.FinalOwner__c || finalRecords.get(event.Lead__c).P09_LastDecisionKey__c != signatures.get(event.Lead__c)) {
                throw new Failure('P09: discrepancia después de las automatizaciones; se revierte el lote.');
            }
        }
        if (!events.isEmpty()) {
            writingHistory = true;
            try {
                insert events;
                List<Group> supervisors = [SELECT Id FROM Group WHERE DeveloperName = 'P09_Supervisors' AND Type = 'Regular'];
                if (supervisors.size() != 1) { throw new Failure('P09: falta el grupo de supervisión.'); }
                List<P09_Decision__Share> shares = new List<P09_Decision__Share>();
                for (P09_Decision__c event : events) { shares.add(new P09_Decision__Share(ParentId=event.Id, UserOrGroupId=supervisors[0].Id, AccessLevel='Read', RowCause=Schema.P09_Decision__Share.RowCause.Manual)); }
                insert shares;
            } finally { writingHistory = false; }
        }
        return summaries;
    }
    private static void validate(Lead lead) {
        if (!new Set<String>{'NORTE','SUR'}.contains(lead.P09_Territory__c) || !new Set<String>{'SOFTWARE','SERVICIOS'}.contains(lead.P09_Specialty__c)) {
            throw new Failure('P09: territorio o especialidad ausente o fuera del dominio.');
        }
    }
    private static Database.DMLOptions silentOptions() {
        Database.DMLOptions options = new Database.DMLOptions();
        options.emailHeader.triggerUserEmail = false; options.emailHeader.triggerOtherEmail = false;
        options.emailHeader.triggerAutoResponseEmail = false; options.optAllOrNone = true;
        return options;
    }
    private static void writeControlled(List<Lead> patches, Map<Id, Lead> baseline, Database.DMLOptions options) {
        for (Lead patch : patches) {
            Map<String, Object> values = new Map<String, Object>();
            for (String field : protectedFields()) { values.put(field, patch.isSet(field) ? patch.get(field) : baseline.get(patch.Id).get(field)); }
            expected.put(patch.Id, values);
        }
        try {
            if (options == null) { options = silentOptions(); }
            List<Database.SaveResult> results = Database.update(patches, options);
            for (Database.SaveResult result : results) {
                if (!result.isSuccess()) { throw new Failure('P09: error técnico de escritura: ' + result.getErrors()[0].getStatusCode() + '. ' + result.getErrors()[0].getMessage()); }
            }
        } finally { expected.clear(); }
    }
    public static Integer cleanupDemo() {
        if (!FeatureManagement.checkPermission('P09_Admin')) { throw new Failure('P09: limpieza reservada a administración.'); }
        List<Lead> demo = [SELECT Id FROM Lead WHERE P09_Key__c IN ('P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY') AND Company = 'P09 FICTICIO' FOR UPDATE];
        Set<Id> ids = new Map<Id, Lead>(demo).keySet();
        List<P09_Decision__c> history = [SELECT Id FROM P09_Decision__c WHERE Lead__c IN :ids];
        Savepoint checkpoint = Database.setSavepoint();
        try {
            removableDecisions.addAll(new Map<Id, P09_Decision__c>(history).keySet());
            delete history; delete demo;
        } catch (Exception problem) { Database.rollback(checkpoint); throw problem; }
        finally { removableDecisions.clear(); }
        return demo.size();
    }
    @TestVisible private static RouteFixture routeFixture;
    public interface RouteFixture { void route(List<Lead> patches, Map<Id, Lead> original, Map<Id, Group> queues); }
}
