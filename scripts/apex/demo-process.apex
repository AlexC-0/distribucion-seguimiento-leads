List<Id> ids=new List<Id>();
for(Lead item:[SELECT Id FROM Lead WHERE P09_Key__c IN ('P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY') WITH USER_MODE]){ids.add(item.Id);}
Map<Id,String> results=P09_Distribution.process(ids);
System.debug(LoggingLevel.INFO,JSON.serialize(results));
