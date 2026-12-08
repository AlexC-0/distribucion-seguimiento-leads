"""Fictitious supervised journey; preserves previous records, Tasks and decisions."""
import argparse,json,uuid
from datetime import datetime,timezone,timedelta
from engagement_race import API,session,http,invoke,state
from leads import evidence_dir, query,records_without_transport,LOCAL

KEY='P09-RACE-F3-DEMO'

def check_action(context,name,inputs):
    value=invoke(context,name,inputs)
    if not isinstance(value,dict) or value.get('isSuccess') is not True or not isinstance(value.get('outputValues'),dict):raise RuntimeError('Acción no completada: '+name+' '+json.dumps(value,ensure_ascii=False))
    return value['outputValues']

def ensure_leads(context,keys):
    if any(not k.startswith('P09-RACE-F3-') or not all(c.isalnum() or c=='-' for c in k) for k in keys):raise RuntimeError('Claves fuera del ensayo ficticio delimitado.')
    quoted=','.join("'"+k+"'" for k in keys)
    rows=records_without_transport(query(context['org'],"SELECT Id,Company,P09_Key__c FROM Lead WHERE P09_Key__c IN ("+quoted+")"))
    if any(r['Company']!='P09 FICTICIO' for r in rows):raise RuntimeError('Una clave corresponde a un dato no identificado como ficticio.')
    by_key={r['P09_Key__c']:r['Id'] for r in rows};missing=[k for k in keys if k not in by_key]
    if missing:
        body={'allOrNone':True,'records':[{'attributes':{'type':'Lead'},'LastName':'Sofía Torres','Company':'P09 FICTICIO','P09_Key__c':key,'P09_Territory__c':'NORTE','P09_Specialty__c':'SOFTWARE'} for key in missing]}
        created=http(context,API+'/composite/sobjects',body)
        if not isinstance(created,list) or len(created)!=len(missing) or any(r.get('success') is not True for r in created):raise RuntimeError('No se completó la carga ficticia: '+json.dumps(created))
        by_key.update({key:r['id'] for key,r in zip(missing,created)})
    return by_key

def snapshot(org,id_value):
    row=state(org,id_value)
    return {'leadId':id_value,'expectedOwnerId':row['OwnerId'],'expectedRevision':row['P09_Revision__c']}

def follow(context,id_value):
    return check_action(context,'P09_FollowupAction',{**snapshot(context['org'],id_value),'requestKey':uuid.uuid4().hex,'actionType':'OTRA','outcome':'CONTACTADO','nextAt':(datetime.now(timezone.utc)+timedelta(hours=24)).replace(microsecond=0).isoformat(),'notes':'Recorrido ficticio de supervisión de leads.'})

def run(org):
    context=session(org);id_value=ensure_leads(context,[KEY])[KEY]
    previous=query(org,"SELECT Id FROM P09_Decision__c WHERE Lead__c='"+id_value+"' AND Operation__c='REASSIGN'")
    if previous:
        print(json.dumps({'preservedExistingJourney':True,'leadId':id_value,'scope':'No se reinicia ni se reconstruye la demo ya reasignada. Consultar su historial.'}));return
    check_action(context,'P09_DistributeAction',{'leadId':id_value});check_action(context,'P09_AcceptAction',snapshot(org,id_value))
    if not state(org,id_value)['P09_LastTaskId__c']:follow(context,id_value)
    before=state(org,id_value);actor=http(context,'/services/oauth2/userinfo',method='GET')['user_id']
    setting=query(org,"SELECT Id,Enabled__c FROM P09_Commercial__c WHERE User__c='"+actor+"'")
    if len(setting)!=1 or setting[0]['Enabled__c'] is not True:raise RuntimeError('Se requiere habilitación comercial propia activa; no se modifica otra identidad.')
    setting_id=setting[0]['Id']
    try:
        response=http(context,API+'/sobjects/P09_Commercial__c/'+setting_id,{'Enabled__c':False},method='PATCH')
        if isinstance(response,dict) and response.get('isSuccess') is False:raise RuntimeError('No se pudo deshabilitar la disponibilidad ficticia propia.')
        if query(org,"SELECT Enabled__c FROM P09_Commercial__c WHERE Id='"+setting_id+"'")[0]['Enabled__c'] is not False:raise RuntimeError('La disponibilidad no cambió como se esperaba.')
        review=check_action(context,'P09_ReviewAction',{'leadId':id_value})
        detected=records_without_transport(query(org,"SELECT OwnerId,P09_ReviewCauses__c,P09_DetectedAt__c,P09_NextFollowupAt__c FROM Lead WHERE Id='"+id_value+"'"))[0]
        if 'ELIGIBILITY' not in (detected['P09_ReviewCauses__c'] or '') or detected['OwnerId']!=before['OwnerId'] or detected['P09_NextFollowupAt__c']!=before['P09_NextFollowupAt__c']:raise RuntimeError('La revisión no conservó la asignación o no detectó la causa.')
    finally:
        restored=http(context,API+'/sobjects/P09_Commercial__c/'+setting_id,{'Enabled__c':True},method='PATCH')
        if query(org,"SELECT Enabled__c FROM P09_Commercial__c WHERE Id='"+setting_id+"'")[0]['Enabled__c'] is not True:raise RuntimeError('Debe restaurarse la habilitación comercial propia.')
    reassignment={**snapshot(org,id_value),'requestKey':uuid.uuid4().hex,'destinationTeam':'P09_Team_B','reason':'Regularización ficticia después de revisar pérdida de disponibilidad.'}
    moved=check_action(context,'P09_ReassignAction',reassignment);pending=state(org,id_value);replay=check_action(context,'P09_ReassignAction',reassignment)
    if pending!=state(org,id_value) or moved['acceptanceDue']!=replay['acceptanceDue'] or pending['P09_AcceptedAt__c'] is not None or pending['P09_NextFollowupAt__c'] is not None:raise RuntimeError('La reasignación o su repetición no preservaron el contrato.')
    check_action(context,'P09_AcceptAction',snapshot(org,id_value));completed=follow(context,id_value)
    tasks=records_without_transport(query(org,"SELECT Id,OwnerId,CreatedById,WhoId,IsClosed,P09_AssignmentKey__c,P09_CompletedAt__c FROM Task WHERE WhoId='"+id_value+"'"))
    if len(tasks)!=2 or not all(t['IsClosed'] for t in tasks) or len({t['P09_AssignmentKey__c'] for t in tasks})!=2:raise RuntimeError('No se conservaron dos actuaciones de asignaciones diferentes.')
    report={'passed':True,'scope':'Demo administrativa; la incidencia real demostrada es pérdida de elegibilidad, no vencimiento temporal fabricado.','leadId':id_value,'before':before,'detected':detected,'reassignment':moved,'pending':pending,'completed':completed,'after':state(org,id_value),'tasks':tasks}
    (evidence_dir()/'supervision-demo.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n',encoding='utf-8');print(json.dumps({'passed':True,'tasks':len(tasks),'evidence':'.local/supervision-demo.json'}))

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--org',required=True);parser.add_argument('--target-config');args=parser.parse_args()
    from leads import select_target_config
    select_target_config(args.target_config);run(args.org)
