"""Structural contracts for the actual deployable metadata; no Salesforce emulation."""
from pathlib import Path
import json
import re
import unittest
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'force-app/main/default'
NS={'m':'http://soap.sforce.com/2006/04/metadata'}

def read(path):return ET.parse(BASE/path).getroot()
def value(tree,name):return tree.findtext('m:'+name,namespaces=NS)

class MetadataContracts(unittest.TestCase):
    def test_all_xml_well_formed_and_namespaced(self):
        files=list(BASE.rglob('*.xml'))+list((ROOT/'manifest').glob('*.xml'))
        self.assertGreater(len(files),50)
        for path in files:
            with self.subTest(path=path.name):self.assertTrue(ET.parse(path).getroot().tag.startswith('{'+NS['m']+'}'))

    def test_manifest_has_no_broad_or_foreign_deployment(self):
        package=ET.parse(ROOT/'manifest/package.xml').getroot()
        entries={value(t,'name'):[m.text for m in t.findall('m:members',NS)] for t in package.findall('m:types',NS)}
        self.assertEqual(['Lead.P09_Distribution'],entries['AssignmentRule'])
        self.assertNotIn('AssignmentRules',entries)
        self.assertNotIn('Profile',entries)
        self.assertNotIn('Settings',entries)
        for members in entries.values():
            for member in members:self.assertIn('P09',member);self.assertNotIn('*',member)
        self.assertEqual({obj+'.'+p.name.split('.')[0] for obj in ['Lead','Activity'] for p in (BASE/f'objects/{obj}/fields').glob('*.xml')},set(entries['CustomField']))
        self.assertEqual({p.stem for p in (BASE/'classes').glob('*.cls')},set(entries['ApexClass']))
        self.assertEqual({p.stem for p in (BASE/'triggers').glob('*.trigger')},set(entries['ApexTrigger']))

    def test_rule_is_inactive_ordered_and_scoped(self):
        rule=read('assignmentRules/Lead.assignmentRules-meta.xml').find('m:assignmentRule',NS)
        self.assertEqual('false',value(rule,'active'))
        rows=rule.findall('m:ruleEntry',NS)
        self.assertEqual(['P09_Incidents','P09_Team_A','P09_Team_B','P09_Incidents'],[value(e,'assignedTo') for e in rows])
        for entry in rows:
            self.assertIn('NOT(ISBLANK(P09_Key__c))',value(entry,'formula'))
            self.assertEqual('Queue',value(entry,'assignedToType'))
            self.assertIsNone(value(entry,'notifyCcRecipients'))
        self.assertIn('NO_ELIGIBLE',value(rows[0],'formula'));self.assertIn('"NORTE"',value(rows[1],'formula'));self.assertIn('"SOFTWARE"',value(rows[1],'formula'))
        self.assertIn('"SUR"',value(rows[2],'formula'));self.assertIn('"SERVICIOS"',value(rows[2],'formula'))
        self.assertEqual('NOT(ISBLANK(P09_Key__c))',value(rows[3],'formula'))

    def test_domains_and_required_validation(self):
        for name,expected in [('P09_Territory__c',{'NORTE','SUR'}),('P09_Specialty__c',{'SOFTWARE','SERVICIOS'})]:
            tree=read('objects/Lead/fields/'+name+'.field-meta.xml')
            self.assertEqual('true',tree.findtext('m:valueSet/m:restricted',namespaces=NS))
            self.assertEqual(expected,{v.findtext('m:fullName',namespaces=NS) for v in tree.findall('m:valueSet/m:valueSetDefinition/m:value',NS)})
        validation=read('objects/Lead/validationRules/P09_ValidDistribution.validationRule-meta.xml')
        self.assertEqual('true',value(validation,'active'))
        self.assertIn('P09_Key__c',value(validation,'errorConditionFormula'))

    def test_native_interface_roles_enable_lightning_without_setup_or_data_administration(self):
        for role in ['P09_Operator','P09_Administrator','P09_Receiver','P09_Supervisor']:
            root=read('permissionsets/'+role+'.permissionset-meta.xml')
            permissions={x.findtext('m:name',namespaces=NS) for x in root.findall('m:userPermissions',NS) if x.findtext('m:enabled',namespaces=NS)=='true'}
            self.assertIn('LightningExperienceUser',permissions)
            self.assertFalse(permissions.intersection({'ModifyAllData','ViewAllData','ManageUsers','ViewSetup','AuthorApex'}))

    def test_minimum_permissions_and_read_only_history(self):
        inputs={'Lead.P09_Key__c','Lead.P09_Territory__c','Lead.P09_Specialty__c','Lead.P09_Closed__c','Lead.FirstName','Lead.Status'}
        for p in (BASE/'permissionsets').glob('*.xml'):
            tree=ET.parse(p).getroot()
            for item in tree.findall('m:objectPermissions',NS):
                self.assertEqual('false',value(item,'modifyAllRecords'));self.assertEqual('false',value(item,'viewAllRecords'))
                if value(item,'object')=='P09_Decision__c':
                    for action in ['allowCreate','allowEdit','allowDelete']:self.assertEqual('false',value(item,action))
            for item in tree.findall('m:fieldPermissions',NS):
                field=value(item,'field')
                if field.startswith('Lead.') and field not in inputs:self.assertEqual('false',value(item,'editable'))
                obj,name=field.split('.')
                if obj=='Task':obj='Activity'
                if name.startswith('P09_') or obj.startswith('P09_'):self.assertTrue((BASE/f'objects/{obj}/fields/{name}.field-meta.xml').exists(),field)
        receiver=read('permissionsets/P09_Receiver.permissionset-meta.xml')
        self.assertEqual({'P09_Receive','P09_Followup'},{value(x,'name') for x in receiver.findall('m:customPermissions',NS)})

    def test_queues_do_not_enable_notifications_or_embed_users(self):
        for p in (BASE/'queues').glob('*.xml'):
            tree=ET.parse(p).getroot()
            self.assertEqual('false',value(tree,'doesSendEmailToMembers'))
            self.assertIsNone(tree.find('m:queueMembers',NS));self.assertIsNone(tree.find('m:email',NS))

    def test_unique_keys_and_review_visibility(self):
        for obj,name in [('Lead','P09_Key__c'),('P09_Decision__c','EventKey__c'),('P09_Commercial__c','UserKey__c')]:
            tree=read(f'objects/{obj}/fields/{name}.field-meta.xml')
            self.assertEqual('true',value(tree,'unique'));self.assertEqual('true',value(tree,'externalId'))
        review=read('objects/Lead/fields/P09_RequiresReview__c.field-meta.xml')
        self.assertIn('CASESAFEID(OwnerId)',value(review,'formula'))
        self.assertIn('P09_DataChanged__c',value(review,'formula'))
        incidents=read('objects/Lead/listViews/P09_Incidents.listView-meta.xml')
        self.assertIn('P09_RequiresReview__c',[value(x,'field') for x in incidents.findall('m:filters',NS)])

    def test_flow_paths_and_quick_action(self):
        tree=read('flows/P09_ProcessLead.flow-meta.xml')
        nodes={value(n,'name') for tag in ['screens','actionCalls'] for n in tree.findall('m:'+tag,NS)}
        for tag in ['connector','faultConnector']:
            for ref in tree.findall('.//m:'+tag+'/m:targetReference',NS):self.assertIn(ref.text,nodes)
        self.assertEqual('DefaultMode',value(tree,'runInMode'))
        self.assertEqual('P09_DistributeAction',tree.findtext('m:actionCalls/m:actionName',namespaces=NS))
        self.assertEqual('P09_ProcessLead',value(read('quickActions/Lead.P09_Process.quickAction-meta.xml'),'flowDefinition'))

    def test_flow_xml_preserves_inherited_element_order(self):
        tree=read('flows/P09_ProcessLead.flow-meta.xml')
        for node in tree.findall('m:screens',NS)+tree.findall('m:actionCalls',NS):
            tags=[c.tag.split('}')[-1] for c in node]
            self.assertEqual(['name','label','locationX','locationY'],tags[:4])
        for field in tree.findall('.//m:fields',NS):self.assertEqual('name',field[0].tag.split('}')[-1])

    def test_salesforce_lookup_and_quick_action_constraints(self):
        for path in BASE.glob('objects/*/fields/*.xml'):
            tree=ET.parse(path).getroot()
            if value(tree,'referenceTo') in ['User','Lead']:self.assertNotEqual('Restrict',value(tree,'deleteConstraint'))
        for path in (BASE/'quickActions').glob('*.xml'):self.assertEqual('false',value(ET.parse(path).getroot(),'optionsCreateFeedItem'))
        for path in (BASE/'objects/Lead/listViews').glob('*.xml'):self.assertNotIn('LEAD_OWNER',path.read_text())

    def test_followup_and_acceptance_metadata_contracts(self):
        for path in (BASE/'objects/Activity/fields').glob('*.xml'):
            tree=ET.parse(path).getroot();self.assertNotEqual('true',value(tree,'unique'));self.assertNotEqual('true',value(tree,'externalId'))
        for name in ['P09_AcceptLead','P09_RecordFollowup']:
            tree=read('flows/'+name+'.flow-meta.xml');self.assertEqual('DefaultMode',value(tree,'runInMode'))
            save=next(node for node in tree.findall('m:actionCalls',NS) if value(node,'name')=='Save')
            inputs={value(node,'name'):node.findtext('m:value/m:elementReference',namespaces=NS) for node in save.findall('m:inputParameters',NS)}
            self.assertEqual('Prepare.expectedOwnerId',inputs['expectedOwnerId']);self.assertEqual('Prepare.expectedRevision',inputs['expectedRevision'])
            if name=='P09_RecordFollowup':self.assertEqual('Prepare.requestKey',inputs['requestKey'])
        receiver=read('permissionsets/P09_Receiver.permissionset-meta.xml')
        for node in receiver.findall('m:fieldPermissions',NS):
            if value(node,'field').startswith('Task.P09_'):self.assertEqual('false',value(node,'editable'))

    def test_version_consistency(self):
        version=json.loads((ROOT/'sfdx-project.json').read_text())['sourceApiVersion']
        self.assertEqual('65.0',version)
        for path in list((BASE/'classes').glob('*-meta.xml'))+list((BASE/'triggers').glob('*-meta.xml')):
            self.assertEqual(version,value(ET.parse(path).getroot(),'apiVersion'))

if __name__=='__main__':unittest.main()
