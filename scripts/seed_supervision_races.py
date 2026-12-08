"""Prepare six stable fictitious records without resetting existing assignments."""
import argparse,json
from demo_supervision import ensure_leads,check_action,snapshot
from engagement_race import session,state
from leads import evidence_dir, LOCAL

def run(org):
    context=session(org)
    mapping={'reassign':'P09-RACE-F3-REASSIGN','reassign-repeat':'P09-RACE-F3-REPEAT','reassign-accept':'P09-RACE-F3-ACCEPT','followup-reassign':'P09-RACE-F3-FOLLOW','review-followup':'P09-RACE-F3-REVIEW-FOLLOW','review-accept':'P09-RACE-F3-REVIEW-ACCEPT'}
    ids=ensure_leads(context,list(mapping.values()))
    for key in mapping.values():
        id_value=ids[key]
        if not state(org,id_value)['P09_Situation__c']:check_action(context,'P09_DistributeAction',{'leadId':id_value})
    for mode in ['followup-reassign','review-followup']:
        id_value=ids[mapping[mode]]
        if not state(org,id_value)['P09_AcceptedAt__c']:check_action(context,'P09_AcceptAction',snapshot(org,id_value))
    result={mode:ids[key] for mode,key in mapping.items()};(evidence_dir()/'supervision-race-leads.json').write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8');print(json.dumps({'prepared':len(result),'evidence':'.local/supervision-race-leads.json'}))
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--org',required=True);parser.add_argument('--target-config');args=parser.parse_args()
    from leads import select_target_config
    select_target_config(args.target_config);run(args.org)
