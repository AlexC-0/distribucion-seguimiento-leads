@IsTest
public class P09_DistributionTest {
    public static void identities() {
        System.runAs(new User(Id=UserInfo.getUserId())) {
        List<Profile> profiles = [SELECT Id FROM Profile WHERE Name IN ('Minimum Access - Salesforce','Acceso mínimo: Salesforce') AND UserLicense.Name = 'Salesforce'];
        System.assert(!profiles.isEmpty(), 'Se necesita el perfil mínimo Salesforce para pruebas restringidas.');
        Id observerProfile=[SELECT Id FROM Profile WHERE Name IN ('System Administrator','Administrador del sistema') AND UserLicense.Name='Salesforce' LIMIT 1].Id;
        Map<String,String> names = new Map<String,String>{'op'=>'Operación de prueba','admin'=>'Administración de prueba','recv'=>'Comercial de prueba','disabled'=>'Comercial no habilitado','inactive'=>'Comercial inactivo','denied'=>'Usuario sin permisos','observe'=>'Observación de prueba'};
        List<User> people = new List<User>();
        for (String role : new List<String>{'op','admin','recv','disabled','inactive','denied','observe'}) {
            people.add(new User(Alias=('p09'+role).left(8), LastName=names.get(role),
                Email='p09-'+role+'@example.invalid', Username='p09-'+role+'-'+EncodingUtil.convertToHex(Crypto.generateAesKey(128))+'@example.invalid',
                TimeZoneSidKey='Europe/Madrid', LocaleSidKey='es_ES', EmailEncodingKey='UTF-8', LanguageLocaleKey='es',
                ProfileId=role=='observe'?observerProfile:profiles[0].Id, IsActive=role != 'inactive'));
        }
        insert people;
        Map<String, Id> permissionSets = new Map<String, Id>();
        for (PermissionSet permission : [SELECT Id, Name FROM PermissionSet WHERE Name IN ('P09_Operator','P09_Administrator','P09_Receiver')]) { permissionSets.put(permission.Name, permission.Id); }
        List<PermissionSetAssignment> grants = new List<PermissionSetAssignment>();
        for (User person : people) {
            String role = person.Alias == 'p09denie' ? 'denied' : (person.Alias == 'p09obser' ? 'observe' : (person.Alias == 'p09disab' ? 'disabled' : (person.Alias == 'p09inact' ? 'inactive' : person.Alias.substring(3))));
            String permission = role == 'op' ? 'P09_Operator' : (role == 'admin' ? 'P09_Administrator' : (role == 'denied' || role == 'observe' ? null : 'P09_Receiver'));
            if (permission != null) { grants.add(new PermissionSetAssignment(AssigneeId=person.Id, PermissionSetId=permissionSets.get(permission))); }
        }
        insert grants;
        List<GroupMember> memberships = new List<GroupMember>();
        for (Group queue : [SELECT Id FROM Group WHERE Type='Queue' AND DeveloperName IN ('P09_Team_A','P09_Team_B','P09_Incidents')]) {
            for (User person : people) { if (person.Alias != 'p09denie' && person.Alias != 'p09obser') { memberships.add(new GroupMember(GroupId=queue.Id, UserOrGroupId=person.Id)); } }
        }
        insert memberships;
        Group operational=new Group(Name='Acceso operativo de prueba',DeveloperName='P09_TestOperationalAccess',Type='Regular');insert operational;
        List<GroupMember> operationalMembers=new List<GroupMember>();for(User person:people){if(person.Alias=='p09op' || person.Alias=='p09admin'){operationalMembers.add(new GroupMember(GroupId=operational.Id,UserOrGroupId=person.Id));}}insert operationalMembers;
    }
        }
    public static User person(String role) { String userAlias=('p09'+role).left(8);return [SELECT Id, IsActive FROM User WHERE Alias = :userAlias LIMIT 1]; }
    private static Id observerId;
    private static Id operationalGroupId;
    private static Boolean needsOperationalShares;
    // Fixture preparation only: business calls keep their minimum-access actor.
    public static void shareOperational(Set<Id> ids) {
        if(observerId==null){observerId=person('observe').Id;}
        System.runAs(new User(Id=observerId)){
            if(needsOperationalShares==null){String model=[SELECT InternalSharingModel FROM EntityDefinition WHERE QualifiedApiName='Lead'].InternalSharingModel;needsOperationalShares=model!='ReadWriteTransfer' && model!='ReadWrite' && model!='FullAccess';}
            if(!needsOperationalShares){return;}
            if(operationalGroupId==null){operationalGroupId=[SELECT Id FROM Group WHERE DeveloperName='P09_TestOperationalAccess' LIMIT 1].Id;}
            Set<Id> present=new Set<Id>();for(LeadShare existing:[SELECT LeadId FROM LeadShare WHERE LeadId IN :ids AND UserOrGroupId=:operationalGroupId]){present.add(existing.LeadId);}
            List<LeadShare> shares=new List<LeadShare>();for(Id idValue:ids){if(!present.contains(idValue)){shares.add(new LeadShare(LeadId=idValue,UserOrGroupId=operationalGroupId,LeadAccessLevel='Edit',RowCause=Schema.LeadShare.RowCause.Manual));}}
            insert shares;
        }
    }
    public static void availability() {
        System.runAs(person('admin')) {
            List<P09_Commercial__c> settings = new List<P09_Commercial__c>();
            for (String role : new List<String>{'recv','disabled','inactive'}) {
                Id userId = person(role).Id;
                settings.add(new P09_Commercial__c(User__c=userId, UserKey__c=String.valueOf(userId), Enabled__c=role != 'disabled'));
            }
            insert settings;
        }
    }
    public class Routes implements P09_Distribution.RouteFixture {
        public void route(List<Lead> patches, Map<Id, Lead> original, Map<Id, Group> queues) {
            Map<String, Id> byName = new Map<String, Id>();
            for (Group queue : queues.values()) { byName.put(queue.DeveloperName, queue.Id); }
            for (Lead patch : patches) {
                Lead prior = original.get(patch.Id);
                String queueName = prior.P09_Territory__c == 'NORTE' && prior.P09_Specialty__c == 'SOFTWARE' ? 'P09_Team_A' :
                    (prior.P09_Territory__c == 'SUR' && prior.P09_Specialty__c == 'SERVICIOS' ? 'P09_Team_B' : 'P09_Incidents');
                patch.OwnerId = byName.get(queueName);
            }
        }
    }
    private class MustNotRoute implements P09_Distribution.RouteFixture {
        public void route(List<Lead> patches, Map<Id, Lead> original, Map<Id, Group> queues) { System.assert(false, 'No se debe reevaluar una asignación existente.'); }
    }
    public static Lead lead(String key, String territory, String specialty) {
        Lead result = new Lead(LastName='Muestra comercial', Company='P09 FICTICIO', P09_Key__c='P09-TEST-'+key,
            P09_Territory__c=territory, P09_Specialty__c=specialty, HasOptedOutOfEmail=true, DoNotCall=true);
        insert result; return result;
    }
    private static Lead state(Id leadId) {
        return [SELECT OwnerId, P09_Situation__c, P09_Incident__c, P09_Candidate__c, P09_AssignedAt__c,
            P09_AcceptedAt__c, P09_Reason__c, P09_DataChanged__c, P09_Revision__c FROM Lead WHERE Id=:leadId];
    }
    @TestSetup static void setup() { identities(); }
    @IsTest static void routesAndRepeat() {
        availability(); P09_Distribution.routeFixture = new Routes();
        System.runAs(person('op')) {
            Lead a=lead('A','NORTE','SOFTWARE'), b=lead('B','SUR','SERVICIOS'), none=lead('NONE','SUR','SOFTWARE');
            Test.startTest(); P09_Distribution.process(new List<Id>{a.Id,b.Id,none.Id}); Test.stopTest();
            System.assertEquals('QUEUED',state(a.Id).P09_Situation__c);
            System.assertEquals('P09_Team_A',state(a.Id).P09_Candidate__c);
            System.assertEquals('P09_Team_B',state(b.Id).P09_Candidate__c);
            System.assertEquals('NO_MATCH',state(none.Id).P09_Incident__c);
            Lead snapshot = state(a.Id);
            P09_Distribution.process(new List<Id>{a.Id,b.Id,none.Id});
            System.assertEquals(snapshot.OwnerId,state(a.Id).OwnerId);
            System.assertEquals(snapshot.P09_AssignedAt__c,state(a.Id).P09_AssignedAt__c);
            System.assertEquals(null,state(a.Id).P09_AcceptedAt__c);
            System.assertEquals(3,[SELECT COUNT() FROM P09_Decision__c]);
            System.assertEquals(0,[SELECT COUNT() FROM Task]);
            for (P09_Decision__c event : [SELECT Lead__c, FinalOwner__c, Actor__c, ConfigVersion__c FROM P09_Decision__c]) {
                System.assertEquals(String.valueOf(state(event.Lead__c).OwnerId),event.FinalOwner__c);
                System.assertEquals(UserInfo.getUserId(),event.Actor__c); System.assertEquals(P09_Policy__mdt.getInstance('Default').Version__c,event.ConfigVersion__c);
            }
        }
    }
    @IsTest static void emptyTeamAndRecovery() {
        availability(); P09_Distribution.routeFixture = new Routes();
        System.runAs(person('admin')) {
            P09_Commercial__c setting=[SELECT Id,Enabled__c FROM P09_Commercial__c WHERE User__c=:person('recv').Id];
            setting.Enabled__c=false; update setting;
        }
        Id leadId;
        System.runAs(person('op')) {
            leadId=lead('EMPTY','NORTE','SOFTWARE').Id;
            P09_Distribution.process(new List<Id>{leadId});
            System.assertEquals('NO_ELIGIBLE',state(leadId).P09_Incident__c);
            System.assertEquals('P09_Team_A',state(leadId).P09_Candidate__c);
            P09_Distribution.process(new List<Id>{leadId});
            System.assertEquals(1,[SELECT COUNT() FROM P09_Decision__c]);
            System.assertEquals([SELECT Id FROM Group WHERE DeveloperName='P09_Incidents' LIMIT 1].Id,state(leadId).OwnerId);
        }
        System.runAs(person('admin')) {
            P09_Commercial__c setting=[SELECT Id FROM P09_Commercial__c WHERE User__c=:person('recv').Id];
            setting.Enabled__c=true; update setting;
        }
        System.runAs(person('op')) {
            P09_Distribution.process(new List<Id>{leadId});
            System.assertEquals('QUEUED',state(leadId).P09_Situation__c);
            System.assertEquals(null,state(leadId).P09_Incident__c);
            System.assertEquals(2,[SELECT COUNT() FROM P09_Decision__c]);
        }
    }
    @IsTest static void preserveAfterConfigurationAndDataChanges() {
        availability(); P09_Distribution.routeFixture=new Routes();
        System.runAs(person('op')) {
            Lead a=lead('CHANGE','NORTE','SOFTWARE'); P09_Distribution.process(new List<Id>{a.Id});
            Lead snapshot=state(a.Id); P09_Distribution.routeFixture=new MustNotRoute();
            P09_Distribution.process(new List<Id>{a.Id});
            update new Lead(Id=a.Id, P09_Territory__c='SUR');
            System.assert(state(a.Id).P09_DataChanged__c);
            P09_Distribution.process(new List<Id>{a.Id});
            System.assertEquals('DATA_CHANGED',state(a.Id).P09_Incident__c);
            System.assertEquals(snapshot.OwnerId,state(a.Id).OwnerId);
            System.assertEquals(snapshot.P09_AssignedAt__c,state(a.Id).P09_AssignedAt__c);
            P09_Distribution.process(new List<Id>{a.Id}); System.assertEquals(2,[SELECT COUNT() FROM P09_Decision__c]);
            update new Lead(Id=a.Id,P09_Territory__c='NORTE'); P09_Distribution.process(new List<Id>{a.Id});
            System.assertEquals(null,state(a.Id).P09_Incident__c);
            System.assertEquals(3,[SELECT COUNT() FROM P09_Decision__c]);
        }
    }
    @IsTest static void bulkMixed200AndAtomicFailure() {
        availability(); P09_Distribution.routeFixture=new Routes();
        System.runAs(person('op')) {
            List<Lead> batch=new List<Lead>();
            for(Integer i=0;i<200;i++) {
                batch.add(new Lead(LastName='Bulk '+i,Company='P09 FICTICIO',P09_Key__c='P09-BULK-'+i,
                    P09_Territory__c=Math.mod(i,3)==0?'NORTE':'SUR', P09_Specialty__c=Math.mod(i,3)==1?'SERVICIOS':'SOFTWARE',HasOptedOutOfEmail=true,DoNotCall=true));
            }
            insert batch; List<Id> ids=new List<Id>(); for(Lead item:batch){ids.add(item.Id);}
            Test.startTest(); P09_Distribution.process(ids); P09_Distribution.process(ids); Test.stopTest();
            System.assertEquals(200,[SELECT COUNT() FROM P09_Decision__c]);
            System.assertEquals(134,[SELECT COUNT() FROM Lead WHERE P09_Situation__c='QUEUED']);
            System.assertEquals(66,[SELECT COUNT() FROM Lead WHERE P09_Incident__c='NO_MATCH']);
            Lead other=new Lead(LastName='Ajeno',Company='OTRO'); insert other;
            Lead fresh=lead('ATOMIC','NORTE','SOFTWARE');
            try { P09_Distribution.process(new List<Id>{fresh.Id,other.Id}); System.assert(false,'Debe rechazar el lote mixto.'); }
            catch(P09_Distribution.P09Exception expected) { System.assert(expected.getMessage().contains('ajeno')); }
            System.assertEquals(null,state(fresh.Id).P09_Situation__c);
            System.assertEquals(200,[SELECT COUNT() FROM P09_Decision__c]);
            System.assertEquals(UserInfo.getUserId(),[SELECT OwnerId FROM Lead WHERE Id=:other.Id].OwnerId);
        }
    }
    @IsTest static void ownerDiscrepancyAndLostEligibility() {
        availability(); P09_Distribution.routeFixture=new Routes();
        System.runAs(person('op')) {
            Lead a=lead('OWNER','NORTE','SOFTWARE'); P09_Distribution.process(new List<Id>{a.Id});
            Lead snapshot=state(a.Id);
            Id otherQueue=[SELECT Id FROM Group WHERE DeveloperName='P09_Team_B' LIMIT 1].Id;
            // An administrative bypass is a fixture, not evidence of a real external channel.
            Datetime accepted=System.now();
            P09_Distribution.expected.put(a.Id,new Map<String,Object>{'OwnerId'=>otherQueue,'P09_AcceptedAt__c'=>accepted});
            update new Lead(Id=a.Id,OwnerId=otherQueue,P09_AcceptedAt__c=accepted);
            P09_Distribution.expected.clear();
            System.assert([SELECT P09_RequiresReview__c FROM Lead WHERE Id=:a.Id].P09_RequiresReview__c);
            P09_Distribution.process(new List<Id>{a.Id});
            System.assertEquals('OWNER_MISMATCH',state(a.Id).P09_Incident__c);
            System.assertEquals(null,state(a.Id).P09_AcceptedAt__c);
            System.assertEquals(otherQueue,state(a.Id).OwnerId);
            System.assertEquals(snapshot.P09_AssignedAt__c,state(a.Id).P09_AssignedAt__c);
        }
    }
    private class UncontrolledRoute implements P09_Distribution.RouteFixture {
        public void route(List<Lead> patches, Map<Id,Lead> original, Map<Id,Group> queues) {
            Id recipient=person('recv').Id;
            for(Lead patch:patches){patch.OwnerId=recipient;}
        }
    }
    @IsTest static void rollsBackAfterOwnershipWrite() {
        availability(); P09_Distribution.routeFixture=new UncontrolledRoute();
        System.runAs(person('op')) {
            Lead a=lead('ROLLBACK','NORTE','SOFTWARE');
            try{P09_Distribution.process(new List<Id>{a.Id});System.assert(false,'Debe rechazar el propietario no previsto.');}
            catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('ajeno'));}
            System.assertEquals(UserInfo.getUserId(),state(a.Id).OwnerId);
            System.assertEquals(null,state(a.Id).P09_Situation__c);
            System.assertEquals(0,[SELECT COUNT() FROM P09_Decision__c]);
        }
    }
    @IsTest static void deployedInactiveRuleOnUpdate() {
        availability(); // No route fixture: this verifies the deployed metadata, not a simulated rule.
        System.runAs(person('op')) {
            Lead a=lead('REAL-A','NORTE','SOFTWARE'), b=lead('REAL-B','SUR','SERVICIOS'), none=lead('REAL-NONE','NORTE','SERVICIOS');
            P09_Distribution.process(new List<Id>{a.Id,b.Id,none.Id});
            System.assertEquals('P09_Team_A',state(a.Id).P09_Candidate__c);
            System.assertEquals('P09_Team_B',state(b.Id).P09_Candidate__c);
            System.assertEquals('NO_MATCH',state(none.Id).P09_Incident__c);
            System.assertEquals(false,[SELECT Active FROM AssignmentRule WHERE Name='P09_Distribution' AND SobjectType='Lead' LIMIT 1].Active);
            Lead unavailable=lead('REAL-EMPTY','NORTE','SOFTWARE');
            System.runAs(person('admin')){P09_Commercial__c setting=[SELECT Id FROM P09_Commercial__c WHERE User__c=:person('recv').Id];setting.Enabled__c=false;update setting;}
            P09_Distribution.process(new List<Id>{unavailable.Id});Lead pending=state(unavailable.Id);
            System.assertEquals('NO_ELIGIBLE',pending.P09_Incident__c);System.assertEquals([SELECT Id FROM Group WHERE DeveloperName='P09_Incidents' LIMIT 1].Id,pending.OwnerId);
            P09_Distribution.process(new List<Id>{unavailable.Id});System.assertEquals(pending.OwnerId,state(unavailable.Id).OwnerId);System.assertEquals(4,[SELECT COUNT() FROM P09_Decision__c]);

        }
    }
    @IsTest static void invalidAndClosed() {
        availability(); P09_Distribution.routeFixture=new Routes();
        System.runAs(person('op')) {
            for (String invalid : new List<String>{null,'ESTE'}) {
                Lead bad=new Lead(LastName='Invalid',Company='P09 FICTICIO',P09_Key__c='P09-INVALID-'+invalid,P09_Territory__c=invalid,P09_Specialty__c='SOFTWARE');
                System.assertEquals(false,Database.insert(bad,false).isSuccess());
            }
            Lead closed=lead('CLOSED','NORTE','SOFTWARE'); update new Lead(Id=closed.Id,P09_Closed__c=true);
            System.assert(P09_Distribution.process(new List<Id>{closed.Id}).get(closed.Id).startsWith('EXCLUDED'));
            System.assertEquals(0,[SELECT COUNT() FROM P09_Decision__c]);
        }
    }
}
