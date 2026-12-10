// El mantenimiento solo afecta a la revisión diaria comprobada de este ejecutor.
System.assert(FeatureManagement.checkPermission('P09_Admin'),'Pausar la revisión diaria requiere permiso de administración.');
P09_Distribution.automationPermission();
System.assertEquals(0,[SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name='P09_ReviewBatch' AND JobType IN ('BatchApex','BatchApexWorker') AND Status NOT IN ('Completed','Failed','Aborted')],'Esperar a que terminen los lotes de revisión de leads.');
System.assertEquals(0,[SELECT COUNT() FROM CronTrigger WHERE CronJobDetail.Name LIKE 'P09_ReviewProbe_%' AND State NOT IN ('DELETED','COMPLETE','ERROR')],'Esperar a que termine la sonda de revisión pendiente; no crear ni retirar otra.');
List<CronTrigger> jobs=[SELECT Id,OwnerId,CronExpression,TimeZoneSidKey,State FROM CronTrigger WHERE CronJobDetail.Name='P09_DailyReview' AND State NOT IN ('DELETED','COMPLETE','ERROR')];
System.assert(jobs.size()<=1,'Revisar los trabajos duplicados de revisión diaria.');
if(!jobs.isEmpty()){
    CronTrigger job=jobs[0];
    System.assertEquals(UserInfo.getUserId(),job.OwnerId,'No retirar el trabajo de otra identidad.');
    System.assertEquals('0 0 7 * * ?',job.CronExpression,'No retirar una configuración diferente.');
    System.assertEquals(UserInfo.getTimeZone().getID(),job.TimeZoneSidKey,'No retirar otra zona horaria.');
    System.assertEquals('WAITING',job.State,'Esperar a que el trabajo de revisión diaria quede en espera.');
    System.debug('Mantenimiento del trabajo de revisión diaria '+job.Id+' en '+job.TimeZoneSidKey);
    System.abortJob(job.Id);
}
