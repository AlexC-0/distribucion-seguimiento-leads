public without sharing class P09_Eligibility {
    public static Map<Id, Set<Id>> members(Set<Id> queueIds) {
        Id receiverSet=receiverContract();
        Map<Id, Set<Id>> result = new Map<Id, Set<Id>>();
        Set<Id> users = new Set<Id>();
        List<GroupMember> memberships = [SELECT GroupId, UserOrGroupId FROM GroupMember WHERE GroupId IN :queueIds];
        for (GroupMember membership : memberships) {
            if (membership.UserOrGroupId.getSObjectType() == User.SObjectType) { users.add(membership.UserOrGroupId); }
        }
        Set<Id> enabled = new Set<Id>();
        for (P09_Commercial__c setting : [SELECT User__c FROM P09_Commercial__c WHERE User__c IN :users AND Enabled__c = true]) {
            enabled.add(setting.User__c);
        }
        Set<Id> licensed = new Set<Id>();
        for (User member : [SELECT Id FROM User WHERE Id IN :enabled AND IsActive = true AND UserType = 'Standard' AND Profile.UserLicense.Name = 'Salesforce']) {
            licensed.add(member.Id);
        }
        // A direct, additive assignment guarantees the Lead CRUD/FLS contract.
        // Group-derived assignments and their muting semantics are deliberately excluded.
        Set<Id> permitted = new Set<Id>();
        for (PermissionSetAssignment grant : [SELECT AssigneeId FROM PermissionSetAssignment WHERE AssigneeId IN :licensed AND PermissionSetId = :receiverSet AND PermissionSetGroupId = null AND IsActive = true]) {
            permitted.add(grant.AssigneeId);
        }
        for (Id queueId : queueIds) { result.put(queueId, new Set<Id>()); }
        for (GroupMember membership : memberships) {
            if (permitted.contains(membership.UserOrGroupId)) { result.get(membership.GroupId).add(membership.UserOrGroupId); }
        }
        return result;
    }
    private static Id checkedReceiver;
    private static Id receiverContract(){
        if(checkedReceiver!=null){return checkedReceiver;}
        List<PermissionSet> receiverSets = [SELECT Id, HasActivationRequired FROM PermissionSet WHERE Name = 'P09_Receiver'];
        if (receiverSets.size() != 1 || receiverSets[0].HasActivationRequired) { throw new P09_Distribution.P09Exception('Operación de leads: falta el permiso de recepción.'); }
        Id receiverSet = receiverSets[0].Id;
        List<ObjectPermissions> leadPermissions = [SELECT PermissionsRead, PermissionsEdit FROM ObjectPermissions WHERE ParentId = :receiverSet AND SobjectType = 'Lead'];
        if (leadPermissions.size() != 1 || !leadPermissions[0].PermissionsRead || !leadPermissions[0].PermissionsEdit) {
            throw new P09_Distribution.P09Exception('Operación de leads: contrato de recepción sin lectura o edición de Lead.');
        }
        Set<String> required = new Set<String>{'Lead.P09_Key__c','Lead.P09_Territory__c','Lead.P09_Specialty__c','Lead.P09_Situation__c','Lead.P09_Incident__c','Lead.P09_Reason__c'};
        for (FieldPermissions permission : [SELECT Field FROM FieldPermissions WHERE ParentId = :receiverSet AND SobjectType = 'Lead' AND PermissionsRead = true]) { required.remove(permission.Field); }
        if (!required.isEmpty()) { throw new P09_Distribution.P09Exception('Operación de leads: contrato de recepción sin lectura de campos necesarios.'); }
        List<CustomPermission> markers = [SELECT Id FROM CustomPermission WHERE DeveloperName = 'P09_Receive'];
        if (markers.isEmpty() || [SELECT COUNT() FROM SetupEntityAccess WHERE ParentId = :receiverSet AND SetupEntityId = :markers[0].Id] == 0) {
            throw new P09_Distribution.P09Exception('Operación de leads: contrato de recepción sin habilitación de negocio.');
        }
        checkedReceiver=receiverSet;return checkedReceiver;
    }
}
