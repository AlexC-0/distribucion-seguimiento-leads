// Inserts only missing fictitious keys. Existing assignments and data are preserved.
P09_Distribution.authorize();
Set<String> keys = new Set<String>{'P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY'};
Set<String> present = new Set<String>();
for (Lead item : [SELECT P09_Key__c FROM Lead WHERE P09_Key__c IN :keys WITH USER_MODE]) { present.add(item.P09_Key__c); }
List<Lead> fresh = new List<Lead>();
for (String key : keys) {
    if (present.contains(key)) { continue; }
    fresh.add(new Lead(LastName=key, Company='P09 FICTICIO', P09_Key__c=key,
        P09_Territory__c=key=='P09-DEMO-B'?'SUR':'NORTE',
        P09_Specialty__c=(key=='P09-DEMO-B'||key=='P09-DEMO-NONE')?'SERVICIOS':'SOFTWARE',
        HasOptedOutOfEmail=true, DoNotCall=true));
}
Database.DMLOptions options = new Database.DMLOptions();
options.emailHeader.triggerUserEmail=false; options.emailHeader.triggerOtherEmail=false;
options.emailHeader.triggerAutoResponseEmail=false; options.optAllOrNone=true;
Database.insert(fresh,options,AccessLevel.USER_MODE);
System.debug(LoggingLevel.INFO,'P09: nuevos registros ficticios = '+fresh.size());
