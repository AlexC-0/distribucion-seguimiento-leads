public with sharing class P09_ReviewBatch implements Database.Batchable<SObject> {
 public Database.QueryLocator start(Database.BatchableContext context){P09_Distribution.automationPermission();return Database.getQueryLocator('SELECT Id FROM Lead WHERE P09_Key__c LIKE \'P09-%\' AND P09_Active__c=true WITH USER_MODE');}
 public void execute(Database.BatchableContext context,List<SObject> scope){List<Id> ids=new List<Id>();for(SObject item:scope){ids.add(item.Id);}if(!ids.isEmpty()){P09_Distribution.scheduledReview(ids,context);}}
 public void finish(Database.BatchableContext context){}
} 
