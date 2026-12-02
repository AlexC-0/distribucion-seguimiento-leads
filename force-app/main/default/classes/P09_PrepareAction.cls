public with sharing class P09_PrepareAction {
    public class Request {@InvocableVariable(required=true) public Id leadId;}
    @InvocableMethod(label='Consultar estado comercial P09')
    public static List<P09_Distribution.Snapshot> execute(List<Request> requests){
        List<Id> ids=new List<Id>();if(requests!=null){for(Request request:requests){ids.add(request==null?null:request.leadId);}}
        return P09_Distribution.prepare(ids);
    }
}
