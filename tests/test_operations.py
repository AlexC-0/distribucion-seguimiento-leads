"""Tests for fail-closed destination checks; no remote requests are made."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('leads',ROOT/'scripts/leads.py');leads=importlib.util.module_from_spec(spec);spec.loader.exec_module(leads)

class DestinationChecks(unittest.TestCase):
    def setUp(self):
        self.folder=tempfile.TemporaryDirectory();self.addCleanup(self.folder.cleanup)
        self.config={'alias':'p09-dev','organizationId':'test-org','purpose':'P09 development','automationReviewComplete':True,'noRealCommunicationsVerified':True}
        self.local=Path(self.folder.name);self.mock_local=patch.object(leads,'LOCAL',self.local);self.mock_local.start();self.addCleanup(self.mock_local.stop)
    def save(self): (self.local/'target.json').write_text(json.dumps(self.config),encoding='utf-8')
    def test_missing_explicit_target_is_rejected(self):
        with self.assertRaises(FileNotFoundError):leads.target('default-org','seed')
    def test_different_alias_never_queries_or_mutates(self):
        self.save()
        with patch.object(leads,'query') as query:
            with self.assertRaisesRegex(RuntimeError,'expresamente'):leads.target('other-org','deploy')
            query.assert_not_called()
    def test_production_is_rejected(self):
        self.save()
        with patch.object(leads,'query',return_value=[{'Id':'test-org','IsSandbox':False,'OrganizationType':'Enterprise Edition'}]):
            with self.assertRaisesRegex(RuntimeError,'producción'):leads.target('p09-dev','deploy')
    def test_org_identity_must_match(self):
        self.save()
        with patch.object(leads,'query',return_value=[{'Id':'other','IsSandbox':True,'OrganizationType':'Enterprise Edition'}]):
            with self.assertRaisesRegex(RuntimeError,'no coincide'):leads.target('p09-dev','seed')
    def test_communications_review_is_required(self):
        self.config['noRealCommunicationsVerified']=False;self.save()
        with patch.object(leads,'query',return_value=[{'Id':'test-org','IsSandbox':False,'OrganizationType':'Developer Edition'}]):
            with self.assertRaisesRegex(RuntimeError,'comunicaciones'):leads.target('p09-dev','seed')
    def test_schedule_maintenance_requires_communications_review(self):
        self.config['automationReviewComplete']=False;self.save()
        with patch.object(leads,'query',return_value=[{'Id':'test-org','IsSandbox':False,'OrganizationType':'Developer Edition'}]):
            for operation in ['pause-review','install-review']:
                with self.subTest(operation=operation),self.assertRaisesRegex(RuntimeError,'automatizaciones'):
                    leads.target('p09-dev',operation)
    def test_explicit_development_target_is_accepted(self):
        self.save()
        with patch.object(leads,'query',return_value=[{'Id':'test-org','IsSandbox':False,'OrganizationType':'Developer Edition'}]):
            self.assertEqual('p09-dev',leads.target('p09-dev','deploy')['alias'])

if __name__=='__main__':unittest.main()
