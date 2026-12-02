public with sharing class P09_AcceptAction {
    @InvocableMethod(label='Aceptar lead P09' description='Aceptación expresa por el comercial que ejecuta la acción.')
    public static List<P09_Distribution.Receipt> execute(List<P09_Distribution.AcceptRequest> requests){return P09_Distribution.accept(requests);}
}
