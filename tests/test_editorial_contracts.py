"""Local compatibility checks for display names, persisted scope and navigation."""
import json
from pathlib import Path
import re
import subprocess
import sys
import unittest
from unittest.mock import patch
from urllib.parse import unquote
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / 'force-app/main/default'
NS = {'m': 'http://soap.sforce.com/2006/04/metadata'}
DEMO_KEYS = {'P09-DEMO-A', 'P09-DEMO-B', 'P09-DEMO-NONE', 'P09-DEMO-EMPTY'}
sys.path.insert(0, str(ROOT / 'scripts'))
import demo_final


class EditorialContracts(unittest.TestCase):
    def test_demo_loader_preserves_keys_and_uses_names_only_on_insert(self):
        source = (ROOT / 'scripts/apex/demo-load.apex').read_text(encoding='utf-8')
        keys = re.search(r'Set<String> keys = new Set<String>\{([^}]+)', source)[1]
        self.assertEqual(DEMO_KEYS, set(re.findall(r"'([^']+)'", keys)))
        names = dict(re.findall(r"'(P09-DEMO-[A-Z]+)'=>'([^']+)'", source))
        self.assertEqual(DEMO_KEYS, set(names))
        self.assertTrue(all(not name.startswith('P09-') for name in names.values()))
        self.assertIn('SELECT P09_Key__c FROM Lead WHERE P09_Key__c IN :keys WITH USER_MODE', source)
        self.assertLess(source.index('if (present.contains(key)) { continue; }'), source.index('fresh.add('))
        self.assertIn('LastName=names.get(key)', source)
        self.assertNotRegex(source, r'(?i)\b(update|upsert|delete)\b')

    def test_old_final_name_is_recovered_by_key_and_unrelated_row_is_excluded(self):
        legacy = {'Id': 'legacy', 'Company': 'P09 FICTICIO', 'LastName': 'P09-FINAL-A',
                  'P09_Key__c': 'P09-FINAL-A', 'OwnerId': 'kept', 'P09_Revision__c': 19}
        outside = {**legacy, 'Id': 'foreign', 'LastName': demo_final.NAMES['A'], 'P09_Key__c': 'OTHER-A'}
        database = [legacy.copy(), outside.copy()]

        def query(org, soql):
            self.assertIn('WHERE P09_Key__c IN (', soql)
            self.assertNotIn('LastName', soql)
            keys = set(re.findall(r"'(P09-FINAL-[A-Z]+)'", soql))
            return [row.copy() for row in database if row['P09_Key__c'] in keys]

        def create(context, url, body):
            result = []
            for record in body['records']:
                self.assertNotEqual(legacy['P09_Key__c'], record['P09_Key__c'])
                self.assertNotEqual(record['LastName'], record['P09_Key__c'])
                row = {**record, 'Id': 'new-' + record['P09_Key__c']}
                database.append(row)
                result.append({'success': True, 'id': row['Id']})
            return result

        with patch.object(demo_final, 'query', side_effect=query), patch.object(demo_final, 'http', side_effect=create) as remote:
            rows, inserted = demo_final.ensure({'org': 'explicit'})
            self.assertEqual(4, inserted)
            self.assertEqual(legacy, rows['A'])
            self.assertEqual(set(demo_final.CASES), set(rows))
            rows_again, inserted_again = demo_final.ensure({'org': 'explicit'})
            self.assertEqual((rows, 0), (rows_again, inserted_again))
            self.assertEqual(1, remote.call_count)
        self.assertEqual(legacy, database[0])
        self.assertEqual(outside, database[1])

    def test_cleanup_selects_exact_keys_and_company_independently_of_names(self):
        source = (BASE / 'classes/P09_Distribution.cls').read_text(encoding='utf-8')
        selector = re.search(r'List<Lead> demo = \[SELECT Id FROM Lead WHERE (.*?) FOR UPDATE\]', source)[1]
        match = re.fullmatch(r"P09_Key__c IN \(([^)]+)\) AND Company = '([^']+)'", selector)
        self.assertIsNotNone(match)
        keys = set(re.findall(r"'([^']+)'", match[1]))
        self.assertEqual(DEMO_KEYS, keys)
        self.assertEqual('P09 FICTICIO', match[2])
        samples = [
            ('old', 'P09-DEMO-A', 'P09 FICTICIO', 'P09-DEMO-A'),
            ('new', 'P09-DEMO-B', 'P09 FICTICIO', 'Bruno Molina'),
            ('foreign-company', 'P09-DEMO-NONE', 'OTHER', 'Clara Vega'),
            ('foreign-key', 'OTHER', 'P09 FICTICIO', 'Alba Serrano'),
            ('final', 'P09-FINAL-A', 'P09 FICTICIO', 'Elena Rivas'),
            ('race', 'P09-RACE-ISO-ACCEPT', 'P09 FICTICIO', 'Julia Robles'),
        ]
        selected = [identity for identity, key, company, name in samples if key in keys and company == match[2]]
        self.assertEqual(['old', 'new'], selected)

    def test_persisted_prefix_and_login_identifiers_remain_compatible(self):
        for name in ['P09_Integrity', 'P09_Distribution']:
            source = (BASE / f'classes/{name}.cls').read_text(encoding='utf-8')
            self.assertIn(".startsWith('P09-')", source)
        for role, alias in [('commercial-a', 'p9vala'), ('commercial-b', 'p9valb'), ('supervisor', 'p9vals')]:
            fixture = json.loads((ROOT / f'config/validation-users/{role}.json').read_text(encoding='utf-8'))
            self.assertEqual(f'p09-{role}@example.invalid', fixture['Username'])
            self.assertEqual(f'p09-{role}@example.invalid', fixture['Email'])
            self.assertEqual(alias, fixture['Alias'])
            self.assertNotEqual('P09', fixture['FirstName'])

    def test_isolated_seed_preserves_old_rows_and_rejects_foreign_collisions(self):
        # Execute the real loader with in-memory transports; never load the CLI SDK.
        result = subprocess.run(['node', str(ROOT / 'tests/isolated_seed_contract.cjs')],
                                cwd=ROOT, capture_output=True, text=True, encoding='utf-8')
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)

    def test_navigation_labels_match_consumers_and_interviews_keep_date(self):
        expected = {
            'applications/P09_Leads.app-meta.xml': 'Distribución y seguimiento de leads',
            'tabs/P09_CommercialActions.tab-meta.xml': 'Gestión comercial',
            'tabs/P09_Supervision.tab-meta.xml': 'Supervisión de leads',
            'flows/P09_CommercialDesk.flow-meta.xml': 'Gestión comercial',
            'flows/P09_SupervisorDesk.flow-meta.xml': 'Supervisión de leads',
        }
        readme = (ROOT / 'README.md').read_text(encoding='utf-8')
        for path, label in expected.items():
            self.assertEqual(label, ET.parse(BASE / path).getroot().findtext('m:label', namespaces=NS))
            self.assertIn(label, readme)
        for path in (BASE / 'flows').glob('*.xml'):
            flow = ET.parse(path).getroot()
            self.assertIn('{!$Flow.CurrentDateTime}', flow.findtext('m:interviewLabel', namespaces=NS))
        for tab, flow in [('P09_CommercialActions', 'P09_CommercialDesk'), ('P09_Supervision', 'P09_SupervisorDesk')]:
            self.assertEqual('/flow/' + flow, ET.parse(BASE / f'tabs/{tab}.tab-meta.xml').getroot().findtext('m:url', namespaces=NS))

    def test_all_flow_and_permission_references_resolve(self):
        for path in (BASE / 'flows').glob('*.xml'):
            flow = ET.parse(path).getroot()
            names = {node.findtext('m:name', namespaces=NS) for node in flow}
            for ref in flow.findall('.//m:targetReference', NS):
                self.assertIn(ref.text, names, path.name)
            for ref in flow.findall('m:subflows/m:flowName', NS):
                self.assertTrue((BASE / f'flows/{ref.text}.flow-meta.xml').exists(), ref.text)
            for call in flow.findall('m:actionCalls', NS):
                if call.findtext('m:actionType', namespaces=NS) == 'apex':
                    name = call.findtext('m:actionName', namespaces=NS)
                    self.assertTrue((BASE / f'classes/{name}.cls').exists(), name)
        for path in (BASE / 'permissionsets').glob('*.xml'):
            tree = ET.parse(path).getroot()
            for tag, folder, extension in [('apexClass', 'classes', '.cls'), ('flow', 'flows', '.flow-meta.xml'), ('application', 'applications', '.app-meta.xml'), ('tab', 'tabs', '.tab-meta.xml')]:
                for ref in tree.findall('.//m:' + tag, NS):
                    if ref.text.startswith('P09_'):
                        self.assertTrue((BASE / folder / (ref.text + extension)).exists(), ref.text)

    def test_policy_and_schedule_remain_24_72_hours_and_daily_draft(self):
        policy = ET.parse(BASE / 'customMetadata/P09_Policy.Default.md-meta.xml').getroot()
        values = {row.findtext('m:field', namespaces=NS): row.findtext('m:value', namespaces=NS) for row in policy.findall('m:values', NS)}
        self.assertEqual(('24', '72'), (values['AcceptanceHours__c'], values['FollowupHours__c']))
        daily = ET.parse(BASE / 'flows/P09_DailyReview.flow-meta.xml').getroot()
        self.assertEqual('Draft', daily.findtext('m:status', namespaces=NS))
        self.assertIn("'0 0 7 * * ?'", (BASE / 'classes/P09_ReviewSchedule.cls').read_text(encoding='utf-8'))
        self.assertEqual(3, len(list((BASE / 'queues').glob('*.xml'))))

    def test_editable_markdown_links_and_anchors_resolve(self):
        def anchors(text):
            return {re.sub(r'[^\w\- ]', '', title.lower()).replace(' ', '-') for title in re.findall(r'^#{1,6}\s+(.+)$', text, flags=re.M)}

        for path in [ROOT / 'README.md', ROOT / 'AGENTS.md', *(ROOT / 'docs').glob('*.md')]:
            for link in re.findall(r'\[[^\]]+\]\(([^)]+)\)', path.read_text(encoding='utf-8')):
                if re.match(r'[a-z]+:', link):
                    continue
                file, _, anchor = unquote(link).partition('#')
                destination = (path.parent / file).resolve() if file else path
                self.assertTrue(destination.is_file(), f'{path.name}: {link}')
                if anchor:
                    self.assertIn(anchor, anchors(destination.read_text(encoding='utf-8')), f'{path.name}: {link}')


if __name__ == '__main__':
    unittest.main()
