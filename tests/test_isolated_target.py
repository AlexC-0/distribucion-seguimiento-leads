"""Fail-closed isolation proof and explicit configuration selection."""
from copy import deepcopy
from datetime import date, timedelta
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
import leads
from validation_target import verify_isolated

SHARED = '00D000000000001AAA'
SCRATCH = '00D000000000002AAA'
INFO = '2SR000000000001AAA'


class IsolationChecks(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.private = Path(self.folder.name)
        self.shared = {'alias': 'p09-dev', 'organizationId': SHARED, 'purpose': 'P09 development'}
        self.organization = {'Id': SCRATCH, 'OrganizationType': 'Enterprise Edition', 'IsSandbox': True}
        self.proof = {'Id': INFO, 'ScratchOrg': SCRATCH[:15], 'Status': 'Active', 'Edition': 'Enterprise',
                      'ExpirationDate': (date.today() + timedelta(days=30)).isoformat(), 'OrgName': 'P09 Validation V1', 'DurationDays': 30}
        self.config = {'alias': 'p09-validation', 'organizationId': SCRATCH, 'purpose': 'P09 development',
                       'environment': 'scratch-validation', 'sharedDevelopment': False, 'sharedOrganizationId': SHARED,
                       'scratchOrgInfoId': INFO, 'expirationDate': self.proof['ExpirationDate'],
                       'devHub': {'alias': 'p09-dev', 'organizationId': SHARED}, 'commercialAliases': []}
        self.local_patch = patch.object(leads, 'LOCAL', self.private)
        self.local_patch.start()
        self.addCleanup(self.local_patch.stop)
        self.addCleanup(leads.select_target_config)
        (self.private / 'target.json').write_text(json.dumps(self.shared), encoding='utf-8')

    def query(self, alias, soql):
        if 'FROM ScratchOrgInfo' in soql:
            return [self.proof]
        return [{'Id': SHARED, 'OrganizationType': 'Developer Edition', 'IsSandbox': False}]

    def selected(self):
        path = self.private / 'isolated/target.json'
        path.parent.mkdir(exist_ok=True)
        path.write_text(json.dumps(self.config), encoding='utf-8')
        leads.select_target_config(path)
        return path

    def test_shared_org_cannot_receive_validation_metadata(self):
        self.organization['Id'] = SHARED
        with self.assertRaisesRegex(RuntimeError, 'compartida'):
            verify_isolated(self.config, self.organization, self.shared, self.query)

    def test_alias_or_local_file_is_not_proof(self):
        with patch.object(leads, 'query') as query:
            self.selected()
            with self.assertRaisesRegex(RuntimeError, 'expresamente'):
                leads.target('p09-dev', 'deploy')
            query.assert_not_called()
        with self.assertRaisesRegex(RuntimeError, 'No se encuentra'):
            verify_isolated(self.config, self.organization, self.shared, lambda alias, sql: [] if 'ScratchOrgInfo' in sql else self.query(alias, sql))

    def test_scratch_record_for_other_org_is_rejected(self):
        self.proof['ScratchOrg'] = '00D000000000099'
        with self.assertRaisesRegex(RuntimeError, 'otra organización'):
            verify_isolated(self.config, self.organization, self.shared, self.query)

    def test_different_hub_and_expiration_are_rejected(self):
        self.config['devHub']['organizationId'] = SCRATCH
        with self.assertRaisesRegex(RuntimeError, 'Dev Hub'):
            verify_isolated(self.config, self.organization, self.shared, self.query)
        self.config['devHub']['organizationId'] = SHARED
        self.proof['ExpirationDate'] = (date.today() - timedelta(days=1)).isoformat()
        self.config['expirationDate'] = self.proof['ExpirationDate']
        with self.assertRaisesRegex(RuntimeError, 'caducado'):
            verify_isolated(self.config, self.organization, self.shared, self.query)

    def test_not_active_or_not_enterprise_is_rejected(self):
        for field, value in [('Status', 'Deleted'), ('Edition', 'Developer'), ('DurationDays', 7)]:
            saved = deepcopy(self.proof)
            self.proof[field] = value
            with self.subTest(field=field), self.assertRaises(RuntimeError):
                verify_isolated(self.config, self.organization, self.shared, self.query)
            self.proof = saved

    def test_configuration_must_match_native_org_id(self):
        self.selected()
        with patch.object(leads, 'query', return_value=[{'Id': SHARED, 'OrganizationType': 'Developer Edition', 'IsSandbox': False}]):
            with self.assertRaisesRegex(RuntimeError, 'no coincide'):
                leads.target('p09-validation', 'snapshot')

    def test_minimum_actor_uses_own_identity_and_separate_setup_observation(self):
        actor='005000000000003AAA';self.config['commercialAliases']=['p09-validation-a']
        self.selected();(leads.evidence_dir()/'users.json').write_text(json.dumps({'commercial-a':{'alias':'p09-validation-a','id':actor}}))
        def observed(alias,soql):
            self.assertNotEqual('p09-validation-a',alias,'No se exige acceso a Setup al comercial.')
            return [self.organization] if alias=='p09-validation' else self.query(alias,soql)
        with patch.object(leads,'query',side_effect=observed),patch.object(leads,'sf',return_value={'body':{'organization_id':SCRATCH,'user_id':actor}}):
            self.assertEqual(SCRATCH,leads.target('p09-validation-a','snapshot')['organizationId'])
        for identity in [{'organization_id':SHARED,'user_id':actor},{'organization_id':SCRATCH,'user_id':'005000000000099AAA'}]:
            with patch.object(leads,'query') as query,patch.object(leads,'sf',return_value={'body':identity}):
                with self.assertRaisesRegex(RuntimeError,'sesión restringida'):
                    leads.target('p09-validation-a','snapshot')
                query.assert_not_called()

    def test_selection_preserves_default_and_separates_reports(self):
        original = (self.private / 'target.json').read_bytes()
        selected = self.selected()
        self.assertEqual(selected.parent, leads.evidence_dir())
        self.assertEqual(original, (self.private / 'target.json').read_bytes())
        leads.select_target_config()
        self.assertEqual(self.private / 'target.json', leads.target_config_path())
        self.assertEqual(self.private, leads.evidence_dir())

    def test_enterprise_without_live_scratch_proof_is_rejected(self):
        self.config.pop('environment')
        self.selected()
        with patch.object(leads, 'query', return_value=[{**self.organization, 'IsSandbox': False}]):
            with self.assertRaisesRegex(RuntimeError, 'producción'):
                leads.target('p09-validation', 'snapshot')

    def test_verified_scratch_is_admitted_by_existing_target_guard(self):
        self.selected()
        with patch.object(leads, 'query', side_effect=[[self.organization], self.query(None, 'Organization'), [self.proof]]):
            self.assertEqual(SCRATCH, leads.target('p09-validation', 'snapshot')['organizationId'])


if __name__ == '__main__':
    unittest.main()
