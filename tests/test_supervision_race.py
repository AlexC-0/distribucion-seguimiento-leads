import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'scripts'))
from supervision_race import evaluate

class SupervisionRaceEvaluation(unittest.TestCase):
 def test_two_failures_never_prove_reassignment(self):
  before={'Id':'lead','OwnerId':'actor','P09_AssignmentKey__c':'old'}
  bad={'isSuccess':False,'errors':[{'message':'pantalla obsoleta'}]}
  result=evaluate('reassign',['actor','actor'],before,before,[{'response':bad},{'response':bad}],[],[],[],[],True)
  self.assertFalse(result['passed']);self.assertEqual('RECOVERABLE_CONFLICT',result['classification'])
 def test_a_reassignment_winner_requires_the_new_generation(self):
  before={'Id':'lead','OwnerId':'actor','P09_AssignmentKey__c':'old'}
  after={'Id':'lead','OwnerId':'queue','P09_AssignmentKey__c':'new','P09_AcceptanceState__c':'PENDING','P09_AcceptedAt__c':None,'P09_NextFollowupAt__c':None}
  success={'isSuccess':True,'outputValues':{'leadId':'lead','status':'REASSIGNED','decisionId':'decision'}}
  conflict={'isSuccess':False,'errors':[{'message':'pantalla obsoleta'}]}
  requests=[{'response':success},{'response':conflict}];events=[{'FinalOwner__c':'queue'}]
  self.assertTrue(evaluate('reassign',['actor','actor'],before,after,requests,[],[],events,[],True)['passed'])
  after['P09_AssignmentKey__c']='old'
  self.assertFalse(evaluate('reassign',['actor','actor'],before,after,requests,[],[],events,[],True)['passed'])
 def test_malformed_success_cannot_prove_replay(self):
  result=evaluate('reassign-repeat',['actor','actor'],{'Id':'lead','OwnerId':'actor'},{},[{'response':None},{'response':{}}],[],[],[],[],True)
  self.assertFalse(result['passed']);self.assertEqual('INCONCLUSIVE',result['classification'])
