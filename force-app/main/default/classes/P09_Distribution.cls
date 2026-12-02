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
        'P09_AcceptedAt__c','P09_LastDecisionKey__c','P09_Revision__c','P09_AcceptanceState__c','P09_AcceptedBy__c','P09_AcceptanceDue__c','P09_LastFollowupAt__c','P09_NextFollowupAt__c','P09_LastTaskId__c','P09_LastResult__c'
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
            throw new P09Exception('P09: sin permiso de procesamiento o edición de Lead.');
        }
        if (!Lead.P09_Territory__c.getDescribe().isAccessible() || !Lead.P09_Specialty__c.getDescribe().isAccessible()) {
            throw new P09Exception('P09: falta acceso de lectura a los criterios.');
        }
    }
    public static Map<Id, String> process(List<Id> requested) {
        authorize();
        if (running) { throw new P09Exception('P09: procesamiento recursivo no permitido.'); }
        if (requested == null || requested.isEmpty() || requested.size() > 200 || requested.contains(null)) {
            throw new P09Exception('P09: indique entre 1 y 200 identificadores de Lead.');
        }
        Set<Id> ids = new Set<Id>(requested);
        if (ids.size() != requested.size()) { throw new P09Exception('P09: identificadores duplicados.'); }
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
            P09_AssignedAt__c, P09_AcceptedAt__c, P09_LastDecisionKey__c, P09_Revision__c, P09_AcceptanceState__c, P09_AcceptedBy__c, P09_AcceptanceDue__c, P09_LastFollowupAt__c, P09_NextFollowupAt__c, P09_LastTaskId__c, P09_LastResult__c
            FROM Lead WHERE Id IN :ids FOR UPDATE];
        List<Lead> visible = [SELECT Id, OwnerId, Status, IsConverted, P09_Closed__c, P09_Key__c, P09_Territory__c, P09_Specialty__c,
            P09_Situation__c, P09_Incident__c, P09_Reason__c, P09_Candidate__c,
            P09_ControlledOwner__c, P09_EvaluatedTerritory__c, P09_EvaluatedSpecialty__c,
            P09_ConfigVersion__c, P09_AssignedAt__c, P09_AcceptedAt__c, P09_LastDecisionKey__c, P09_Revision__c, P09_AcceptanceState__c, P09_AcceptedBy__c, P09_AcceptanceDue__c, P09_LastFollowupAt__c, P09_NextFollowupAt__c, P09_LastTaskId__c, P09_LastResult__c
            FROM Lead WHERE Id IN :ids WITH USER_MODE];
        if (visible.size() != ids.size()) { throw new P09Exception('P09: lead inexistente o sin acceso.'); }
        Set<Id> editable = new Set<Id>();
        for (UserRecordAccess access : [SELECT RecordId, HasEditAccess FROM UserRecordAccess WHERE UserId = :UserInfo.getUserId() AND RecordId IN :ids]) {
            if (!access.HasEditAccess) { throw new P09Exception('P09: falta acceso de edición a un lead.'); }
            editable.add(access.RecordId);
        }
        if (editable.size() != ids.size()) { throw new P09Exception('P09: no se pudo verificar el acceso de edición.'); }
        Map<Id, Group> queues = new Map<Id, Group>([SELECT Id, DeveloperName FROM Group WHERE Type = 'Queue' AND DeveloperName IN ('P09_Team_A','P09_Team_B','P09_Incidents')]);
        Id incidents;
        for (Group queue : queues.values()) { if (queue.DeveloperName == 'P09_Incidents') { incidents = queue.Id; } }
        if (queues.size() != 3 || incidents == null) { throw new P09Exception('P09: faltan las colas de instalación.'); }
        List<AssignmentRule> rules = [SELECT Id, Name FROM AssignmentRule WHERE SobjectType = 'Lead' AND Name = 'P09_Distribution'];
        if (rules.size() != 1 && routeFixture == null) { throw new P09Exception('P09: falta la regla propia de distribución.'); }
        P09_Policy__mdt policy = P09_Policy__mdt.getInstance('Default');
        if (policy == null || String.isBlank(policy.Version__c)) { throw new P09Exception('P09: falta la política versionada.'); }
        Set<String> closedStatuses = new Set<String>();
        if (!String.isBlank(policy.ClosedStatuses__c)) { closedStatuses.addAll(policy.ClosedStatuses__c.split(';')); }
        Map<Id, Lead> original = new Map<Id, Lead>();
        List<Lead> unresolved = new List<Lead>();
        Map<Id, String> summaries = new Map<Id, String>();
        for (Lead lead : locked) {
            original.put(lead.Id, lead.clone(true, false, false, false));
            if (String.isBlank(lead.P09_Key__c)) { throw new P09Exception('P09: el lote contiene un lead ajeno al proyecto.'); }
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
                    if (ownerChanged) { patch.P09_AcceptedAt__c = null; patch.P09_AcceptedBy__c = null; patch.P09_AcceptanceState__c = 'REVIEW'; patch.P09_NextFollowupAt__c = null; }
                } else {
                    summaries.put(lead.Id, 'PRESERVED: asignación existente conservada.');
                    if (String.isBlank(prior.P09_Incident__c)) { continue; }
                    result = 'PRESERVED'; reason = 'Revisión resuelta; asignación conservada.'; patch.P09_Incident__c = null;
                }
            } else {
                if (!queues.containsKey(finalOwner)) { throw new P09Exception('P09: una automatización dejó un propietario ajeno a las colas previstas.'); }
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
                Result__c=result, Reason__c=reason, EventKey__c=String.valueOf(lead.Id) + ':' + String.valueOf(patch.P09_Revision__c)));
            summaries.put(lead.Id, result + ': ' + reason);
        }
        if (!patches.isEmpty()) { writeControlled(patches, original, silentOptions()); }
        Map<Id, Lead> finalRecords = new Map<Id, Lead>([SELECT Id, OwnerId, P09_LastDecisionKey__c, P09_Territory__c, P09_Specialty__c FROM Lead WHERE Id IN :ids]);
        for (Lead actual : finalRecords.values()) {
            Lead prior = original.get(actual.Id);
            if (actual.OwnerId != plannedOwners.get(actual.Id) || actual.P09_Territory__c != prior.P09_Territory__c || actual.P09_Specialty__c != prior.P09_Specialty__c) {
                throw new P09Exception('P09: propietario o criterios alterados por otra automatización; se revierte el lote.');
            }
        }
        for (P09_Decision__c event : events) {
            if (String.valueOf(finalRecords.get(event.Lead__c).OwnerId) != event.FinalOwner__c || finalRecords.get(event.Lead__c).P09_LastDecisionKey__c != signatures.get(event.Lead__c)) {
                throw new P09Exception('P09: discrepancia después de las automatizaciones; se revierte el lote.');
            }
        }
        saveHistory(events);
        return summaries;
    }
    private static void saveHistory(List<P09_Decision__c> events) {
        if (!events.isEmpty()) {
            writingHistory = true;
            try {
                insert events;
                List<Group> supervisors = [SELECT Id FROM Group WHERE DeveloperName = 'P09_Supervisors' AND Type = 'Regular'];
                if (supervisors.size() != 1) { throw new P09Exception('P09: falta el grupo de supervisión.'); }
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
            throw new P09Exception('P09: territorio o especialidad ausente o fuera del dominio.');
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
                if (!result.isSuccess()) { throw new P09Exception('P09: error técnico de escritura: ' + result.getErrors()[0].getStatusCode() + '. ' + result.getErrors()[0].getMessage()); }
            }
        } finally { expected.clear(); routingLeads.clear(); routingQueues.clear(); }
    }
    public static Integer cleanupDemo() {
        if (!FeatureManagement.checkPermission('P09_Admin')) { throw new P09Exception('P09: limpieza reservada a administración.'); }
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
        @InvocableVariable public Id leadId;
        @InvocableVariable public String status;
        @InvocableVariable public String summary;
        @InvocableVariable public Id taskId;
        @InvocableVariable public Datetime acceptedAt;
        @InvocableVariable public Datetime nextDue;
        @InvocableVariable public Decimal revision;
    }
    public class Snapshot {
        @InvocableVariable public Id expectedOwnerId;
        @InvocableVariable public Decimal expectedRevision;
        @InvocableVariable public String requestKey;
        @InvocableVariable public String summary;
    }
    private static Map<String,Task> expectedTasks = new Map<String,Task>();
    private static Set<Id> removableTasks = new Set<Id>();
    @TestVisible private static String engagementFault;
    public static List<String> taskFields() { return new List<String>{'WhoId','WhatId','OwnerId','Subject','Status','Description','ActivityDate','IsReminderSet',
        'P09_LeadKey__c','P09_RequestKey__c','P09_PayloadHash__c','P09_Type__c','P09_Result__c','P09_CompletedAt__c','P09_NextAt__c','P09_PolicyVersion__c'}; }
    public static Boolean permitsTaskInsert(Task item) { return taskInsertMismatch(item)==null; }
    public static String taskInsertMismatch(Task item){
        Task wanted=expectedTasks.get(item.P09_RequestKey__c);
        if(wanted==null){return 'NO_REQUEST';}
        for(String field:taskFields()){if(item.get(field)!=wanted.get(field)){return field;}}
        return null;
    }
    public static Boolean permitsTaskDelete(Id taskId) { return removableTasks.contains(taskId); }
    private static Integer policyHours(Decimal hours) {
        if(hours==null || hours<=0 || hours>8760 || hours!=hours.setScale(0)) {throw new P09Exception('P09: el plazo configurado debe ser un número entero positivo de horas.');}
        return hours.intValue();
    }
    private static Datetime nowSecond(){return secondPrecision(System.now());}
    private static Datetime secondPrecision(Datetime value){return value==null?null:Datetime.valueOfGmt(value.formatGmt('yyyy-MM-dd HH:mm:ss'));}
    private static Decimal revisionOf(Lead item) { return item.P09_Revision__c==null?0:item.P09_Revision__c; }
    private static String digest(String value) {return EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256',Blob.valueOf(value)));}
    private static void commercialPermission(String permission, Boolean tasks) {
        if(!FeatureManagement.checkPermission(permission) || !Lead.SObjectType.getDescribe().isAccessible() || !Lead.SObjectType.getDescribe().isUpdateable()) {
            throw new P09Exception('P09: sin permiso de negocio o acceso de lectura/edición a Lead.');
        }
        List<User> actors=[SELECT Id FROM User WHERE Id=:UserInfo.getUserId() AND IsActive=true AND UserType='Standard' AND Profile.UserLicense.Name='Salesforce'];
        if(actors.isEmpty()){throw new P09Exception('P09: la identidad no está activa o su licencia no es compatible.');}
        if(tasks && (!Task.SObjectType.getDescribe().isCreateable() || !Task.SObjectType.getDescribe().isAccessible() || !Task.Description.getDescribe().isCreateable())) {
            throw new P09Exception('P09: faltan permisos efectivos de creación/lectura de Task o de sus observaciones.');
        }
        if(tasks){
            Map<String,Schema.SObjectField> fields=Task.SObjectType.getDescribe().fields.getMap();
            for(String field:new List<String>{'WhoId','Description','P09_LeadKey__c','P09_RequestKey__c','P09_PayloadHash__c','P09_Type__c','P09_Result__c','P09_CompletedAt__c','P09_NextAt__c','P09_PolicyVersion__c'}){
                if(!fields.get(field).getDescribe().isAccessible()){throw new P09Exception('P09: falta acceso de lectura a los campos de seguimiento.');}
            }
        }
    }
    private static List<Lead> engagementLeads(Set<Id> ids, Boolean lockRows) {
        List<String> fields=new List<String>{'Id','Status','IsConverted','P09_Closed__c','P09_Territory__c','P09_Specialty__c'};
        fields.addAll(protectedFields());
        String queryText='SELECT '+String.join(fields,',')+' FROM Lead WHERE Id IN :ids';
        List<Lead> rows=(List<Lead>)Database.queryWithBinds(queryText+(lockRows?' FOR UPDATE':''),new Map<String,Object>{'ids'=>ids},AccessLevel.SYSTEM_MODE);
        List<Lead> visible=(List<Lead>)Database.queryWithBinds(queryText,new Map<String,Object>{'ids'=>ids},AccessLevel.USER_MODE);
        if(visible.size()!=ids.size()){throw new P09Exception('P09: el lead ya no está disponible o su acceso/propietario cambió. Actualice la pantalla.');}
        Set<Id> editable=new Set<Id>();
        for(UserRecordAccess access:[SELECT RecordId,HasEditAccess FROM UserRecordAccess WHERE UserId=:UserInfo.getUserId() AND RecordId IN :ids]){
            if(access.HasEditAccess){editable.add(access.RecordId);}
        }
        if(editable.size()!=ids.size()){throw new P09Exception('P09: falta acceso de edición a un lead.');}
        return rows;
    }
    private static void checkBatch(List<Id> ids) {
        if(ids==null || ids.isEmpty() || ids.size()>200 || ids.contains(null) || new Set<Id>(ids).size()!=ids.size()){
            throw new P09Exception('P09: indique entre 1 y 200 leads distintos.');
        }
    }
    private static P09_Policy__mdt engagementPolicy() {
        P09_Policy__mdt policy=P09_Policy__mdt.getInstance('Default');
        if(policy==null || String.isBlank(policy.Version__c)){throw new P09Exception('P09: falta la política versionada.');}
        policyHours(policy.AcceptanceHours__c);policyHours(policy.FollowupHours__c);return policy;
    }
    private static void activeLead(Lead item,P09_Policy__mdt policy) {
        if(String.isBlank(item.P09_Key__c) || !item.P09_Key__c.startsWith('P09-')){throw new P09Exception('P09: lead ajeno al proyecto.');}
        Boolean closedStatus=!String.isBlank(policy.ClosedStatuses__c) && new Set<String>(policy.ClosedStatuses__c.split(';')).contains(item.Status);
        if(item.IsConverted || item.P09_Closed__c || closedStatus){throw new P09Exception('P09: el lead está cerrado o convertido.');}
    }
    private static void currentScreen(Lead item,Id owner,Decimal revision) {
        if(owner==null || revision==null || item.OwnerId!=owner || revisionOf(item)!=revision){
            throw new P09Exception('P09: la pantalla está obsoleta. Actualice el lead y vuelva a intentarlo.');
        }
    }
    private static Receipt receipt(Lead item,String status,String text,Id taskId) {
        Receipt result=new Receipt();result.leadId=item.Id;result.status=status;result.summary=text;result.taskId=taskId;
        result.acceptedAt=item.P09_AcceptedAt__c;result.nextDue=item.P09_NextFollowupAt__c;result.revision=revisionOf(item);return result;
    }
    private static P09Exception recoverable(Exception problem) {
        String message=problem.getMessage();
        if(message!=null && (message.contains('UNABLE_TO_LOCK_ROW') || message.toLowerCase().contains('exclusive access') || message.toLowerCase().contains('unable to lock'))){
            return new P09Exception('P09: otro proceso está trabajando sobre este lead. Actualice y vuelva a intentarlo; no se ha aplicado esta solicitud.');
        }
        return new P09Exception(message);
    }
    public static List<Snapshot> prepare(List<Id> ids) {
        if(!FeatureManagement.checkPermission('P09_Receive') && !FeatureManagement.checkPermission('P09_Followup')){throw new P09Exception('P09: sin permiso comercial.');}
        checkBatch(ids);commercialPermission(FeatureManagement.checkPermission('P09_Receive')?'P09_Receive':'P09_Followup',false);
        Map<Id,Lead> rows=new Map<Id,Lead>(engagementLeads(new Set<Id>(ids),false));List<Snapshot> result=new List<Snapshot>();
        for(Id leadId:ids){
            Lead item=rows.get(leadId);Snapshot snapshot=new Snapshot();snapshot.expectedOwnerId=item.OwnerId;snapshot.expectedRevision=revisionOf(item);
            snapshot.requestKey=EncodingUtil.convertToHex(Crypto.generateAesKey(128));
            snapshot.summary='Lead '+item.P09_Key__c+'. Aceptación: '+(item.P09_AcceptanceState__c==null?'pendiente de distribución':item.P09_AcceptanceState__c)+'. Próximo seguimiento: '+String.valueOf(item.P09_NextFollowupAt__c);
            result.add(snapshot);
        }
        return result;
    }
    public static List<Receipt> accept(List<AcceptRequest> requests) {
        commercialPermission('P09_Receive',false);
        if(running){throw new P09Exception('P09: operación recursiva no permitida.');}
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
                if(item.OwnerId!=actor){throw new P09Exception('P09: otro comercial ya ha aceptado este lead.');}
                results.put(item.Id,receipt(item,'PRESERVED','La aceptación ya estaba completada. Se conservan las fechas y el vencimiento.',null));continue;
            }
            currentScreen(item,request.expectedOwnerId,request.expectedRevision);
            if(!teams.containsKey(item.OwnerId) || item.P09_Situation__c!='QUEUED' || item.P09_AssignedAt__c==null || item.P09_ControlledOwner__c!=String.valueOf(item.OwnerId) || !String.isBlank(item.P09_Incident__c)){
                throw new P09Exception('P09: el lead no está disponible en una cola P09 o requiere revisión.');
            }
            if(item.P09_Territory__c!=item.P09_EvaluatedTerritory__c || item.P09_Specialty__c!=item.P09_EvaluatedSpecialty__c){throw new P09Exception('P09: los criterios han cambiado y requieren revisión.');}
            if(!eligible.get(item.OwnerId).contains(actor)){throw new P09Exception('P09: no es miembro directo elegible y habilitado de esta cola.');}
            if(item.P09_AcceptedAt__c!=null || item.P09_AcceptedBy__c!=null){throw new P09Exception('P09: existe una aceptación incompatible; se requiere revisión.');}
            Lead patch=new Lead(Id=item.Id,OwnerId=actor,P09_ControlledOwner__c=String.valueOf(actor),P09_AcceptanceState__c='ACCEPTED',
                P09_AcceptedBy__c=actor,P09_AcceptedAt__c=nowValue,P09_NextFollowupAt__c=nowValue.addHours(policyHours(policy.FollowupHours__c)),P09_Revision__c=revisionOf(item)+1);
            if(item.P09_AcceptanceDue__c==null){patch.P09_AcceptanceDue__c=item.P09_AssignedAt__c.addHours(policyHours(policy.AcceptanceHours__c));}
            patch.P09_LastDecisionKey__c=digest('ACCEPT|'+String.valueOf(item.Id)+'|'+String.valueOf(actor)+'|'+String.valueOf(patch.P09_Revision__c));
            patches.add(patch);
            events.add(new P09_Decision__c(Lead__c=item.Id,Operation__c='ACCEPT',OccurredAt__c=nowValue,Actor__c=actor,Criterion__c='ACEPTACION_EXPRESA',
                Values__c=item.P09_Territory__c+'|'+item.P09_Specialty__c,ConfigVersion__c=policy.Version__c,Candidate__c=item.P09_Candidate__c,
                PreviousOwner__c=String.valueOf(item.OwnerId),FinalOwner__c=String.valueOf(actor),Result__c='ACCEPTED',Reason__c='Aceptación expresa por el comercial elegible.',
                EventKey__c=String.valueOf(item.Id)+':'+String.valueOf(patch.P09_Revision__c)));
        }
        if(!patches.isEmpty()){
            writeControlled(patches,rows,silentOptions());
            if(engagementFault=='AFTER_ACCEPT_WRITE'){throw new P09Exception('P09: fallo transaccional de prueba.');}
            Map<Id,Lead> finalRows=new Map<Id,Lead>(engagementLeads(new Set<Id>(new Map<Id,Lead>(patches).keySet()),false));
            for(Lead patch:patches){
                Lead actual=finalRows.get(patch.Id);
                if(actual.OwnerId!=actor || actual.P09_ControlledOwner__c!=String.valueOf(actor) || actual.P09_AcceptedBy__c!=actor || actual.P09_AcceptedAt__c!=nowValue || actual.P09_NextFollowupAt__c!=patch.P09_NextFollowupAt__c || revisionOf(actual)!=patch.P09_Revision__c || actual.P09_AcceptanceState__c!='ACCEPTED'){
                    throw new P09Exception('P09: otra automatización alteró la aceptación; se revierte la operación.');
                }
                activeLead(actual,policy);results.put(actual.Id,receipt(actual,'ACCEPTED','Aceptación registrada. Primer seguimiento: '+String.valueOf(actual.P09_NextFollowupAt__c),null));
            }
            saveHistory(events);
        }
        List<Receipt> ordered=new List<Receipt>();for(AcceptRequest request:requests){ordered.add(results.get(request.leadId));}return ordered;
    }
    public static List<Receipt> followup(List<FollowupRequest> requests) {
        commercialPermission('P09_Followup',true);
        if(running){throw new P09Exception('P09: operación recursiva no permitida.');}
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
            if(String.isBlank(request.requestKey) || !Pattern.matches('[A-Za-z0-9_-]{16,80}',request.requestKey)){throw new P09Exception('P09: identificador de solicitud no válido.');}
            if(!new Set<String>{'LLAMADA','REUNION','OTRA'}.contains(request.actionType) || !new Set<String>{'CONTACTADO','SIN_RESPUESTA','CERRADO'}.contains(request.outcome)){throw new P09Exception('P09: tipo y resultado son obligatorios y deben pertenecer a los valores admitidos.');}
            if(request.notes!=null && request.notes.length()>2000){throw new P09Exception('P09: la observación admite hasta 2000 caracteres.');}
            keys.put(request.leadId,digest(String.valueOf(request.leadId)+'|'+String.valueOf(actor)+'|'+request.requestKey));allKeys.add(keys.get(request.leadId));
            fingerprints.put(request.leadId,digest(JSON.serialize(new List<String>{request.actionType,request.outcome,request.nextAt==null?null:String.valueOf(request.nextAt.getTime()),request.notes==null?null:request.notes.trim()})));
        }
        Map<String,Task> previous=new Map<String,Task>();
        for(Task task:[SELECT Id,WhoId,OwnerId,CreatedById,IsClosed,P09_RequestKey__c,P09_PayloadHash__c FROM Task WHERE P09_RequestKey__c IN :allKeys]){previous.put(task.P09_RequestKey__c,task);}
        List<TaskStatus> closedStatuses=[SELECT ApiName FROM TaskStatus WHERE IsClosed=true ORDER BY SortOrder LIMIT 1];
        if(closedStatuses.isEmpty()){throw new P09Exception('P09: falta un estado de Task completado.');}
        List<Task> tasks=new List<Task>();Map<Id,Receipt> results=new Map<Id,Receipt>();Map<Id,FollowupRequest> pending=new Map<Id,FollowupRequest>();
        for(FollowupRequest request:requests){
            Lead item=rows.get(request.leadId);
            if(String.isBlank(item.P09_Key__c) || !item.P09_Key__c.startsWith('P09-')){throw new P09Exception('P09: lead ajeno al proyecto.');}
            if(item.OwnerId!=actor || item.P09_ControlledOwner__c!=String.valueOf(actor) || item.P09_AcceptedBy__c!=actor || item.P09_AcceptedAt__c==null || item.P09_AcceptanceState__c!='ACCEPTED' || item.P09_Incident__c=='OWNER_MISMATCH'){
                throw new P09Exception('P09: solo el propietario con aceptación vigente puede registrar el seguimiento.');
            }
            Task replay=previous.get(keys.get(item.Id));
            if(replay!=null){
                if(replay.WhoId!=item.Id || replay.OwnerId!=actor || replay.CreatedById!=actor || !replay.IsClosed || replay.P09_PayloadHash__c!=fingerprints.get(item.Id)){throw new P09Exception('P09: conflicto de solicitud; la clave ya corresponde a otra actuación.');}
                results.put(item.Id,receipt(item,'PRESERVED','La solicitud ya estaba registrada. Se conserva el vencimiento actual.',replay.Id));continue;
            }
            activeLead(item,policy);currentScreen(item,request.expectedOwnerId,request.expectedRevision);
            Boolean closing=request.outcome=='CERRADO';
            if(closing && request.nextAt!=null){throw new P09Exception('P09: un cierre no admite siguiente fecha.');}
            if(!closing && (request.nextAt==null || request.nextAt<=nowValue || request.nextAt>nowValue.addHours(policyHours(policy.FollowupHours__c)))){throw new P09Exception('P09: la siguiente fecha debe ser futura y no superar el plazo configurado desde esta actuación.');}
            Task task=new Task(WhoId=item.Id,OwnerId=actor,Subject='P09 '+request.actionType+' '+request.outcome,Status=closedStatuses[0].ApiName,
                ActivityDate=Date.today(),IsReminderSet=false,Description='Resultado: '+request.outcome+'\nPróxima fecha: '+String.valueOf(request.nextAt)+'\n'+(request.notes==null?'':request.notes.trim()),
                P09_LeadKey__c=item.P09_Key__c,P09_RequestKey__c=keys.get(item.Id),P09_PayloadHash__c=fingerprints.get(item.Id),P09_Type__c=request.actionType,
                P09_Result__c=request.outcome,P09_CompletedAt__c=nowValue,P09_NextAt__c=request.nextAt,P09_PolicyVersion__c=policy.Version__c);
            task.Description=task.Description.trim();
            tasks.add(task);pending.put(item.Id,request);expectedTasks.put(task.P09_RequestKey__c,task.clone(false,false,false,false));
        }
        if(!tasks.isEmpty()){
            List<Database.SaveResult> saves=Database.insert(tasks,silentOptions());
            for(Database.SaveResult saved:saves){if(!saved.isSuccess()){throw new P09Exception('P09: no se pudo registrar la actuación: '+saved.getErrors()[0].getStatusCode());}}
            expectedTasks.clear();
            if(engagementFault=='AFTER_TASK_INSERT'){throw new P09Exception('P09: fallo transaccional de prueba.');}
            List<Lead> patches=new List<Lead>();Set<Id> taskIds=new Map<Id,Task>(tasks).keySet();
            Map<Id,Task> effectiveTasks=new Map<Id,Task>([SELECT Id,WhoId,OwnerId,CreatedById,IsClosed,P09_RequestKey__c,P09_PayloadHash__c,P09_CompletedAt__c,P09_NextAt__c FROM Task WHERE Id IN :taskIds WITH USER_MODE]);
            if(effectiveTasks.size()!=tasks.size()){throw new P09Exception('P09: no se pudo consultar la actuación registrada.');}
            for(Task task:tasks){
                Task actual=effectiveTasks.get(task.Id);Id leadId=task.WhoId;FollowupRequest request=pending.get(leadId);
                if(actual.WhoId!=leadId || actual.OwnerId!=actor || actual.CreatedById!=actor || !actual.IsClosed || actual.P09_RequestKey__c!=keys.get(leadId) || actual.P09_PayloadHash__c!=fingerprints.get(leadId) || actual.P09_CompletedAt__c!=nowValue || actual.P09_NextAt__c!=request.nextAt){throw new P09Exception('P09: otra automatización alteró la actuación.');}
                patches.add(new Lead(Id=leadId,P09_LastFollowupAt__c=nowValue,P09_NextFollowupAt__c=request.nextAt,P09_LastTaskId__c=String.valueOf(task.Id),P09_LastResult__c=request.outcome,
                    P09_Closed__c=request.outcome=='CERRADO',P09_Revision__c=revisionOf(rows.get(leadId))+1));
            }
            writeControlled(patches,rows,silentOptions());
            Map<Id,Lead> finalRows=new Map<Id,Lead>(engagementLeads(new Set<Id>(pending.keySet()),false));
            for(Task task:tasks){
                Lead actual=finalRows.get(task.WhoId);FollowupRequest request=pending.get(task.WhoId);
                if(actual.OwnerId!=actor || actual.P09_ControlledOwner__c!=String.valueOf(actor) || actual.P09_AcceptedBy__c!=actor || actual.P09_LastTaskId__c!=String.valueOf(task.Id) || actual.P09_LastFollowupAt__c!=nowValue || actual.P09_NextFollowupAt__c!=request.nextAt || actual.IsConverted || actual.P09_Closed__c!=(request.outcome=='CERRADO')){throw new P09Exception('P09: el propietario o el estado cambió durante el seguimiento.');}
                results.put(actual.Id,receipt(actual,'RECORDED',request.outcome=='CERRADO'?'Actuación completada y cierre registrado.':'Actuación completada. Próximo seguimiento: '+String.valueOf(actual.P09_NextFollowupAt__c),task.Id));
            }
        }
        List<Receipt> ordered=new List<Receipt>();for(FollowupRequest request:requests){ordered.add(results.get(request.leadId));}return ordered;
    }

}
