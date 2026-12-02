public with sharing class P09_FollowupAction {
    @InvocableMethod(label='Registrar seguimiento P09' description='Registra una Task completada y la siguiente fecha de actuación.')
    public static List<P09_Distribution.Receipt> execute(List<P09_Distribution.FollowupRequest> requests){return P09_Distribution.followup(requests);}
}
