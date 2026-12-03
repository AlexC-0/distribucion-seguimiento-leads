"""Local orchestration. Every remote operation requires an explicit alias."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
LOCAL = ROOT / '.local'
SF = shutil.which('sf.cmd') or shutil.which('sf')

def sf(*args):
    if not SF:
        raise RuntimeError('Salesforce CLI no disponible.')
    env = dict(os.environ, SF_DISABLE_TELEMETRY='true', SF_AUTOUPDATE_DISABLE='true')
    result = subprocess.run([SF, *args, '--json'], cwd=ROOT, env=env, capture_output=True, text=True, encoding='utf-8')
    try:
        payload = json.loads(result.stdout)
    except json.JSONDecodeError as error:
        raise RuntimeError('Salida de Salesforce CLI no interpretable; no se muestra sin filtrar.') from error
    if result.returncode or payload.get('status'):
        if list(args[:3]) == ['project','deploy','start']:
            LOCAL.mkdir(exist_ok=True)
            (LOCAL/'last-deploy-failure.json').write_text(json.dumps(payload,indent=2)+'\n',encoding='utf-8')
        if list(args[:3]) == ['api','request','rest']:
            LOCAL.mkdir(exist_ok=True)
            result_body=payload.get('result',{})
            safe={'status':payload.get('status'),'message':payload.get('message'),'name':payload.get('name'),'body':result_body.get('body') if isinstance(result_body,dict) else result_body}
            (LOCAL/'last-api-failure.json').write_text(json.dumps(safe,indent=2)+'\n',encoding='utf-8')
            raise RuntimeError(json.dumps(safe,ensure_ascii=False))
        raise RuntimeError(str(payload.get('message') or 'Falló Salesforce CLI; consulte .local/last-deploy-failure.json si corresponde a un despliegue.'))
    return payload['result']

def query(org, soql, tooling=False):
    args = ['data','query','--target-org',org,'--api-version','65.0','--query',soql]
    if tooling:
        args += ['--use-tooling-api']
    return sf(*args)['records']

def records_without_transport(rows):
    if isinstance(rows, list):
        return [records_without_transport(row) for row in rows]
    if isinstance(rows, dict):
        return {key: records_without_transport(value) for key,value in rows.items() if key != 'attributes'}
    return rows

def inspect(org):
    queries = {
        'organization': ('SELECT Id, OrganizationType, IsSandbox, TrialExpirationDate FROM Organization',False),
        'licenses': ('SELECT Name, TotalLicenses, UsedLicenses FROM UserLicense',False),
        'users': ('SELECT Id, IsActive, UserType, ProfileId, Profile.Name, Profile.UserLicense.Name FROM User WHERE IsActive = true',False),
        'assignmentRules': ("SELECT Id, Name, Active FROM AssignmentRule WHERE SobjectType = 'Lead'",False),
        'duplicates': ("SELECT Id, DeveloperName, IsActive FROM DuplicateRule WHERE SobjectType = 'Lead'",False),
        'triggers': ("SELECT Id, Name, Status, Body FROM ApexTrigger WHERE TableEnumOrId = 'Lead'",True),
        'validations': ("SELECT Id, ValidationName, Active, ErrorMessage FROM ValidationRule WHERE EntityDefinition.QualifiedApiName = 'Lead'",True),
        'flows': ('SELECT Id, DeveloperName, ActiveVersionId FROM FlowDefinition',True),
        'leadObjectPermissions': ("SELECT ParentId, Parent.Name, PermissionsRead, PermissionsCreate, PermissionsEdit, PermissionsViewAllRecords, PermissionsModifyAllRecords FROM ObjectPermissions WHERE SobjectType = 'Lead'",False),
        'leadFieldPermissions': ("SELECT ParentId, Field, PermissionsRead, PermissionsEdit FROM FieldPermissions WHERE SobjectType = 'Lead'",False),
    }
    evidence = {'alias':org, 'apiPinned':'65.0', 'queries':{}, 'errors':{}}
    for key,(soql,tooling) in queries.items():
        try:
            evidence['queries'][key] = records_without_transport(query(org,soql,tooling))
        except RuntimeError as error:
            evidence['errors'][key] = str(error)
    try:
        response=sf('api','request','rest','/services/data/','--target-org',org)
        evidence['supportedVersions']=[v['version'] for v in response['body']]
    except (RuntimeError,KeyError) as error:
        evidence['errors']['supportedVersions']=str(error)
    LOCAL.mkdir(exist_ok=True)
    (LOCAL/'inspection.json').write_text(json.dumps(evidence,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    print('Inspección guardada en .local/inspection.json; errores:',len(evidence['errors']))
    print('La inspección no autoriza el destino ni demuestra ausencia de comunicaciones.')

def target(org, operation):
    config=json.loads((LOCAL/'target.json').read_text(encoding='utf-8'))
    if org not in [config.get('alias'), *config.get('commercialAliases', [])] or config.get('purpose') != 'P09 development':
        raise RuntimeError('Falta identificar expresamente el destino de desarrollo P09.')
    organization=query(org,'SELECT Id, OrganizationType, IsSandbox FROM Organization')[0]
    if config.get('organizationId') != organization['Id']:
        raise RuntimeError('La identidad de organización no coincide.')
    if not organization['IsSandbox'] and organization['OrganizationType'] != 'Developer Edition':
        raise RuntimeError('El destino no es Developer Edition ni sandbox; no se permite producción.')
    if operation in ('seed','process','cleanup','deploy','pause-review','install-review'):
        if config.get('automationReviewComplete') is not True or config.get('noRealCommunicationsVerified') is not True:
            raise RuntimeError('Falta comprobar automatizaciones y ausencia de comunicaciones reales.')
    return config

def main():
    parser=argparse.ArgumentParser(description='Operaciones delimitadas P09')
    parser.add_argument('operation',choices=['inspect','validate','deploy','seed','process','cleanup','test','snapshot','pause-review','install-review'])
    parser.add_argument('--org',required=True)
    args=parser.parse_args()
    if args.operation=='inspect':
        inspect(args.org);return
    target(args.org,args.operation)
    if args.operation in ('validate','deploy'):
        command=['project','deploy','start','--target-org',args.org,'--manifest','manifest/package.xml',
            '--test-level','RunSpecifiedTests','--tests','P09_DistributionTest','--tests','P09_SecurityTest','--tests','P09_EngagementTest','--tests','P09_SupervisionTest','--wait','30']
        if args.operation=='validate':command += ['--dry-run']
        result=sf(*command)
        LOCAL.mkdir(exist_ok=True)
        (LOCAL/(args.operation+'-result.json')).write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
        print('Resultado guardado en .local/'+args.operation+'-result.json')
    elif args.operation in ('seed','process','cleanup','pause-review','install-review'):
        filename={'seed':'demo-load.apex','process':'demo-process.apex','cleanup':'demo-cleanup.apex','pause-review':'pause-review.apex','install-review':'install-review.apex'}[args.operation]
        result=sf('apex','run','--target-org',args.org,'--file',str(ROOT/'scripts/apex'/filename),'--api-version','65.0')
        if not result.get('success') or not result.get('compiled'):
            raise RuntimeError('La ejecución Apex no terminó correctamente.')
        LOCAL.mkdir(exist_ok=True)
        (LOCAL/(args.operation+'-result.json')).write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
        print('Operación Apex completada:',args.operation)
    elif args.operation=='test':
        result=sf('apex','run','test','--target-org',args.org,'--class-names','P09_DistributionTest,P09_SecurityTest,P09_EngagementTest,P09_SupervisionTest',
            '--result-format','json','--code-coverage','--wait','30','--output-dir',str(LOCAL/'apex-tests'))
        (LOCAL/'test-result.json').write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
        print('Resultados en .local/apex-tests y .local/test-result.json')
    elif args.operation=='snapshot':
        # Retrieval is written outside force-app and is never part of a deployment.
        result=sf('project','retrieve','start','--target-org',args.org,'--manifest','manifest/inspection.xml',
            '--target-metadata-dir',str(LOCAL/'baseline'),'--unzip','--wait','30')
        print('Estado previo recuperado en .local/baseline')

if __name__=='__main__':
    try:main()
    except (RuntimeError,OSError,ValueError) as error:
        print(str(error),file=sys.stderr);sys.exit(1)
