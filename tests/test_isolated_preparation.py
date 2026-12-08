"""Isolation boundaries of the reproducible source preparation."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'scripts'))
import isolated_env
import leads


class PreparationChecks(unittest.TestCase):
    def test_isolated_metadata_is_outside_normal_source_packages(self):
        packages=json.loads((ROOT/'sfdx-project.json').read_text(encoding='utf-8'))['packageDirectories']
        self.assertEqual(['force-app'],[x['path'] for x in packages])
        normal=(ROOT/'manifest/package.xml').read_text(encoding='utf-8')
        self.assertNotIn('<name>SharingRules</name>',normal)
        self.assertNotIn('<members>Lead</members>',normal)
        for path in (ROOT/'validation-access/mdapi').rglob('*'):
            if path.is_file():ET.parse(path)

    def test_access_archive_has_manifest_at_root_without_cli_wrapper(self):
        import zipfile
        with tempfile.TemporaryDirectory() as folder:
            archive=Path(folder)/'access.zip'
            isolated_env.build_access_zip(archive)
            with zipfile.ZipFile(archive) as source:
                self.assertEqual({'package.xml','objects/Lead.object','sharingRules/Lead.sharingRules'},set(source.namelist()))
                manifest=ET.fromstring(source.read('package.xml'))
                self.assertTrue(manifest.tag.endswith('Package'))

    def test_scratch_definition_has_no_data_source_or_extra_features(self):
        definition=json.loads((ROOT/'config/leads-validation-scratch-def.json').read_text(encoding='utf-8'))
        self.assertEqual('Enterprise',definition['edition'])
        self.assertFalse(definition['hasSampleData'])
        self.assertEqual('private',definition['objectSettings']['lead']['sharingModel'])
        for field in ['sourceOrg','snapshot','namespace','features']:
            self.assertNotIn(field,definition)

    def test_user_definitions_never_assign_admin_or_generate_passwords(self):
        roles={'commercial-a':{'P09_Receiver','P09_ApiAccess'},'commercial-b':{'P09_Receiver','P09_ApiAccess'},'supervisor':{'P09_Supervisor','P09_ApiAccess'}}
        for role,expected in roles.items():
            value=json.loads((ROOT/'config/validation-users'/(role+'.json')).read_text(encoding='utf-8'))
            self.assertEqual('Minimum Access - Salesforce',value['profileName'])
            self.assertFalse(value['generatePassword'])
            self.assertEqual(expected,set(value['permsets']))
            self.assertTrue(value['Email'].endswith('@example.invalid'))
            self.assertNotIn('UserLicenseId',value)

    def test_access_command_cannot_write_to_a_shared_target(self):
        with patch.object(leads,'target',return_value={'alias':'p09-dev','sharedDevelopment':True}),patch.object(leads,'sf') as cli:
            with self.assertRaisesRegex(RuntimeError,'aislado'):
                isolated_env.access('p09-dev')
            cli.assert_not_called()

    def test_policy_copy_uses_real_native_statuses_and_preserves_source(self):
        source=ROOT/'force-app/main/default/customMetadata/P09_Policy.Default.md-meta.xml'
        before=source.read_bytes()
        with tempfile.TemporaryDirectory() as folder:
            report=isolated_env.prepare_install_copy(Path(folder),[{'ApiName':'Open - Not Contacted'}])
            self.assertTrue(report['usesExplicitP09Closed'])
            self.assertEqual([],report['nativeClosedStatuses'])
            path=Path(folder)/source.relative_to(ROOT)
            root=ET.parse(path).getroot();ns={'m':'http://soap.sforce.com/2006/04/metadata'}
            closed=next(x for x in root.findall('m:values',ns) if x.findtext('m:field',namespaces=ns)=='ClosedStatuses__c')
            self.assertEqual('true',closed.find('m:value',ns).get('{http://www.w3.org/2001/XMLSchema-instance}nil'))
        self.assertEqual(before,source.read_bytes())


if __name__=='__main__':unittest.main()
