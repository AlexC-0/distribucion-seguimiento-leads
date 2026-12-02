@IsTest
private class P09_EngagementTest {
    @TestSetup static void setup(){P09_DistributionTest.identities();}
    private static Id queued(String key){
        P09_DistributionTest.availability();P09_Distribution.routeFixture=new P09_DistributionTest.Routes();Id leadId;
        System.runAs(P09_DistributionTest.person('op')){Lead item=P09_DistributionTest.lead(key,'NORTE','SOFTWARE');leadId=item.Id;P09_Distribution.process(new List<Id>{leadId});}
        return leadId;
    }
    private static Lead state(Id leadId){return [SELECT Id,OwnerId,P09_ControlledOwner__c,P09_AcceptanceState__c,P09_AcceptedBy__c,P09_AcceptedAt__c,P09_AcceptanceDue__c,
        P09_NextFollowupAt__c,P09_LastFollowupAt__c,P09_LastTaskId__c,P09_LastResult__c,P09_Revision__c,P09_Closed__c FROM Lead WHERE Id=:leadId];}
    private static P09_Distribution.AcceptRequest acceptRequest(Id leadId){
        Lead item=state(leadId);P09_Distribution.AcceptRequest request=new P09_Distribution.AcceptRequest();request.leadId=leadId;request.expectedOwnerId=item.OwnerId;request.expectedRevision=item.P09_Revision__c;return request;
    }
    private static void acceptLead(Id leadId){P09_Distribution.accept(new List<P09_Distribution.AcceptRequest>{acceptRequest(leadId)});}
    private static P09_Distribution.FollowupRequest followRequest(Id leadId,String key){
        Lead item=state(leadId);P09_Distribution.FollowupRequest request=new P09_Distribution.FollowupRequest();request.leadId=leadId;request.expectedOwnerId=item.OwnerId;request.expectedRevision=item.P09_Revision__c;
        request.requestKey=key;request.actionType='LLAMADA';request.outcome='CONTACTADO';request.nextAt=System.now().addHours(24);request.notes='Actuación ficticia completada.';return request;
    }
    @IsTest static void acceptanceIsAtomicAndRepeatable(){
        Id leadId=queued('ACCEPT');
        System.runAs(P09_DistributionTest.person('recv')){
            System.assert(!Lead.P09_AcceptedAt__c.getDescribe().isUpdateable());
            P09_Distribution.AcceptRequest request=acceptRequest(leadId);Datetime due=state(leadId).P09_AcceptanceDue__c;
            Test.startTest();P09_Distribution.accept(new List<P09_Distribution.AcceptRequest>{request});Lead first=state(leadId);
            P09_Distribution.accept(new List<P09_Distribution.AcceptRequest>{request});Test.stopTest();Lead repeated=state(leadId);
            System.assertEquals(UserInfo.getUserId(),first.OwnerId);System.assertEquals(UserInfo.getUserId(),first.P09_AcceptedBy__c);
            System.assertEquals('ACCEPTED',first.P09_AcceptanceState__c);System.assertEquals(first.P09_AcceptedAt__c, repeated.P09_AcceptedAt__c);
            System.assertEquals(first.P09_AcceptedAt__c.addHours(72),repeated.P09_NextFollowupAt__c);System.assertEquals(due,repeated.P09_AcceptanceDue__c);
            System.assertEquals(1,[SELECT COUNT() FROM P09_Decision__c WHERE Lead__c=:leadId AND Operation__c='ACCEPT']);
            System.assertEquals(1,[SELECT COUNT() FROM P09_Decision__c WHERE Lead__c=:leadId AND Operation__c='DISTRIBUTE']);
            System.assertEquals(0,[SELECT COUNT() FROM Task]);
        }
    }
    @IsTest static void disabledAndStaleAndUnauthorizedAreRejected(){
        Id leadId=queued('DENY');P09_Distribution.AcceptRequest stale=acceptRequest(leadId);stale.expectedRevision+=1;
        System.runAs(P09_DistributionTest.person('recv')){
            try{P09_Distribution.accept(new List<P09_Distribution.AcceptRequest>{stale});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('obsoleta'));}
        }
        System.runAs(P09_DistributionTest.person('admin')){P09_Commercial__c setting=[SELECT Id FROM P09_Commercial__c WHERE User__c=:P09_DistributionTest.person('recv').Id];setting.Enabled__c=false;update setting;}
        System.runAs(P09_DistributionTest.person('recv')){
            try{acceptLead(leadId);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('elegible'));}
        }
        System.runAs(P09_DistributionTest.person('op')){
            try{acceptLead(leadId);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('permiso'));}
        }
        System.assertEquals(null,state(leadId).P09_AcceptedAt__c);System.assertEquals(1,[SELECT COUNT() FROM P09_Decision__c]);
    }
    @IsTest static void anotherOwnerAndObsoleteFollowupAreRejected(){
        Id leadId=queued('CONFLICT');P09_Distribution.AcceptRequest old=acceptRequest(leadId);
        System.runAs(P09_DistributionTest.person('recv')){
            acceptLead(leadId);P09_Distribution.FollowupRequest stale=followRequest(leadId,'stale-request-000001');stale.expectedRevision-=1;
            try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{stale});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('obsoleta'));}
        }
        System.runAs(P09_DistributionTest.person('disabled')){
            try{P09_Distribution.accept(new List<P09_Distribution.AcceptRequest>{old});System.assert(false);}catch(Exception expected){System.assert(expected.getMessage().length()>0);}
        }
        System.assertEquals(P09_DistributionTest.person('recv').Id,state(leadId).OwnerId);System.assertEquals(1,[SELECT COUNT() FROM P09_Decision__c WHERE Operation__c='ACCEPT']);
    }
    @IsTest static void completedTaskReplayAndLegitimateSimilarAction(){
        Id leadId=queued('FOLLOW');
        System.runAs(P09_DistributionTest.person('recv')){
            acceptLead(leadId);P09_Distribution.FollowupRequest request=followRequest(leadId,'request-follow-000001');
            Test.startTest();List<P09_Distribution.Receipt> receipt=P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});Lead first=state(leadId);
            P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});Test.stopTest();
            System.assertEquals(1,[SELECT COUNT() FROM Task]);System.assertEquals(first.P09_NextFollowupAt__c,state(leadId).P09_NextFollowupAt__c);
            System.assertEquals(request.nextAt,first.P09_NextFollowupAt__c);System.assertEquals('CONTACTADO',first.P09_LastResult__c);
            Task task=[SELECT WhoId,OwnerId,CreatedById,IsClosed,P09_Type__c,P09_Result__c,P09_CompletedAt__c FROM Task WHERE Id=:receipt[0].taskId];
            System.assertEquals(leadId,task.WhoId);System.assertEquals(UserInfo.getUserId(),task.OwnerId);System.assertEquals(UserInfo.getUserId(),task.CreatedById);System.assert(task.IsClosed);
            System.assertEquals(first.P09_LastFollowupAt__c,task.P09_CompletedAt__c);
            request.expectedRevision=state(leadId).P09_Revision__c;request.requestKey='request-follow-000002';P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});
            System.assertEquals(2,[SELECT COUNT() FROM Task]);System.assertEquals(2,[SELECT COUNT() FROM P09_Decision__c]);
            request.outcome='SIN_RESPUESTA';try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('conflicto'));}
        }
    }
    @IsTest static void invalidResultsDatesAndNativeTasksDoNotCount(){
        Id leadId=queued('INVALID');
        System.runAs(P09_DistributionTest.person('recv')){
            acceptLead(leadId);Lead first=state(leadId);P09_Distribution.FollowupRequest request=followRequest(leadId,'request-invalid-00001');
            for(String outcome:new List<String>{null,'','INVENTADO'}){
                request.outcome=outcome;try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('resultado'));}
            }
            request.outcome='CONTACTADO';
            for(Datetime invalid:new List<Datetime>{null,System.now().addHours(-1),System.now().addHours(73)}){
                request.nextAt=invalid;try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('fecha'));}
            }
            insert new Task(WhoId=leadId,OwnerId=UserInfo.getUserId(),Subject='Nota externa de prueba',Status=[SELECT ApiName FROM TaskStatus WHERE IsClosed=false LIMIT 1].ApiName);
            System.assertEquals(first.P09_NextFollowupAt__c,state(leadId).P09_NextFollowupAt__c);System.assertEquals(null,state(leadId).P09_LastFollowupAt__c);
            System.assertEquals(false,Database.insert(new Task(WhoId=leadId,Subject='Historial falso',P09_LeadKey__c='P09-TEST-INVALID',P09_RequestKey__c='falso'),false).isSuccess());
            Lead forbidden=new Lead(Id=leadId,P09_NextFollowupAt__c=System.now().addHours(50));System.assertEquals(false,Database.update(forbidden,false).isSuccess());
            try{update as user forbidden;System.assert(false);}catch(DmlException expected){System.assert(expected.getMessage().length()>0);}
        }
    }
    @IsTest static void availabilityDoesNotRemoveExistingManagement(){
        Id leadId=queued('AVAILABLE');System.runAs(P09_DistributionTest.person('recv')){acceptLead(leadId);}
        System.runAs(P09_DistributionTest.person('admin')){P09_Commercial__c setting=[SELECT Id FROM P09_Commercial__c WHERE User__c=:P09_DistributionTest.person('recv').Id];setting.Enabled__c=false;update setting;}
        System.runAs(P09_DistributionTest.person('op')){P09_Distribution.process(new List<Id>{leadId});}
        System.runAs(P09_DistributionTest.person('recv')){
            P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{followRequest(leadId,'disabled-existing-0001')});
            System.assertEquals(1,[SELECT COUNT() FROM Task]);System.assertEquals(UserInfo.getUserId(),state(leadId).OwnerId);
        }
    }
    @IsTest static void closingIsValidAndNewOperationsAreExcluded(){
        Id leadId=queued('CLOSE');
        System.runAs(P09_DistributionTest.person('recv')){
            acceptLead(leadId);P09_Distribution.FollowupRequest request=followRequest(leadId,'closing-request-00001');request.outcome='CERRADO';request.nextAt=null;
            P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});System.assert(state(leadId).P09_Closed__c);System.assertEquals(null,state(leadId).P09_NextFollowupAt__c);
            P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});System.assertEquals(1,[SELECT COUNT() FROM Task]);
            request.requestKey='closing-request-00002';request.expectedRevision=state(leadId).P09_Revision__c;
            try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('cerrado'));}
            try{acceptLead(leadId);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('cerrado'));}
            Task saved=[SELECT Id FROM Task WHERE WhoId=:leadId LIMIT 1];System.assertEquals(false,Database.delete(saved,false).isSuccess());
            System.assertEquals(false,Database.update(new Task(Id=saved.Id,Subject='Alterado'),false).isSuccess());
        }
    }
    @IsTest static void configuredStandardClosureExcludesActiveCircuit(){
        Id leadId=queued('STATUS-CLOSED');
        String closed=P09_Policy__mdt.getInstance('Default').ClosedStatuses__c.split(';')[0];
        String openStatus=[SELECT ApiName FROM LeadStatus WHERE IsDefault=true LIMIT 1].ApiName;
        System.assertEquals(1,[SELECT COUNT() FROM LeadStatus WHERE ApiName=:closed AND IsConverted=false]);
        System.runAs(P09_DistributionTest.person('recv')){
            Datetime past=System.now().addHours(-1);
            P09_Distribution.expected.put(leadId,new Map<String,Object>{'P09_AcceptanceDue__c'=>past});
            update new Lead(Id=leadId,P09_AcceptanceDue__c=past);P09_Distribution.expected.clear();
            System.assertEquals(true,[SELECT P09_AcceptanceOverdue__c FROM Lead WHERE Id=:leadId].P09_AcceptanceOverdue__c);
            update new Lead(Id=leadId,Status=closed);
            System.assertEquals(false,[SELECT P09_AcceptanceOverdue__c FROM Lead WHERE Id=:leadId].P09_AcceptanceOverdue__c);
            System.assertEquals(false,[SELECT P09_Active__c FROM Lead WHERE Id=:leadId].P09_Active__c);
            try{acceptLead(leadId);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('cerrado'));}
        }
        System.runAs(P09_DistributionTest.person('op')){
            System.assert(P09_Distribution.process(new List<Id>{leadId}).get(leadId).startsWith('EXCLUDED'));
        }
        System.runAs(P09_DistributionTest.person('recv')){
            update new Lead(Id=leadId,Status=openStatus);
            System.assertEquals(true,[SELECT P09_Active__c FROM Lead WHERE Id=:leadId].P09_Active__c);
            acceptLead(leadId);
            Datetime past=System.now().addHours(-1);
            P09_Distribution.expected.put(leadId,new Map<String,Object>{'P09_NextFollowupAt__c'=>past});
            update new Lead(Id=leadId,P09_NextFollowupAt__c=past);P09_Distribution.expected.clear();
            System.assertEquals(true,[SELECT P09_FollowupOverdue__c FROM Lead WHERE Id=:leadId].P09_FollowupOverdue__c);
            Lead before=state(leadId);update new Lead(Id=leadId,Status=closed);
            System.assertEquals(false,[SELECT P09_FollowupOverdue__c FROM Lead WHERE Id=:leadId].P09_FollowupOverdue__c);
            try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{followRequest(leadId,'standard-closed-00001')});System.assert(false);}
            catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('cerrado'));}
            System.assertEquals(0,[SELECT COUNT() FROM Task]);
            System.assertEquals(before.P09_NextFollowupAt__c,state(leadId).P09_NextFollowupAt__c);
            System.assertEquals(before.OwnerId,state(leadId).OwnerId);
        }
    }
    @IsTest static void failuresLeaveNoPartialEffects(){
        Id leadId=queued('ROLLBACK2');
        System.runAs(P09_DistributionTest.person('recv')){
            P09_Distribution.engagementFault='AFTER_ACCEPT_WRITE';try{acceptLead(leadId);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('prueba'));}
            System.assertEquals(null,state(leadId).P09_AcceptedAt__c);System.assertEquals(0,[SELECT COUNT() FROM P09_Decision__c WHERE Operation__c='ACCEPT']);
            P09_Distribution.engagementFault=null;acceptLead(leadId);Lead accepted=state(leadId);P09_Distribution.engagementFault='AFTER_TASK_INSERT';
            try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{followRequest(leadId,'rollback-task-000001')});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('prueba'));}
            System.assertEquals(0,[SELECT COUNT() FROM Task]);System.assertEquals(accepted.P09_NextFollowupAt__c,state(leadId).P09_NextFollowupAt__c);System.assertEquals(null,state(leadId).P09_LastFollowupAt__c);
        }
    }
    @IsTest static void nonMemberWithRecordAccessCannotAccept(){
        User outsider=P09_DistributionTest.person('denied');
        System.runAs(new User(Id=UserInfo.getUserId())){
            insert new PermissionSetAssignment(AssigneeId=outsider.Id,PermissionSetId=[SELECT Id FROM PermissionSet WHERE Name='P09_Receiver' LIMIT 1].Id);
        }
        Id leadId=queued('NONMEMBER');
        System.runAs(P09_DistributionTest.person('admin')){insert new P09_Commercial__c(User__c=outsider.Id,UserKey__c=String.valueOf(outsider.Id),Enabled__c=true);}
        UserRecordAccess access=[SELECT RecordId,HasEditAccess FROM UserRecordAccess WHERE UserId=:outsider.Id AND RecordId=:leadId];
        if(!access.HasEditAccess){insert new LeadShare(LeadId=leadId,UserOrGroupId=outsider.Id,LeadAccessLevel='Edit',RowCause=Schema.LeadShare.RowCause.Manual);}
        System.runAs(outsider){
            System.assertEquals(true,[SELECT RecordId,HasEditAccess FROM UserRecordAccess WHERE UserId=:UserInfo.getUserId() AND RecordId=:leadId].HasEditAccess);
            try{acceptLead(leadId);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('elegible'));}
        }
        System.assertEquals(null,state(leadId).P09_AcceptedAt__c);
    }
    @IsTest static void missingFlsIsCheckedByUserMode(){
        User limited=P09_DistributionTest.person('denied');
        System.runAs(new User(Id=UserInfo.getUserId())){
            PermissionSet minimal=new PermissionSet(Name='P09_FlsFixture',Label='P09 FLS fixture');insert minimal;
            insert new ObjectPermissions(ParentId=minimal.Id,SobjectType='Lead',PermissionsRead=true,PermissionsEdit=true);
            insert new SetupEntityAccess(ParentId=minimal.Id,SetupEntityId=[SELECT Id FROM CustomPermission WHERE DeveloperName='P09_Receive' LIMIT 1].Id);
            insert new PermissionSetAssignment(AssigneeId=limited.Id,PermissionSetId=minimal.Id);
        }
        Id leadId=queued('FLS');
        System.runAs(limited){
            System.assert(Lead.SObjectType.getDescribe().isUpdateable());System.assertEquals(false,Lead.P09_Key__c.getDescribe().isAccessible());
            P09_Distribution.AcceptRequest request=new P09_Distribution.AcceptRequest();request.leadId=leadId;request.expectedOwnerId=limited.Id;request.expectedRevision=1;
            try{P09_Distribution.accept(new List<P09_Distribution.AcceptRequest>{request});System.assert(false);}catch(Exception expected){System.assert(expected.getMessage().length()>0);}
        }
        System.assertEquals(null,state(leadId).P09_AcceptedAt__c);
    }
    @IsTest static void taskCrudIsCheckedSeparatelyFromBusinessPermission(){
        User operator=P09_DistributionTest.person('op');
        System.runAs(new User(Id=UserInfo.getUserId())){
            PermissionSet grant=new PermissionSet(Name='P09_FollowupWithoutTasks',Label='P09 business only fixture');insert grant;
            insert new SetupEntityAccess(ParentId=grant.Id,SetupEntityId=[SELECT Id FROM CustomPermission WHERE DeveloperName='P09_Followup' LIMIT 1].Id);
            insert new PermissionSetAssignment(AssigneeId=operator.Id,PermissionSetId=grant.Id);
        }
        Id leadId=queued('TASKCRUD');
        System.runAs(operator){
            System.assert(FeatureManagement.checkPermission('P09_Followup'));System.assert(Lead.SObjectType.getDescribe().isUpdateable());
            System.assert(!Task.SObjectType.getDescribe().isCreateable() || !Task.Description.getDescribe().isCreateable());
            try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{followRequest(leadId,'task-crud-request-0001')});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('Task'));}
        }
        System.assertEquals(0,[SELECT COUNT() FROM Task]);
    }
    @IsTest static void convertedLeadCannotAcceptOrFollowup(){
        Id leadId=queued('CONVERTED');System.runAs(P09_DistributionTest.person('recv')){acceptLead(leadId);}
        Database.LeadConvert conversion=new Database.LeadConvert();conversion.setLeadId(leadId);conversion.setDoNotCreateOpportunity(true);conversion.setSendNotificationEmail(false);
        conversion.setConvertedStatus([SELECT MasterLabel FROM LeadStatus WHERE IsConverted=true LIMIT 1].MasterLabel);conversion.setOwnerId(P09_DistributionTest.person('recv').Id);
        Database.LeadConvertResult converted=Database.convertLead(conversion);System.assert(converted.isSuccess());
        System.runAs(P09_DistributionTest.person('recv')){
            try{acceptLead(leadId);System.assert(false);}catch(Exception expected){System.assert(expected.getMessage().length()>0);}
            P09_Distribution.FollowupRequest request=new P09_Distribution.FollowupRequest();request.leadId=leadId;request.expectedOwnerId=UserInfo.getUserId();request.expectedRevision=2;request.requestKey='converted-request-0001';request.actionType='OTRA';request.outcome='CONTACTADO';request.nextAt=System.now().addHours(1);
            try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{request});System.assert(false);}catch(Exception expected){System.assert(expected.getMessage().length()>0);}
        }
        System.assertEquals(0,[SELECT COUNT() FROM Task]);
    }
    @IsTest static void invocableEntriesPreserveAuthorizationAndSnapshots(){
        Id leadId=queued('ENTRY');
        System.runAs(P09_DistributionTest.person('op')){
            P09_DistributeAction.Request process=new P09_DistributeAction.Request();process.leadId=leadId;
            System.assert(P09_DistributeAction.execute(new List<P09_DistributeAction.Request>{process})[0].summary.startsWith('PRESERVED'));
            try{P09_DistributeAction.execute(null);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('indique'));}
            try{P09_AcceptAction.execute(new List<P09_Distribution.AcceptRequest>{acceptRequest(leadId)});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('permiso'));}
            try{P09_FollowupAction.execute(new List<P09_Distribution.FollowupRequest>{followRequest(leadId,'entry-denied-000001')});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('permiso'));}
        }
        System.runAs(P09_DistributionTest.person('recv')){
            P09_PrepareAction.Request input=new P09_PrepareAction.Request();input.leadId=leadId;
            P09_Distribution.Snapshot snapshot=P09_PrepareAction.execute(new List<P09_PrepareAction.Request>{input})[0];System.assertEquals(32,snapshot.requestKey.length());
            P09_Distribution.AcceptRequest accepting=new P09_Distribution.AcceptRequest();accepting.leadId=leadId;accepting.expectedOwnerId=snapshot.expectedOwnerId;accepting.expectedRevision=snapshot.expectedRevision;
            System.assertEquals('ACCEPTED',P09_AcceptAction.execute(new List<P09_Distribution.AcceptRequest>{accepting})[0].status);
            P09_Distribution.FollowupRequest follow=followRequest(leadId,'entry-follow-000001');System.assertEquals('RECORDED',P09_FollowupAction.execute(new List<P09_Distribution.FollowupRequest>{follow})[0].status);
            try{P09_PrepareAction.execute(null);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('200'));}
        }
        System.assertEquals(1,[SELECT COUNT() FROM Task]);
    }
    @IsTest static void bulk200AcceptanceAndFollowup(){
        P09_DistributionTest.availability();P09_Distribution.routeFixture=new P09_DistributionTest.Routes();List<Id> ids=new List<Id>();
        System.runAs(P09_DistributionTest.person('op')){
            List<Lead> batch=new List<Lead>();for(Integer i=0;i<200;i++){batch.add(new Lead(LastName='Actuación '+i,Company='P09 FICTICIO',P09_Key__c='P09-ENG-BULK-'+i,P09_Territory__c='NORTE',P09_Specialty__c='SOFTWARE'));}insert batch;
            for(Lead item:batch){ids.add(item.Id);}P09_Distribution.process(ids);
        }
        System.runAs(P09_DistributionTest.person('recv')){
            List<P09_Distribution.AcceptRequest> accepting=new List<P09_Distribution.AcceptRequest>();
            for(Lead item:[SELECT Id,OwnerId,P09_Revision__c FROM Lead WHERE Id IN :ids]){P09_Distribution.AcceptRequest request=new P09_Distribution.AcceptRequest();request.leadId=item.Id;request.expectedOwnerId=item.OwnerId;request.expectedRevision=item.P09_Revision__c;accepting.add(request);}
            Test.startTest();List<P09_Distribution.Receipt> accepted=P09_Distribution.accept(accepting);
            List<P09_Distribution.FollowupRequest> followups=new List<P09_Distribution.FollowupRequest>();
            for(P09_Distribution.Receipt item:accepted){P09_Distribution.FollowupRequest request=new P09_Distribution.FollowupRequest();request.leadId=item.leadId;request.expectedOwnerId=UserInfo.getUserId();request.expectedRevision=item.revision;request.requestKey='bulk-request-'+String.valueOf(item.leadId);request.actionType='OTRA';request.outcome='SIN_RESPUESTA';request.nextAt=System.now().addHours(48);followups.add(request);}
            P09_Distribution.followup(followups);P09_Distribution.followup(followups);Test.stopTest();
            System.assertEquals(200,[SELECT COUNT() FROM Task WHERE WhoId IN :ids]);System.assertEquals(200,[SELECT COUNT() FROM P09_Decision__c WHERE Operation__c='ACCEPT']);
            System.assertEquals(200,[SELECT COUNT() FROM Lead WHERE Id IN :ids AND P09_AcceptanceState__c='ACCEPTED' AND P09_LastResult__c='SIN_RESPUESTA']);
        }
    }
}
