"""Local compatibility checks for display names, persisted scope and navigation."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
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
import isolated_env
import leads


class EditorialContracts(unittest.TestCase):
    def test_relationship_labels_preserve_installed_names_and_targets(self):
        relationships = {
            'Lead/fields/P09_AcceptedBy__c': ('Aceptaciones de leads', 'P09_Acceptances', 'User'),
            'Lead/fields/P09_LastDecision__c': ('Detalle de última decisión', 'P09_LastDecisionLeads', 'P09_Decision__c'),
            'P09_Commercial__c/fields/User__c': ('Habilitaciones comerciales', 'P09_Commercials', 'User'),
            'P09_Decision__c/fields/Lead__c': ('Decisiones de distribución', 'P09_Decisions', 'Lead'),
        }
        for path, (label, name, target) in relationships.items():
            tree = ET.parse(BASE / f'objects/{path}.field-meta.xml').getroot()
            with self.subTest(path=path):
                self.assertEqual(label, tree.findtext('m:relationshipLabel', namespaces=NS))
                self.assertEqual(name, tree.findtext('m:relationshipName', namespaces=NS))
                self.assertEqual(path.split('/')[-1], tree.findtext('m:fullName', namespaces=NS))
                self.assertEqual(target, tree.findtext('m:referenceTo', namespaces=NS))
        rule = ET.parse(ROOT / 'validation-access/mdapi/sharingRules/Lead.sharingRules').getroot().find('m:sharingCriteriaRules', NS)
        self.assertEqual('Supervisión de leads en validación aislada', rule.findtext('m:label', namespaces=NS))
        self.assertEqual('P09_ValidationSupervisors', rule.findtext('m:fullName', namespaces=NS))
        self.assertEqual('Edit', rule.findtext('m:accessLevel', namespaces=NS))
        self.assertEqual('P09_Supervisors', rule.findtext('m:sharedTo/m:group', namespaces=NS))
        criteria = rule.findall('m:criteriaItems', NS)
        self.assertEqual(1, len(criteria))
        self.assertEqual(['P09_Key__c', 'startsWith', 'P09-'], [criteria[0].findtext('m:' + tag, namespaces=NS) for tag in ['field', 'operation', 'value']])

    def test_trigger_errors_describe_effects_and_keep_diagnostic_markers(self):
        expected = {
            'P09_CommercialGuard': ['Eliminar habilitaciones comerciales requiere permiso de administración.'],
            'P09_DecisionGuard': ['Las decisiones se registran únicamente mediante las acciones autorizadas.',
                                  'El historial de decisiones es inmutable.', 'El historial de decisiones es inmutable.'],
            'P09_LeadGuard': ['La eliminación del lead requiere una limpieza delimitada que proteja su historial.'],
            'P09_TaskGuard': ['El seguimiento completado se registra mediante la acción autorizada y su historial es inmutable. ['],
        }
        for name, messages in expected.items():
            source = (BASE / f'triggers/{name}.trigger').read_text(encoding='utf-8')
            self.assertEqual(messages, re.findall(r"\.addError\('([^']*)'", source), name)
            self.assertTrue(all('P09' not in message for message in messages))
        task = (BASE / 'triggers/P09_TaskGuard.trigger').read_text(encoding='utf-8')
        self.assertIn("String.valueOf(Trigger.operationType)+':'+(Trigger.isInsert?P09_Distribution.taskInsertMismatch(item):'IMMUTABLE')+']'", task)
        distribution = (BASE / 'classes/P09_Distribution.cls').read_text(encoding='utf-8')
        self.assertIn("if(wanted==null){return 'NO_REQUEST';}", distribution)

    def test_operation_messages_distinguish_prose_from_api_identifiers(self):
        for filename in ['demo-cleanup.apex', 'enable-commercial.apex', 'install-review.apex', 'pause-review.apex']:
            source = (ROOT / 'scripts/apex' / filename).read_text(encoding='utf-8')
            # Queries and API names are not prose; inspect human-facing literals only.
            for literal in re.findall(r"'([^']*)'", source):
                if ' ' in literal and not literal.startswith('SELECT '):
                    self.assertNotRegex(literal, r'\bP09\b', filename)
        schedule = (BASE / 'classes/P09_ReviewSchedule.cls').read_text(encoding='utf-8')
        self.assertIn("checkPermission('P09_Admin')", schedule)
        self.assertIn('Configurar la revisión diaria requiere permiso de administración.', schedule)
        self.assertIn("System.schedule('P09_DailyReview'", schedule)

    def test_generated_apex_keeps_roles_and_uses_functional_messages(self):
        registry = {role: {'id': '005' + str(number).zfill(12) + 'AAA'}
                    for number, role in enumerate(['commercial-a', 'commercial-b', 'supervisor'], 1)}
        config = {'administratorUserId': '005000000000004AAA'}
        with tempfile.TemporaryDirectory() as folder:
            local = Path(folder)
            (local / 'users.json').write_text(json.dumps(registry), encoding='utf-8')
            with patch.object(isolated_env, 'isolated_admin', return_value=config), \
                    patch.object(leads, 'evidence_dir', return_value=local), \
                    patch.object(leads, 'query', return_value=[{'PermissionSet': {'Name': name}} for name in ['P09_Administrator', 'P09_Automation']]), \
                    patch.object(leads, 'sf') as cli, patch.object(isolated_env, 'run_apex') as runner:
                isolated_env.configure('explicit-isolated')
                cli.assert_not_called()
                self.assertEqual(2, runner.call_count)
                members, commercials = [call.args[2] for call in runner.call_args_list]
        for name in ['P09_Team_A', 'P09_Team_B', 'P09_Incidents', 'P09_Supervisors']:
            self.assertIn(name, members)
        self.assertIn('Faltan colas o el grupo de supervisión de leads.', members)
        self.assertIn('Membresías nuevas en colas y grupo de supervisión ', members)
        self.assertIn('Habilitaciones comerciales nuevas ', commercials)
        self.assertIn('P09_Commercial__c', commercials)
        for source in [members, commercials]:
            self.assertNotIn('P09:', source)

    def test_isolated_verdict_and_current_guides_are_consistent(self):
        guide = (ROOT / 'docs/ISOLATED_VALIDATION.md').read_text(encoding='utf-8')
        self.assertIn('V1 cerrada técnicamente el **03/12/2026**, con **C1–C9 acreditados**.', guide)
        self.assertIn('caducidad registrada de la scratch org es el **02/01/2027**', guide)
        self.assertIn('Su disponibilidad actual no se comprobó en esta revisión', guide)
        self.assertNotIn('V1 candidata', guide)
        self.assertNotIn('scratch org disponible hasta', guide)
        for path in ['AGENTS.md', 'docs/INSTALLATION.md', 'docs/TESTING_AND_DEMO.md', 'docs/PROJECT_EVIDENCE.md', 'docs/ISOLATED_VALIDATION.md', 'docs/STATUS.md']:
            self.assertNotRegex((ROOT / path).read_text(encoding='utf-8'), r'(?i)\b(?:identidad|identidades|planificación|habilitación|habilitaciones|administración) P09\b', path)
        self.assertNotIn('El staging, commit y push quedan a cargo', (ROOT / 'docs/STATUS.md').read_text(encoding='utf-8'))

    def test_six_original_evidence_sources_remain_intact(self):
        # SHA-256 over UTF-8 text with normalized newlines, from the reviewed base.
        expected = {
            'isolated-validation-results.md': 'c60528b38a9b5a32f2439e48904f857b2cb7015ad6032ad0acf52227e07fd396',
            'isolated-validation-summary.json': '23903e28e9ea61f1da8677162c2579acc90819d124b631a0312f00866b6f4192',
            'local-checks.txt': 'e400b0bee624fdefb27e346c3f63201498a0ec443e2bebcb45136d97bf3cd02e',
            'phase2-results.md': '8caa92ca264e669d63f82c157b0f43e86aa44bbba8f495585bfafceb56a0f63d',
            'phase3-results.md': '3581c8cd768863f4a6a509966b0a9ecdd4a58788c52c34d7d24cebf93ff91351',
            'phase4-results.md': '8a470b0fd8e60f3f9ed5948f638081888cf6645e5b1feb0040ed300c0e87e05e',
        }
        for name, digest in expected.items():
            text = (ROOT / 'docs/evidence' / name).read_text(encoding='utf-8')
            self.assertEqual(digest, hashlib.sha256(text.encode('utf-8')).hexdigest(), name)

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
