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
from p09 import query,sf,target,LOCAL,records_without_transport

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
        for name,value in (headers or {}).items():args+=['--header',name+':'+value]
        try:result=sf(*args)
        except RuntimeError as error:return {'isSuccess':False,'errors':[{'message':str(error)}]}
        return result.get('body')

def invoke(context,action,inputs):
    result=http(context,API+'/actions/custom/apex/'+action,{'inputs':[inputs]})
    return result[0] if isinstance(result,list) else result

def state(org,lead_id):
    rows=query(org,"SELECT Id,Company,P09_Key__c,OwnerId,P09_Situation__c,P09_AcceptanceState__c,P09_AcceptedBy__c,P09_AcceptedAt__c,P09_AcceptanceValid__c,P09_RequiresReview__c,P09_NextFollowupAt__c,P09_LastTaskId__c,P09_Revision__c FROM Lead WHERE Id='"+lead_id+"'")
    if not rows or rows[0]['Company']!='P09 FICTICIO' or not ((rows[0]['P09_Key__c'] or '').startswith('P09-RACE-') or rows[0]['P09_Key__c'] in {'P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY'}):
        raise RuntimeError('Se requiere un ficticio P09-RACE- o una de las cuatro demos identificadas.')
    return records_without_transport(rows[0])

def run(mode,org_a,org_b,lead_id):
    contexts=[session(org_a),session(org_b)]
    people=[http(c,'/services/oauth2/userinfo',method='GET') for c in contexts]
    if people[0].get('organization_id')!=people[1].get('organization_id'):
        raise RuntimeError('Las sesiones pertenecen a organizaciones distintas.')
    actors=[p['user_id'] for p in people]
    before=state(org_a,lead_id)
    if mode in ('accept','distribution-accept') and (before['P09_AcceptedAt__c'] or before['P09_Situation__c']!='QUEUED'):
        raise RuntimeError('La aceptación requiere un lead distribuido todavía sin aceptar.')
    if mode in ('followup','followup-ownerchange') and (before['OwnerId']!=actors[0] or not before['P09_AcceptanceValid__c']):
        raise RuntimeError('La primera sesión debe ser su propietario con aceptación vigente.')
    baseline={'leadId':lead_id,'expectedOwnerId':before['OwnerId'],'expectedRevision':before['P09_Revision__c']}
    follow={**baseline,'requestKey':uuid.uuid4().hex,'actionType':'OTRA','outcome':'CONTACTADO',
        'nextAt':(datetime.now(timezone.utc)+timedelta(hours=24)).replace(microsecond=0).isoformat(),'notes':'Ensayo concurrente ficticio P09.'}
    operations=[]
    if mode=='accept':operations=[lambda:invoke(contexts[0],'P09_AcceptAction',baseline),lambda:invoke(contexts[1],'P09_AcceptAction',baseline)]
    elif mode=='followup':operations=[lambda:invoke(contexts[0],'P09_FollowupAction',follow),lambda:invoke(contexts[1],'P09_FollowupAction',follow)]
    elif mode=='distribution-accept':operations=[lambda:invoke(contexts[0],'P09_DistributeAction',{'leadId':lead_id}),lambda:invoke(contexts[1],'P09_AcceptAction',baseline)]
    else:
        queue=query(org_b,"SELECT Id FROM Group WHERE Type='Queue' AND DeveloperName='P09_Team_A'")[0]['Id']
        operations=[lambda:invoke(contexts[0],'P09_FollowupAction',follow),lambda:http(contexts[1],API+'/sobjects/Lead/'+lead_id,{'OwnerId':queue},method='PATCH')]
    old_tasks={x['Id'] for x in query(org_a,"SELECT Id FROM Task WHERE WhoId='"+lead_id+"'")}
    old_accepts={x['Id'] for x in query(org_a,"SELECT Id FROM P09_Decision__c WHERE Lead__c='"+lead_id+"' AND Operation__c='ACCEPT'")}
    barrier=Barrier(2)
    def request(index):
        barrier.wait(timeout=30);start=time.monotonic();response=operations[index]();end=time.monotonic()
        return {'start':start,'end':end,'response':response}
    with ThreadPoolExecutor(max_workers=2) as pool:
        futures=[pool.submit(request,index) for index in range(2)]
        outcomes=[f.result() for f in futures]
    after=state(org_a,lead_id)
    tasks=records_without_transport(query(org_a,"SELECT Id,OwnerId,CreatedById,WhoId,IsClosed,P09_RequestKey__c,P09_CompletedAt__c FROM Task WHERE WhoId='"+lead_id+"'"))
    accepts=records_without_transport(query(org_a,"SELECT Id,Actor__c,FinalOwner__c,OccurredAt__c FROM P09_Decision__c WHERE Lead__c='"+lead_id+"' AND Operation__c='ACCEPT'"))
    new_tasks=[x for x in tasks if x['Id'] not in old_tasks];new_accepts=[x for x in accepts if x['Id'] not in old_accepts]
    overlapping=max(x['start'] for x in outcomes)<min(x['end'] for x in outcomes)
    successes=[(x['response'] or {}).get('isSuccess',True) for x in outcomes]
    if mode=='accept':
        passed=overlapping and len(new_accepts)==1 and (sum(successes)==2 if actors[0]==actors[1] else sum(successes)==1) and after['OwnerId']==new_accepts[0]['FinalOwner__c']
    elif mode=='followup':
        passed=overlapping and len(new_tasks)==1 and (sum(successes)==2 if actors[0]==actors[1] else sum(successes)==1) and new_tasks[0]['CreatedById']==actors[0] and new_tasks[0]['IsClosed']
    elif mode=='distribution-accept':
        passed=overlapping and all(successes) and len(new_accepts)==1 and after['P09_AcceptanceValid__c']
    else:
        transfer_blocked=not successes[1]
        passed=overlapping and len(new_tasks)<=1 and all(t['CreatedById']==before['OwnerId'] and t['OwnerId']==before['OwnerId'] and t['IsClosed'] for t in new_tasks)
        passed=passed and ((transfer_blocked and after['OwnerId']==before['OwnerId']) or (not after['P09_AcceptanceValid__c'] and after['P09_RequiresReview__c']))
    report={'mode':mode,'actors':actors,'sameActor':actors[0]==actors[1],'overlappingRequests':overlapping,'before':before,'after':after,
        'requests':outcomes,'newTasks':new_tasks,'newAcceptances':new_accepts,'passed':passed,
        'scope':'Transacciones REST independientes. Un ensayo no prueba todos los intercalados posibles.'}
    LOCAL.mkdir(exist_ok=True);name='race-'+mode+'-'+lead_id+'.json';(LOCAL/name).write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    print(json.dumps({'mode':mode,'sameActor':report['sameActor'],'overlap':overlapping,'passed':passed,'evidence':'.local/'+name}))
    if not passed:raise RuntimeError('El ensayo ha fallado o es inconcluso; revisar evidencia.')

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--mode',choices=['accept','followup','distribution-accept','followup-ownerchange'],required=True)
    parser.add_argument('--org-a',required=True);parser.add_argument('--org-b',required=True);parser.add_argument('--lead-id',required=True);args=parser.parse_args()
    if not re.fullmatch(r'00Q[A-Za-z0-9]{12}(?:[A-Za-z0-9]{3})?',args.lead_id):parser.error('Identificador de Lead no válido.')
    run(args.mode,args.org_a,args.org_b,args.lead_id)
