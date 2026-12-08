"""Recover a native minimum-access creation without duplicating users or widening profiles."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'scripts'))
import isolated_env
import leads


class PersistentUserRecovery(unittest.TestCase):
    def exercise(self,create_first=False,retained=True):
        config={'alias':'p09-validation','organizationId':'00D000000000001AAA','administratorUserId':'005000000000001AAA','commercialAliases':[]}
        people={};fixtures={}
        for number,role in enumerate(['commercial-a','commercial-b','supervisor'],2):
            fixture=json.loads((ROOT/'config/validation-users'/(role+'.json')).read_text(encoding='utf-8'));fixtures[role]=fixture
            people[role]={'Id':f'005{number:012d}AAA','Username':fixture['Username']+'.'+config['organizationId'].lower(),'FirstName':'P09','LastName':{'commercial-a':'Commercial A','commercial-b':'Commercial B','supervisor':'Supervisor'}[role],'CreatedById':config['administratorUserId'],'ProfileId':'00e000000000001AAA','Profile':{'Name':'Minimum Access - Salesforce','UserLicense':{'Name':'Salesforce'}},'UserRoleId':None,'IsActive':True}
        created=set() if create_first else set(people)
        calls=[]
        def query(org,soql,*args):
            if 'FROM UserLicense' in soql:return [{'TotalLicenses':5,'UsedLicenses':1}]
            if 'FROM Profile' in soql:return [{'Id':'00e000000000001AAA','Name':'Minimum Access - Salesforce','PermissionsModifyAllData':False,'PermissionsViewAllData':False,'PermissionsAuthorApex':False,'PermissionsManageUsers':False}]
            if 'FROM PermissionSetAssignment' in soql:return []
            for role,fixture in fixtures.items():
                if "Alias='"+fixture['Alias']+"'" in soql:return [people[role]] if role in created else []
            self.fail('Unexpected query')
        def sf(*args):
            calls.append(args)
            if args[:2]==('alias','list'):return []
            if args[:3]==('org','list','auth'):return [{'username':person['Username'],'orgId':config['organizationId']} for role,person in people.items() if role in created] if retained else []
            if args[:3]==('org','create','user'):
                file=args[args.index('--definition-file')+1];role=Path(file).stem
                self.assertNotIn(role,created);created.add(role)
                raise RuntimeError('API is disabled for this User')
            if args[:3]==('api','request','rest'):
                username=args[args.index('--target-org')+1];person=next(x for x in people.values() if x['Username']==username)
                return {'body':{'organization_id':config['organizationId'],'user_id':person['Id']}}
            if args[:3]==('org','assign','permset') or args[:2]==('alias','set'):return {}
            self.fail('Unexpected command')
        with tempfile.TemporaryDirectory() as folder:
            private=Path(folder);target=private/'target.json';target.write_text(json.dumps(config))
            with patch.object(isolated_env,'isolated_admin',return_value=config),patch.object(leads,'query',side_effect=query),patch.object(leads,'sf',side_effect=sf),patch.object(leads,'evidence_dir',return_value=private),patch.object(leads,'target_config_path',return_value=target):
                if not retained:
                    with self.assertRaisesRegex(RuntimeError,'autenticación nativa'):
                        isolated_env.users(config['alias'])
                else:
                    isolated_env.users(config['alias'])
                    registry=json.loads((private/'users.json').read_text())
                    self.assertEqual(set(people),set(registry))
                    self.assertEqual(3,len(json.loads(target.read_text())['commercialAliases']))
        return calls

    def test_existing_native_identities_with_retained_auth_are_not_created_again(self):
        calls=self.exercise()
        self.assertFalse(any(c[:3]==('org','create','user') for c in calls))
        assignments=[c[c.index('--name')+1] for c in calls if c[:3]==('org','assign','permset')]
        self.assertEqual(['P09_ApiAccess','P09_ApiAccess','P09_ApiAccess','P09_Receiver','P09_Receiver','P09_Supervisor'],sorted(assignments))

    def test_api_disabled_partial_creation_is_bound_once_per_role(self):
        calls=self.exercise(create_first=True)
        self.assertEqual(3,sum(c[:3]==('org','create','user') for c in calls))

    def test_native_user_without_retained_auth_gets_no_permissions_or_alias(self):
        calls=self.exercise(retained=False)
        self.assertFalse(any(c[:3]==('org','assign','permset') or c[:2]==('alias','set') for c in calls))


if __name__=='__main__':unittest.main()
