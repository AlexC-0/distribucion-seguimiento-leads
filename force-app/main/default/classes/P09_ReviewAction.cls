public with sharing class P09_ReviewAction {
 @InvocableMethod(label='Revisar incidencias P09')
 public static List<P09_Distribution.Receipt> execute(List<P09_DistributeAction.Request> requests){List<Id> ids=new List<Id>();for(P09_DistributeAction.Request request:requests){ids.add(request.leadId);}return P09_Distribution.review(ids);}
}
