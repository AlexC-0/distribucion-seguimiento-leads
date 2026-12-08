// Inserts only missing fictitious keys. Existing assignments and data are preserved.
P09_Distribution.authorize();
Set<String> keys = new Set<String>{'P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY'};
Map<String,String> names = new Map<String,String>{
    'P09-DEMO-A'=>'Alba Serrano', 'P09-DEMO-B'=>'Bruno Molina',
    'P09-DEMO-NONE'=>'Clara Vega', 'P09-DEMO-EMPTY'=>'Diego Santos'
};
Set<String> present = new Set<String>();
for (Lead item : [SELECT P09_Key__c FROM Lead WHERE P09_Key__c IN :keys WITH USER_MODE]) { present.add(item.P09_Key__c); }
List<Lead> fresh = new List<Lead>();
for (String key : keys) {
    if (present.contains(key)) { continue; }
    fresh.add(new Lead(LastName=names.get(key), Company='P09 FICTICIO', P09_Key__c=key,
        P09_Territory__c=key=='P09-DEMO-B'?'SUR':'NORTE',
        P09_Specialty__c=(key=='P09-DEMO-B'||key=='P09-DEMO-NONE')?'SERVICIOS':'SOFTWARE'));
}
Database.DMLOptions options = new Database.DMLOptions();
options.emailHeader.triggerUserEmail=false; options.emailHeader.triggerOtherEmail=false;
options.emailHeader.triggerAutoResponseEmail=false; options.optAllOrNone=true;
Database.insert(fresh,options,AccessLevel.USER_MODE);
System.debug(LoggingLevel.INFO,'Nuevos leads ficticios = '+fresh.size());
