public with sharing class P09_ReassignAction {
 @InvocableMethod(label='Reasignar lead P09')
 public static List<P09_Distribution.Receipt> execute(List<P09_Distribution.ReassignRequest> requests){return P09_Distribution.reassign(requests);}
}
