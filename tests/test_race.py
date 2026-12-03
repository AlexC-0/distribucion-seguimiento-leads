import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'scripts'))
from engagement_race import evaluate,response_kind

class RaceEvaluation(unittest.TestCase):
    def setUp(self):
        self.before={'Id':'lead','OwnerId':'actor','P09_AcceptanceValid__c':True,'P09_AcceptedAt__c':'date','P09_AcceptedBy__c':'actor'}
        self.after={**self.before,'P09_LastTaskId__c':'task'}
        self.task={'Id':'task','WhoId':'lead','OwnerId':'actor','CreatedById':'actor','IsClosed':True}
        self.success={'isSuccess':True,'outputValues':{'leadId':'lead','status':'RECORDED','taskId':'task'}}
        self.rejected={'isSuccess':False,'errors':[{'message':'FIELD_CUSTOM_VALIDATION_EXCEPTION OwnerId controlled'}]}
    def result(self,a,b,tasks):
        return evaluate('followup-ownerchange',['actor','actor'],self.before,self.after,tasks,[],[{'response':a},{'response':b}],True)
    def test_both_fail_cannot_pass_without_task(self):
        self.assertFalse(self.result(self.rejected,self.rejected,[])['passed'])
    def test_expected_success_requires_one_valid_task_and_receipt(self):
        self.assertTrue(self.result(self.success,self.rejected,[self.task])['passed'])
        for tasks in [[],[self.task,self.task],[{**self.task,'IsClosed':False}],[{**self.task,'CreatedById':'other'}]]:
            self.assertFalse(self.result(self.success,self.rejected,tasks)['passed'])
    def test_empty_and_malformed_are_never_success(self):
        for value in [None,'',{},[],{'isSuccess':True},{'isSuccess':True,'outputValues':{}},{'isSuccess':False}]:
            self.assertEqual('INCONCLUSIVE',response_kind(value))
            self.assertFalse(self.result(value,self.rejected,[self.task])['passed'])
    def test_conflict_and_technical_failure_are_distinct(self):
        self.assertEqual('RECOVERABLE_CONFLICT',response_kind({'isSuccess':False,'errors':[{'message':'pantalla obsoleta'}]}))
        self.assertEqual('TECHNICAL_FAILURE',response_kind({'isSuccess':False,'errors':[{'message':'CPU limit'}]}))
    def test_property_or_acceptance_change_invalidates_expected_scenario(self):
        self.after['OwnerId']='other';self.assertFalse(self.result(self.success,self.rejected,[self.task])['passed'])
        self.after['OwnerId']='actor';self.after['P09_AcceptedAt__c']='other-date';self.assertFalse(self.result(self.success,self.rejected,[self.task])['passed'])

    def test_distinct_acceptance_requires_winner_actor_and_dates(self):
        before={'Id':'lead','OwnerId':'queue'}
        after={'Id':'lead','OwnerId':'a','P09_AcceptedBy__c':'a','P09_AcceptedAt__c':'at','P09_AcceptanceValid__c':True}
        event={'Actor__c':'a','FinalOwner__c':'a','OccurredAt__c':'at'}
        good={'isSuccess':True,'outputValues':{'leadId':'lead','status':'ACCEPTED'}}
        conflict={'isSuccess':False,'errors':[{'message':'el lead ya no está disponible o su acceso/propietario cambió'}]}
        def check(events, final=after):
            return evaluate('accept',['a','b'],before,final,[],events,[{'response':good},{'response':conflict}],True)['passed']
        self.assertTrue(check([event]))
        self.assertFalse(check([{**event,'Actor__c':'b'}]))
        self.assertFalse(check([event],{**after,'P09_AcceptedAt__c':'different'}))
        self.assertFalse(check([event,event]))

    def test_native_lead_requests_disable_implicit_assignment_only(self):
        from unittest.mock import patch
        from engagement_race import http
        with patch('engagement_race.sf',return_value={'body':None}) as call:
            http({'org':'explicit'},'/services/data/v65.0/sobjects/Lead/00Qexample',{'OwnerId':'queue'},method='PATCH')
            self.assertIn('Sforce-Auto-Assign:FALSE',call.call_args.args)
            http({'org':'explicit'},'/services/data/v65.0/actions/custom/apex/P09_DistributeAction',{'inputs':[]})
            self.assertNotIn('Sforce-Auto-Assign:FALSE',call.call_args.args)
