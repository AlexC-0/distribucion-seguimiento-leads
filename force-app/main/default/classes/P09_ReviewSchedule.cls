public with sharing class P09_ReviewSchedule implements Schedulable {
 public void execute(SchedulableContext context){
  P09_Distribution.automationPermission();
  if(!System.isScheduled() || context==null){throw new P09_Distribution.P09Exception('Operación de leads: contexto programado obligatorio.');}
  Id triggerId=context.getTriggerId();CronTrigger job=[SELECT OwnerId,CronJobDetail.Name FROM CronTrigger WHERE Id=:triggerId];
  if(job.OwnerId!=UserInfo.getUserId() || (job.CronJobDetail.Name!='P09_DailyReview' && !job.CronJobDetail.Name.startsWith('P09_ReviewProbe_'))){throw new P09_Distribution.P09Exception('Operación de leads: planificación no autorizada.');}
  Database.executeBatch(new P09_ReviewBatch(),200);
 }
 public static Id installDaily(){
  configure();List<CronTrigger> jobs=[SELECT Id,OwnerId,CronExpression,TimeZoneSidKey FROM CronTrigger WHERE CronJobDetail.Name='P09_DailyReview' AND State NOT IN ('DELETED','COMPLETE','ERROR')];
  if(!jobs.isEmpty()){
   if(jobs.size()!=1 || jobs[0].OwnerId!=UserInfo.getUserId() || jobs[0].CronExpression!='0 0 7 * * ?' || jobs[0].TimeZoneSidKey!=UserInfo.getTimeZone().getID()){throw new P09_Distribution.P09Exception('Operación de leads: ya existe una planificación diferente; revisar sin sustituirla.');}return jobs[0].Id;
  }
  return System.schedule('P09_DailyReview','0 0 7 * * ?',new P09_ReviewSchedule());
 }
 public static Id scheduleProbe(){
  configure();Datetime timeValue=System.now().addMinutes(2);
  return System.schedule('P09_ReviewProbe_'+String.valueOf(System.now().getTime()),timeValue.format('s m H d M ? yyyy'),new P09_ReviewSchedule());
 }
 private static void configure(){if(!FeatureManagement.checkPermission('P09_Admin')){throw new P09_Distribution.P09Exception('Operación de leads: configurar planificación requiere administración P09.');}P09_Distribution.automationPermission();}
} 
