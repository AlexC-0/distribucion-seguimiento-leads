"""Final fictitious journey, independent of previous demos; never resets protected state."""
import argparse
from datetime import datetime, timedelta, timezone
import json
from leads import evidence_dir, query, records_without_transport, LOCAL
from engagement_race import API, session, http, invoke, response_kind

CASES = {
    'A': ('NORTE', 'SOFTWARE'), 'B': ('SUR', 'SERVICIOS'),
    'NONE': ('NORTE', 'SERVICIOS'), 'EMPTY': ('NORTE', 'SOFTWARE'),
    'WAIT': ('NORTE', 'SOFTWARE'),
}
NAMES = {'A': 'Elena Rivas', 'B': 'Fabio Montes', 'NONE': 'Gloria Vidal',
         'EMPTY': 'Hugo Campos', 'WAIT': 'Inés Soler'}
PREFIX = 'P09-FINAL-'
FIELDS = ('Id,Company,P09_Key__c,OwnerId,P09_Territory__c,P09_Specialty__c,'
          'P09_Situation__c,P09_Incident__c,P09_Candidate__c,P09_EffectiveTeam__c,'
          'P09_AssignedAt__c,P09_AssignmentAt__c,P09_AssignmentKey__c,P09_Revision__c,'
          'P09_AcceptanceState__c,P09_AcceptedAt__c,P09_AcceptedBy__c,P09_AcceptanceDue__c,'
          'P09_NextFollowupAt__c,P09_LastTaskId__c,P09_CurrentFollowupAt__c,'
          'P09_ReviewCauses__c,P09_DetectedAt__c,P09_LastDecision__c')


def require(value, message):
    if not value:
        raise RuntimeError(message)


def rows(org):
    keys = ','.join("'" + PREFIX + k + "'" for k in CASES)
    found = records_without_transport(query(org, 'SELECT ' + FIELDS + ' FROM Lead WHERE P09_Key__c IN (' + keys + ') ORDER BY P09_Key__c'))
    require(all(r['Company'] == 'P09 FICTICIO' for r in found), 'Una clave final pertenece a datos no ficticios; no se modifica.')
    return {r['P09_Key__c'][len(PREFIX):]: r for r in found}


def ensure(context):
    existing = rows(context['org'])
    missing = [k for k in CASES if k not in existing]
    if missing:
        body = {'allOrNone': True, 'records': [
            {'attributes': {'type': 'Lead'}, 'LastName': NAMES[k], 'Company': 'P09 FICTICIO',
             'P09_Key__c': PREFIX + k, 'P09_Territory__c': CASES[k][0], 'P09_Specialty__c': CASES[k][1]}
            for k in missing]}
        result = http(context, API + '/composite/sobjects', body)
        require(isinstance(result, list) and len(result) == len(missing) and all(r.get('success') is True for r in result), 'Carga final incompleta: ' + json.dumps(result))
    return rows(context['org']), len(missing)


def action(context, name, inputs):
    response = invoke(context, name, inputs)
    require(isinstance(response, dict) and response.get('isSuccess') is True and isinstance(response.get('outputValues'), dict), 'Acción fallida: ' + name + ' ' + json.dumps(response, ensure_ascii=False))
    output = response['outputValues']
    if name == 'P09_DestinationsAction':
        require(isinstance(output.get('members'), list), 'Respuesta de elegibles incompleta.')
    else:
        require(response_kind(response) == 'SUCCESS' and output.get('leadId') == inputs.get('leadId'), 'Respuesta de acci?n vac?a, malformada o correspondiente a otro Lead.')
    context.pop('_rows', None)
    return output


def current(context, key):
    if '_rows' not in context:
        context['_rows'] = rows(context['org'])
    return context['_rows'][key]


def snapshot(context, key):
    r = current(context, key)
    return {'leadId': r['Id'], 'expectedOwnerId': r['OwnerId'], 'expectedRevision': r['P09_Revision__c']}


def history(org, lead_id):
    return records_without_transport(query(org, "SELECT Id,Name,Operation__c,Result__c,Reason__c,Actor__c,OccurredAt__c,PreviousOwner__c,FinalOwner__c,AssignmentKey__c,PreviousAssignmentKey__c,Values__c,Criterion__c,Candidate__c,ConfigVersion__c FROM P09_Decision__c WHERE Lead__c='" + lead_id + "' ORDER BY OccurredAt__c,Id"))


def tasks(org, lead_id):
    return records_without_transport(query(org, "SELECT Id,OwnerId,CreatedById,WhoId,IsClosed,P09_AssignmentKey__c,P09_CompletedAt__c,P09_NextAt__c FROM Task WHERE WhoId='" + lead_id + "' AND P09_RequestKey__c != null ORDER BY CreatedDate,Id"))


def completed_journey(events, actions):
    generations = {t.get('P09_AssignmentKey__c') for t in actions if t.get('IsClosed') and t.get('P09_AssignmentKey__c')}
    return any(e['Operation__c'] == 'REASSIGN' for e in events) and len(generations) >= 2


def distribute(context, key):
    return action(context, 'P09_DistributeAction', {'leadId': current(context, key)['Id']})


def follow_once(context, key, nonce):
    r = current(context, key)
    if any(t['P09_AssignmentKey__c'] == r['P09_AssignmentKey__c'] for t in tasks(context['org'], r['Id'])):
        return
    action(context, 'P09_FollowupAction', {**snapshot(context, key), 'requestKey': nonce,
           'actionType': 'OTRA', 'outcome': 'CONTACTADO',
           'nextAt': (datetime.now(timezone.utc) + timedelta(hours=24)).replace(microsecond=0).isoformat(),
           'notes': 'Demostración de seguimiento ficticio.'})


def run(org, allow_toggle=False, observe=False):
    context = session(org)
    before = rows(org)
    if observe:
        require(len(before) == len(CASES), 'Falta cargar el conjunto final.')
        loaded, inserted = before, 0
    else:
        loaded, inserted = ensure(context)
    context['_rows'] = loaded
    lead_id = loaded['A']['Id']
    prior_events = history(org, lead_id)
    completed = completed_journey(prior_events, tasks(org, lead_id))
    checkpoints = {}
    if not observe and not completed:
        require(allow_toggle, 'El recorrido inicial requiere --allow-own-availability-toggle para comprobar falta de elegibles propios; no se cambia ninguna otra identidad.')
        actor = http(context, '/services/oauth2/userinfo', method='GET')['user_id']
        settings = query(org, "SELECT Id,Enabled__c FROM P09_Commercial__c WHERE User__c='" + actor + "'")
        require(len(settings) == 1 and settings[0]['Enabled__c'] is True, 'Se requiere disponibilidad comercial propia activa.')
        eligible = action(context, 'P09_DestinationsAction', {'teamName': 'P09_Team_A'}).get('members', [])
        require({u['Id'] for u in eligible} == {actor}, 'La falta de elegibles exige un equipo de demo cuyo único elegible sea esta identidad del circuito; no se modifican terceros.')
        for key in ['A', 'B', 'WAIT']:
            if not current(context, key)['P09_Situation__c']:
                distribute(context, key)
        checkpoints['routes'] = {k: current(context, k) for k in ['A', 'B', 'WAIT']}
        require(checkpoints['routes']['A']['P09_Candidate__c'] == 'P09_Team_A' and checkpoints['routes']['B']['P09_Candidate__c'] == 'P09_Team_B', 'Rutas A/B incorrectas.')
        if not current(context, 'NONE')['P09_Situation__c']:
            distribute(context, 'NONE')
        if current(context, 'NONE')['P09_Incident__c'] == 'NO_MATCH':
            checkpoints['noMatch'] = current(context, 'NONE')
            result = http(context, API + '/sobjects/Lead/' + loaded['NONE']['Id'], {'P09_Specialty__c': 'SOFTWARE'}, method='PATCH')
            require(result in (None, ''), 'No se corrigió el dato comercial ficticio: ' + json.dumps(result))
            context.pop('_rows', None)
            distribute(context, 'NONE')
        require(current(context, 'NONE')['P09_Situation__c'] == 'QUEUED', 'No se resolvió el caso sin coincidencia.')
        reassigned = any(e['Operation__c'] == 'REASSIGN' for e in prior_events)
        if not reassigned:
            action(context, 'P09_AcceptAction', snapshot(context, 'A'))
            stable = current(context, 'A')
            action(context, 'P09_AcceptAction', snapshot(context, 'A'))
            require(stable == current(context, 'A'), 'La aceptación repetida cambió el control.')
            follow_once(context, 'A', 'p09-final-follow-original-v1')
            before_review = current(context, 'A')
            try:
                result = http(context, API + '/sobjects/P09_Commercial__c/' + settings[0]['Id'], {'Enabled__c': False}, method='PATCH')
                require(result in (None, ''), 'No se cambió la disponibilidad propia.')
                if current(context, 'EMPTY')['P09_Situation__c'] != 'QUEUED':
                    distribute(context, 'EMPTY')
                    empty = current(context, 'EMPTY')
                    require(empty['P09_Incident__c'] == 'NO_ELIGIBLE' and empty['P09_Candidate__c'] == 'P09_Team_A', 'No se excluyó el equipo sin elegibles.')
                    checkpoints['noEligible'] = empty
                    distribute(context, 'EMPTY')
                    require(empty == current(context, 'EMPTY'), 'La repetición de falta de elegibles cambió el estado.')
                action(context, 'P09_ReviewAction', {'leadId': lead_id})
                detected = current(context, 'A')
                require('ELIGIBILITY' in (detected['P09_ReviewCauses__c'] or ''), 'No se detectó pérdida de elegibilidad.')
                require(all(detected[f] == before_review[f] for f in ['OwnerId', 'P09_AssignmentAt__c', 'P09_AcceptedAt__c', 'P09_AcceptanceDue__c', 'P09_NextFollowupAt__c']), 'La revisión movió propietario o plazos.')
                checkpoints['detection'] = detected
                action(context, 'P09_ReviewAction', {'leadId': lead_id})
                require(detected == current(context, 'A'), 'La revisión repetida duplicó la situación.')
            finally:
                http(context, API + '/sobjects/P09_Commercial__c/' + settings[0]['Id'], {'Enabled__c': True}, method='PATCH')
                require(query(org, "SELECT Enabled__c FROM P09_Commercial__c WHERE Id='" + settings[0]['Id'] + "'")[0]['Enabled__c'] is True, 'Debe restaurarse la disponibilidad propia.')
            distribute(context, 'EMPTY')
            require(current(context, 'EMPTY')['P09_Situation__c'] == 'QUEUED', 'No se recuperó el equipo habilitado.')
            request = {**snapshot(context, 'A'), 'requestKey': 'p09-final-reassign-to-b-v1',
                       'destinationTeam': 'P09_Team_B', 'reason': 'Regularización ficticia después de revisar pérdida de disponibilidad.'}
            moved = action(context, 'P09_ReassignAction', request)
            pending = current(context, 'A')
            replay = action(context, 'P09_ReassignAction', request)
            require(pending == current(context, 'A') and moved['decisionId'] == replay['decisionId'], 'El reenvío duplicó la reasignación.')
            require(pending['P09_AcceptedAt__c'] is None and pending['P09_NextFollowupAt__c'] is None and pending['P09_AssignmentKey__c'] != before_review['P09_AssignmentKey__c'], 'No se inició una asignación pendiente nueva.')
            checkpoints['newAssignment'] = pending
        if current(context, 'A')['P09_AcceptedAt__c'] is None:
            action(context, 'P09_AcceptAction', snapshot(context, 'A'))
        follow_once(context, 'A', 'p09-final-follow-reassigned-v1')
    final = rows(org)
    final_tasks = tasks(org, lead_id)
    final_events = {k: history(org, r['Id']) for k, r in final.items()}
    if completed or observe:
        require(before == final and inserted == 0, 'La observación/carga repetida modificó registros existentes.')
    require(len(final_tasks) >= 2 and all(t['IsClosed'] for t in final_tasks) and len({t['P09_AssignmentKey__c'] for t in final_tasks}) >= 2, 'Falta el historial completado de dos asignaciones.')
    report = {'passed': True, 'observedAt': datetime.now(timezone.utc).isoformat(), 'inserted': inserted,
              'preservedCompletedJourney': completed, 'observeOnly': observe,
              'scope': 'Recorrido técnico con identidad administrativa que combina roles del circuito. Vencimientos: pruebas Apex con reloj aislado; no se fabrican fechas en Salesforce.',
              'checkpoints': checkpoints, 'leads': final, 'tasks': final_tasks, 'history': final_events}
    evidence_dir().mkdir(parents=True,exist_ok=True)
    if checkpoints:
        path = evidence_dir() / 'lead-journey-initial.json'
        if not path.exists() and not (evidence_dir() / 'phase4-demo-initial.json').exists():
            path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    (evidence_dir() / 'lead-journey-latest.json').write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(json.dumps({'passed': True, 'inserted': inserted, 'preservedCompletedJourney': completed, 'leads': len(final), 'tasksOnA': len(final_tasks), 'evidence': '.local/lead-journey-latest.json'}))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Demostración de leads sin borrado ni reinicio.')
    parser.add_argument('--org', required=True)
    parser.add_argument('--allow-own-availability-toggle', action='store_true')
    parser.add_argument('--observe', action='store_true')
    parser.add_argument('--target-config')
    args = parser.parse_args()
    from leads import select_target_config
    select_target_config(args.target_config)
    run(args.org, args.allow_own_availability_toggle, args.observe)
