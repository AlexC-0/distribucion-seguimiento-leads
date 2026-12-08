"""Concurrent requests to native Apex Actions REST endpoints; no development permissions required."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime,timezone,timedelta
import json
from pathlib import Path
import re
from threading import Barrier
import time
import tempfile
import uuid
from leads import query,sf,target,LOCAL,records_without_transport

API='/services/data/v65.0'

def session(org):
    target(org,'process')
    # Salesforce CLI manages authentication; scripts never retrieve or store tokens.
    return {'org':org}

def http(context,path,body=None,headers=None,method='POST'):
    with tempfile.TemporaryDirectory(prefix='p09-http-') as folder:
        args=['api','request','rest',path,'--target-org',context['org'],'--method',method]
        if body is not None:
            request_file=Path(folder)/'request.json';request_file.write_text(json.dumps(body),encoding='utf-8');args+=['--body','@'+str(request_file)]
        request_headers=dict(headers or {})
        if method in {'POST','PATCH'} and ('/sobjects/Lead' in path or '/composite/sobjects' in path):request_headers.setdefault('Sforce-Auto-Assign','FALSE')
        for name,value in request_headers.items():args+=['--header',name+':'+value]
        try:result=sf(*args)
        except RuntimeError as error:return {'isSuccess':False,'errors':[{'message':str(error)}]}
        return result.get('body')

def invoke(context,action,inputs):
    result=http(context,API+'/actions/custom/apex/'+action,{'inputs':[inputs]})
    return result[0] if isinstance(result,list) else result

def state(org,lead_id):
    rows=query(org,"SELECT Id,Company,P09_Key__c,OwnerId,P09_Situation__c,P09_AcceptanceState__c,P09_AcceptedBy__c,P09_AcceptedAt__c,P09_AcceptanceValid__c,P09_RequiresReview__c,P09_NextFollowupAt__c,P09_LastTaskId__c,P09_Revision__c,P09_EffectiveTeam__c,P09_Candidate__c,P09_AssignmentKey__c,P09_AssignmentAt__c,P09_AcceptanceDue__c,P09_CurrentFollowupAt__c FROM Lead WHERE Id='"+lead_id+"'")
    if not rows or rows[0]['Company']!='P09 FICTICIO' or not ((rows[0]['P09_Key__c'] or '').startswith('P09-RACE-') or rows[0]['P09_Key__c'] in {'P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY'}):
        raise RuntimeError('Se requiere un ficticio P09-RACE- o una de las cuatro demos identificadas.')
    return records_without_transport(rows[0])

def response_kind(response):
    if not isinstance(response,dict):return 'INCONCLUSIVE'
    if response.get('isSuccess') is True:
        output=response.get('outputValues')
        if isinstance(output,dict) and isinstance(output.get('leadId'),str) and output.get('status') in {'ACCEPTED','PRESERVED','RECORDED','PROCESSED','QUEUED','PENDING','REVIEW','REASSIGNED','REVIEWED'}:
            return 'SUCCESS'
        return 'INCONCLUSIVE'
    if response.get('isSuccess') is not False:return 'INCONCLUSIVE'
    errors=response.get('errors')
    if not isinstance(errors,list) or not errors:return 'INCONCLUSIVE'
    message=json.dumps(errors,ensure_ascii=False).lower()
    if 'field_custom_validation_exception' in message and 'ownerid' in message:return 'REJECTED_TRANSFER'
    if any(token in message for token in ['unable_to_lock_row','unable to lock','exclusive access','obsoleta','otro proceso','otro comercial','solo el propietario','ya no est']):return 'RECOVERABLE_CONFLICT'
    return 'TECHNICAL_FAILURE'


def evaluate(mode,actors,before,after,new_tasks,new_accepts,outcomes,overlapping):
    kinds=[response_kind(x.get('response')) for x in outcomes]
    success=[k=='SUCCESS' for k in kinds]
    valid_tasks=all(t.get('WhoId')==before['Id'] and t.get('CreatedById')==actors[0] and t.get('OwnerId')==actors[0] and t.get('IsClosed') is True for t in new_tasks)
    def task_receipts():
        return len(new_tasks)==1 and all(not success[i] or outcomes[i]['response']['outputValues'].get('taskId')==new_tasks[0]['Id'] for i in range(len(outcomes)))
    passed=False
    if mode=='accept':
        passed=len(new_accepts)==1 and after.get('P09_AcceptanceValid__c') is True and any(success)
        if passed:
            event=new_accepts[0];winner=actors[success.index(True)]
            passed=after.get('OwnerId')==after.get('P09_AcceptedBy__c')==event.get('Actor__c')==event.get('FinalOwner__c')==winner
            passed=passed and after.get('P09_AcceptedAt__c') is not None and after.get('P09_AcceptedAt__c')==event.get('OccurredAt__c')
            passed=passed and (all(success) if actors[0]==actors[1] else sum(success)==1 and 'RECOVERABLE_CONFLICT' in kinds)
    elif mode=='followup':
        passed=valid_tasks and task_receipts() and (all(success) if actors[0]==actors[1] else sum(success)==1 and 'RECOVERABLE_CONFLICT' in kinds)
    elif mode=='distribution-accept':
        passed=all(success) and len(new_accepts)==1 and after.get('P09_AcceptanceValid__c') is True
    elif mode=='followup-ownerchange':
        passed=kinds==['SUCCESS','REJECTED_TRANSFER'] and len(new_tasks)==1 and valid_tasks
        passed=passed and outcomes[0]['response']['outputValues'].get('taskId')==new_tasks[0]['Id'] and after.get('P09_LastTaskId__c')==new_tasks[0]['Id']
        passed=passed and after.get('OwnerId')==before.get('OwnerId') and after.get('P09_AcceptanceValid__c') is True
        passed=passed and all(after.get(f)==before.get(f) for f in ['P09_AcceptedAt__c','P09_AcceptedBy__c'])
    receipts_match=all(not success[i] or outcomes[i]['response']['outputValues'].get('leadId')==before.get('Id') for i in range(len(outcomes)))
    passed=bool(passed and overlapping and receipts_match)
    outcome='VERIFIED' if passed else ('TECHNICAL_FAILURE' if 'TECHNICAL_FAILURE' in kinds else ('RECOVERABLE_CONFLICT' if 'RECOVERABLE_CONFLICT' in kinds else 'INCONCLUSIVE'))
    return {'passed':passed,'classification':outcome,'responses':kinds}


def run(mode,org_a,org_b,lead_id,observer_org=None):
    contexts=[session(org_a),session(org_b)]
    people=[http(c,'/services/oauth2/userinfo',method='GET') for c in contexts]
    if people[0].get('organization_id')!=people[1].get('organization_id'):
        raise RuntimeError('Las sesiones pertenecen a organizaciones distintas.')
    actors=[p['user_id'] for p in people]
    observer=observer_org or org_a
    session(observer)
    observer_person=http({'org':observer},'/services/oauth2/userinfo',method='GET')
    if observer_person.get('organization_id')!=people[0].get('organization_id'):raise RuntimeError('La observación pertenece a otra organización.')
    if observer_org and observer_person.get('user_id') in actors:raise RuntimeError('La observación explícita requiere otra identidad; no sustituye a los comerciales.')
    before=state(observer,lead_id)
    if mode=='accept':
        for context in contexts:
            visible=http(context,API+'/sobjects/Lead/'+lead_id+'?fields=Id,OwnerId',method='GET')
            if not isinstance(visible,dict) or visible.get('Id')!=lead_id:raise RuntimeError('Ambos actores deben poder consultar el Lead antes de aceptar.')
    if mode in ('accept','distribution-accept') and (before['P09_AcceptedAt__c'] or before['P09_Situation__c']!='QUEUED'):
        raise RuntimeError('La aceptación requiere un lead distribuido todavía sin aceptar.')
    if mode in ('followup','followup-ownerchange') and (before['OwnerId']!=actors[0] or not before['P09_AcceptanceValid__c']):
        raise RuntimeError('La primera sesión debe ser su propietario con aceptación vigente.')
    baseline={'leadId':lead_id,'expectedOwnerId':before['OwnerId'],'expectedRevision':before['P09_Revision__c']}
    follow={**baseline,'requestKey':uuid.uuid4().hex,'actionType':'OTRA','outcome':'CONTACTADO',
        'nextAt':(datetime.now(timezone.utc)+timedelta(hours=24)).replace(microsecond=0).isoformat(),'notes':'Ensayo concurrente de leads ficticios.'}
    operations=[]
    if mode=='accept':operations=[lambda:invoke(contexts[0],'P09_AcceptAction',baseline),lambda:invoke(contexts[1],'P09_AcceptAction',baseline)]
    elif mode=='followup':operations=[lambda:invoke(contexts[0],'P09_FollowupAction',follow),lambda:invoke(contexts[1],'P09_FollowupAction',follow)]
    elif mode=='distribution-accept':operations=[lambda:invoke(contexts[0],'P09_DistributeAction',{'leadId':lead_id}),lambda:invoke(contexts[1],'P09_AcceptAction',baseline)]
    else:
        queue=query(org_b,"SELECT Id FROM Group WHERE Type='Queue' AND DeveloperName='P09_Team_A'")[0]['Id']
        operations=[lambda:invoke(contexts[0],'P09_FollowupAction',follow),lambda:http(contexts[1],API+'/sobjects/Lead/'+lead_id,{'OwnerId':queue},method='PATCH')]
    old_tasks={x['Id'] for x in query(observer,"SELECT Id FROM Task WHERE WhoId='"+lead_id+"'")}
    old_accepts={x['Id'] for x in query(observer,"SELECT Id FROM P09_Decision__c WHERE Lead__c='"+lead_id+"' AND Operation__c='ACCEPT'")}
    barrier=Barrier(2)
    def request(index):
        barrier.wait(timeout=30);start=time.monotonic();response=operations[index]();end=time.monotonic()
        return {'start':start,'end':end,'response':response}
    with ThreadPoolExecutor(max_workers=2) as pool:
        futures=[pool.submit(request,index) for index in range(2)]
        outcomes=[f.result() for f in futures]
    after=state(observer,lead_id)
    tasks=records_without_transport(query(observer,"SELECT Id,OwnerId,CreatedById,WhoId,IsClosed,P09_RequestKey__c,P09_CompletedAt__c FROM Task WHERE WhoId='"+lead_id+"'"))
    accepts=records_without_transport(query(observer,"SELECT Id,Actor__c,FinalOwner__c,OccurredAt__c FROM P09_Decision__c WHERE Lead__c='"+lead_id+"' AND Operation__c='ACCEPT'"))
    new_tasks=[x for x in tasks if x['Id'] not in old_tasks];new_accepts=[x for x in accepts if x['Id'] not in old_accepts]
    overlapping=max(x['start'] for x in outcomes)<min(x['end'] for x in outcomes)
    evaluation=evaluate(mode,actors,before,after,new_tasks,new_accepts,outcomes,overlapping)
    passed=evaluation['passed']
    report={'observerAlias':observer,'separateObserver':observer_org is not None,'mode':mode,'actors':actors,'sameActor':actors[0]==actors[1],'overlappingRequests':overlapping,'before':before,'after':after,
        'evaluation':evaluation,'requests':outcomes,'newTasks':new_tasks,'newAcceptances':new_accepts,'passed':passed,
        'scope':'Transacciones REST independientes. Un ensayo no prueba todos los intercalados posibles.'}
    from leads import evidence_dir
    output=evidence_dir();output.mkdir(parents=True,exist_ok=True);name='race-'+mode+'-'+lead_id+'.json';(output/name).write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    print(json.dumps({'mode':mode,'sameActor':report['sameActor'],'overlap':overlapping,'passed':passed,'evidence':str((output/name).relative_to(LOCAL.parent))}))
    if not passed:raise RuntimeError('El ensayo ha fallado o es inconcluso; revisar evidencia.')

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--mode',choices=['accept','followup','distribution-accept','followup-ownerchange'],required=True)
    parser.add_argument('--org-a',required=True);parser.add_argument('--org-b',required=True);parser.add_argument('--lead-id',required=True);parser.add_argument('--target-config');parser.add_argument('--observer-org');args=parser.parse_args()
    from leads import select_target_config
    select_target_config(args.target_config)
    if not re.fullmatch(r'00Q[A-Za-z0-9]{12}(?:[A-Za-z0-9]{3})?',args.lead_id):parser.error('Identificador de Lead no válido.')
    run(args.mode,args.org_a,args.org_b,args.lead_id,args.observer_org)
