@IsTest
private class P09_SupervisionTest {
 @TestSetup static void setup(){
  P09_DistributionTest.identities();
  System.runAs(new User(Id=UserInfo.getUserId())){
   Id profile=[SELECT Id FROM Profile WHERE Name IN ('Minimum Access - Salesforce','Acceso mínimo: Salesforce') AND UserLicense.Name='Salesforce' LIMIT 1].Id;
   List<User> people=new List<User>();for(String role:new List<String>{'sup','sup2','auto'}){people.add(new User(Alias=('p09'+role),LastName=role=='auto'?'Revisión programada de prueba':(role=='sup'?'Responsable de prueba':'Segundo responsable de prueba'),Email='p09-'+role+'@example.invalid',Username='p09-'+role+'-'+EncodingUtil.convertToHex(Crypto.generateAesKey(128))+'@example.invalid',TimeZoneSidKey='Europe/Madrid',LocaleSidKey='es_ES',EmailEncodingKey='UTF-8',LanguageLocaleKey='es',ProfileId=profile));}insert people;
   Map<String,Id> sets=new Map<String,Id>();for(PermissionSet p:[SELECT Id,Name FROM PermissionSet WHERE Name IN ('P09_Supervisor','P09_Automation','P09_Administrator')]){sets.put(p.Name,p.Id);}
   List<PermissionSetAssignment> grants=new List<PermissionSetAssignment>();for(User person:people){String role=person.Alias.substring(3);grants.add(new PermissionSetAssignment(AssigneeId=person.Id,PermissionSetId=sets.get(role=='auto'?'P09_Automation':'P09_Supervisor')));if(role=='auto'){grants.add(new PermissionSetAssignment(AssigneeId=person.Id,PermissionSetId=sets.get('P09_Administrator')));}}insert grants;
   List<GroupMember> members=new List<GroupMember>();for(Group queueValue:[SELECT Id FROM Group WHERE Type='Queue' AND DeveloperName IN ('P09_Team_A','P09_Team_B','P09_Incidents')]){for(User person:people){members.add(new GroupMember(GroupId=queueValue.Id,UserOrGroupId=person.Id));}}Id operational=[SELECT Id FROM Group WHERE DeveloperName='P09_TestOperationalAccess' LIMIT 1].Id;for(User person:people){members.add(new GroupMember(GroupId=operational,UserOrGroupId=person.Id));}insert members;
  }
 }
 private static Map<String,User> peopleByRole;
 private static User person(String role){if(peopleByRole==null){peopleByRole=new Map<String,User>();for(User person:[SELECT Id,IsActive,Alias FROM User WHERE Alias IN ('p09op','p09admin','p09recv','p09disab','p09inact','p09denie','p09obser','p09sup','p09sup2','p09auto')]){peopleByRole.put(person.Alias,person);}}return peopleByRole.get(('p09'+role).left(8));}

 private static Lead row(Id idValue){List<String> fields=P09_Distribution.protectedFields();return (Lead)Database.query('SELECT Id,Status,P09_Closed__c,P09_Territory__c,P09_Specialty__c,P09_Active__c,P09_AcceptanceOverdue__c,P09_FollowupOverdue__c,P09_OwnerMismatch__c,'+String.join(fields,',')+' FROM Lead WHERE Id=\''+String.escapeSingleQuotes(String.valueOf(idValue))+'\'');}
 private static Id queued(String key){P09_DistributionTest.availability();P09_Distribution.routeFixture=new P09_DistributionTest.Routes();Id result;System.runAs(person('op')){result=P09_DistributionTest.lead(key,'NORTE','SOFTWARE').Id;P09_Distribution.process(new List<Id>{result});}P09_DistributionTest.shareOperational(new Set<Id>{result});return result;}
 private static void control(Id idValue,Map<String,Object> values){P09_Distribution.expected.put(idValue,values);Lead patch=new Lead(Id=idValue);for(String field:values.keySet()){patch.put(field,values.get(field));}update patch;P09_Distribution.expected.clear();P09_DistributionTest.shareOperational(new Set<Id>{idValue});}
 private static P09_Distribution.AcceptRequest acceptRequest(Id idValue){Lead item=row(idValue);P09_Distribution.AcceptRequest r=new P09_Distribution.AcceptRequest();r.leadId=idValue;r.expectedOwnerId=item.OwnerId;r.expectedRevision=item.P09_Revision__c;return r;}
 private static void accept(Id idValue){P09_Distribution.accept(new List<P09_Distribution.AcceptRequest>{acceptRequest(idValue)});P09_DistributionTest.shareOperational(new Set<Id>{idValue});}
 private static P09_Distribution.FollowupRequest follow(Id idValue,String nonce){Lead item=row(idValue);P09_Distribution.FollowupRequest r=new P09_Distribution.FollowupRequest();r.leadId=idValue;r.expectedOwnerId=item.OwnerId;r.expectedRevision=item.P09_Revision__c;r.requestKey=nonce;r.actionType='LLAMADA';r.outcome='CONTACTADO';r.nextAt=System.now().addHours(24);return r;}
 private static P09_Distribution.ReassignRequest request(Id idValue,String team,String nonce){Lead item=row(idValue);P09_Distribution.ReassignRequest r=new P09_Distribution.ReassignRequest();r.leadId=idValue;r.expectedOwnerId=item.OwnerId;r.expectedRevision=item.P09_Revision__c;r.requestKey=nonce;r.destinationTeam=team;r.reason='Regularización ficticia documentada.';return r;}
 private static List<P09_Distribution.Receipt> reassign(List<P09_Distribution.ReassignRequest> requests){List<P09_Distribution.Receipt> result=P09_Distribution.reassign(requests);Set<Id> ids=new Set<Id>();for(P09_Distribution.ReassignRequest input:requests){ids.add(input.leadId);}P09_DistributionTest.shareOperational(ids);return result;}
 private static List<P09_Distribution.Receipt> reassignAction(List<P09_Distribution.ReassignRequest> requests){List<P09_Distribution.Receipt> result=P09_ReassignAction.execute(requests);Set<Id> ids=new Set<Id>();for(P09_Distribution.ReassignRequest input:requests){ids.add(input.leadId);}P09_DistributionTest.shareOperational(ids);return result;}
 private static Integer count(String operation){return [SELECT COUNT() FROM P09_Decision__c WHERE Operation__c=:operation];}
 @IsTest static void acceptanceBoundaryRepeatedReviewAndResolution(){
  Id idValue=queued('F3-BOUNDARY');Datetime due=Datetime.newInstanceGmt(2030,1,1,12,0,0);control(idValue,new Map<String,Object>{'P09_AcceptanceDue__c'=>due});
  System.runAs(person('sup')){
   P09_Distribution.reviewClock=due.addSeconds(-1);P09_Distribution.review(new List<Id>{idValue});System.assertEquals(0,count('REVIEW'));
   P09_Distribution.reviewClock=due;P09_Distribution.review(new List<Id>{idValue});System.assertEquals(0,count('REVIEW'));
   Test.startTest();P09_Distribution.reviewClock=due.addSeconds(1);P09_DistributeAction.Request input=new P09_DistributeAction.Request();input.leadId=idValue;
   P09_PrepareSupervisionAction.execute(new List<P09_DistributeAction.Request>{input});P09_ReviewAction.execute(new List<P09_DistributeAction.Request>{input});Lead first=row(idValue);
   System.assertEquals('ACCEPTANCE_OVERDUE',first.P09_ReviewCauses__c);P09_Distribution.review(new List<Id>{idValue});System.assertEquals(first.P09_Revision__c,row(idValue).P09_Revision__c);System.assertEquals(1,count('REVIEW'));System.assertEquals(due,row(idValue).P09_AcceptanceDue__c);
  }
  System.runAs(person('recv')){accept(idValue);}
  System.runAs(person('sup')){P09_Distribution.reviewClock=System.now();P09_Distribution.review(new List<Id>{idValue});System.assertEquals(null,row(idValue).P09_ReviewCauses__c);System.assertEquals(2,count('REVIEW'));}
  Test.stopTest();
 }
 @IsTest static void followupBoundaryAndEligibilityRemainSeparate(){
  Id idValue=queued('F3-FOLLOW-BOUNDARY');System.runAs(person('recv')){accept(idValue);}Datetime due=Datetime.newInstanceGmt(2030,1,1,12,0,0);control(idValue,new Map<String,Object>{'P09_NextFollowupAt__c'=>due});
  Test.startTest();
  System.runAs(person('sup')){for(Datetime timeValue:new List<Datetime>{due.addSeconds(-1),due}){P09_Distribution.reviewClock=timeValue;P09_Distribution.review(new List<Id>{idValue});System.assertEquals(0,count('REVIEW'));}P09_Distribution.reviewClock=due.addSeconds(1);P09_Distribution.review(new List<Id>{idValue});System.assertEquals('FOLLOWUP_OVERDUE',row(idValue).P09_ReviewCauses__c);}
  System.runAs(person('admin')){P09_Commercial__c setting=[SELECT Id FROM P09_Commercial__c WHERE User__c=:person('recv').Id];setting.Enabled__c=false;update setting;}
  System.runAs(person('sup')){P09_Distribution.review(new List<Id>{idValue});System.assert(row(idValue).P09_ReviewCauses__c.contains('ELIGIBILITY'));System.assert(row(idValue).P09_ReviewCauses__c.contains('FOLLOWUP_OVERDUE'));System.assertEquals(person('recv').Id,row(idValue).OwnerId);}
  System.runAs(person('recv')){P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{follow(idValue,'f3-valid-disabled-0001')});}
  System.assertEquals(1,[SELECT COUNT() FROM Task]);
  Test.stopTest();
 }
 @IsTest static void externalMismatchDoesNotLegitimizeAndRegularizes(){
  Id idValue=queued('F3-MISMATCH');System.runAs(person('recv')){accept(idValue);}Lead previous=row(idValue);Id outsider=person('disabled').Id;
  control(idValue,new Map<String,Object>{'OwnerId'=>outsider});System.runAs(person('op')){update new Lead(Id=idValue,P09_Territory__c='SUR');}
  Test.startTest();
  System.runAs(person('sup')){P09_Distribution.review(new List<Id>{idValue});Lead first=row(idValue);System.assertEquals('OWNER_MISMATCH',first.P09_Incident__c);System.assert(first.P09_ReviewCauses__c.contains('ELIGIBILITY'));System.assert(first.P09_ReviewCauses__c.contains('DATA_CHANGED'));System.assert(first.P09_ExternalMismatch__c);System.assertEquals(null,first.P09_AcceptedAt__c);System.assertEquals(outsider,first.OwnerId);P09_Distribution.review(new List<Id>{idValue});System.assertEquals(1,count('REVIEW'));
   P09_Decision__c event=[SELECT PreviousAcceptedAt__c,Actor__c,Criterion__c FROM P09_Decision__c WHERE Operation__c='REVIEW'];System.assertEquals(previous.P09_AcceptedAt__c,event.PreviousAcceptedAt__c);System.assertEquals(UserInfo.getUserId(),event.Actor__c);System.assertEquals('DETECCION_ACTUAL',event.Criterion__c);
   reassign(new List<P09_Distribution.ReassignRequest>{request(idValue,'P09_Team_B','f3-regularization-001')});System.assertEquals(false,row(idValue).P09_ExternalMismatch__c);System.assertEquals('PENDING',row(idValue).P09_AcceptanceState__c);System.assertEquals(previous.P09_EvaluatedTerritory__c,row(idValue).P09_EvaluatedTerritory__c);
  }
  System.runAs(person('recv')){accept(idValue);}
  Test.stopTest();
 }
 @IsTest static void missingControlIsReportedWithoutInventingDates(){
  Id idValue=queued('F3-MISSING');control(idValue,new Map<String,Object>{'P09_AcceptanceDue__c'=>null,'P09_ControlledOwner__c'=>null});
  System.runAs(person('sup')){P09_Distribution.review(new List<Id>{idValue});System.assert(row(idValue).P09_ReviewCauses__c.contains('MISSING_ACCEPTANCE_DUE'));System.assert(row(idValue).P09_ReviewCauses__c.contains('MISSING_CONTROLLED_OWNER'));System.assertEquals(null,row(idValue).P09_ControlledOwner__c);System.assertEquals(null,row(idValue).P09_AcceptanceDue__c);}
 }
 @IsTest static void queueReassignmentNewActorPreservesTaskAndFoundation(){
  Id idValue=queued('F3-QUEUE');System.runAs(person('recv')){accept(idValue);P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{follow(idValue,'f3-before-reassign-001')});}Lead original=row(idValue);Task oldTask=[SELECT Id,OwnerId,CreatedById,P09_AssignmentKey__c,P09_CompletedAt__c FROM Task LIMIT 1];
  Test.startTest();
  System.runAs(person('sup')){P09_Distribution.ReassignRequest input=request(idValue,'P09_Team_B','f3-queue-reassign-001');reassignAction(new List<P09_Distribution.ReassignRequest>{input});Lead assigned=row(idValue);System.assertEquals('P09_Team_B',assigned.P09_EffectiveTeam__c);System.assertEquals(original.P09_Candidate__c,assigned.P09_Candidate__c);System.assertEquals(original.P09_AssignedAt__c,assigned.P09_AssignedAt__c);System.assertEquals(original.P09_LastFollowupAt__c,assigned.P09_LastFollowupAt__c);System.assertEquals(null,assigned.P09_CurrentFollowupAt__c);System.assertEquals(null,assigned.P09_NextFollowupAt__c);System.assertEquals(null,assigned.P09_AcceptedAt__c);System.assertEquals(assigned.P09_AssignmentAt__c.addHours(24),assigned.P09_AcceptanceDue__c);
   reassign(new List<P09_Distribution.ReassignRequest>{input});System.assertEquals(1,count('REASSIGN'));System.assertEquals(assigned.P09_AcceptanceDue__c,row(idValue).P09_AcceptanceDue__c);
  }
  System.runAs(person('admin')){P09_Commercial__c setting=[SELECT Id FROM P09_Commercial__c WHERE User__c=:person('disabled').Id];setting.Enabled__c=true;update setting;}
  System.runAs(person('disabled')){accept(idValue);System.assertEquals(1,[SELECT COUNT() FROM Task WHERE Id=:oldTask.Id WITH USER_MODE]);P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{follow(idValue,'f3-after-reassign-0001')});}
  Task preserved=[SELECT Id,OwnerId,CreatedById,P09_AssignmentKey__c,P09_CompletedAt__c FROM Task WHERE Id=:oldTask.Id];System.assertEquals(JSON.serialize(oldTask),JSON.serialize(preserved));System.assertEquals(2,[SELECT COUNT() FROM Task]);System.assertEquals(person('disabled').Id,row(idValue).P09_AcceptedBy__c);
  Test.stopTest();
 }
 @IsTest static void directAssignmentRequiresRecipientAcceptance(){
  Id idValue=queued('F3-DIRECT');
  System.runAs(person('sup')){P09_Distribution.ReassignRequest input=request(idValue,'P09_Team_B','f3-direct-reassign-001');input.destinationUserId=person('recv').Id;reassign(new List<P09_Distribution.ReassignRequest>{input});System.assertEquals(person('recv').Id,row(idValue).OwnerId);System.assertEquals(null,row(idValue).P09_AcceptedAt__c);System.assert(!FeatureManagement.checkPermission('P09_Receive'));System.assert(!FeatureManagement.checkPermission('P09_Admin'));try{accept(idValue);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('permiso'));}
   P09_Distribution.DestinationRequest target=new P09_Distribution.DestinationRequest();target.teamName='P09_Team_B';System.assertEquals(1,P09_DestinationsAction.execute(new List<P09_Distribution.DestinationRequest>{target})[0].members.size());}
  P09_Distribution.AcceptRequest inaccessible=acceptRequest(idValue);System.runAs(person('disabled')){try{P09_Distribution.accept(new List<P09_Distribution.AcceptRequest>{inaccessible});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().length()>0);}}
  System.runAs(person('recv')){accept(idValue);System.assertEquals(UserInfo.getUserId(),row(idValue).P09_AcceptedBy__c);}
 }
 @IsTest static void replayReturnsOriginalEvenAfterAnotherAssignment(){
  Id idValue=queued('F3-REPLAY');
  Test.startTest();
  System.runAs(person('sup')){P09_Distribution.ReassignRequest first=request(idValue,'P09_Team_B','f3-first-reassign-0001');P09_Distribution.Receipt saved=reassign(new List<P09_Distribution.ReassignRequest>{first})[0];reassign(new List<P09_Distribution.ReassignRequest>{request(idValue,'P09_Team_A','f3-second-reassign-001')});Lead current=row(idValue);P09_Distribution.Receipt replay=reassign(new List<P09_Distribution.ReassignRequest>{first})[0];System.assertEquals(saved.assignedOwnerId,replay.assignedOwnerId);System.assertEquals(saved.acceptanceDue,replay.acceptanceDue);System.assertEquals(current.OwnerId,row(idValue).OwnerId);System.assertEquals(current.P09_Revision__c,row(idValue).P09_Revision__c);System.assertEquals(2,count('REASSIGN'));first.reason='Otro motivo';try{reassign(new List<P09_Distribution.ReassignRequest>{first});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('conflicto'));}}
  Test.stopTest();
 }
 @IsTest static void rejectsEquivalentInvalidReasonRecipientAndStale(){
  Id idValue=queued('F3-INVALID');
  Test.startTest();
  System.runAs(person('sup')){
   for(String reason:new List<String>{null,'',String.valueOf('x').repeat(256)}){P09_Distribution.ReassignRequest input=request(idValue,'P09_Team_B','f3-invalid-reassign01');input.reason=reason;try{reassign(new List<P09_Distribution.ReassignRequest>{input});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('motivo'));}}
   P09_Distribution.ReassignRequest same=request(idValue,'P09_Team_A','f3-equivalent-000001');try{reassign(new List<P09_Distribution.ReassignRequest>{same});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('equivalente'));}
   for(String team:new List<String>{'OTHER','P09_Incidents'}){P09_Distribution.ReassignRequest bad=request(idValue,team,'f3-invalid-team-00001');try{reassign(new List<P09_Distribution.ReassignRequest>{bad});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('equipo'));}}
   P09_Distribution.ReassignRequest invalid=request(idValue,'P09_Team_B','f3-invalid-user-00001');invalid.destinationUserId=person('disabled').Id;try{reassign(new List<P09_Distribution.ReassignRequest>{invalid});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('elegible'));}
   invalid.destinationUserId=null;invalid.expectedRevision+=1;try{reassign(new List<P09_Distribution.ReassignRequest>{invalid});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('obsoleta'));}System.assertEquals(0,count('REASSIGN'));
   P09_Distribution.ReassignRequest maximum=request(idValue,'P09_Team_B','f3-maximum-reason-001');maximum.reason=String.valueOf('x').repeat(255);reassign(new List<P09_Distribution.ReassignRequest>{maximum});System.assertEquals(255,row(idValue).P09_Reason__c.length());
  }
  Test.stopTest();
 }
 @IsTest static void unauthorizedDirectWritesAndScheduledEntryAreDenied(){
  Id idValue=queued('F3-SECURITY');System.runAs(person('op')){
   System.assertEquals(false,Database.insert(new Lead(LastName='Spoofed',Company='P09 FICTICIO',P09_Key__c='P09-F3-SPOOF',P09_Territory__c='NORTE',P09_Specialty__c='SOFTWARE',P09_ExternalMismatch__c=true),false).isSuccess());
   try{P09_Distribution.review(new List<Id>{idValue});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('permiso'));}
   try{reassign(new List<P09_Distribution.ReassignRequest>{request(idValue,'P09_Team_B','f3-no-permission-0001')});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('permiso'));}
   System.assertEquals(false,Database.update(new Lead(Id=idValue,P09_EffectiveTeam__c='P09_Team_B'),false).isSuccess());
  }
  System.runAs(person('auto')){try{P09_Distribution.scheduledReview(new List<Id>{idValue},null);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('exclusiva'));}try{new P09_ReviewSchedule().execute(null);System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('contexto'));}}
  System.runAs(person('sup')){try{P09_ReviewSchedule.scheduleProbe();System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('administración'));}}
 }
 @IsTest static void failureRollsBackReassignmentAndReview(){
  Id idValue=queued('F3-ROLLBACK');control(idValue,new Map<String,Object>{'P09_AcceptanceDue__c'=>System.now().addHours(-1)});Lead before=row(idValue);
  System.runAs(person('sup')){P09_Distribution.failReassignment=true;try{reassign(new List<P09_Distribution.ReassignRequest>{request(idValue,'P09_Team_B','f3-rollback-reassign1')});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('prueba'));}P09_Distribution.failReassignment=false;System.assertEquals(before.OwnerId,row(idValue).OwnerId);System.assertEquals(before.P09_AcceptanceDue__c,row(idValue).P09_AcceptanceDue__c);System.assertEquals(0,count('REASSIGN'));
   P09_Distribution.failReview=true;try{P09_Distribution.review(new List<Id>{idValue});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('prueba'));}P09_Distribution.failReview=false;System.assertEquals(null,row(idValue).P09_ReviewCauses__c);System.assertEquals(0,count('REVIEW'));}
 }
 @IsTest static void policyChangeDoesNotMoveExistingDeadline(){
  Id idValue=queued('F3-POLICY');Lead before=row(idValue);control(idValue,new Map<String,Object>{'P09_LastDecision__c'=>null,'P09_LastDecisionAt__c'=>null});P09_Distribution.policyFixture=new P09_Policy__mdt(Version__c='TEST_NEXT',AcceptanceHours__c=36,FollowupHours__c=48,ClosedStatuses__c='Closed - Not Converted');
  System.runAs(person('sup')){P09_Distribution.review(new List<Id>{idValue});System.assertEquals(before.P09_AcceptanceDue__c,row(idValue).P09_AcceptanceDue__c);System.assertEquals(before.P09_LastDecision__c,row(idValue).P09_LastDecision__c);System.assertEquals(0,count('REVIEW'));reassign(new List<P09_Distribution.ReassignRequest>{request(idValue,'P09_Team_B','f3-policy-reassign001')});Lead assigned=row(idValue);System.assertEquals(assigned.P09_AssignmentAt__c.addHours(36),assigned.P09_AcceptanceDue__c);}
 }
 @IsTest static void oldFollowupRequestCannotCountInNewAssignment(){
  Id idValue=queued('F3-OLD-REQUEST');P09_Distribution.FollowupRequest old;
  System.runAs(person('recv')){accept(idValue);old=follow(idValue,'f3-old-request-000001');P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{old});}
  Test.startTest();
  System.runAs(person('sup')){P09_Distribution.ReassignRequest input=request(idValue,'P09_Team_B','f3-another-generation');input.destinationUserId=person('recv').Id;reassign(new List<P09_Distribution.ReassignRequest>{input});}
  System.runAs(person('recv')){accept(idValue);try{P09_Distribution.followup(new List<P09_Distribution.FollowupRequest>{old});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('anterior'));}System.assertEquals(null,row(idValue).P09_CurrentFollowupAt__c);System.assertEquals(1,[SELECT COUNT() FROM Task]);}
  Test.stopTest();
 }
 @IsTest static void bulk200ReviewAndReassignmentStayAtomic(){
  P09_DistributionTest.availability();P09_Distribution.routeFixture=new P09_DistributionTest.Routes();List<Id> ids=new List<Id>();
  System.runAs(person('op')){List<Lead> batch=new List<Lead>();for(Integer i=0;i<200;i++){batch.add(new Lead(LastName='Supervisión masiva '+i,Company='P09 FICTICIO',P09_Key__c='P09-F3-BULK-'+i,P09_Territory__c='NORTE',P09_Specialty__c='SOFTWARE'));}insert batch;for(Lead item:batch){ids.add(item.Id);}P09_Distribution.process(ids);}
  List<Lead> late=new List<Lead>();Datetime due=System.now().addHours(-1);for(Id idValue:ids){P09_Distribution.expected.put(idValue,new Map<String,Object>{'P09_AcceptanceDue__c'=>due});late.add(new Lead(Id=idValue,P09_AcceptanceDue__c=due));}update late;P09_Distribution.expected.clear();
  System.runAs(person('sup')){Test.startTest();P09_Distribution.review(ids);P09_Distribution.review(ids);List<P09_Distribution.ReassignRequest> requests=new List<P09_Distribution.ReassignRequest>();for(Lead item:[SELECT Id,OwnerId,P09_Revision__c FROM Lead WHERE Id IN :ids]){P09_Distribution.ReassignRequest input=new P09_Distribution.ReassignRequest();input.leadId=item.Id;input.expectedOwnerId=item.OwnerId;input.expectedRevision=item.P09_Revision__c;input.requestKey='f3-bulk-reassign-0001';input.destinationTeam='P09_Team_B';input.reason='Reasignación masiva ficticia.';requests.add(input);}reassign(requests);reassign(requests);Test.stopTest();System.assertEquals(200,count('REVIEW'));System.assertEquals(200,count('REASSIGN'));System.assertEquals(0,[SELECT COUNT() FROM Task]);}
 }
 @IsTest static void realBatchContextReviewsOnlyOpenP09(){
  Id idValue=queued('F3-BATCH');control(idValue,new Map<String,Object>{'P09_AcceptanceDue__c'=>System.now().addHours(-1)});Lead other=new Lead(LastName='Other',Company='OTHER');insert other;
  System.runAs(person('auto')){Test.startTest();Id job=Database.executeBatch(new P09_ReviewBatch(),200);Test.stopTest();System.assertEquals(0,[SELECT NumberOfErrors FROM AsyncApexJob WHERE Id=:job].NumberOfErrors);}
  System.assertEquals('ACCEPTANCE_OVERDUE',row(idValue).P09_ReviewCauses__c);System.assertEquals(null,[SELECT P09_ReviewCauses__c FROM Lead WHERE Id=:other.Id].P09_ReviewCauses__c);
 }
 @IsTest static void realScheduledContextAndIdempotentInstallation(){
  System.runAs(person('auto')){Test.startTest();Id first=P09_ReviewSchedule.installDaily();System.assertEquals(first,P09_ReviewSchedule.installDaily());Test.stopTest();System.assertEquals(1,[SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name='P09_ReviewBatch']);}
 }

 @IsTest static void closedExcludedFromReviewAndReassignment(){
  Id idValue=queued('F3-CLOSED');System.runAs(person('op')){update new Lead(Id=idValue,P09_Closed__c=true);}
  System.runAs(person('sup')){System.assertEquals('EXCLUDED',P09_Distribution.review(new List<Id>{idValue})[0].status);try{reassign(new List<P09_Distribution.ReassignRequest>{request(idValue,'P09_Team_B','f3-closed-reassign001')});System.assert(false);}catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('cerrado'));}}
 }
 @IsTest static void convertedExcludedFromReassignment(){
  Id idValue=queued('F3-CONVERTED');System.runAs(person('recv')){accept(idValue);}P09_Distribution.ReassignRequest stale=request(idValue,'P09_Team_B','f3-converted-reassign');
  Test.startTest();Database.LeadConvert convertValue=new Database.LeadConvert();convertValue.setLeadId(idValue);convertValue.setDoNotCreateOpportunity(true);convertValue.setSendNotificationEmail(false);convertValue.setConvertedStatus([SELECT MasterLabel FROM LeadStatus WHERE IsConverted=true LIMIT 1].MasterLabel);convertValue.setOwnerId(person('recv').Id);Database.LeadConvertResult result=Database.convertLead(convertValue);System.assert(result.isSuccess(),JSON.serialize(result.getErrors()));
  System.assertEquals(true,[SELECT IsConverted FROM Lead WHERE Id=:idValue].IsConverted);Boolean denied=false;
  System.runAs(person('sup')){try{reassign(new List<P09_Distribution.ReassignRequest>{stale});}catch(P09_Distribution.P09Exception expected){denied=true;}catch(QueryException expected){denied=true;}}Test.stopTest();System.assert(denied,'Una conversión no admite una nueva reasignación.');System.assertEquals(0,count('REASSIGN'));System.assertEquals(person('recv').Id,[SELECT OwnerId FROM Lead WHERE Id=:idValue].OwnerId);
 }
 @IsTest static void supervisionFlsIsCheckedInUserMode(){
  User limited=person('denied');System.runAs(new User(Id=UserInfo.getUserId())){
   PermissionSet minimal=new PermissionSet(Name='P09_SuperviseFlsFixture',Label='Acceso limitado a campos de supervisión');insert minimal;insert new ObjectPermissions(ParentId=minimal.Id,SobjectType='Lead',PermissionsRead=true,PermissionsEdit=true);insert new PermissionSetAssignment(AssigneeId=limited.Id,PermissionSetId=minimal.Id);
  }
  Id idValue=queued('F3-FLS');System.runAs(limited){
   System.assert(Lead.SObjectType.getDescribe().isUpdateable(),'El fixture debe tener edición Lead.');System.assertEquals(false,Lead.P09_Key__c.getDescribe().isAccessible());
   try{P09_Distribution.controlLeads(new Set<Id>{idValue},true,true);System.assert(false,'USER_MODE debe rechazar los campos inaccesibles.');}
   catch(QueryException expected){System.assert(expected.getMessage().length()>0);}
  }System.assertEquals(0,count('REASSIGN'));
 }

}
