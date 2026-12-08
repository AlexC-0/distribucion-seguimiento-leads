"""Supplementary technical demo using the explicitly authenticated administrator.
It does not replace tests or UI evidence with persistent restricted commercial identities.
"""
import argparse
from datetime import datetime,timezone,timedelta
import json
from pathlib import Path
import tempfile
import uuid
from leads import evidence_dir, query,sf,target,LOCAL,ROOT,records_without_transport
from engagement_race import session,invoke

KEYS=['P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY']
def apex(org,code):
    with tempfile.TemporaryDirectory(prefix='p09-demo-') as folder:
        path=Path(folder)/'operation.apex';path.write_text(code,encoding='utf-8')
        result=sf('apex','run','--target-org',org,'--file',str(path),'--api-version','65.0')
        if not result.get('success') or not result.get('compiled'):
            raise RuntimeError('No se completó el paso administrativo ficticio: '+str(result.get('exceptionMessage')))

def run(org):
    target(org,'process');context=session(org)
    for _ in range(2):
        result=sf('apex','run','--target-org',org,'--file',str(ROOT/'scripts/apex/demo-load.apex'),'--api-version','65.0')
        if not result.get('compiled') or not result.get('success'):raise RuntimeError('La carga de demo no terminó correctamente.')
    def leads():
        return {r['P09_Key__c']:records_without_transport(r) for r in query(org,"SELECT Id,Company,P09_Key__c,OwnerId,P09_Situation__c,P09_Incident__c,P09_Candidate__c,P09_AssignedAt__c,P09_AcceptanceState__c,P09_AcceptedAt__c,P09_AcceptanceDue__c,P09_NextFollowupAt__c,P09_LastTaskId__c,P09_Revision__c FROM Lead WHERE P09_Key__c IN ('P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY')")}
    rows=leads()
    if len(rows)!=4 or any(rows[k]['Company']!='P09 FICTICIO' for k in KEYS):raise RuntimeError('Las cuatro claves deben corresponder a datos ficticios identificados.')
    report={'scope':'Demostración técnica complementaria con administrador; no acredita una interfaz comercial restringida.','loadCountAfterTwoLoads':len(rows)}
    def action(name,body,success=True):
        result=invoke(context,name,body)
        if bool(result.get('isSuccess'))!=success:raise RuntimeError('Resultado inesperado de '+name+': '+json.dumps(result,ensure_ascii=False))
        return result
    def process(key):return action('P09_DistributeAction',{'leadId':rows[key]['Id']})
    def enabled(value):apex(org,"P09_Commercial__c setting=[SELECT Id FROM P09_Commercial__c WHERE User__c=:UserInfo.getUserId() LIMIT 1];setting.Enabled__c="+str(value).lower()+";update setting;")
    enabled(True)
    for key in KEYS[:3]:process(key)
    first=leads();assert first['P09-DEMO-A']['P09_Candidate__c']=='P09_Team_A';assert first['P09-DEMO-B']['P09_Candidate__c']=='P09_Team_B';assert first['P09-DEMO-NONE']['P09_Incident__c']=='NO_MATCH' or first['P09-DEMO-NONE']['P09_AssignedAt__c']
    report['routesAndNoMatch']=first
    if not first['P09-DEMO-EMPTY']['P09_AssignedAt__c']:
        try:
            enabled(False);process('P09-DEMO-EMPTY');pending=leads()['P09-DEMO-EMPTY'];process('P09-DEMO-EMPTY');repeated=leads()['P09-DEMO-EMPTY']
            assert pending['P09_Incident__c']=='NO_ELIGIBLE' and pending['OwnerId']==repeated['OwnerId'] and pending['P09_Revision__c']==repeated['P09_Revision__c']
            report['noEligibleRepeat']={'before':pending,'after':repeated}
        finally:enabled(True)
    else:report['noEligibleRepeat']={'preservedExistingAssignment':True}
    process('P09-DEMO-EMPTY');assert leads()['P09-DEMO-EMPTY']['P09_Situation__c']=='QUEUED'
    process('P09-DEMO-A');assert first['P09-DEMO-A']['P09_AssignedAt__c']==leads()['P09-DEMO-A']['P09_AssignedAt__c']
    current=leads()['P09-DEMO-A'];accept={'leadId':current['Id'],'expectedOwnerId':current['OwnerId'],'expectedRevision':current['P09_Revision__c']}
    action('P09_AcceptAction',accept);accepted=leads()['P09-DEMO-A'];action('P09_AcceptAction',accept);assert accepted==leads()['P09-DEMO-A']
    if not accepted['P09_LastTaskId__c']:
        follow={'leadId':current['Id'],'expectedOwnerId':accepted['OwnerId'],'expectedRevision':accepted['P09_Revision__c'],'requestKey':uuid.uuid4().hex,'actionType':'LLAMADA','outcome':'CONTACTADO',
            'nextAt':(datetime.now(timezone.utc)+timedelta(hours=24)).replace(microsecond=0).isoformat(),'notes':'Demostración ficticia de seguimiento de leads.'}
        action('P09_FollowupAction',follow);completed=leads()['P09-DEMO-A'];action('P09_FollowupAction',follow);assert completed==leads()['P09-DEMO-A']
        changed={**follow,'outcome':'SIN_RESPUESTA'};action('P09_FollowupAction',changed,success=False)
        invalid={**follow,'requestKey':uuid.uuid4().hex,'outcome':''};action('P09_FollowupAction',invalid,success=False)
        tasks=records_without_transport(query(org,"SELECT Id,WhoId,OwnerId,CreatedById,IsClosed,P09_Type__c,P09_Result__c,P09_CompletedAt__c,P09_NextAt__c FROM Task WHERE WhoId='"+current['Id']+"'"));assert len(tasks)==1 and tasks[0]['IsClosed']
    else:
        tasks=records_without_transport(query(org,"SELECT Id,WhoId,OwnerId,CreatedById,IsClosed,P09_Type__c,P09_Result__c,P09_CompletedAt__c,P09_NextAt__c FROM Task WHERE Id='"+accepted['P09_LastTaskId__c']+"'"));completed=accepted
    report.update({'accepted':accepted,'completed':completed,'task':tasks[0],'finalLeads':leads(),'passed':True})
    evidence_dir().mkdir(parents=True,exist_ok=True);(evidence_dir()/'demo-engagement.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    print(json.dumps({'passed':True,'leads':len(rows),'tasksOnA':len(tasks),'evidence':'.local/demo-engagement.json'}))

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--org',required=True);parser.add_argument('--target-config');args=parser.parse_args()
    from leads import select_target_config
    select_target_config(args.target_config);run(args.org)
