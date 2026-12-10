"""Bounded P09 scratch-org lifecycle. Never enables Dev Hub or deletes an org."""
import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import re
import tempfile
import leads
from validation_target import require, sf_id

BASE = leads.LOCAL / 'isolated'
DEFINITION = leads.ROOT / 'config/leads-validation-scratch-def.json'
ORG_NAME = 'P09 Validation V1'


def save(name, value):
    BASE.mkdir(parents=True, exist_ok=True)
    (BASE / name).write_text(json.dumps(value, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')


def hub(alias):
    shared = json.loads(leads.LOCAL.joinpath('target.json').read_text(encoding='utf-8'))
    require(alias == shared['alias'], 'Elegir expresamente el Dev Hub documentado para el circuito de leads.')
    leads.select_target_config()
    leads.target(alias, 'snapshot')
    organization = leads.query(alias, 'SELECT Id,Name,OrganizationType,IsSandbox FROM Organization')[0]
    require(organization['OrganizationType'] == 'Developer Edition' and not organization['IsSandbox'], 'El Dev Hub designado debe ser la Developer Edition comprobada.')
    require(organization['Id'] == shared['organizationId'], 'Identidad del Dev Hub diferente.')
    return shared, organization



def refresh_cached_hub(alias):
    def enabled(rows):
        return any(alias in (x.get('alias') or '').split(',') and x.get('isDevHub') is True for x in rows)
    if not enabled(leads.sf('org','list','auth')):
        # Official inventory refresh updates the stale local flag after manual activation.
        leads.sf('org','list','--all')
        require(enabled(leads.sf('org','list','auth')), 'La CLI aún no reconoce el Dev Hub; revisar la autenticación explícita de esa organización.')


def preflight(alias):
    shared, organization = hub(alias)
    try:
        leads.query(alias, 'SELECT COUNT() FROM ScratchOrgInfo')
        enabled = True
    except RuntimeError as error:
        if 'INVALID_TYPE' not in str(error) and "sObject type 'ScratchOrgInfo' is not supported" not in str(error):
            raise RuntimeError('No se pudo determinar Dev Hub; revisar autenticación y permisos sin crear destinos.') from None
        enabled = False
    if enabled:
        refresh_cached_hub(alias)
    limits = leads.sf('org', 'list', 'limits', '--target-org', alias)
    allocation = [x for x in limits if x['name'] in {'ActiveScratchOrgs', 'DailyScratchOrgs'}]
    result = {'devHubAlias': alias, 'organizationId': organization['Id'], 'organizationName': organization['Name'],
              'devHubEnabled': enabled, 'scratchLimits': allocation, 'checkedAt': datetime.now(timezone.utc).isoformat()}
    save('devhub-preflight.json', result)
    print(json.dumps({'devHubAlias': alias, 'devHubEnabled': enabled, 'scratchLimits': allocation}))
    return shared, result


def creation_records(alias):
    return leads.records_without_transport(leads.query(alias,
        "SELECT Id,ScratchOrg,Status,Edition,ExpirationDate,OrgName,DurationDays,SignupUsername,CreatedDate FROM ScratchOrgInfo WHERE OrgName='" + ORG_NAME + "' ORDER BY CreatedDate DESC"))


def bind_target(alias, hub_alias, record, path):
    shared, _ = hub(hub_alias)
    require(record.get('Status') == 'Active' and record.get('Edition') == 'Enterprise' and record.get('DurationDays') == 30,
            'La creación no acredita una scratch org Enterprise activa de 30 días.')
    organization = leads.query(alias, 'SELECT Id,OrganizationType,IsSandbox FROM Organization')[0]
    require(organization['Id'][:15] == sf_id(record['ScratchOrg'])[:15] and organization['Id'] != shared['organizationId'], 'El alias no corresponde al nuevo destino.')
    identity = leads.sf('api', 'request', 'rest', '/services/oauth2/userinfo', '--target-org', alias, '--method', 'GET')['body']
    config = {'alias': alias, 'organizationId': organization['Id'], 'purpose': 'P09 development',
              'environment': 'scratch-validation', 'sharedDevelopment': False, 'sharedOrganizationId': shared['organizationId'],
              'devHub': {'alias': hub_alias, 'organizationId': shared['organizationId']},
              'scratchOrgInfoId': record['Id'], 'expirationDate': record['ExpirationDate'],
              'administratorUserId': identity['user_id'], 'automationReviewComplete': False,
              'noRealCommunicationsVerified': False, 'commercialAliases': []}
    path.parent.mkdir(parents=True, exist_ok=True)
    require(not path.exists(), 'No sobrescribir una configuración aislada existente.')
    path.write_text(json.dumps(config, indent=2) + '\n', encoding='utf-8')
    leads.select_target_config(path)
    leads.target(alias, 'snapshot')
    inspect_target(alias)


def create(alias, hub_alias, path):
    require(re.fullmatch(r'p09-validation(?:-[a-z0-9-]+)?', alias), 'Alias propio de validación no válido.')
    _, status = preflight(hub_alias)
    require(status['devHubEnabled'], 'Dev Hub desactivado: activar únicamente Setup > Dev Hub > Enable en la Developer Edition comprobada. La activación es irreversible.')
    if path.exists():
        leads.select_target_config(path)
        config = leads.target(alias, 'snapshot')
        require(config.get('environment') == 'scratch-validation' and alias == config['alias'], 'El archivo no corresponde a esta validación.')
        inspect_target(alias)
        print('Se conserva la scratch org ya registrada; no se crea otra.')
        return
    aliases = leads.sf('alias', 'list')
    require(not any(x['alias'] == alias for x in aliases), 'El alias ya existe y no tiene esta configuración: comprobar su identidad, sin sobrescribirlo.')
    before = creation_records(hub_alias)
    pending = [x for x in before if x['Status'] not in {'Deleted', 'Error'}]
    require(not pending, 'Existe una creación del circuito activa o pendiente en el Dev Hub; recuperar esa creación antes de solicitar otra.')
    attempt = path.parent / 'create-attempt.json'
    require(not attempt.exists(), 'Hay una solicitud previa registrada: recuperar su job-id; no crear un duplicado.')
    allocation = {x['name']: x for x in status['scratchLimits']}
    require(all(allocation.get(k, {}).get('remaining', 0) > 0 for k in ['ActiveScratchOrgs', 'DailyScratchOrgs']), 'No se ha acreditado cuota activa y diaria disponible.')
    path.parent.mkdir(parents=True, exist_ok=True)
    attempt.write_text(json.dumps({'alias': alias, 'devHubAlias': hub_alias, 'startedAt': datetime.now(timezone.utc).isoformat(), 'previousIds': [x['Id'] for x in before]}, indent=2), encoding='utf-8')
    try:
        leads.sf('org', 'create', 'scratch', '--target-dev-hub', hub_alias, '--definition-file', str(DEFINITION),
               '--alias', alias, '--duration-days', '30', '--wait', '30')
    except RuntimeError as error:
        safe = re.sub(r'(?:https?|force)://\S+', '[URL omitida]', str(error))
        safe = re.sub(r'(?i)(accessToken|refreshToken|sfdxAuthUrl|sid|password)[\s\"\':=]+[^\s,}]+', r'\1=[omitido]', safe)
        (path.parent/'create-failure.json').write_text(json.dumps({'message':safe},indent=2)+'\n',encoding='utf-8')
        raise RuntimeError('La creación no terminó correctamente. Se conserva create-attempt.json; consultar el Dev Hub y reanudar esa solicitud, sin crear otra.') from None
    rows = [x for x in creation_records(hub_alias) if x['Id'] not in {y['Id'] for y in before}]
    require(len(rows) == 1, 'No se pudo identificar una única creación nueva del circuito.')
    bind_target(alias, hub_alias, rows[0], path)


def inspect_target(alias):
    config = leads.target(alias, 'snapshot')
    queries = {
        'organization': 'SELECT Id,OrganizationType,IsSandbox FROM Organization',
        'licenses': 'SELECT Name,TotalLicenses,UsedLicenses FROM UserLicense',
        'sharing': "SELECT InternalSharingModel,ExternalSharingModel FROM EntityDefinition WHERE QualifiedApiName='Lead'",
        'leadStatuses': 'SELECT ApiName,MasterLabel,IsConverted,IsDefault FROM LeadStatus',
        'taskStatuses': 'SELECT ApiName,MasterLabel,IsClosed,IsDefault FROM TaskStatus',
        'p09Objects': "SELECT QualifiedApiName FROM EntityDefinition WHERE QualifiedApiName LIKE 'P09_%'",
        'leads': 'SELECT COUNT(Id) total FROM Lead', 'tasks': 'SELECT COUNT(Id) total FROM Task'}
    result = {k: leads.records_without_transport(leads.query(alias, q)) for k, q in queries.items()}
    result['p09Classes'] = leads.records_without_transport(leads.query(alias, "SELECT Id,Name FROM ApexClass WHERE Name LIKE 'P09_%'", True))
    result['expirationDate'] = config['expirationDate']
    registry = leads.evidence_dir() / 'users.json'
    known = json.loads(registry.read_text(encoding='utf-8')) if registry.exists() else {}
    missing = len({'commercial-a','commercial-b','supervisor'} - set(known))
    result['additionalUsersNeeded'] = missing
    result['sufficientSalesforceSeats'] = any(x['Name'] == 'Salesforce' and x['TotalLicenses'] >= 4 and x['TotalLicenses'] - x['UsedLicenses'] >= missing for x in result['licenses'])
    result['newP09Installation'] = not result['p09Classes'] and not result['p09Objects']
    output = leads.evidence_dir() / ('first-install-baseline.json' if result['newP09Installation'] else 'current-inspection.json')
    if result['newP09Installation'] and output.exists():
        output = leads.evidence_dir() / 'clean-baseline-repeat.json'
    output.write_text(json.dumps(result, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(json.dumps({'alias': alias, 'expirationDate': config['expirationDate'], 'sufficientSalesforceSeats': result['sufficientSalesforceSeats'], 'newP09Installation': result['newP09Installation']}))
    return result


def isolated_admin(alias):
    config = leads.target(alias, 'deploy')
    require(config.get('environment') == 'scratch-validation' and alias == config['alias'], 'Esta operación requiere el administrador del destino aislado.')
    actor = leads.sf('api', 'request', 'rest', '/services/oauth2/userinfo', '--target-org', alias, '--method', 'GET')['body']['user_id']
    require(actor == config['administratorUserId'], 'La sesión no es la administración de instalación registrada.')
    return config


def build_access_zip(destination):
    import zipfile
    root = leads.ROOT / 'validation-access/mdapi'
    expected = {'package.xml','objects/Lead.object','sharingRules/Lead.sharingRules'}
    actual = {x.relative_to(root).as_posix() for x in root.rglob('*') if x.is_file()}
    require(actual == expected, 'El paquete aislado debe contener únicamente sus tres archivos explícitos.')
    with zipfile.ZipFile(destination, 'w', compression=zipfile.ZIP_DEFLATED) as archive:
        for name in sorted(expected):
            file = root / name
            require(file.resolve().is_relative_to(root.resolve()), 'Archivo fuera del paquete aislado.')
            archive.write(file, name)


def access(alias):
    isolated_admin(alias)
    # An explicit ZIP avoids the CLI directory wrapper when singlePackage is true.
    with tempfile.TemporaryDirectory(prefix='p09-validation-access-') as folder:
        archive = Path(folder) / 'access.zip'
        build_access_zip(archive)
        result = leads.sf('project', 'deploy', 'start', '--metadata-dir', str(archive), '--single-package',
                        '--target-org', alias, '--api-version', '65.0', '--test-level', 'NoTestRun', '--wait', '20')
    (leads.evidence_dir() / 'access-deploy.json').write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    require(result.get('success') is True, 'No se desplegó la configuración aislada de acceso.')
    print('Acceso aislado aplicado; el manifiesto habitual permanece separado.')


def users(alias):
    config = isolated_admin(alias)
    licenses = leads.query(alias, "SELECT TotalLicenses,UsedLicenses FROM UserLicense WHERE Name='Salesforce'")
    require(len(licenses) == 1 and licenses[0]['TotalLicenses'] >= 4, 'No hay capacidad Salesforce suficiente; no se crean usuarios parciales.')
    profiles = leads.query(alias, "SELECT Id,Name,PermissionsModifyAllData,PermissionsViewAllData,PermissionsAuthorApex,PermissionsManageUsers FROM Profile WHERE Name='Minimum Access - Salesforce' AND UserLicense.Name='Salesforce'")
    require(len(profiles) == 1 and not any(profiles[0][x] for x in ['PermissionsModifyAllData','PermissionsViewAllData','PermissionsAuthorApex','PermissionsManageUsers']), 'No se ha resuelto un perfil mínimo Salesforce adecuado.')
    record = leads.evidence_dir() / 'users.json'
    existing = json.loads(record.read_text(encoding='utf-8')) if record.exists() else {}
    aliases = {x['alias']: x['value'] for x in leads.sf('alias', 'list')}
    mapping = [('commercial-a', alias + '-a'), ('commercial-b', alias + '-b'), ('supervisor', alias + '-supervisor')]
    fixtures = {role:json.loads((leads.ROOT/'config/validation-users'/(role+'.json')).read_text(encoding='utf-8')) for role,_ in mapping}
    def lookup(role):
        rows = leads.query(alias, "SELECT Id,Username,CreatedById,ProfileId,Profile.Name,Profile.UserLicense.Name,UserRoleId,IsActive FROM User WHERE Alias='" + fixtures[role]['Alias'] + "'")
        require(len(rows)<=1, 'Alias funcional duplicado; no se adopta una identidad ambigua.')
        return rows[0] if rows else None
    native = {role:lookup(role) for role,_ in mapping}
    missing = sum(not native[role] for role,_ in mapping)
    require(licenses[0]['TotalLicenses'] - licenses[0]['UsedLicenses'] >= missing, 'Plazas disponibles insuficientes para los tres roles previstos.')
    for role, session_alias in mapping:
        fixture = fixtures[role]
        expected_username = fixture['Username'] + '.' + config['organizationId'].lower()
        require(session_alias not in aliases or aliases[session_alias] == expected_username, 'El alias de sesión identifica otro usuario; no se sobrescribe.')
        intent = leads.evidence_dir()/('user-create-'+role+'.json')
        if not native[role]:
            intent.write_text(json.dumps({'role':role,'username':expected_username,'organizationId':config['organizationId'],'startedAt':datetime.now(timezone.utc).isoformat(),'status':'requested'},indent=2)+'\n',encoding='utf-8')
            try:
                leads.sf('org','create','user','--target-org',alias,'--definition-file',str(leads.ROOT/'config/validation-users'/(role+'.json')),'--set-alias',session_alias,'--set-unique-username')
            except RuntimeError as error:
                # This CLI authenticates before assigning permsets. Its official auth store
                # retains the new OAuth identity even if the minimum profile lacks API.
                require('API is disabled for this User' in str(error), 'Falló la creación; recuperar el intento registrado antes de repetir.')
            native[role] = lookup(role)
        person = native[role]
        require(person and person['Username'] == expected_username and person['CreatedById'] == config['administratorUserId'] and person['IsActive'] and person['ProfileId'] == profiles[0]['Id'] and person['Profile']['UserLicense']['Name'] == 'Salesforce' and person['UserRoleId'] is None, 'La identidad no coincide con la creación mínima prevista.')
        if role in existing:
            require(existing[role]['id'] == person['Id'] and existing[role]['username'] == person['Username'], 'El registro local identifica otra persona.')
        authorizations = leads.sf('org','list','auth')
        require(any(x.get('username') == person['Username'] and (x.get('orgId') or '')[:15] == config['organizationId'][:15] for x in authorizations), 'No existe autenticación nativa retenida para esta identidad; recuperar antes de continuar.')
        assigned = {x['PermissionSet']['Name'] for x in leads.query(alias,"SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE AssigneeId='"+sf_id(person['Id'])+"'")}
        require(not assigned.intersection({'P09_Administrator','P09_Operator','P09_Automation'}), 'La identidad restringida tiene privilegios adicionales.')
        for name in fixture['permsets']:
            if name not in assigned:
                leads.sf('org','assign','permset','--target-org',alias,'--on-behalf-of',person['Username'],'--name',name)
        identity = leads.sf('api','request','rest','/services/oauth2/userinfo','--target-org',person['Username'],'--method','GET')['body']
        require(identity['organization_id'] == config['organizationId'] and identity['user_id'] == person['Id'], 'La sesión real no coincide con la identidad creada.')
        if aliases.get(session_alias) != person['Username']:
            leads.sf('alias','set',session_alias+'='+person['Username'])
        existing[role] = {'id':person['Id'],'username':person['Username'],'alias':session_alias}
        record.write_text(json.dumps(existing,indent=2)+'\n',encoding='utf-8')
        config['commercialAliases'] = sorted({*config.get('commercialAliases',[]),session_alias})
        leads.target_config_path().write_text(json.dumps(config,indent=2)+'\n',encoding='utf-8')
        intent.write_text(json.dumps({'role':role,'id':person['Id'],'organizationId':config['organizationId'],'status':'authenticated-and-bound'},indent=2)+'\n',encoding='utf-8')
        print('Identidad mínima verificada: '+role,flush=True)
    print('Tres identidades persistentes registradas, sin contraseñas generadas ni perfiles administrativos.')



def run_apex(alias, name, source):
    config = isolated_admin(alias)
    prefix = "System.assertEquals((Id)'" + sf_id(config['organizationId']) + "',UserInfo.getOrganizationId(),'Destino aislado incorrecto.');\n"
    with tempfile.TemporaryDirectory(prefix='p09-isolated-apex-') as folder:
        file = Path(folder) / (name + '.apex')
        file.write_text(prefix + source, encoding='utf-8')
        result = leads.sf('apex','run','--target-org',alias,'--file',str(file),'--api-version','65.0')
    (leads.evidence_dir() / (name + '.json')).write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    require(result.get('compiled') and result.get('success'), 'No se completó el paso aislado ' + name)


def configure(alias):
    config = isolated_admin(alias)
    registry = json.loads((leads.evidence_dir() / 'users.json').read_text(encoding='utf-8'))
    require(set(registry) == {'commercial-a','commercial-b','supervisor'}, 'Faltan identidades persistentes registradas.')
    assigned = {x['PermissionSet']['Name'] for x in leads.query(alias, "SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE AssigneeId='" + sf_id(config['administratorUserId']) + "'")}
    for name in ['P09_Administrator','P09_Automation']:
        if name not in assigned:
            isolated_admin(alias)
            leads.sf('org','assign','permset','--target-org',alias,'--name',name)
    require(not assigned.intersection({'P09_Receiver','P09_Supervisor'}), 'La instalación no debe combinar recepción o supervisión.')
    a = sf_id(registry['commercial-a']['id']);b = sf_id(registry['commercial-b']['id']);supervisor = sf_id(registry['supervisor']['id'])
    wanted = {'P09_Team_A':[a,b,supervisor], 'P09_Team_B':[b,supervisor], 'P09_Incidents':[supervisor], 'P09_Supervisors':[supervisor]}
    payload = json.dumps(wanted)
    source = "Map<String,Object> wanted=(Map<String,Object>)JSON.deserializeUntyped('" + payload + "');\n"
    source += """Map<String,Id> groups=new Map<String,Id>();for(Group g:[SELECT Id,DeveloperName FROM Group WHERE DeveloperName IN :wanted.keySet()]){groups.put(g.DeveloperName,g.Id);}
System.assertEquals(wanted.size(),groups.size(),'Faltan colas o el grupo de supervisión de leads.');Set<Id> groupIds=new Set<Id>(groups.values());Set<String> existing=new Set<String>();
for(GroupMember m:[SELECT GroupId,UserOrGroupId FROM GroupMember WHERE GroupId IN :groupIds]){existing.add(String.valueOf(m.GroupId)+'|'+String.valueOf(m.UserOrGroupId));}
List<GroupMember> fresh=new List<GroupMember>();for(String name:wanted.keySet()){for(Object raw:(List<Object>)wanted.get(name)){Id person=(Id)(String)raw;String key=String.valueOf(groups.get(name))+'|'+String.valueOf(person);if(!existing.contains(key)){fresh.add(new GroupMember(GroupId=groups.get(name),UserOrGroupId=person));}}}
insert fresh;System.debug('Membresías nuevas en colas y grupo de supervisión '+fresh.size());"""
    run_apex(alias,'configure-members',source)
    # Setup and commercial configuration use separate transactions.
    source = "Set<Id> users=new Set<Id>{'" + a + "','" + b + "'};\n"
    source += """Map<Id,P09_Commercial__c> existing=new Map<Id,P09_Commercial__c>();for(P09_Commercial__c c:[SELECT Id,User__c,UserKey__c,Enabled__c FROM P09_Commercial__c WHERE User__c IN :users]){existing.put(c.User__c,c);System.assertEquals(String.valueOf(c.User__c),c.UserKey__c);}
List<P09_Commercial__c> fresh=new List<P09_Commercial__c>();for(Id person:users){if(!existing.containsKey(person)){fresh.add(new P09_Commercial__c(User__c=person,UserKey__c=String.valueOf(person),Enabled__c=true));}}
insert fresh;System.debug('Habilitaciones comerciales nuevas '+fresh.size());"""
    run_apex(alias,'configure-commercials',source)
    print('Membresías y habilitaciones configuradas sin reiniciar disponibilidades existentes.')


def prepare_install_copy(destination, statuses):
    import shutil
    import xml.etree.ElementTree as ET
    for name in ['force-app','manifest']:
        shutil.copytree(leads.ROOT / name, destination / name)
    shutil.copy2(leads.ROOT / 'sfdx-project.json',destination / 'sfdx-project.json')
    shutil.copy2(leads.ROOT / '.forceignore',destination / '.forceignore')
    path = destination / 'force-app/main/default/customMetadata/P09_Policy.Default.md-meta.xml'
    ns={'m':'http://soap.sforce.com/2006/04/metadata'}
    ET.register_namespace('',ns['m']);ET.register_namespace('xsi','http://www.w3.org/2001/XMLSchema-instance')
    root = ET.parse(path).getroot()
    field = next(x for x in root.findall('m:values',ns) if x.findtext('m:field',namespaces=ns)=='ClosedStatuses__c')
    value = field.find('m:value',ns)
    configured = (value.text or '').split(';')
    available = {x['ApiName'] for x in statuses}
    chosen = [x for x in configured if x and x in available]
    if chosen != [x for x in configured if x]:
        value.attrib.clear()
        if chosen:
            value.set('{http://www.w3.org/2001/XMLSchema-instance}type','xsd:string');value.text=';'.join(chosen)
        else:
            value.set('{http://www.w3.org/2001/XMLSchema-instance}nil','true');value.text=None
        version = next(x for x in root.findall('m:values',ns) if x.findtext('m:field',namespaces=ns)=='Version__c')
        version.find('m:value',ns).text='4-isolated'
        root.set('xmlns:xsd','http://www.w3.org/2001/XMLSchema')
        ET.indent(root,space='    ');path.write_text(ET.tostring(root,encoding='unicode',xml_declaration=True)+'\n',encoding='utf-8')
    return {'nativeClosedStatuses':chosen,'usesExplicitP09Closed':not chosen,'sourcePolicyUnchanged':True}


def install(alias):
    import os,subprocess
    isolated_admin(alias)
    baseline = inspect_target(alias)
    require(baseline['sufficientSalesforceSeats'], 'No hay cuatro plazas Salesforce; investigar una alternativa documentada antes de instalar.')
    with tempfile.TemporaryDirectory(prefix='p09-first-install-') as folder:
        copy = Path(folder)
        policy = prepare_install_copy(copy,baseline['leadStatuses'])
        isolated_admin(alias)
        command=[leads.SF,'project','deploy','start','--target-org',alias,'--manifest','manifest/package.xml','--test-level','RunSpecifiedTests',
                 '--tests','P09_DistributionTest','--tests','P09_SecurityTest','--tests','P09_EngagementTest','--tests','P09_SupervisionTest','--wait','30','--json']
        completed=subprocess.run(command,cwd=copy,capture_output=True,text=True,encoding='utf-8',env=dict(os.environ,SF_DISABLE_TELEMETRY='true',SF_AUTOUPDATE_DISABLE='true'))
        try:report=json.loads(completed.stdout)
        except ValueError:raise RuntimeError('Respuesta de despliegue no interpretable; no se muestra sin filtrar.') from None
        (leads.evidence_dir()/'first-install-deploy.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
        (leads.evidence_dir()/'policy-adaptation.json').write_text(json.dumps(policy,indent=2)+'\n',encoding='utf-8')
        require(completed.returncode==0 and report.get('status')==0 and report.get('result',{}).get('success') is True, 'La instalación no terminó correctamente; consultar el resultado privado antes de continuar.')
    print('Instalación finalizada desde copia de metadatos fuente, sin datos ni configuración del destino compartido.')


def main():
    parser = argparse.ArgumentParser(description='Preparación y creación delimitadas de validación de leads.')
    parser.add_argument('operation', choices=['preflight','create','inspect','install','access','users','configure'])
    parser.add_argument('--dev-hub', required=True)
    parser.add_argument('--org', default='p09-validation')
    parser.add_argument('--target-config', default='.local/isolated/target.json')
    args = parser.parse_args()
    path = (leads.ROOT / args.target_config).resolve()
    require(path.is_relative_to(leads.LOCAL.resolve()) and path != leads.LOCAL.joinpath('target.json').resolve(), 'Usar un archivo aislado propio dentro de .local, distinto del compartido.')
    if args.operation == 'preflight':
        preflight(args.dev_hub)
    elif args.operation == 'create':
        create(args.org, args.dev_hub, path)
    else:
        hub(args.dev_hub)
        leads.select_target_config(path)
        if args.operation == 'inspect': inspect_target(args.org)
        elif args.operation == 'access': access(args.org)
        elif args.operation == 'users': users(args.org)
        elif args.operation == 'configure': configure(args.org)
        elif args.operation == 'install': install(args.org)


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, ValueError, KeyError) as error:
        print(str(error));raise SystemExit(1)
