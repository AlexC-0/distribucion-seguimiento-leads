public with sharing class P09_DistributeAction {
    public class Request {
        @InvocableVariable(required=true label='Lead P09') public Id leadId;
    }
    public class Result {
        @InvocableVariable public Id leadId;
        @InvocableVariable public String status;
        @InvocableVariable public String summary;
        public Result(Id idValue,String value) { leadId=idValue;summary=value;status=value.substringBefore(':'); }
    }
    @InvocableMethod(label='Procesar leads' description='Distribuye o revisa sin reasignar asignaciones existentes.')
    public static List<Result> execute(List<Request> requests) {
        if (requests == null) { throw new P09_Distribution.P09Exception('Operación de leads: indique leads.'); }
        List<Id> ids = new List<Id>();
        for (Request item : requests) { ids.add(item == null ? null : item.leadId); }
        Map<Id, String> summaries = P09_Distribution.process(ids);
        List<Result> results = new List<Result>();
        for (Id leadId : ids) { results.add(new Result(leadId,summaries.get(leadId))); }
        return results;
    }
}
