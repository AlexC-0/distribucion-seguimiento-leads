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
_TARGET_CONFIG = None

def select_target_config(path=None):
    global _TARGET_CONFIG
    selected = None if path is None else (ROOT / path).resolve()
    if selected is not None and (not selected.is_relative_to(LOCAL.resolve()) or not selected.is_file()):
        raise RuntimeError('La configuración seleccionada debe existir dentro de .local.')
    _TARGET_CONFIG = selected

def target_config_path():
    return _TARGET_CONFIG or LOCAL.joinpath('target.json')

def evidence_dir():
    return _TARGET_CONFIG.parent if _TARGET_CONFIG is not None else LOCAL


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
            evidence_dir().mkdir(parents=True,exist_ok=True)
            (evidence_dir()/'last-deploy-failure.json').write_text(json.dumps(payload,indent=2)+'\n',encoding='utf-8')
        if list(args[:3]) == ['api','request','rest']:
            evidence_dir().mkdir(parents=True,exist_ok=True)
            result_body=payload.get('result',{})
            safe={'status':payload.get('status'),'message':payload.get('message'),'name':payload.get('name'),'body':result_body.get('body') if isinstance(result_body,dict) else result_body}
            (evidence_dir()/'last-api-failure.json').write_text(json.dumps(safe,indent=2)+'\n',encoding='utf-8')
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
    evidence_dir().mkdir(parents=True,exist_ok=True)
    (evidence_dir()/'inspection.json').write_text(json.dumps(evidence,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    print('Inspección guardada en',str((evidence_dir()/'inspection.json').relative_to(ROOT)),'; errores:',len(evidence['errors']))
    print('La inspección no autoriza el destino ni demuestra ausencia de comunicaciones.')

def target(org, operation):
    config=json.loads(target_config_path().read_text(encoding='utf-8'))
    if org not in [config.get('alias'), *config.get('commercialAliases', [])] or config.get('purpose') != 'P09 development':
        raise RuntimeError('Falta identificar expresamente el destino de desarrollo del circuito de leads.')
    if config.get('environment') == 'scratch-validation' and org != config['alias']:
        # Minimum-access actors need no permission to inspect organization setup.
        identity=sf('api','request','rest','/services/oauth2/userinfo','--target-org',org,'--method','GET')['body']
        registry=json.loads((evidence_dir()/'users.json').read_text(encoding='utf-8'))
        expected=[person for person in registry.values() if person.get('alias') == org]
        if len(expected)!=1 or identity.get('organization_id')!=config.get('organizationId') or identity.get('user_id')!=expected[0].get('id'):
            raise RuntimeError('La sesión restringida no coincide con su identidad u organización registradas.')
        organization=query(config['alias'],'SELECT Id, OrganizationType, IsSandbox FROM Organization')[0]
    else:
        organization=query(org,'SELECT Id, OrganizationType, IsSandbox FROM Organization')[0]
    if config.get('organizationId') != organization['Id']:
        raise RuntimeError('La identidad de organización no coincide.')
    if config.get('environment') == 'scratch-validation':
        from validation_target import verify_isolated
        shared=json.loads(LOCAL.joinpath('target.json').read_text(encoding='utf-8'))
        verify_isolated(config,organization,shared,query)
    elif not organization['IsSandbox'] and organization['OrganizationType'] != 'Developer Edition':
        raise RuntimeError('El destino no es Developer Edition ni sandbox; no se permite producción.')
    if operation in ('seed','process','cleanup','deploy','pause-review','install-review'):
        if config.get('automationReviewComplete') is not True or config.get('noRealCommunicationsVerified') is not True:
            raise RuntimeError('Falta comprobar automatizaciones y ausencia de comunicaciones reales.')
    return config

def main():
    parser=argparse.ArgumentParser(description='Operaciones delimitadas de distribución y seguimiento de leads')
    parser.add_argument('operation',choices=['inspect','validate','deploy','seed','process','cleanup','test','snapshot','pause-review','install-review'])
    parser.add_argument('--org',required=True)
    parser.add_argument('--target-config',help='Archivo privado explícito; por defecto .local/target.json.')
    args=parser.parse_args()
    select_target_config(args.target_config)
    if args.operation=='inspect':
        inspect(args.org);return
    target(args.org,args.operation)
    if args.operation in ('validate','deploy'):
        command=['project','deploy','start','--target-org',args.org,'--manifest','manifest/package.xml',
            '--test-level','RunSpecifiedTests','--tests','P09_DistributionTest','--tests','P09_SecurityTest','--tests','P09_EngagementTest','--tests','P09_SupervisionTest','--wait','30']
        if args.operation=='validate':command += ['--dry-run']
        result=sf(*command)
        evidence_dir().mkdir(parents=True,exist_ok=True)
        (evidence_dir()/(args.operation+'-result.json')).write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
        print('Resultado guardado en',str((evidence_dir()/(args.operation+'-result.json')).relative_to(ROOT)))
    elif args.operation in ('seed','process','cleanup','pause-review','install-review'):
        filename={'seed':'demo-load.apex','process':'demo-process.apex','cleanup':'demo-cleanup.apex','pause-review':'pause-review.apex','install-review':'install-review.apex'}[args.operation]
        result=sf('apex','run','--target-org',args.org,'--file',str(ROOT/'scripts/apex'/filename),'--api-version','65.0')
        if not result.get('success') or not result.get('compiled'):
            raise RuntimeError('La ejecución Apex no terminó correctamente.')
        evidence_dir().mkdir(parents=True,exist_ok=True)
        (evidence_dir()/(args.operation+'-result.json')).write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
        print('Operación Apex completada:',args.operation)
    elif args.operation=='test':
        # Shared setup queues take group locks; serialize classes without changing org settings.
        results=[]
        for name in ['P09_DistributionTest','P09_SecurityTest','P09_EngagementTest','P09_SupervisionTest']:
            print('Prueba Apex síncrona: '+name,flush=True)
            result=sf('apex','run','test','--target-org',args.org,'--class-names',name,'--synchronous',
                '--result-format','json','--code-coverage','--wait','30','--output-dir',str(evidence_dir()/'apex-tests-serial'/name))
            summary=result.get('summary',{})
            tests=result.get('tests',[])
            if summary.get('outcome')!='Passed' or summary.get('failing')!=0 or summary.get('skipped')!=0 or not tests or summary.get('testsRan')!=len(tests) or any(t.get('Outcome')!='Pass' or not t.get('FullName','').startswith(name+'.') for t in tests):
                raise RuntimeError('La clase no acredita ejecución completa y correcta: '+name)
            results.append({'className':name,'result':result})
            (evidence_dir()/'test-progress.json').write_text(json.dumps(results,indent=2)+'\n',encoding='utf-8')
        combined={'mode':'four-sequential-synchronous-classes','results':results,'testsPassed':sum(x['result']['summary']['passing'] for x in results),'testsFailed':0,'passed':True}
        (evidence_dir()/'test-result.json').write_text(json.dumps(combined,indent=2)+'\n',encoding='utf-8')
        print('Cuatro clases Apex completadas secuencialmente; resultados en',str(evidence_dir().relative_to(ROOT)))
    elif args.operation=='snapshot':
        # Retrieval is written outside force-app and is never part of a deployment.
        result=sf('project','retrieve','start','--target-org',args.org,'--manifest','manifest/inspection.xml',
            '--target-metadata-dir',str(evidence_dir()/'baseline'),'--unzip','--wait','30')
        print('Estado previo recuperado en',str((evidence_dir()/'baseline').relative_to(ROOT)))

if __name__=='__main__':
    try:main()
    except (RuntimeError,OSError,ValueError) as error:
        print(str(error),file=sys.stderr);sys.exit(1)
