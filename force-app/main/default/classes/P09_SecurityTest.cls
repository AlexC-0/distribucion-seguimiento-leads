@IsTest
private class P09_SecurityTest {
    @TestSetup static void setup() { P09_DistributionTest.identities(); }
    @IsTest static void deniesDirectProcessingAndHistory() {
        System.runAs(P09_DistributionTest.person('denied')) {
            System.assertEquals(false,Lead.SObjectType.getDescribe().isUpdateable(),'El fixture debe estar realmente restringido.');
            try { P09_Distribution.process(new List<Id>{UserInfo.getUserId()}); System.assert(false,'Debe denegar la invocación directa.'); }
            catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('sin permiso'));}
            System.assertEquals(false,Database.insert(new P09_Decision__c(Result__c='QUEUED'),false).isSuccess());
        }
    }
    @IsTest static void protectsFieldsAndOwner() {
        System.runAs(P09_DistributionTest.person('op')) {
            Lead item=P09_DistributionTest.lead('SECURITY','NORTE','SOFTWARE');
            System.assertEquals(false,Lead.P09_Situation__c.getDescribe().isUpdateable());
            Lead forbidden=new Lead(Id=item.Id,P09_Situation__c='QUEUED');
            try { update as user forbidden; System.assert(false,'USER_MODE debe rechazar FLS.'); }
            catch(DmlException expected){System.assert(expected.getMessage().length()>0);}
            System.assertEquals(false,Database.update(forbidden,false).isSuccess(),'El trigger debe cubrir DML en modo sistema.');
            System.assertEquals(false,Database.update(new Lead(Id=item.Id,OwnerId=P09_DistributionTest.person('recv').Id),false).isSuccess());
            System.assertEquals(false,Database.insert(new P09_Commercial__c(User__c=UserInfo.getUserId(),UserKey__c=UserInfo.getUserId(),Enabled__c=true),false).isSuccess());
        }
    }
    @IsTest static void historyRemainsImmutable() {
        P09_DistributionTest.availability(); P09_Distribution.routeFixture=new P09_DistributionTest.Routes();
        System.runAs(P09_DistributionTest.person('op')) {
            Lead item=P09_DistributionTest.lead('HISTORY','NORTE','SOFTWARE');P09_Distribution.process(new List<Id>{item.Id});
            P09_Decision__c event=[SELECT Id,Reason__c FROM P09_Decision__c WHERE Lead__c=:item.Id LIMIT 1];
            event.Reason__c='Cambio no permitido';System.assertEquals(false,Database.update(event,false).isSuccess());
            System.assertEquals(false,Database.delete(event,false).isSuccess());
            System.assertEquals(1,[SELECT COUNT() FROM P09_Decision__c WHERE Lead__c=:item.Id]);
            try{P09_Distribution.cleanupDemo();System.assert(false,'Limpieza no autorizada.');}
            catch(P09_Distribution.P09Exception expected){System.assert(expected.getMessage().contains('administración'));}
        }
    }
    @IsTest static void deletionAuthorityAndScopedCleanup(){
        P09_DistributionTest.availability();P09_Distribution.routeFixture=new P09_DistributionTest.Routes();Id protectedLead;Id foreignCompany;
        System.runAs(P09_DistributionTest.person('op')){
            protectedLead=P09_DistributionTest.lead('KEEP','NORTE','SOFTWARE').Id;
            System.assertEquals(false,Database.delete(new Lead(Id=protectedLead),false).isSuccess());
            Lead demo=new Lead(LastName='P09-DEMO-A',Company='P09 FICTICIO',P09_Key__c='P09-DEMO-A',P09_Territory__c='NORTE',P09_Specialty__c='SOFTWARE');insert demo;
            P09_Distribution.process(new List<Id>{demo.Id});
            Lead outside=new Lead(LastName='Alba Serrano',Company='OTRA COMPAÑÍA',P09_Key__c='P09-DEMO-B',P09_Territory__c='SUR',P09_Specialty__c='SERVICIOS');insert outside;foreignCompany=outside.Id;
        }
        System.runAs(P09_DistributionTest.person('admin')){
            P09_Commercial__c fixture=[SELECT Id FROM P09_Commercial__c WHERE Enabled__c=false LIMIT 1];delete fixture;
            System.assertEquals(1,P09_Distribution.cleanupDemo());
        }
        System.assertEquals(1,[SELECT COUNT() FROM Lead WHERE Id=:foreignCompany]);System.assertEquals(1,[SELECT COUNT() FROM Lead WHERE Id=:protectedLead]);System.assertEquals(0,[SELECT COUNT() FROM Lead WHERE P09_Key__c='P09-DEMO-A']);System.assertEquals(0,[SELECT COUNT() FROM P09_Decision__c]);
    }
    @IsTest static void eligibilityDisabledAndInactive() {
        P09_DistributionTest.availability();
        Set<Id> queues=new Map<Id,Group>([SELECT Id FROM Group WHERE DeveloperName IN ('P09_Team_A','P09_Team_B')]).keySet();
        Map<Id,Set<Id>> actual=P09_Eligibility.members(queues);
        for(Set<Id> people:actual.values()) {
            System.assert(people.contains(P09_DistributionTest.person('recv').Id));
            System.assert(!people.contains(P09_DistributionTest.person('inactive').Id));
            System.assert(!people.contains(P09_DistributionTest.person('disabled').Id));
            System.assert(!people.contains(P09_DistributionTest.person('op').Id));
        }
    }
}
