public with sharing class P09_DestinationsAction {
 @InvocableMethod(label='Consultar comerciales elegibles P09')
 public static List<P09_Distribution.Destinations> execute(List<P09_Distribution.DestinationRequest> requests){return P09_Distribution.destinations(requests);}
}
