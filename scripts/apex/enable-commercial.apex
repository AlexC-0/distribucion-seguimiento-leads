// Set the explicitly selected P09 identity locally. Never infer it from the current user.
Id commercialId = null;
System.assertNotEquals(null,commercialId,'Indique una identidad P09 activa y comprobada.');
P09_Commercial__c setting=new P09_Commercial__c(User__c=commercialId,UserKey__c=String.valueOf(commercialId),Enabled__c=true);
upsert setting UserKey__c;
