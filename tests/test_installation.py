"""Installation regressions: incomplete packages and destructive repeated demo loads."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
import check_package
import demo_final


class InstallationChecks(unittest.TestCase):
    def package(self, folder, kind, member):
        xml = '<Package xmlns="http://soap.sforce.com/2006/04/metadata"><types><members>' + member + '</members><name>' + kind + '</name></types><version>65.0</version></Package>'
        p = Path(folder) / 'package.xml'
        p.write_text(xml, encoding='utf-8')
        return p

    def test_manifest_with_missing_class_is_not_success(self):
        with tempfile.TemporaryDirectory() as folder:
            manifest = self.package(folder, 'ApexClass', 'P09_Absent')
            with self.assertRaisesRegex(RuntimeError, 'ausente'):
                check_package.verify(folder, manifest)

    def test_existing_object_without_required_field_is_not_success(self):
        with tempfile.TemporaryDirectory() as folder:
            manifest = self.package(folder, 'CustomField', 'Lead.P09_Key__c')
            obj = Path(folder) / 'objects'
            obj.mkdir()
            (obj / 'Lead.object').write_text('<CustomObject xmlns="http://soap.sforce.com/2006/04/metadata"/>', encoding='utf-8')
            with self.assertRaisesRegex(RuntimeError, 'Subcomponente ausente'):
                check_package.verify(folder, manifest)

    def test_repeated_load_never_writes_existing_assignments(self):
        original = {key: {'Id': key, 'OwnerId': 'original', 'P09_Revision__c': 19} for key in demo_final.CASES}
        with patch.object(demo_final, 'rows', return_value=original), patch.object(demo_final, 'http') as remote:
            result, count = demo_final.ensure({'org': 'explicit'})
            self.assertEqual((original, 0), (result, count))
            remote.assert_not_called()

    def test_partial_load_only_inserts_missing_keys_without_control_fields(self):
        prior = {key: {'Id': key} for key in demo_final.CASES if key != 'B'}
        with patch.object(demo_final, 'rows', side_effect=[prior, {**prior, 'B': {'Id': 'new'}}]), patch.object(demo_final, 'http', return_value=[{'success': True, 'id': 'new'}]) as remote:
            _, count = demo_final.ensure({'org': 'explicit'})
            payload = remote.call_args.args[2]
            self.assertEqual(1, count)
            self.assertTrue(payload['allOrNone'])
            self.assertEqual(1, len(payload['records']))
            self.assertEqual('P09-FINAL-B', payload['records'][0]['P09_Key__c'])
            self.assertNotIn('OwnerId', payload['records'][0])
            self.assertNotIn('P09_AcceptanceDue__c', payload['records'][0])

    def test_empty_action_receipts_are_never_success(self):
        for response in [{}, {'isSuccess': True, 'outputValues': {}}, {'isSuccess': True, 'outputValues': {'leadId': 'other', 'status': 'ACCEPTED'}}]:
            with self.subTest(response=response),patch.object(demo_final, 'invoke', return_value=response):
                with self.assertRaises(RuntimeError):
                    demo_final.action({'org': 'explicit'}, 'P09_AcceptAction', {'leadId': 'expected'})

    def test_two_old_tasks_do_not_complete_the_new_assignment(self):
        events = [{'Operation__c': 'REASSIGN'}]
        old = [{'IsClosed': True, 'P09_AssignmentKey__c': 'old'}] * 2
        self.assertFalse(demo_final.completed_journey(events, old))
        self.assertFalse(demo_final.completed_journey(events, old + [{'IsClosed': True, 'P09_AssignmentKey__c': None}]))
        self.assertTrue(demo_final.completed_journey(events, old + [{'IsClosed': True, 'P09_AssignmentKey__c': 'new'}]))

    def test_nonfictitious_collision_stops_before_writing(self):
        with patch.object(demo_final, 'query', return_value=[{'Company': 'OTHER', 'P09_Key__c': 'P09-FINAL-A'}]), patch.object(demo_final, 'http') as remote:
            with self.assertRaisesRegex(RuntimeError, 'no ficticios'):
                demo_final.ensure({'org': 'explicit'})
            remote.assert_not_called()


if __name__ == '__main__':
    unittest.main()
