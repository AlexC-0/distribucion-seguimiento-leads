// Maintenance affects only the verified P09 daily schedule of this identity.
System.assert(FeatureManagement.checkPermission('P09_Admin'),'Se requiere administración P09.');
P09_Distribution.automationPermission();
System.assertEquals(0,[SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name='P09_ReviewBatch' AND JobType IN ('BatchApex','BatchApexWorker') AND Status NOT IN ('Completed','Failed','Aborted')],'Esperar a que terminen los lotes P09.');
System.assertEquals(0,[SELECT COUNT() FROM CronTrigger WHERE CronJobDetail.Name LIKE 'P09_ReviewProbe_%' AND State NOT IN ('DELETED','COMPLETE','ERROR')],'Esperar la sonda P09 pendiente; no crear ni retirar otra.');
List<CronTrigger> jobs=[SELECT Id,OwnerId,CronExpression,TimeZoneSidKey,State FROM CronTrigger WHERE CronJobDetail.Name='P09_DailyReview' AND State NOT IN ('DELETED','COMPLETE','ERROR')];
System.assert(jobs.size()<=1,'Revisar planificaciones P09 duplicadas.');
if(!jobs.isEmpty()){
    CronTrigger job=jobs[0];
    System.assertEquals(UserInfo.getUserId(),job.OwnerId,'No retirar el trabajo de otra identidad.');
    System.assertEquals('0 0 7 * * ?',job.CronExpression,'No retirar una configuración diferente.');
    System.assertEquals(UserInfo.getTimeZone().getID(),job.TimeZoneSidKey,'No retirar otra zona horaria.');
    System.assertEquals('WAITING',job.State,'Esperar a que el trabajo P09 quede en espera.');
    System.debug('P09: mantenimiento de trabajo propio '+job.Id+' en '+job.TimeZoneSidKey);
    System.abortJob(job.Id);
}
