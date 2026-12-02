public with sharing class P09_DistributeAction {
    public class Request {
        @InvocableVariable(required=true label='Lead P09') public Id leadId;
    }
    public class Result {
        @InvocableVariable public String summary;
        public Result(String value) { summary = value; }
    }
    @InvocableMethod(label='Procesar leads P09' description='Distribuye o revisa sin reasignar asignaciones existentes.')
    public static List<Result> execute(List<Request> requests) {
        if (requests == null) { throw new P09_Distribution.P09Exception('P09: indique leads.'); }
        List<Id> ids = new List<Id>();
        for (Request item : requests) { ids.add(item == null ? null : item.leadId); }
        Map<Id, String> summaries = P09_Distribution.process(ids);
        List<Result> results = new List<Result>();
        for (Id leadId : ids) { results.add(new Result(summaries.get(leadId))); }
        return results;
    }
}
