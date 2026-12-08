"""Independent REST races including authorized supervised reassignment."""
import argparse,json,time,uuid
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime,timezone,timedelta
from threading import Barrier
from engagement_race import session,http,invoke,state,response_kind
from leads import evidence_dir, query,records_without_transport,LOCAL

MODES=['reassign','reassign-repeat','reassign-accept','followup-reassign','review-followup','review-accept']

def evaluate(mode,actors,before,after,requests,tasks,accepts,reassigns,reviews,overlap):
    kinds=[response_kind(r['response']) for r in requests];success=[k=='SUCCESS' for k in kinds]
    valid_tasks=all(t.get('WhoId')==before['Id'] and t.get('CreatedById')==before['OwnerId'] and t.get('OwnerId')==before['OwnerId'] and t.get('IsClosed') is True and t.get('P09_AssignmentKey__c')==before.get('P09_AssignmentKey__c') for t in tasks)
    valid_assignment=len(reassigns)==1 and after.get('OwnerId')==reassigns[0]['FinalOwner__c'] and after.get('P09_AcceptanceState__c')=='PENDING' and after.get('P09_AcceptedAt__c') is None and after.get('P09_NextFollowupAt__c') is None and after.get('P09_AssignmentKey__c')!=before.get('P09_AssignmentKey__c')
    winner_conflict=sum(success)==1 and 'RECOVERABLE_CONFLICT' in kinds
    passed=False
    if mode=='reassign-repeat':passed=all(success) and valid_assignment and not tasks and not accepts and requests[0]['response']['outputValues'].get('decisionId')==requests[1]['response']['outputValues'].get('decisionId')
    elif mode=='reassign':passed=winner_conflict and valid_assignment and not tasks and not accepts
    elif mode=='reassign-accept':passed=winner_conflict and not tasks and ((valid_assignment and not accepts) or (len(accepts)==1 and not reassigns and after.get('P09_AcceptanceValid__c') is True and after.get('OwnerId')==accepts[0]['FinalOwner__c']))
    elif mode=='followup-reassign':passed=winner_conflict and ((valid_assignment and not tasks) or (not reassigns and len(tasks)==1 and valid_tasks and after.get('OwnerId')==before['OwnerId'] and after.get('P09_LastTaskId__c')==tasks[0]['Id'] and after.get('P09_AcceptanceValid__c') is True))
    elif mode=='review-followup':passed=not reassigns and after.get('OwnerId')==before['OwnerId'] and ((all(success) and len(tasks)==1 and valid_tasks and after.get('P09_LastTaskId__c')==tasks[0]['Id']) or (winner_conflict and success[0] and len(reviews)==1 and not tasks))
    elif mode=='review-accept':passed=not reassigns and not tasks and ((all(success) and len(accepts)==1 and after.get('P09_AcceptanceValid__c') is True) or (winner_conflict and success[0] and len(reviews)==1 and not accepts))
    passed=bool(passed and overlap)
    return {'passed':passed,'classification':('VERIFIED_CONFLICT' if passed and winner_conflict else 'VERIFIED') if passed else ('TECHNICAL_FAILURE' if 'TECHNICAL_FAILURE' in kinds else ('RECOVERABLE_CONFLICT' if 'RECOVERABLE_CONFLICT' in kinds else 'INCONCLUSIVE')),'responses':kinds}

def run(mode,org_a,org_b,lead_id):
    contexts=[session(org_a),session(org_b)];people=[http(c,'/services/oauth2/userinfo',method='GET') for c in contexts]
    if not all(isinstance(p,dict) and p.get('organization_id') for p in people) or people[0]['organization_id']!=people[1]['organization_id']:raise RuntimeError('Sesiones inválidas o de organizaciones distintas.')
    actors=[p['user_id'] for p in people];before=state(org_a,lead_id)
    if mode in ['reassign-accept','review-accept'] and (before['P09_AcceptedAt__c'] or before['P09_Situation__c']!='QUEUED'):raise RuntimeError('Se requiere una asignación todavía sin aceptar.')
    if mode in ['followup-reassign','review-followup'] and (before['OwnerId']!=actors[0 if mode=='followup-reassign' else 1] or not before['P09_AcceptanceValid__c']):raise RuntimeError('La sesión de seguimiento debe ser el propietario aceptante.')
    baseline={'leadId':lead_id,'expectedOwnerId':before['OwnerId'],'expectedRevision':before['P09_Revision__c']}
    target='P09_Team_B' if (before.get('P09_EffectiveTeam__c') or before.get('P09_Candidate__c'))=='P09_Team_A' else 'P09_Team_A'
    move={**baseline,'requestKey':uuid.uuid4().hex,'destinationTeam':target,'reason':'Ensayo ficticio de reasignación supervisada de leads.'}
    follow={**baseline,'requestKey':uuid.uuid4().hex,'actionType':'OTRA','outcome':'CONTACTADO','nextAt':(datetime.now(timezone.utc)+timedelta(hours=24)).replace(microsecond=0).isoformat(),'notes':'Ensayo concurrente de leads ficticios.'}
    if mode in ['reassign','reassign-repeat']:
        second=move if mode=='reassign-repeat' else {**move,'requestKey':uuid.uuid4().hex}
        operations=[lambda:invoke(contexts[0],'P09_ReassignAction',move),lambda:invoke(contexts[1],'P09_ReassignAction',second)]
    elif mode=='reassign-accept':operations=[lambda:invoke(contexts[0],'P09_ReassignAction',move),lambda:invoke(contexts[1],'P09_AcceptAction',baseline)]
    elif mode=='followup-reassign':operations=[lambda:invoke(contexts[0],'P09_FollowupAction',follow),lambda:invoke(contexts[1],'P09_ReassignAction',move)]
    elif mode=='review-followup':operations=[lambda:invoke(contexts[0],'P09_ReviewAction',{'leadId':lead_id}),lambda:invoke(contexts[1],'P09_FollowupAction',follow)]
    else:operations=[lambda:invoke(contexts[0],'P09_ReviewAction',{'leadId':lead_id}),lambda:invoke(contexts[1],'P09_AcceptAction',baseline)]
    def history():return records_without_transport(query(org_a,"SELECT Id,Operation__c,FinalOwner__c,Actor__c,Revision__c FROM P09_Decision__c WHERE Lead__c='"+lead_id+"'"))
    def activities():return records_without_transport(query(org_a,"SELECT Id,WhoId,OwnerId,CreatedById,IsClosed,P09_AssignmentKey__c FROM Task WHERE WhoId='"+lead_id+"'"))
    old_events={r['Id'] for r in history()};old_task_rows=activities();old_tasks={r['Id'] for r in old_task_rows};barrier=Barrier(2)
    def worker(i):
        barrier.wait(timeout=30);start=time.monotonic();response=operations[i]();return {'start':start,'end':time.monotonic(),'response':response}
    with ThreadPoolExecutor(max_workers=2) as pool:
        pending=[pool.submit(worker,i) for i in range(2)];requests=[f.result() for f in pending]
    after=state(org_a,lead_id);events=[r for r in history() if r['Id'] not in old_events];after_tasks=activities();by_id={r['Id']:r for r in after_tasks};tasks=[r for r in after_tasks if r['Id'] not in old_tasks];history_preserved=all(r==by_id.get(r['Id']) for r in old_task_rows)
    accepts=[r for r in events if r['Operation__c']=='ACCEPT'];reassigns=[r for r in events if r['Operation__c']=='REASSIGN'];reviews=[r for r in events if r['Operation__c']=='REVIEW']
    overlap=max(r['start'] for r in requests)<min(r['end'] for r in requests);evaluation=evaluate(mode,actors,before,after,requests,tasks,accepts,reassigns,reviews,overlap)
    evaluation['historyPreserved']=history_preserved
    if not history_preserved:evaluation.update({'passed':False,'classification':'INCONSISTENT_HISTORY'})
    report={'mode':mode,'actors':actors,'sameActor':actors[0]==actors[1],'before':before,'after':after,'requests':requests,'newTasks':tasks,'newAcceptances':accepts,'newReassignments':reassigns,'newReviews':reviews,'overlappingRequests':overlap,'evaluation':evaluation,'passed':evaluation['passed'],'scope':'Transacciones REST independientes; solapamiento CLI no acredita contención servidor ni todos los intercalados.'}
    path=evidence_dir()/('supervision-race-'+mode+'-'+lead_id+'.json');path.write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n',encoding='utf-8');print(json.dumps({'mode':mode,'sameActor':report['sameActor'],**evaluation,'evidence':str(path.relative_to(LOCAL.parent))}))
    if not evaluation['passed']:raise RuntimeError('Ensayo fallido o inconcluso; consultar evidencia.')

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--mode',choices=MODES,required=True);parser.add_argument('--org-a',required=True);parser.add_argument('--org-b',required=True);parser.add_argument('--lead-id',required=True);parser.add_argument('--target-config');a=parser.parse_args()
    from leads import select_target_config
    select_target_config(a.target_config)
    import re
    if not re.fullmatch(r'00Q[A-Za-z0-9]{12}(?:[A-Za-z0-9]{3})?',a.lead_id):parser.error('Identificador de Lead no válido.')
    run(a.mode,a.org_a,a.org_b,a.lead_id)
