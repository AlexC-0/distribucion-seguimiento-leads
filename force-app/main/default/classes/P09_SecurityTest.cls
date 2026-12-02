@IsTest
private class P09_SecurityTest {
    @TestSetup static void setup() { P09_DistributionTest.identities(); }
    @IsTest static void deniesDirectProcessingAndHistory() {
        System.runAs(P09_DistributionTest.person('denied')) {
            System.assertEquals(false,Lead.SObjectType.getDescribe().isUpdateable(),'El fixture debe estar realmente restringido.');
            try { P09_Distribution.process(new List<Id>{UserInfo.getUserId()}); System.assert(false,'Debe denegar la invocación directa.'); }
            catch(P09_Distribution.Failure expected){System.assert(expected.getMessage().contains('sin permiso'));}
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
            catch(P09_Distribution.Failure expected){System.assert(expected.getMessage().contains('administración'));}
        }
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
