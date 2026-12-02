public with sharing class P09_PrepareSupervisionAction {
 @InvocableMethod(label='Preparar supervisión P09')
 public static List<P09_Distribution.Snapshot> execute(List<P09_DistributeAction.Request> requests){List<Id> ids=new List<Id>();for(P09_DistributeAction.Request request:requests){ids.add(request.leadId);}return P09_Distribution.prepareSupervision(ids);}
}
