// Copiar localmente y seleccionar el comercial expresamente autorizado.
Id commercialId = null;
System.assertNotEquals(null,commercialId,'Indique el usuario comercial activo y comprobado.');
User selected = [SELECT Id,IsActive,UserType,Profile.UserLicense.Name FROM User WHERE Id=:commercialId];
System.assert(selected.IsActive && selected.UserType=='Standard' && selected.Profile.UserLicense.Name=='Salesforce','Se requiere licencia Salesforce compatible con Lead.');
String keyValue=String.valueOf(selected.Id);
List<P09_Commercial__c> existing=[SELECT Id,User__c,Enabled__c FROM P09_Commercial__c WHERE UserKey__c=:keyValue];
if(existing.isEmpty()){
    insert new P09_Commercial__c(User__c=selected.Id,UserKey__c=keyValue,Enabled__c=true);
}else{
    System.assertEquals(selected.Id,existing[0].User__c,'La clave pertenece a otra identidad.');
    System.debug('Habilitación comercial existente conservada, incluida su disponibilidad.');
}
