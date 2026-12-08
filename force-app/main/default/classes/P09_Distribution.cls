public without sharing class P09_Distribution {
    public class P09Exception extends Exception {}
    @TestVisible private static Map<Id, Map<String, Object>> expected = new Map<Id, Map<String, Object>>();
    private static Set<Id> removableLeads = new Set<Id>();
    private static Set<Id> removableDecisions = new Set<Id>();
    private static Boolean writingHistory = false;
    private static Boolean running = false;
    private static Set<Id> routingLeads=new Set<Id>();
    private static Set<Id> routingQueues=new Set<Id>();
    public static List<String> protectedFields() { return new List<String>{
        'OwnerId','P09_Key__c','P09_Situation__c','P09_Incident__c','P09_Reason__c',
        'P09_Candidate__c','P09_ControlledOwner__c','P09_EvaluatedTerritory__c',
        'P09_EvaluatedSpecialty__c','P09_ConfigVersion__c','P09_AssignedAt__c',
        'P09_AcceptedAt__c','P09_LastDecisionKey__c','P09_Revision__c','P09_AcceptanceState__c','P09_AcceptedBy__c','P09_AcceptanceDue__c','P09_LastFollowupAt__c','P09_NextFollowupAt__c','P09_LastTaskId__c','P09_LastResult__c','P09_EffectiveTeam__c','P09_AssignmentAt__c','P09_AssignmentKey__c','P09_AssignmentTerritory__c','P09_AssignmentSpecialty__c','P09_CurrentFollowupAt__c','P09_ReviewCauses__c','P09_ReviewSignature__c','P09_DetectedAt__c','P09_ExternalMismatch__c','P09_LastDecisionAt__c','P09_LastDecision__c'
    }; }
    public static Boolean permits(Id leadId, String field, Object value) {
        if(field=='OwnerId' && routingLeads.contains(leadId) && routingQueues.contains((Id)value)){return true;}
        return expected.containsKey(leadId) && expected.get(leadId).get(field) == value;
    }
    public static Boolean permitsLeadDelete(Id leadId) { return removableLeads.contains(leadId); }
    public static Boolean permitsHistoryInsert() { return writingHistory; }
    public static Boolean permitsHistoryDelete(Id decisionId) { return removableDecisions.contains(decisionId); }
    public static void authorize() {
        if (!FeatureManagement.checkPermission('P09_Process') || !Lead.SObjectType.getDescribe().isUpdateable()) {
            throw new P09Exception('Operación de leads: sin permiso de procesamiento o edición de Lead.');
        }
        if (!Lead.P09_Territory__c.getDescribe().isAccessible() || !Lead.P09_Specialty__c.getDescribe().isAccessible()) {
            throw new P09Exception('Operación de leads: falta acceso de lectura a los criterios.');
        }
    }
    public static Map<Id, String> process(List<Id> requested) {
        authorize();
        if (running) { throw new P09Exception('Operación de leads: procesamiento recursivo no permitido.'); }
        if (requested == null || requested.isEmpty() || requested.size() > 200 || requested.contains(null)) {
            throw new P09Exception('Operación de leads: indique entre 1 y 200 identificadores de Lead.');
        }
        Set<Id> ids = new Set<Id>(requested);
        if (ids.size() != requested.size()) { throw new P09Exception('Operación de leads: identificadores duplicados.'); }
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
            P09_AssignedAt__c, P09_AcceptedAt__c, P09_LastDecisionKey__c, P09_Revision__c, P09_AcceptanceState__c, P09_AcceptedBy__c, P09_AcceptanceDue__c, P09_LastFollowupAt__c, P09_NextFollowupAt__c, P09_LastTaskId__c, P09_LastResult__c, P09_EffectiveTeam__c,P09_AssignmentAt__c,P09_AssignmentKey__c,P09_AssignmentTerritory__c,P09_AssignmentSpecialty__c,P09_CurrentFollowupAt__c,P09_ReviewCauses__c,P09_ReviewSignature__c,P09_DetectedAt__c,P09_ExternalMismatch__c,P09_LastDecisionAt__c,P09_LastDecision__c
            FROM Lead WHERE Id IN :ids FOR UPDATE];
        List<Lead> visible = [SELECT Id, OwnerId, Status, IsConverted, P09_Closed__c, P09_Key__c, P09_Territory__c, P09_Specialty__c,
            P09_Situation__c, P09_Incident__c, P09_Reason__c, P09_Candidate__c,
            P09_ControlledOwner__c, P09_EvaluatedTerritory__c, P09_EvaluatedSpecialty__c,
            P09_ConfigVersion__c, P09_AssignedAt__c, P09_AcceptedAt__c, P09_LastDecisionKey__c, P09_Revision__c, P09_AcceptanceState__c, P09_AcceptedBy__c, P09_AcceptanceDue__c, P09_LastFollowupAt__c, P09_NextFollowupAt__c, P09_LastTaskId__c, P09_LastResult__c, P09_EffectiveTeam__c,P09_AssignmentAt__c,P09_AssignmentKey__c,P09_AssignmentTerritory__c,P09_AssignmentSpecialty__c,P09_CurrentFollowupAt__c,P09_ReviewCauses__c,P09_ReviewSignature__c,P09_DetectedAt__c,P09_ExternalMismatch__c,P09_LastDecisionAt__c,P09_LastDecision__c
            FROM Lead WHERE Id IN :ids WITH USER_MODE];
        if (visible.size() != ids.size()) { throw new P09Exception('Operación de leads: lead inexistente o sin acceso.'); }
        locked=visible;
        Set<Id> editable = new Set<Id>();
        for (UserRecordAccess access : [SELECT RecordId, HasEditAccess FROM UserRecordAccess WHERE UserId = :UserInfo.getUserId() AND RecordId IN :ids]) {
            if (!access.HasEditAccess) { throw new P09Exception('Operación de leads: falta acceso de edición a un lead.'); }
            editable.add(access.RecordId);
        }
        if (editable.size() != ids.size()) { throw new P09Exception('Operación de leads: no se pudo verificar el acceso de edición.'); }
        Map<Id, Group> queues = new Map<Id, Group>([SELECT Id, DeveloperName FROM Group WHERE Type = 'Queue' AND DeveloperName IN ('P09_Team_A','P09_Team_B','P09_Incidents')]);
        Id incidents;
        for (Group queue : queues.values()) { if (queue.DeveloperName == 'P09_Incidents') { incidents = queue.Id; } }
        if (queues.size() != 3 || incidents == null) { throw new P09Exception('Operación de leads: faltan las colas de instalación.'); }
        List<AssignmentRule> rules = [SELECT Id, Name FROM AssignmentRule WHERE SobjectType = 'Lead' AND Name = 'P09_Distribution'];
        if (rules.size() != 1 && routeFixture == null) { throw new P09Exception('Operación de leads: falta la regla propia de distribución.'); }
        P09_Policy__mdt policy = P09_Policy__mdt.getInstance('Default');
        if (policy == null || String.isBlank(policy.Version__c)) { throw new P09Exception('Operación de leads: falta la política versionada.'); }
        Set<String> closedStatuses = new Set<String>();
        if (!String.isBlank(policy.ClosedStatuses__c)) { closedStatuses.addAll(policy.ClosedStatuses__c.split(';')); }
        Map<Id, Lead> original = new Map<Id, Lead>();
        List<Lead> unresolved = new List<Lead>();
        Map<Id, String> summaries = new Map<Id, String>();
        for (Lead lead : locked) {
            original.put(lead.Id, lead.clone(true, false, false, false));
            if (String.isBlank(lead.P09_Key__c)) { throw new P09Exception('Operación de leads: el lote contiene un lead ajeno al circuito.'); }
            if (lead.IsConverted || lead.P09_Closed__c || closedStatuses.contains(lead.Status)) {
                summaries.put(lead.Id, 'EXCLUDED: lead cerrado o convertido.'); continue;
            }
            validate(lead);
            if (lead.P09_AssignedAt__c == null && (lead.P09_ControlledOwner__c == null || String.valueOf(lead.OwnerId) == lead.P09_ControlledOwner__c)) {
                Lead pending=new Lead(Id=lead.Id);
                if(lead.P09_Incident__c=='NO_ELIGIBLE'){pending.P09_Incident__c=null;}
                unresolved.add(pending);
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
        Datetime nowValue = nowSecond();
        for (Lead lead : locked) {
            if (summaries.containsKey(lead.Id)) { continue; }
            Lead prior = original.get(lead.Id);
            Id finalOwner = effective.get(lead.Id).OwnerId;
            Lead patch = new Lead(Id=lead.Id);
            String result, reason, candidate = prior.P09_Candidate__c, criterion = 'CONSERVACION';
            Boolean existing = prior.P09_AssignedAt__c != null;
            Boolean ownerChanged = prior.P09_ExternalMismatch__c || prior.P09_ControlledOwner__c != null && String.valueOf(prior.OwnerId) != prior.P09_ControlledOwner__c;
            if (existing || ownerChanged) {
                Boolean eligibleOwner = false;
                if (queues.containsKey(finalOwner) && finalOwner != incidents) { eligibleOwner = !eligible.get(finalOwner).isEmpty(); }
                else if ((prior.P09_EffectiveTeam__c==null?candidate:prior.P09_EffectiveTeam__c) != null) {
                    for (Group queue : queues.values()) {
                        if (queue.DeveloperName == (prior.P09_EffectiveTeam__c==null?candidate:prior.P09_EffectiveTeam__c) && eligible.get(queue.Id).contains(finalOwner)) { eligibleOwner = true; }
                    }
                }
                Boolean changedData = assignmentDataChanged(prior);
                if (ownerChanged || !eligibleOwner || changedData) {
                    result = 'REVIEW';
                    reason = ownerChanged ? 'Propietario distinto de la última asignación controlada.' : (!eligibleOwner ? 'Propietario o equipo sin elegibilidad vigente.' : 'Datos distintos de los evaluados originalmente.');
                    patch.P09_Incident__c = ownerChanged ? 'OWNER_MISMATCH' : (!eligibleOwner ? 'ELIGIBILITY' : 'DATA_CHANGED');
                    // Distribution state and original assignment dates remain intact.
                    if (ownerChanged) { patch.P09_ExternalMismatch__c=true;patch.P09_CurrentFollowupAt__c=null;patch.P09_AcceptedAt__c = null; patch.P09_AcceptedBy__c = null; patch.P09_AcceptanceState__c = 'REVIEW'; patch.P09_NextFollowupAt__c = null; }
                } else {
                    summaries.put(lead.Id, 'PRESERVED: asignación existente conservada.');
                    if (String.isBlank(prior.P09_Incident__c) || !String.isBlank(prior.P09_ReviewCauses__c)) { continue; }
                    result = 'PRESERVED'; reason = 'Revisión resuelta; asignación conservada.'; patch.P09_Incident__c = null;
                }
            } else {
                if (!queues.containsKey(finalOwner)) { throw new P09Exception('Operación de leads: una automatización dejó un propietario ajeno a las colas previstas.'); }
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
                    patch.P09_AssignmentAt__c=nowValue;patch.P09_EffectiveTeam__c=candidate;
                    patch.P09_AssignmentTerritory__c=prior.P09_Territory__c;patch.P09_AssignmentSpecialty__c=prior.P09_Specialty__c;
                    patch.P09_AssignmentKey__c=digest('DISTRIBUTE|'+String.valueOf(lead.Id)+'|'+String.valueOf(nowValue));
                    patch.P09_AcceptanceState__c = 'PENDING';
                    patch.P09_AcceptanceDue__c = nowValue.addHours(policyHours(policy.AcceptanceHours__c));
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
                PreviousAcceptedAt__c=prior.P09_AcceptedAt__c,PreviousAcceptanceDue__c=prior.P09_AcceptanceDue__c,PreviousFollowupDue__c=prior.P09_NextFollowupAt__c,PreviousAssignedAt__c=prior.P09_AssignmentAt__c==null?prior.P09_AssignedAt__c:prior.P09_AssignmentAt__c,PreviousTeam__c=assignmentTeam(prior),Result__c=result, Reason__c=reason, EventKey__c=String.valueOf(lead.Id) + ':' + String.valueOf(patch.P09_Revision__c)));
            summaries.put(lead.Id, result + ': ' + reason);
        }
        if (!patches.isEmpty()) { writeControlled(patches, original, silentOptions()); }
        Map<Id, Lead> finalRecords = new Map<Id, Lead>([SELECT Id, OwnerId, P09_LastDecisionKey__c, P09_Territory__c, P09_Specialty__c FROM Lead WHERE Id IN :ids]);
        for (Lead actual : finalRecords.values()) {
            Lead prior = original.get(actual.Id);
            if (actual.OwnerId != plannedOwners.get(actual.Id) || actual.P09_Territory__c != prior.P09_Territory__c || actual.P09_Specialty__c != prior.P09_Specialty__c) {
                throw new P09Exception('Operación de leads: propietario o criterios alterados por otra automatización; se revierte el lote.');
            }
        }
        for (P09_Decision__c event : events) {
            if (String.valueOf(finalRecords.get(event.Lead__c).OwnerId) != event.FinalOwner__c || finalRecords.get(event.Lead__c).P09_LastDecisionKey__c != signatures.get(event.Lead__c)) {
                throw new P09Exception('Operación de leads: discrepancia después de las automatizaciones; se revierte el lote.');
            }
        }
        saveHistory(events);
        return summaries;
    }
    private static void saveHistory(List<P09_Decision__c> events) {
        if (!events.isEmpty()) {
            writingHistory = true;
            try {
                for(P09_Decision__c event:events){if(event.Revision__c==null){event.Revision__c=Decimal.valueOf(event.EventKey__c.substringAfter(':'));}}
                insert events;
                Set<Id> changedIds=new Set<Id>();for(P09_Decision__c event:events){changedIds.add(event.Lead__c);}
                Map<Id,Lead> decisionBaseline=new Map<Id,Lead>(controlLeads(changedIds,false,false));List<Lead> links=new List<Lead>();
                for(P09_Decision__c event:events){links.add(new Lead(Id=event.Lead__c,P09_LastDecision__c=event.Id,P09_LastDecisionAt__c=event.OccurredAt__c));}
                writeControlled(links,decisionBaseline,silentOptions());
                assertControl(links,decisionBaseline);
                List<Group> supervisors = [SELECT Id FROM Group WHERE DeveloperName = 'P09_Supervisors' AND Type = 'Regular'];
                if (supervisors.size() != 1) { throw new P09Exception('Operación de leads: falta el grupo de supervisión.'); }
                List<P09_Decision__Share> shares = new List<P09_Decision__Share>();
                for (P09_Decision__c event : events) { shares.add(new P09_Decision__Share(ParentId=event.Id, UserOrGroupId=supervisors[0].Id, AccessLevel='Read', RowCause=Schema.P09_Decision__Share.RowCause.Manual)); }
                insert shares;
                Set<Id> leadIds=new Set<Id>();for(P09_Decision__c event:events){leadIds.add(event.Lead__c);}
                syncResponsibleHistory(leadIds);
            } finally { writingHistory = false; }
        }
    }
    private static void syncResponsibleHistory(Set<Id> ids){
        Map<Id,Lead> owners=new Map<Id,Lead>([SELECT Id,OwnerId FROM Lead WHERE Id IN :ids]);
        List<P09_Decision__c> history=[SELECT Id,Lead__c,OwnerId FROM P09_Decision__c WHERE Lead__c IN :ids];
        Map<Id,P09_Decision__c> byId=new Map<Id,P09_Decision__c>(history);Set<Id> eventIds=byId.keySet();Set<String> kept=new Set<String>();List<P09_Decision__Share> removeShares=new List<P09_Decision__Share>();
        for(P09_Decision__Share share:[SELECT Id,ParentId,UserOrGroupId FROM P09_Decision__Share WHERE ParentId IN :eventIds AND RowCause='P09_Responsible__c']){
            P09_Decision__c event=byId.get(share.ParentId);Id owner=owners.get(event.Lead__c).OwnerId;
            if(owner.getSObjectType()!=User.SObjectType || owner==event.OwnerId || share.UserOrGroupId!=owner){removeShares.add(share);}else{kept.add(String.valueOf(event.Id)+'|'+String.valueOf(owner));}
        }
        if(!removeShares.isEmpty()){delete removeShares;}
        List<P09_Decision__Share> newShares=new List<P09_Decision__Share>();
        for(P09_Decision__c event:history){Id owner=owners.get(event.Lead__c).OwnerId;
            if(owner.getSObjectType()==User.SObjectType && owner!=event.OwnerId && !kept.contains(String.valueOf(event.Id)+'|'+String.valueOf(owner))){
                newShares.add(new P09_Decision__Share(ParentId=event.Id,UserOrGroupId=owner,AccessLevel='Read',RowCause=Schema.P09_Decision__Share.RowCause.P09_Responsible__c));
            }
        }
        if(!newShares.isEmpty()){insert newShares;}
    }
    private static void validate(Lead lead) {
        if (!new Set<String>{'NORTE','SUR'}.contains(lead.P09_Territory__c) || !new Set<String>{'SOFTWARE','SERVICIOS'}.contains(lead.P09_Specialty__c)) {
            throw new P09Exception('Operación de leads: territorio o especialidad ausente o fuera del dominio.');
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
            if(options.assignmentRuleHeader.assignmentRuleId!=null){
                routingLeads.addAll(new Map<Id,Lead>(patches).keySet());
                routingQueues.addAll(new Map<Id,Group>([SELECT Id FROM Group WHERE Type='Queue' AND DeveloperName IN ('P09_Team_A','P09_Team_B','P09_Incidents')]).keySet());
            }
            List<Database.SaveResult> results = Database.update(patches, options);
            for (Database.SaveResult result : results) {
                if (!result.isSuccess()) { throw new P09Exception('Operación de leads: error técnico de escritura: ' + result.getErrors()[0].getStatusCode() + '. ' + result.getErrors()[0].getMessage()); }
            }
        } finally { expected.clear(); routingLeads.clear(); routingQueues.clear(); }
    }
    public static Integer cleanupDemo() {
        if (!FeatureManagement.checkPermission('P09_Admin')) { throw new P09Exception('Operación de leads: limpieza reservada a administración.'); }
        List<Lead> demo = [SELECT Id FROM Lead WHERE P09_Key__c IN ('P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY') AND Company = 'P09 FICTICIO' FOR UPDATE];
        Set<Id> ids = new Map<Id, Lead>(demo).keySet();
        List<P09_Decision__c> history = [SELECT Id FROM P09_Decision__c WHERE Lead__c IN :ids];
        Savepoint checkpoint = Database.setSavepoint();
        try {
            removableDecisions.addAll(new Map<Id, P09_Decision__c>(history).keySet());
            List<Task> tasks = [SELECT Id FROM Task WHERE WhoId IN :ids AND P09_LeadKey__c != null];
            removableTasks.addAll(new Map<Id,Task>(tasks).keySet());
            removableLeads.addAll(ids);
            delete tasks; delete history; delete demo;
        } catch (Exception problem) { Database.rollback(checkpoint); throw problem; }
        finally { removableDecisions.clear(); removableTasks.clear(); removableLeads.clear(); }
        return demo.size();
    }
    @TestVisible private static RouteFixture routeFixture;
    public interface RouteFixture { void route(List<Lead> patches, Map<Id, Lead> original, Map<Id, Group> queues); }

    public class AcceptRequest {
        @InvocableVariable(required=true) public Id leadId;
        @InvocableVariable(required=true) public Id expectedOwnerId;
        @InvocableVariable(required=true) public Decimal expectedRevision;
    }
    public class FollowupRequest {
        @InvocableVariable(required=true) public Id leadId;
        @InvocableVariable(required=true) public Id expectedOwnerId;
        @InvocableVariable(required=true) public Decimal expectedRevision;
        @InvocableVariable(required=true) public String requestKey;
        @InvocableVariable(required=true) public String actionType;
        @InvocableVariable(required=true) public String outcome;
        @InvocableVariable public Datetime nextAt;
        @InvocableVariable public String notes;
    }
    public class Receipt {
        @InvocableVariable public Id assignedOwnerId;
        @InvocableVariable public Datetime assignedAt;
        @InvocableVariable public Datetime acceptanceDue;
        @InvocableVariable public Id decisionId;
        @InvocableVariable public String assignmentKey;
        @InvocableVariable public Id leadId;
        @InvocableVariable public String status;
        @InvocableVariable public String summary;
        @InvocableVariable public Id taskId;
        @InvocableVariable public Datetime acceptedAt;
        @InvocableVariable public Datetime nextDue;
        @InvocableVariable public Decimal revision;
    }
    public class Snapshot {
        @InvocableVariable public Id decisionId;
        @InvocableVariable public Id expectedOwnerId;
        @InvocableVariable public Decimal expectedRevision;
        @InvocableVariable public String requestKey;
        @InvocableVariable public String summary;
    }
    private static Map<String,Task> expectedTasks = new Map<String,Task>();
    private static Set<Id> removableTasks = new Set<Id>();
    @TestVisible private static String engagementFault;
    public static List<String> taskFields() { return new List<String>{'WhoId','WhatId','OwnerId','Subject','Status','Description','ActivityDate','IsReminderSet',
        'P09_LeadKey__c','P09_RequestKey__c','P09_PayloadHash__c','P09_Type__c','P09_Result__c','P09_CompletedAt__c','P09_NextAt__c','P09_PolicyVersion__c','P09_AssignmentKey__c'}; }
    public static Boolean permitsTaskInsert(Task item) { return taskInsertMismatch(item)==null; }
    public static String taskInsertMismatch(Task item){
        Task wanted=expectedTasks.get(item.P09_RequestKey__c);
        if(wanted==null){return 'NO_REQUEST';}
        for(String field:taskFields()){if(item.get(field)!=wanted.get(field)){return field;}}
        return null;
    }
    public static Boolean permitsTaskDelete(Id taskId) { return removableTasks.contains(taskId); }
    private static Integer policyHours(Decimal hours) {
        if(hours==null || hours<=0 || hours>8760 || hours!=hours.setScale(0)) {throw new P09Exception('Operación de leads: el plazo configurado debe ser un número entero positivo de horas.');}
        return hours.intValue();
    }
    private static Datetime nowSecond(){return secondPrecision(System.now());}
    private static Datetime secondPrecision(Datetime value){return value==null?null:Datetime.valueOfGmt(value.formatGmt('yyyy-MM-dd HH:mm:ss'));}
    private static Decimal revisionOf(Lead item) { return item.P09_Revision__c==null?0:item.P09_Revision__c; }
    private static String digest(String value) {return EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256',Blob.valueOf(value)));}
    private static void commercialPermission(String permission, Boolean tasks) {
        if(!FeatureManagement.checkPermission(permission) || !Lead.SObjectType.getDescribe().isAccessible() || !Lead.SObjectType.getDescribe().isUpdateable()) {
            throw new P09Exception('Operación de leads: sin permiso de negocio o acceso de lectura/edición a Lead.');
        }
        List<User> actors=[SELECT Id FROM User WHERE Id=:UserInfo.getUserId() AND IsActive=true AND UserType='Standard' AND Profile.UserLicense.Name='Salesforce'];
        if(actors.isEmpty()){throw new P09Exception('Operación de leads: la identidad no está activa o su licencia no es compatible.');}
        if(tasks && (!Task.SObjectType.getDescribe().isCreateable() || !Task.SObjectType.getDescribe().isAccessible() || !Task.Description.getDescribe().isCreateable())) {
            throw new P09Exception('Operación de leads: faltan permisos efectivos de creación/lectura de Task o de sus observaciones.');
        }
        if(tasks){
            Map<String,Schema.SObjectField> fields=Task.SObjectType.getDescribe().fields.getMap();
            for(String field:new List<String>{'WhoId','Description','P09_LeadKey__c','P09_RequestKey__c','P09_PayloadHash__c','P09_Type__c','P09_Result__c','P09_CompletedAt__c','P09_NextAt__c','P09_PolicyVersion__c','P09_AssignmentKey__c'}){
                if(!fields.get(field).getDescribe().isAccessible()){throw new P09Exception('Operación de leads: falta acceso de lectura a los campos de seguimiento.');}
            }
        }
    }
    private static List<Lead> engagementLeads(Set<Id> ids, Boolean lockRows) {
        return controlLeads(ids,lockRows,true);
    }
    @TestVisible private static List<Lead> controlLeads(Set<Id> ids,Boolean lockRows,Boolean userAccess){
        List<String> fields=new List<String>{'Id','Name','Status','IsConverted','P09_Closed__c','P09_Territory__c','P09_Specialty__c'};fields.addAll(protectedFields());
        String queryText='SELECT '+String.join(fields,',')+' FROM Lead WHERE Id IN :ids';
        List<Lead> rows=(List<Lead>)Database.queryWithBinds(queryText+(lockRows?' FOR UPDATE':''),new Map<String,Object>{'ids'=>ids},AccessLevel.SYSTEM_MODE);
        if(rows.size()!=ids.size()){throw new P09Exception('Operación de leads: lead inexistente.');}
        if(userAccess){
            List<Lead> visible=(List<Lead>)Database.queryWithBinds(queryText,new Map<String,Object>{'ids'=>ids},AccessLevel.USER_MODE);
            if(visible.size()!=ids.size()){throw new P09Exception('Operación de leads: el lead ya no está disponible o su acceso/propietario cambió. Actualice la pantalla.');}
            rows=visible;
            Set<Id> editable=new Set<Id>();
            for(UserRecordAccess access:[SELECT RecordId,HasEditAccess FROM UserRecordAccess WHERE UserId=:UserInfo.getUserId() AND RecordId IN :ids]){if(access.HasEditAccess){editable.add(access.RecordId);}}
            if(editable.size()!=ids.size()){throw new P09Exception('Operación de leads: falta acceso de edición a un lead.');}
        }
        return rows;
    }
    private static void checkBatch(List<Id> ids) {
        if(ids==null || ids.isEmpty() || ids.size()>200 || ids.contains(null) || new Set<Id>(ids).size()!=ids.size()){
            throw new P09Exception('Operación de leads: indique entre 1 y 200 leads distintos.');
        }
    }
    @TestVisible private static P09_Policy__mdt policyFixture;
    private static P09_Policy__mdt engagementPolicy() {
        P09_Policy__mdt policy=policyFixture==null?P09_Policy__mdt.getInstance('Default'):policyFixture;
        if(policy==null || String.isBlank(policy.Version__c)){throw new P09Exception('Operación de leads: falta la política versionada.');}
        policyHours(policy.AcceptanceHours__c);policyHours(policy.FollowupHours__c);return policy;
    }
    private static void activeLead(Lead item,P09_Policy__mdt policy) {
        if(String.isBlank(item.P09_Key__c) || !item.P09_Key__c.startsWith('P09-')){throw new P09Exception('Operación de leads: lead ajeno al circuito.');}
        Boolean closedStatus=!String.isBlank(policy.ClosedStatuses__c) && new Set<String>(policy.ClosedStatuses__c.split(';')).contains(item.Status);
        if(item.IsConverted || item.P09_Closed__c || closedStatus){throw new P09Exception('Operación de leads: el lead está cerrado o convertido.');}
    }
    private static void currentScreen(Lead item,Id owner,Decimal revision) {
        if(owner==null || revision==null || item.OwnerId!=owner || revisionOf(item)!=revision){
            throw new P09Exception('Operación de leads: la pantalla está obsoleta. Actualice el lead y vuelva a intentarlo.');
        }
    }
    private static Receipt receipt(Lead item,String status,String text,Id taskId) {
        Receipt result=new Receipt();result.leadId=item.Id;result.status=status;result.summary=text;result.taskId=taskId;
        result.assignedOwnerId=item.OwnerId;result.assignedAt=item.P09_AssignmentAt__c==null?item.P09_AssignedAt__c:item.P09_AssignmentAt__c;result.acceptanceDue=item.P09_AcceptanceDue__c;result.decisionId=item.P09_LastDecision__c;result.assignmentKey=item.P09_AssignmentKey__c;
        result.acceptedAt=item.P09_AcceptedAt__c;result.nextDue=item.P09_NextFollowupAt__c;result.revision=revisionOf(item);return result;
    }
    private static P09Exception recoverable(Exception problem) {
        String message=problem.getMessage();
        if(message!=null && (message.contains('UNABLE_TO_LOCK_ROW') || message.toLowerCase().contains('exclusive access') || message.toLowerCase().contains('unable to lock'))){
            return new P09Exception('Operación de leads: otro proceso está trabajando sobre este lead. Actualice y vuelva a intentarlo; no se ha aplicado esta solicitud.');
        }
        return new P09Exception(message);
    }
    public static List<Snapshot> prepare(List<Id> ids) {
        if(!FeatureManagement.checkPermission('P09_Receive') && !FeatureManagement.checkPermission('P09_Followup')){throw new P09Exception('Operación de leads: sin permiso comercial.');}
        checkBatch(ids);commercialPermission(FeatureManagement.checkPermission('P09_Receive')?'P09_Receive':'P09_Followup',false);
        Map<Id,Lead> rows=new Map<Id,Lead>(engagementLeads(new Set<Id>(ids),false));List<Snapshot> result=new List<Snapshot>();
        for(Id leadId:ids){
            Lead item=rows.get(leadId);Snapshot snapshot=new Snapshot();snapshot.expectedOwnerId=item.OwnerId;snapshot.expectedRevision=revisionOf(item);
            snapshot.requestKey=EncodingUtil.convertToHex(Crypto.generateAesKey(128));
            snapshot.decisionId=item.P09_LastDecision__c;
            snapshot.summary='Lead '+item.Name+'. Aceptación: '+(item.P09_AcceptanceState__c==null?'pendiente de distribución':item.P09_AcceptanceState__c)+'. Próximo seguimiento: '+String.valueOf(item.P09_NextFollowupAt__c);
            result.add(snapshot);
        }
        return result;
    }
    public static List<Receipt> accept(List<AcceptRequest> requests) {
        commercialPermission('P09_Receive',false);
        if(running){throw new P09Exception('Operación de leads: operación recursiva no permitida.');}
        List<Id> ids=new List<Id>();if(requests!=null){for(AcceptRequest request:requests){ids.add(request==null?null:request.leadId);}}checkBatch(ids);
        Savepoint checkpoint=Database.setSavepoint();running=true;
        try{return acceptLocked(requests,new Map<Id,Lead>(engagementLeads(new Set<Id>(ids),true)));}
        catch(Exception problem){Database.rollback(checkpoint);throw recoverable(problem);}
        finally{running=false;expected.clear();writingHistory=false;}
    }
    private static List<Receipt> acceptLocked(List<AcceptRequest> requests,Map<Id,Lead> rows) {
        commercialPermission('P09_Receive',false);P09_Policy__mdt policy=engagementPolicy();Id actor=UserInfo.getUserId();Datetime nowValue=nowSecond();
        Map<Id,Group> teams=new Map<Id,Group>([SELECT Id,DeveloperName FROM Group WHERE Type='Queue' AND DeveloperName IN ('P09_Team_A','P09_Team_B')]);
        Map<Id,Set<Id>> eligible=P09_Eligibility.members(teams.keySet());
        List<Lead> patches=new List<Lead>();List<P09_Decision__c> events=new List<P09_Decision__c>();Map<Id,Receipt> results=new Map<Id,Receipt>();
        for(AcceptRequest request:requests){
            Lead item=rows.get(request.leadId);activeLead(item,policy);
            Boolean validAcceptance=item.P09_AcceptanceState__c=='ACCEPTED' && item.P09_AcceptedAt__c!=null && item.P09_AcceptedBy__c==item.OwnerId && item.P09_ControlledOwner__c==String.valueOf(item.OwnerId);
            if(validAcceptance){
                if(item.OwnerId!=actor){throw new P09Exception('Operación de leads: otro comercial ya ha aceptado este lead.');}
                results.put(item.Id,receipt(item,'PRESERVED','La aceptación ya estaba completada. Se conservan las fechas y el vencimiento.',null));continue;
            }
            currentScreen(item,request.expectedOwnerId,request.expectedRevision);
            Id assignedTeam=teamId(item,teams);
            Boolean directPending=item.OwnerId==actor && assignedTeam!=null && item.P09_AcceptanceState__c=='PENDING';
            if((!teams.containsKey(item.OwnerId) && !directPending) || item.P09_Situation__c!='QUEUED' || item.P09_AssignedAt__c==null || item.P09_AcceptanceDue__c==null || item.P09_ControlledOwner__c!=String.valueOf(item.OwnerId) || (!String.isBlank(item.P09_Incident__c) && item.P09_Incident__c!='ACCEPTANCE_OVERDUE')){
                throw new P09Exception('Operación de leads: el lead no está disponible en una cola del circuito o requiere revisión.');
            }
            if(assignmentDataChanged(item)){throw new P09Exception('Operación de leads: los criterios han cambiado y requieren revisión.');}
            if(assignedTeam==null || !eligible.get(assignedTeam).contains(actor)){throw new P09Exception('Operación de leads: no es miembro directo elegible y habilitado de esta cola.');}
            if(item.P09_AcceptedAt__c!=null || item.P09_AcceptedBy__c!=null){throw new P09Exception('Operación de leads: existe una aceptación incompatible; se requiere revisión.');}
            Lead patch=new Lead(Id=item.Id,OwnerId=actor,P09_ControlledOwner__c=String.valueOf(actor),P09_AcceptanceState__c='ACCEPTED',
                P09_AcceptedBy__c=actor,P09_AcceptedAt__c=nowValue,P09_NextFollowupAt__c=nowValue.addHours(policyHours(policy.FollowupHours__c)),P09_Revision__c=revisionOf(item)+1);

            patch.P09_LastDecisionKey__c=digest('ACCEPT|'+String.valueOf(item.Id)+'|'+String.valueOf(actor)+'|'+String.valueOf(patch.P09_Revision__c));
            patches.add(patch);
            events.add(new P09_Decision__c(Lead__c=item.Id,Operation__c='ACCEPT',OccurredAt__c=nowValue,Actor__c=actor,Criterion__c='ACEPTACION_EXPRESA',
                Values__c=item.P09_Territory__c+'|'+item.P09_Specialty__c,ConfigVersion__c=policy.Version__c,Candidate__c=item.P09_Candidate__c,
                PreviousOwner__c=String.valueOf(item.OwnerId),FinalOwner__c=String.valueOf(actor),Result__c='ACCEPTED',Reason__c='Aceptación expresa por el comercial elegible.',
                EventKey__c=String.valueOf(item.Id)+':'+String.valueOf(patch.P09_Revision__c)));
        }
        if(!patches.isEmpty()){
            writeControlled(patches,rows,silentOptions());
            if(engagementFault=='AFTER_ACCEPT_WRITE'){throw new P09Exception('Operación de leads: fallo transaccional de prueba.');}
            Map<Id,Lead> finalRows=new Map<Id,Lead>(engagementLeads(new Set<Id>(new Map<Id,Lead>(patches).keySet()),false));
            for(Lead patch:patches){
                Lead actual=finalRows.get(patch.Id);
                if(actual.OwnerId!=actor || actual.P09_ControlledOwner__c!=String.valueOf(actor) || actual.P09_AcceptedBy__c!=actor || actual.P09_AcceptedAt__c!=nowValue || actual.P09_NextFollowupAt__c!=patch.P09_NextFollowupAt__c || revisionOf(actual)!=patch.P09_Revision__c || actual.P09_AcceptanceState__c!='ACCEPTED'){
                    throw new P09Exception('Operación de leads: otra automatización alteró la aceptación; se revierte la operación.');
                }
                activeLead(actual,policy);results.put(actual.Id,receipt(actual,'ACCEPTED','Aceptación registrada. Primer seguimiento: '+String.valueOf(actual.P09_NextFollowupAt__c),null));
            }
            saveHistory(events);
        }
        List<Receipt> ordered=new List<Receipt>();for(AcceptRequest request:requests){ordered.add(results.get(request.leadId));}return ordered;
    }
    public static List<Receipt> followup(List<FollowupRequest> requests) {
        commercialPermission('P09_Followup',true);
        if(running){throw new P09Exception('Operación de leads: operación recursiva no permitida.');}
        List<Id> ids=new List<Id>();if(requests!=null){for(FollowupRequest request:requests){ids.add(request==null?null:request.leadId);}}checkBatch(ids);
        Savepoint checkpoint=Database.setSavepoint();running=true;
        try{return followupLocked(requests,new Map<Id,Lead>(engagementLeads(new Set<Id>(ids),true)));}
        catch(Exception problem){Database.rollback(checkpoint);throw recoverable(problem);}
        finally{running=false;expected.clear();expectedTasks.clear();}
    }
    private static List<Receipt> followupLocked(List<FollowupRequest> requests,Map<Id,Lead> rows) {
        commercialPermission('P09_Followup',true);P09_Policy__mdt policy=engagementPolicy();Id actor=UserInfo.getUserId();Datetime nowValue=nowSecond();
        Map<Id,String> keys=new Map<Id,String>();Map<Id,String> fingerprints=new Map<Id,String>();Set<String> allKeys=new Set<String>();
        for(FollowupRequest request:requests){
            request.nextAt=secondPrecision(request.nextAt);
            request.notes=String.isBlank(request.notes)?null:request.notes.trim();
            if(String.isBlank(request.requestKey) || !Pattern.matches('[A-Za-z0-9_-]{16,80}',request.requestKey)){throw new P09Exception('Operación de leads: identificador de solicitud no válido.');}
            if(!new Set<String>{'LLAMADA','REUNION','OTRA'}.contains(request.actionType) || !new Set<String>{'CONTACTADO','SIN_RESPUESTA','CERRADO'}.contains(request.outcome)){throw new P09Exception('Operación de leads: tipo y resultado son obligatorios y deben pertenecer a los valores admitidos.');}
            if(request.notes!=null && request.notes.length()>2000){throw new P09Exception('Operación de leads: la observación admite hasta 2000 caracteres.');}
            keys.put(request.leadId,digest(String.valueOf(request.leadId)+'|'+String.valueOf(actor)+'|'+request.requestKey));allKeys.add(keys.get(request.leadId));
            fingerprints.put(request.leadId,digest(JSON.serialize(new List<String>{request.actionType,request.outcome,request.nextAt==null?null:String.valueOf(request.nextAt.getTime()),request.notes==null?null:request.notes.trim()})));
        }
        Map<String,Task> previous=new Map<String,Task>();
        for(Task task:[SELECT Id,WhoId,OwnerId,CreatedById,IsClosed,P09_RequestKey__c,P09_PayloadHash__c,P09_AssignmentKey__c FROM Task WHERE P09_RequestKey__c IN :allKeys]){previous.put(task.P09_RequestKey__c,task);}
        List<TaskStatus> closedStatuses=[SELECT ApiName FROM TaskStatus WHERE IsClosed=true ORDER BY SortOrder LIMIT 1];
        if(closedStatuses.isEmpty()){throw new P09Exception('Operación de leads: falta un estado de Task completado.');}
        List<Task> tasks=new List<Task>();Map<Id,Receipt> results=new Map<Id,Receipt>();Map<Id,FollowupRequest> pending=new Map<Id,FollowupRequest>();
        for(FollowupRequest request:requests){
            Lead item=rows.get(request.leadId);
            if(String.isBlank(item.P09_Key__c) || !item.P09_Key__c.startsWith('P09-')){throw new P09Exception('Operación de leads: lead ajeno al circuito.');}
            if(item.OwnerId!=actor || item.P09_ControlledOwner__c!=String.valueOf(actor) || item.P09_AcceptedBy__c!=actor || item.P09_AcceptedAt__c==null || item.P09_AcceptanceState__c!='ACCEPTED' || item.P09_Incident__c=='OWNER_MISMATCH'){
                throw new P09Exception('Operación de leads: solo el propietario con aceptación vigente puede registrar el seguimiento.');
            }
            Task replay=previous.get(keys.get(item.Id));
            if(replay!=null){
                if(replay.P09_AssignmentKey__c!=item.P09_AssignmentKey__c){throw new P09Exception('Operación de leads: conflicto de solicitud de una asignación anterior. Abra una nueva pantalla.');}
                if(replay.WhoId!=item.Id || replay.OwnerId!=actor || replay.CreatedById!=actor || !replay.IsClosed || replay.P09_PayloadHash__c!=fingerprints.get(item.Id)){throw new P09Exception('Operación de leads: conflicto de solicitud; la clave ya corresponde a otra actuación.');}
                results.put(item.Id,receipt(item,'PRESERVED','La solicitud ya estaba registrada. Se conserva el vencimiento actual.',replay.Id));continue;
            }
            activeLead(item,policy);currentScreen(item,request.expectedOwnerId,request.expectedRevision);
            Boolean closing=request.outcome=='CERRADO';
            if(closing && request.nextAt!=null){throw new P09Exception('Operación de leads: un cierre no admite siguiente fecha.');}
            if(!closing && (request.nextAt==null || request.nextAt<=nowValue || request.nextAt>nowValue.addHours(policyHours(policy.FollowupHours__c)))){throw new P09Exception('Operación de leads: la siguiente fecha debe ser futura y no superar el plazo configurado desde esta actuación.');}
            Task task=new Task(WhoId=item.Id,OwnerId=actor,Subject='Seguimiento '+request.actionType+' '+request.outcome,Status=closedStatuses[0].ApiName,
                ActivityDate=Date.today(),IsReminderSet=false,Description='Resultado: '+request.outcome+'\nPróxima fecha: '+String.valueOf(request.nextAt)+'\n'+(request.notes==null?'':request.notes.trim()),
                P09_LeadKey__c=item.P09_Key__c,P09_RequestKey__c=keys.get(item.Id),P09_PayloadHash__c=fingerprints.get(item.Id),P09_Type__c=request.actionType,
                P09_Result__c=request.outcome,P09_CompletedAt__c=nowValue,P09_NextAt__c=request.nextAt,P09_PolicyVersion__c=policy.Version__c,P09_AssignmentKey__c=item.P09_AssignmentKey__c);
            task.Description=task.Description.trim();
            tasks.add(task);pending.put(item.Id,request);expectedTasks.put(task.P09_RequestKey__c,task.clone(false,false,false,false));
        }
        if(!tasks.isEmpty()){
            List<Database.SaveResult> saves=Database.insert(tasks,silentOptions());
            for(Database.SaveResult saved:saves){if(!saved.isSuccess()){throw new P09Exception('Operación de leads: no se pudo registrar la actuación: '+saved.getErrors()[0].getStatusCode());}}
            expectedTasks.clear();
            if(engagementFault=='AFTER_TASK_INSERT'){throw new P09Exception('Operación de leads: fallo transaccional de prueba.');}
            List<Lead> patches=new List<Lead>();Set<Id> taskIds=new Map<Id,Task>(tasks).keySet();
            Map<Id,Task> effectiveTasks=new Map<Id,Task>([SELECT Id,WhoId,OwnerId,CreatedById,IsClosed,P09_RequestKey__c,P09_PayloadHash__c,P09_CompletedAt__c,P09_NextAt__c FROM Task WHERE Id IN :taskIds WITH USER_MODE]);
            if(effectiveTasks.size()!=tasks.size()){throw new P09Exception('Operación de leads: no se pudo consultar la actuación registrada.');}
            for(Task task:tasks){
                Task actual=effectiveTasks.get(task.Id);Id leadId=task.WhoId;FollowupRequest request=pending.get(leadId);
                if(actual.WhoId!=leadId || actual.OwnerId!=actor || actual.CreatedById!=actor || !actual.IsClosed || actual.P09_RequestKey__c!=keys.get(leadId) || actual.P09_PayloadHash__c!=fingerprints.get(leadId) || actual.P09_CompletedAt__c!=nowValue || actual.P09_NextAt__c!=request.nextAt){throw new P09Exception('Operación de leads: otra automatización alteró la actuación.');}
                patches.add(new Lead(Id=leadId,P09_LastFollowupAt__c=nowValue,P09_NextFollowupAt__c=request.nextAt,P09_LastTaskId__c=String.valueOf(task.Id),P09_LastResult__c=request.outcome,
                    P09_CurrentFollowupAt__c=nowValue,P09_Closed__c=request.outcome=='CERRADO',P09_Revision__c=revisionOf(rows.get(leadId))+1));
            }
            writeControlled(patches,rows,silentOptions());
            Map<Id,Lead> finalRows=new Map<Id,Lead>(engagementLeads(new Set<Id>(pending.keySet()),false));
            for(Task task:tasks){
                Lead actual=finalRows.get(task.WhoId);FollowupRequest request=pending.get(task.WhoId);
                if(actual.OwnerId!=actor || actual.P09_ControlledOwner__c!=String.valueOf(actor) || actual.P09_AcceptedBy__c!=actor || actual.P09_LastTaskId__c!=String.valueOf(task.Id) || actual.P09_LastFollowupAt__c!=nowValue || actual.P09_NextFollowupAt__c!=request.nextAt || actual.IsConverted || actual.P09_Closed__c!=(request.outcome=='CERRADO')){throw new P09Exception('Operación de leads: el propietario o el estado cambió durante el seguimiento.');}
                results.put(actual.Id,receipt(actual,'RECORDED',request.outcome=='CERRADO'?'Actuación completada y cierre registrado.':'Actuación completada. Próximo seguimiento: '+String.valueOf(actual.P09_NextFollowupAt__c),task.Id));
            }
        }
        List<Receipt> ordered=new List<Receipt>();for(FollowupRequest request:requests){ordered.add(results.get(request.leadId));}return ordered;
    }


    public class ReassignRequest {
        @InvocableVariable(required=true) public Id leadId;
        @InvocableVariable(required=true) public Id expectedOwnerId;
        @InvocableVariable(required=true) public Decimal expectedRevision;
        @InvocableVariable(required=true) public String requestKey;
        @InvocableVariable(required=true) public String destinationTeam;
        @InvocableVariable public Id destinationUserId;
        @InvocableVariable(required=true) public String reason;
    }
    @TestVisible private static Datetime reviewClock;
    @TestVisible private static Boolean failReassignment=false;
    @TestVisible private static Boolean failReview=false;
    @TestVisible private static Boolean deadlinePassed(Datetime due,Datetime atTime){return due!=null && due<atTime;}
    private static String assignmentTeam(Lead item){return item.P09_EffectiveTeam__c==null?item.P09_Candidate__c:item.P09_EffectiveTeam__c;}
    private static Id teamId(Lead item,Map<Id,Group> teams){
        if(teams.containsKey(item.OwnerId)){return item.OwnerId;}
        String name=assignmentTeam(item);for(Group team:teams.values()){if(team.DeveloperName==name){return team.Id;}}return null;
    }
    private static Boolean assignmentDataChanged(Lead item){
        return item.P09_Territory__c!=(item.P09_AssignmentTerritory__c==null?item.P09_EvaluatedTerritory__c:item.P09_AssignmentTerritory__c) ||
            item.P09_Specialty__c!=(item.P09_AssignmentSpecialty__c==null?item.P09_EvaluatedSpecialty__c:item.P09_AssignmentSpecialty__c);
    }
    private static Map<Id,Group> commercialTeams(){return new Map<Id,Group>([SELECT Id,DeveloperName FROM Group WHERE Type='Queue' AND DeveloperName IN ('P09_Team_A','P09_Team_B')]);}
    private static void supervisorPermission(String permission){
        commercialPermission(permission,false);
        if(permission=='P09_Reassign' && !FeatureManagement.checkPermission('P09_Supervise')){throw new P09Exception('Operación de leads: falta autorización de supervisión.');}
    }
    public static void automationPermission(){commercialPermission('P09_Automation',false);}
    public static List<Snapshot> prepareSupervision(List<Id> ids){
        supervisorPermission('P09_Supervise');checkBatch(ids);Map<Id,Lead> rows=new Map<Id,Lead>(engagementLeads(new Set<Id>(ids),false));List<Snapshot> result=new List<Snapshot>();
        for(Id idValue:ids){Lead item=rows.get(idValue);activeLead(item,engagementPolicy());Snapshot value=new Snapshot();
            value.expectedOwnerId=item.OwnerId;value.expectedRevision=revisionOf(item);value.requestKey=EncodingUtil.convertToHex(Crypto.generateAesKey(128));value.decisionId=item.P09_LastDecision__c;
            value.summary='Lead '+item.P09_Key__c+'. Equipo vigente: '+assignmentTeam(item)+'. Causas detectadas: '+(String.isBlank(item.P09_ReviewCauses__c)?'ninguna materializada':item.P09_ReviewCauses__c)+'. Revisión '+revisionOf(item)+'.';result.add(value);
        }return result;
    }
    public static List<Receipt> review(List<Id> ids){supervisorPermission('P09_Supervise');return reviewTransaction(ids,false);}
    public static void scheduledReview(List<Id> ids,Database.BatchableContext context){
        automationPermission();
        if(!System.isBatch() || context==null){throw new P09Exception('Operación de leads: entrada exclusiva del lote de revisión programada.');}
        Id jobId=context.getJobId();
        List<AsyncApexJob> jobs=[SELECT Id FROM AsyncApexJob WHERE Id=:jobId AND ApexClass.Name='P09_ReviewBatch' AND CreatedById=:UserInfo.getUserId()];
        if(jobs.size()!=1){throw new P09Exception('Operación de leads: contexto de revisión programada no verificable.');}
        reviewTransaction(ids,true);
    }
    private static List<Receipt> reviewTransaction(List<Id> ids,Boolean automatic){
        checkBatch(ids);if(running){throw new P09Exception('Operación de leads: operación recursiva no permitida.');}
        Savepoint checkpoint=Database.setSavepoint();running=true;
        try{
            Map<Id,Lead> rows=new Map<Id,Lead>(engagementLeads(new Set<Id>(ids),true));
            if(automatic){automationPermission();}else{supervisorPermission('P09_Supervise');}
            Map<Id,Group> teams=commercialTeams();Map<Id,Set<Id>> eligible=P09_Eligibility.members(teams.keySet());
            P09_Policy__mdt policy=engagementPolicy();Datetime atTime=reviewClock==null?nowSecond():reviewClock;
            List<Lead> patches=new List<Lead>();List<P09_Decision__c> events=new List<P09_Decision__c>();Map<Id,Receipt> results=new Map<Id,Receipt>();
            for(Id idValue:ids){Lead item=rows.get(idValue);
                if(String.isBlank(item.P09_Key__c) || !item.P09_Key__c.startsWith('P09-')){throw new P09Exception('Operación de leads: lead ajeno al circuito.');}
                if(item.IsConverted || item.P09_Closed__c || (!String.isBlank(policy.ClosedStatuses__c) && new Set<String>(policy.ClosedStatuses__c.split(';')).contains(item.Status))){results.put(item.Id,receipt(item,'EXCLUDED','Lead cerrado o convertido; sin cambios.',null));continue;}
                List<String> causes=new List<String>();Boolean mismatch=item.P09_ExternalMismatch__c || (item.P09_ControlledOwner__c!=null && item.P09_ControlledOwner__c!=String.valueOf(item.OwnerId));
                if(mismatch){causes.add('OWNER_MISMATCH');}
                Boolean assigned=item.P09_AssignedAt__c!=null;
                if(!assigned && item.P09_Incident__c=='NO_MATCH'){causes.add('NO_MATCH');}
                if(!assigned && item.P09_Incident__c=='NO_ELIGIBLE'){causes.add('NO_ELIGIBLE');}
                if(!assigned && item.P09_Incident__c!='NO_MATCH' && item.P09_Incident__c!='NO_ELIGIBLE'){causes.add('MISSING_ASSIGNMENT');}
                if(assigned){
                    if(String.isBlank(item.P09_ControlledOwner__c)){causes.add('MISSING_CONTROLLED_OWNER');}
                    if(item.P09_Situation__c!='QUEUED'){causes.add('MISSING_ASSIGNMENT_STATE');}
                    Id team=teamId(item,teams);Boolean validOwner=team!=null && (teams.containsKey(item.OwnerId)?!eligible.get(team).isEmpty():eligible.get(team).contains(item.OwnerId));
                    if(!validOwner){causes.add('ELIGIBILITY');}
                    if(assignmentDataChanged(item)){causes.add('DATA_CHANGED');}
                    if(!mismatch && item.P09_AcceptanceState__c=='PENDING'){
                        if(item.P09_AcceptanceDue__c==null){causes.add('MISSING_ACCEPTANCE_DUE');}else if(deadlinePassed(item.P09_AcceptanceDue__c,atTime)){causes.add('ACCEPTANCE_OVERDUE');}
                    }else if(!mismatch && item.P09_AcceptanceState__c=='ACCEPTED'){
                        if(item.P09_AcceptedAt__c==null || item.P09_AcceptedBy__c!=item.OwnerId){causes.add('ACCEPTANCE_INVALID');}
                        if(item.P09_NextFollowupAt__c==null){causes.add('MISSING_FOLLOWUP_DUE');}else if(deadlinePassed(item.P09_NextFollowupAt__c,atTime)){causes.add('FOLLOWUP_OVERDUE');}
                    }else if(!mismatch){causes.add('ACCEPTANCE_INVALID');}
                }
                String joined=String.join(causes,';');String signature=digest(joined+'|'+String.valueOf(item.OwnerId)+'|'+item.P09_ControlledOwner__c+'|'+assignmentTeam(item)+'|'+item.P09_Territory__c+'|'+item.P09_Specialty__c);
                if((String.isBlank(joined) && String.isBlank(item.P09_ReviewCauses__c)) || signature==item.P09_ReviewSignature__c){results.put(item.Id,receipt(item,'PRESERVED','Revisión sin cambios; se conservan fechas e historial.',null));continue;}
                Lead patch=new Lead(Id=item.Id,P09_ReviewCauses__c=String.isBlank(joined)?null:joined,P09_ReviewSignature__c=signature,P09_DetectedAt__c=atTime,
                    P09_Incident__c=causes.isEmpty()?null:causes[0],P09_Reason__c=causes.isEmpty()?'Causas de revisión resueltas; asignación conservada.':'Causas detectadas: '+joined,P09_Revision__c=revisionOf(item)+1);
                if(mismatch){patch.P09_ExternalMismatch__c=true;patch.P09_AcceptedAt__c=null;patch.P09_AcceptedBy__c=null;patch.P09_AcceptanceState__c='REVIEW';patch.P09_NextFollowupAt__c=null;patch.P09_CurrentFollowupAt__c=null;}
                patch.P09_LastDecisionKey__c=signature;patches.add(patch);
                P09_Decision__c event=supervisionEvent(item,patch,'REVIEW',atTime,policy.Version__c,patch.P09_Reason__c);
                event.Criterion__c='DETECCION_ACTUAL';event.Values__c='Controlado: '+item.P09_ControlledOwner__c+'; observado: '+String.valueOf(item.OwnerId)+'; '+joined;
                event.Result__c=causes.isEmpty()?'RESOLVED':'REVIEW';events.add(event);
            }
            recoverDecisionLinks(rows,results);
            if(!patches.isEmpty()){
                writeControlled(patches,rows,silentOptions());assertControl(patches,rows);
                if(failReview){throw new P09Exception('Operación de leads: fallo transaccional de prueba.');}saveHistory(events);
                Map<Id,Lead> saved=new Map<Id,Lead>(controlLeads(new Map<Id,Lead>(patches).keySet(),false,false));
                for(Lead patch:patches){results.put(patch.Id,receipt(saved.get(patch.Id),'REVIEWED',patch.P09_Reason__c,null));}
            }
            List<Receipt> result=new List<Receipt>();for(Id idValue:ids){result.add(results.get(idValue));}return result;
        }catch(Exception problem){Database.rollback(checkpoint);throw recoverable(problem);}finally{running=false;expected.clear();writingHistory=false;}
    }
    private static P09_Decision__c supervisionEvent(Lead old,Lead patch,String operation,Datetime atTime,String version,String reason){
        return new P09_Decision__c(Lead__c=old.Id,Operation__c=operation,OccurredAt__c=atTime,Actor__c=UserInfo.getUserId(),ConfigVersion__c=version,
            Candidate__c=old.P09_Candidate__c,PreviousOwner__c=String.valueOf(old.OwnerId),FinalOwner__c=String.valueOf(patch.isSet('OwnerId')?patch.OwnerId:old.OwnerId),
            Reason__c=reason,EventKey__c=String.valueOf(old.Id)+':'+String.valueOf(patch.P09_Revision__c),Revision__c=patch.P09_Revision__c,
            PreviousTeam__c=assignmentTeam(old),PreviousAssignmentKey__c=old.P09_AssignmentKey__c,PreviousAssignedAt__c=old.P09_AssignmentAt__c==null?old.P09_AssignedAt__c:old.P09_AssignmentAt__c,
            PreviousAcceptedAt__c=old.P09_AcceptedAt__c,PreviousAcceptanceDue__c=old.P09_AcceptanceDue__c,PreviousFollowupDue__c=old.P09_NextFollowupAt__c);
    }
    private static void assertControl(List<Lead> patches,Map<Id,Lead> before){
        Map<Id,Lead> after=new Map<Id,Lead>(controlLeads(new Map<Id,Lead>(patches).keySet(),false,false));
        for(Lead patch:patches){for(String field:protectedFields()){
            Object wanted=patch.isSet(field)?patch.get(field):before.get(patch.Id).get(field);
            if(after.get(patch.Id).get(field)!=wanted){throw new P09Exception('Operación de leads: una automatización alteró '+field+'; se revierte la operación.');}
        }}
    }


    public static List<Receipt> reassign(List<ReassignRequest> requests){
        supervisorPermission('P09_Reassign');List<Id> ids=new List<Id>();if(requests!=null){for(ReassignRequest request:requests){ids.add(request==null?null:request.leadId);}}checkBatch(ids);
        for(ReassignRequest request:requests){
            request.reason=String.isBlank(request.reason)?null:request.reason.trim();
            if(request.reason==null || request.reason.length()>255){throw new P09Exception('Operación de leads: motivo obligatorio de hasta 255 caracteres.');}
            if(String.isBlank(request.requestKey) || !Pattern.matches('[A-Za-z0-9_-]{16,80}',request.requestKey)){throw new P09Exception('Operación de leads: identificador de solicitud no válido.');}
            if(!new Set<String>{'P09_Team_A','P09_Team_B'}.contains(request.destinationTeam)){throw new P09Exception('Operación de leads: equipo no permitido.');}
        }
        if(running){throw new P09Exception('Operación de leads: operación recursiva no permitida.');}Savepoint checkpoint=Database.setSavepoint();running=true;
        try{
            Map<Id,Lead> rows=new Map<Id,Lead>(engagementLeads(new Set<Id>(ids),true));supervisorPermission('P09_Reassign');
            Map<Id,Group> teams=commercialTeams();Map<String,Id> teamNames=new Map<String,Id>();for(Group team:teams.values()){teamNames.put(team.DeveloperName,team.Id);}
            Map<Id,Set<Id>> eligible=P09_Eligibility.members(teams.keySet());P09_Policy__mdt policy=engagementPolicy();Datetime atTime=nowSecond();
            Map<Id,String> keys=new Map<Id,String>();Map<Id,String> hashes=new Map<Id,String>();
            for(ReassignRequest request:requests){
                request.reason=String.isBlank(request.reason)?null:request.reason.trim();
                if(request.reason==null || request.reason.length()>255){throw new P09Exception('Operación de leads: motivo obligatorio de hasta 255 caracteres.');}
                if(String.isBlank(request.requestKey) || !Pattern.matches('[A-Za-z0-9_-]{16,80}',request.requestKey)){throw new P09Exception('Operación de leads: identificador de solicitud no válido.');}
                keys.put(request.leadId,digest(String.valueOf(request.leadId)+'|'+String.valueOf(UserInfo.getUserId())+'|REASSIGN|'+request.requestKey));
                hashes.put(request.leadId,digest(JSON.serialize(new List<String>{request.destinationTeam,String.valueOf(request.destinationUserId),request.reason})));
            }
            Set<String> allKeys=new Set<String>(keys.values());Map<String,P09_Decision__c> previous=new Map<String,P09_Decision__c>();
            for(P09_Decision__c event:[SELECT Id,Lead__c,Actor__c,Operation__c,RequestKey__c,PayloadHash__c,OccurredAt__c,FinalOwner__c,AcceptanceDue__c,Revision__c,AssignmentKey__c FROM P09_Decision__c WHERE RequestKey__c IN :allKeys]){previous.put(event.RequestKey__c,event);}
            List<Lead> patches=new List<Lead>();List<P09_Decision__c> events=new List<P09_Decision__c>();Map<Id,Receipt> results=new Map<Id,Receipt>();
            for(ReassignRequest request:requests){Lead item=rows.get(request.leadId);P09_Decision__c completed=previous.get(keys.get(item.Id));
                if(completed!=null){
                    if(completed.Lead__c!=item.Id || completed.Actor__c!=UserInfo.getUserId() || completed.Operation__c!='REASSIGN' || completed.PayloadHash__c!=hashes.get(item.Id)){throw new P09Exception('Operación de leads: conflicto de solicitud; la clave ya corresponde a otra reasignación.');}
                    Receipt replay=new Receipt();replay.leadId=item.Id;replay.status='PRESERVED';replay.summary='Solicitud de reasignación ya completada; se conserva su resultado original.';
                    replay.assignedOwnerId=(Id)completed.FinalOwner__c;replay.assignedAt=completed.OccurredAt__c;replay.acceptanceDue=completed.AcceptanceDue__c;replay.revision=completed.Revision__c;replay.assignmentKey=completed.AssignmentKey__c;replay.decisionId=completed.Id;results.put(item.Id,replay);continue;
                }
                activeLead(item,policy);validate(item);currentScreen(item,request.expectedOwnerId,request.expectedRevision);
                Id team=teamNames.get(request.destinationTeam);if(team==null || eligible.get(team).isEmpty()){throw new P09Exception('Operación de leads: equipo no permitido o sin comerciales elegibles.');}
                Id owner=team;
                if(request.destinationUserId!=null){
                    if(request.destinationUserId.getSObjectType()!=User.SObjectType || !eligible.get(team).contains(request.destinationUserId)){throw new P09Exception('Operación de leads: destinatario no elegible para el equipo seleccionado.');}owner=request.destinationUserId;
                }
                Boolean controlled=item.P09_ControlledOwner__c==String.valueOf(item.OwnerId) && !item.P09_ExternalMismatch__c;
                if(owner==item.OwnerId && assignmentTeam(item)==request.destinationTeam && controlled){throw new P09Exception('Operación de leads: destino equivalente a la asignación vigente; no se reinician los plazos.');}
                Decimal revision=revisionOf(item)+1;String assignment=digest('REASSIGN|'+keys.get(item.Id));
                Lead patch=new Lead(Id=item.Id,OwnerId=owner,P09_ControlledOwner__c=String.valueOf(owner),P09_EffectiveTeam__c=request.destinationTeam,
                    P09_AssignmentAt__c=atTime,P09_AssignmentKey__c=assignment,P09_AssignmentTerritory__c=item.P09_Territory__c,P09_AssignmentSpecialty__c=item.P09_Specialty__c,
                    P09_Situation__c='QUEUED',P09_AcceptanceState__c='PENDING',P09_AcceptedBy__c=null,P09_AcceptedAt__c=null,P09_AcceptanceDue__c=atTime.addHours(policyHours(policy.AcceptanceHours__c)),
                    P09_NextFollowupAt__c=null,P09_CurrentFollowupAt__c=null,P09_Incident__c=null,P09_ReviewCauses__c=null,P09_ReviewSignature__c=null,P09_DetectedAt__c=null,P09_ExternalMismatch__c=false,
                    P09_Reason__c=request.reason,P09_Revision__c=revision,P09_LastDecisionKey__c=keys.get(item.Id));
                if(item.P09_AssignedAt__c==null){patch.P09_AssignedAt__c=atTime;}
                patches.add(patch);P09_Decision__c event=supervisionEvent(item,patch,'REASSIGN',atTime,policy.Version__c,request.reason);
                event.Criterion__c='DECISION_SUPERVISADA';event.Result__c='PENDING_ACCEPTANCE';event.TargetTeam__c=request.destinationTeam;event.AssignmentKey__c=assignment;
                event.RequestKey__c=keys.get(item.Id);event.PayloadHash__c=hashes.get(item.Id);event.AcceptanceDue__c=patch.P09_AcceptanceDue__c;
                event.Values__c='Distribución: '+item.P09_EvaluatedTerritory__c+'|'+item.P09_EvaluatedSpecialty__c+'; actuales: '+item.P09_Territory__c+'|'+item.P09_Specialty__c+'; controlado: '+item.P09_ControlledOwner__c;events.add(event);
            }
            if(!patches.isEmpty()){
                writeControlled(patches,rows,silentOptions());assertControl(patches,rows);
                if(failReassignment){throw new P09Exception('Operación de leads: fallo transaccional de prueba.');}saveHistory(events);
                Map<Id,Lead> saved=new Map<Id,Lead>(controlLeads(new Map<Id,Lead>(patches).keySet(),false,false));
                for(Lead patch:patches){Lead item=saved.get(patch.Id);results.put(item.Id,receipt(item,'REASSIGNED','Reasignación registrada. Se requiere nueva aceptación antes de '+String.valueOf(item.P09_AcceptanceDue__c)+'.',null));}
            }
            List<Receipt> result=new List<Receipt>();for(Id idValue:ids){result.add(results.get(idValue));}return result;
        }catch(Exception problem){Database.rollback(checkpoint);throw recoverable(problem);}finally{running=false;expected.clear();writingHistory=false;}
    }
    public class DestinationRequest { @InvocableVariable(required=true) public String teamName; }
    public class Destinations { @InvocableVariable public List<User> members; }
    public static List<Destinations> destinations(List<DestinationRequest> requests){
        supervisorPermission('P09_Reassign');Map<Id,Group> teams=commercialTeams();Map<Id,Set<Id>> eligible=P09_Eligibility.members(teams.keySet());Set<Id> users=new Set<Id>();
        for(Set<Id> members:eligible.values()){users.addAll(members);}Map<Id,User> names=new Map<Id,User>([SELECT Id,Name FROM User WHERE Id IN :users WITH USER_MODE]);List<Destinations> result=new List<Destinations>();
        for(DestinationRequest request:requests){Destinations value=new Destinations();value.members=new List<User>();
            for(Group team:teams.values()){if(team.DeveloperName==request.teamName){for(Id userId:eligible.get(team.Id)){if(names.containsKey(userId)){value.members.add(names.get(userId));}}}}result.add(value);
        }return result;
    }


    private static void recoverDecisionLinks(Map<Id,Lead> rows,Map<Id,Receipt> results){
        Set<Id> ids=new Set<Id>();for(Id idValue:results.keySet()){if(results.get(idValue).status=='PRESERVED' && rows.get(idValue).P09_LastDecision__c==null){ids.add(idValue);}}
        if(ids.isEmpty()){return;}
        Map<Id,P09_Decision__c> latest=new Map<Id,P09_Decision__c>();Map<Id,Decimal> revisions=new Map<Id,Decimal>();
        for(P09_Decision__c event:[SELECT Id,Lead__c,OccurredAt__c,EventKey__c,Revision__c FROM P09_Decision__c WHERE Lead__c IN :ids]){
            Decimal revision=event.Revision__c;
            if(revision==null && event.EventKey__c!=null && event.EventKey__c.contains(':')){revision=Decimal.valueOf(event.EventKey__c.substringAfter(':'));}
            if(revision!=null && (!revisions.containsKey(event.Lead__c) || revision>revisions.get(event.Lead__c))){revisions.put(event.Lead__c,revision);latest.put(event.Lead__c,event);}
        }
        List<Lead> patches=new List<Lead>();for(Id idValue:latest.keySet()){P09_Decision__c event=latest.get(idValue);patches.add(new Lead(Id=idValue,P09_LastDecision__c=event.Id,P09_LastDecisionAt__c=event.OccurredAt__c));results.get(idValue).decisionId=event.Id;}
        if(!patches.isEmpty()){writeControlled(patches,rows,silentOptions());assertControl(patches,rows);}
    }

}
