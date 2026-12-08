/** Persistent-user API validation; authentication remains managed by Salesforce CLI. */
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const {spawnSync} = require('node:child_process');
const {randomUUID} = require('node:crypto');
const ROOT = path.resolve(__dirname, '..');
const argv = process.argv.slice(2);
const operation = argv.shift();
function option(name, fallback) { const i = argv.indexOf(name); return i < 0 ? fallback : argv[i + 1]; }
const configFile = path.resolve(ROOT, option('--target-config', '.local/isolated/target.json'));
function requireThat(value, message) { if (!value) throw new Error(message); }
function read(file) { return JSON.parse(fs.readFileSync(file, 'utf8')); }
function clean(value) {
  if (Array.isArray(value)) return value.map(clean);
  if (value && typeof value === 'object') return Object.fromEntries(Object.entries(value).filter(([k]) => k !== 'attributes').map(([k, v]) => [k, clean(v)]));
  return value;
}
function equal(a, b) { return JSON.stringify(a) === JSON.stringify(b); }
const local = path.join(ROOT, '.local') + path.sep;
requireThat(configFile.startsWith(local) && configFile !== path.join(ROOT, '.local/target.json'), 'Se necesita una configuración aislada dentro de .local.');
const cfg = read(configFile);
const output = path.dirname(configFile);
function save(name, value) { fs.writeFileSync(path.join(output, name + '.json'), JSON.stringify(clean(value), null, 2) + '\n', 'utf8'); }
function core() {
  const roots = [process.env.SF_CLI_ROOT, process.env.APPDATA && path.join(process.env.APPDATA, 'npm/node_modules/@salesforce/cli'), __dirname].filter(Boolean);
  try { return require(require.resolve('@salesforce/core', {paths: roots})); }
  catch { throw new Error('No se encuentra el SDK de la CLI; indicar SF_CLI_ROOT con el directorio instalado de @salesforce/cli.'); }
}
process.env.SF_LOG_LEVEL = 'error';
const API = '/services/data/v65.0';
const FIELDS = ['Id','Company','P09_Key__c','OwnerId','Status','P09_Territory__c','P09_Specialty__c','P09_Closed__c',
  'P09_Situation__c','P09_Incident__c','P09_Candidate__c','P09_ControlledOwner__c','P09_AssignedAt__c','P09_AssignmentAt__c','P09_AssignmentKey__c','P09_EffectiveTeam__c',
  'P09_AcceptanceState__c','P09_AcceptanceValid__c','P09_AcceptedBy__c','P09_AcceptedAt__c','P09_AcceptanceDue__c','P09_LastFollowupAt__c','P09_LastResult__c',
  'P09_NextFollowupAt__c','P09_CurrentFollowupAt__c','P09_LastTaskId__c','P09_Revision__c','P09_ReviewCauses__c','P09_DetectedAt__c','P09_LastDecision__c',
  'P09_Reason__c','P09_EvaluatedTerritory__c','P09_EvaluatedSpecialty__c','P09_ConfigVersion__c','P09_LastDecisionKey__c','P09_AssignmentTerritory__c','P09_AssignmentSpecialty__c','P09_ReviewSignature__c','P09_ExternalMismatch__c','P09_LastDecisionAt__c','LastModifiedDate','LastModifiedById','SystemModstamp'];
const NAMES = {'ACCEPT':'Julia Robles', 'JOURNEY':'Lucas Ferrer', 'OTHER-QUEUE':'Marta Salas',
  'INELIGIBLE':'Nicolás Pardo', 'HIDDEN':'Olga Marín', 'SCHEDULE':'Pablo Cuesta', 'NO-MATCH':'Rocío León'};
const KEYS = ['ACCEPT','JOURNEY','OTHER-QUEUE','INELIGIBLE','HIDDEN','SCHEDULE','NO-MATCH'].map(x => 'P09-RACE-ISO-' + x);
let admin, users, connections, identities;
async function query(c, soql) { const r = await c.query(soql); requireThat(r.done, 'Consulta incompleta; no se acepta evidencia truncada.'); return clean(r.records); }
async function request(c, suffix, method = 'GET', body) {
  try { return clean(await c.request({url: suffix.startsWith('/services/') ? suffix : API + suffix, method,
    ...(body === undefined ? {} : {body: JSON.stringify(body), headers: {'Content-Type':'application/json','Sforce-Auto-Assign':'FALSE'}})})); }
  catch (e) { return {isSuccess:false, errors:[{statusCode:e.errorCode || e.name, message:e.message}]}; }
}
async function invoke(actor, action, body) {
  const r = await request(connections[actor], '/actions/custom/apex/' + action, 'POST', {inputs:[body]});
  return Array.isArray(r) ? r[0] : r;
}
function success(r, status) { requireThat(r && r.isSuccess === true && r.outputValues && (!status || r.outputValues.status === status), 'La acción no acredita el resultado esperado.'); return r.outputValues; }
async function rows() { return query(admin, `SELECT ${FIELDS.join(',')} FROM Lead WHERE P09_Key__c LIKE 'P09-RACE-ISO-%' ORDER BY P09_Key__c`); }
async function lead(suffix) { const row = (await rows()).find(x => x.P09_Key__c === 'P09-RACE-ISO-' + suffix); requireThat(row && row.Company === 'P09 FICTICIO', 'No existe el ficticio esperado.'); return row; }
function screen(row) { return {leadId:row.Id, expectedOwnerId:row.OwnerId, expectedRevision:row.P09_Revision__c || 0}; }
function follow(row) { return {...screen(row), requestKey:randomUUID().replaceAll('-',''), actionType:'LLAMADA', outcome:'CONTACTADO', nextAt:new Date(Date.now()+86400000).toISOString(), notes:'Comprobación de seguimiento ficticio.'}; }
async function snapshot(id) {
  return {lead:(await query(admin, `SELECT ${FIELDS.join(',')} FROM Lead WHERE Id='${id}'`))[0],
    tasks:await query(admin, `SELECT Id,WhoId,OwnerId,CreatedById,IsClosed,P09_Type__c,P09_Result__c,P09_RequestKey__c,P09_CompletedAt__c,P09_NextAt__c,P09_AssignmentKey__c FROM Task WHERE WhoId='${id}' ORDER BY Id`),
    decisions:await query(admin, `SELECT Id,Operation__c,Actor__c,FinalOwner__c,OccurredAt__c,Result__c,Reason__c,Revision__c,AssignmentKey__c FROM P09_Decision__c WHERE Lead__c='${id}' ORDER BY CreatedDate,Id`)};
}
async function connect() {
  const guard = spawnSync('python', ['-c', "import sys;sys.path.insert(0,'scripts');import leads;leads.select_target_config(sys.argv[2]);leads.target(sys.argv[1],'process')", cfg.alias, configFile], {cwd:ROOT, encoding:'utf8', windowsHide:true});
  requireThat(guard.status === 0, 'El control vivo del destino aislado rechazó la operación; revisar la configuración y el Dev Hub.');
  users = read(path.join(output, 'users.json'));
  const {Org} = core(); connections = {}; identities = {};
  const expected = {admin:{alias:cfg.alias,id:cfg.administratorUserId}, ...users};
  for (const [role, person] of Object.entries(expected)) {
    const org = await Org.create({aliasOrUsername:person.alias}); const c = org.getConnection('65.0');
    const who = await c.request('/services/oauth2/userinfo');
    requireThat(who.organization_id === cfg.organizationId && who.user_id === person.id, 'La identidad efectiva no coincide con su registro privado.');
    connections[role] = c; identities[role] = {organizationId:who.organization_id,userId:who.user_id,alias:person.alias};
  }
  requireThat(new Set(Object.values(identities).map(x => x.userId)).size === 4, 'Se necesitan cuatro identidades diferentes.');
  admin = connections.admin;
}
async function audit() {
  const report = {identities, restricted:{}};
  for (const role of ['commercial-a','commercial-b','supervisor']) {
    const uid = users[role].id;
    const person = (await query(admin, `SELECT Id,IsActive,UserRoleId,ProfileId,Profile.Name,Profile.UserLicense.Name FROM User WHERE Id='${uid}'`))[0];
    requireThat(person.IsActive && !person.UserRoleId && person.Profile.Name === 'Minimum Access - Salesforce' && person.Profile.UserLicense.Name === 'Salesforce', 'El perfil, rol o licencia no es el mínimo previsto.');
    const assignments = await query(admin, `SELECT PermissionSetId,PermissionSet.Name,PermissionSetGroupId FROM PermissionSetAssignment WHERE AssigneeId='${uid}'`);
    requireThat(assignments.every(x => !x.PermissionSetGroupId), 'Revisar grupos adicionales de permisos antes de continuar.');
    const own = await query(admin, `SELECT Id FROM PermissionSet WHERE ProfileId='${person.ProfileId}'`);
    const setIds = [...own.map(x=>x.Id), ...assignments.map(x=>x.PermissionSetId)];
    const ids = setIds.map(x=>`'${x}'`).join(',');
    const system = await query(admin, `SELECT Id,Name,PermissionsModifyAllData,PermissionsViewAllData,PermissionsAuthorApex,PermissionsManageUsers,PermissionsApiEnabled,PermissionsRunFlow,PermissionsLightningExperienceUser FROM PermissionSet WHERE Id IN (${ids})`);
    requireThat(system.every(x => !x.PermissionsModifyAllData && !x.PermissionsViewAllData && !x.PermissionsAuthorApex && !x.PermissionsManageUsers), 'Se detectaron permisos globales incompatibles.');
    requireThat(system.some(x=>x.PermissionsLightningExperienceUser) && system.some(x=>x.PermissionsApiEnabled) && system.some(x=>x.PermissionsRunFlow),'Falta acceso efectivo a Lightning, Flow o API.');
    const objectPermissions = await query(admin, `SELECT ParentId,SobjectType,PermissionsRead,PermissionsCreate,PermissionsEdit,PermissionsViewAllRecords,PermissionsModifyAllRecords FROM ObjectPermissions WHERE ParentId IN (${ids})`);
    requireThat(objectPermissions.every(x => !x.PermissionsViewAllRecords && !x.PermissionsModifyAllRecords), 'Se detectó acceso general a registros.');
    const p09 = assignments.map(x=>x.PermissionSet.Name).filter(x=>x.startsWith('P09_')).sort();
    const intended = ['P09_ApiAccess', role==='supervisor'?'P09_Supervisor':'P09_Receiver'].sort();
    requireThat(equal(p09,intended), 'Los papeles funcionales se han combinado.');
    const fields = await query(admin, `SELECT ParentId,Field,PermissionsRead,PermissionsEdit FROM FieldPermissions WHERE ParentId IN (${ids}) AND SobjectType='Lead'`);
    report.restricted[role] = {person,assignments,system,objectPermissions,fields};
  }
  report.administratorAssignments=await query(admin,`SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE AssigneeId='${cfg.administratorUserId}'`);
  const adminP09=report.administratorAssignments.map(x=>x.PermissionSet.Name).filter(x=>x.startsWith('P09_')).sort();
  requireThat(equal(adminP09,['P09_Administrator','P09_Automation'].sort()),'La instalación combina funciones comerciales.');
  report.licenses = await query(admin,"SELECT Name,TotalLicenses,UsedLicenses FROM UserLicense WHERE Name='Salesforce'");
  report.sharing = await query(admin,"SELECT InternalSharingModel,ExternalSharingModel FROM EntityDefinition WHERE QualifiedApiName='Lead'");
  requireThat(report.sharing[0].InternalSharingModel === 'Private', 'Lead debe continuar privado.');
  report.memberships = await query(admin,"SELECT Group.DeveloperName,UserOrGroupId FROM GroupMember WHERE Group.DeveloperName IN ('P09_Team_A','P09_Team_B','P09_Incidents','P09_Supervisors') ORDER BY Group.DeveloperName,UserOrGroupId");
  const expectedMembers=[['P09_Team_A','commercial-a'],['P09_Team_A','commercial-b'],['P09_Team_A','supervisor'],['P09_Team_B','commercial-b'],['P09_Team_B','supervisor'],['P09_Incidents','supervisor'],['P09_Supervisors','supervisor']].map(([group,role])=>group+'|'+users[role].id).sort();
  requireThat(equal(report.memberships.map(x=>x.Group.DeveloperName+'|'+x.UserOrGroupId).sort(),expectedMembers),'Las membresías reales no coinciden con el aislamiento previsto.');
  report.enabled = await query(admin,"SELECT User__c,UserKey__c,Enabled__c FROM P09_Commercial__c ORDER BY UserKey__c");
  requireThat(report.enabled.length===2 && report.enabled.every(x=>x.Enabled__c && [users['commercial-a'].id,users['commercial-b'].id].includes(x.User__c)), 'La habilitación comercial no coincide.');
  report.passed = true; save('persistent-permission-audit', report);
  console.log(JSON.stringify({passed:true,distinctIdentities:4,restrictedIdentities:3,privateLead:true,licenses:report.licenses}));
}
async function seed() {
  const prior = await rows();
  requireThat(prior.every(x=>KEYS.includes(x.P09_Key__c) && x.Company==='P09 FICTICIO'), 'Colisión con datos no previstos.');
  const description=await admin.describe('Lead');const createable=new Set(description.fields.filter(x=>x.createable).map(x=>x.name));
  const optionalContactGuards=Object.fromEntries(['HasOptedOutOfEmail','DoNotCall'].filter(x=>createable.has(x)).map(x=>[x,true]));
  const created=[];
  for (const key of KEYS) {
    if(prior.some(x=>x.P09_Key__c===key)) continue;
    const b = key.endsWith('OTHER-QUEUE'); const none=key.endsWith('NO-MATCH');
    const r=await request(admin,'/sobjects/Lead','POST',{LastName:NAMES[key.slice('P09-RACE-ISO-'.length)],Company:'P09 FICTICIO',P09_Key__c:key,P09_Territory__c:b||none?'SUR':'NORTE',P09_Specialty__c:b?'SERVICIOS':'SOFTWARE',...optionalContactGuards});
    save('persistent-seed-last-request',{key,response:r});requireThat(r && r.success===true,'No se insertó el ficticio previsto; consultar persistent-seed-last-request.'); created.push(r.id);
  }
  const beforeExisting={};for(const row of prior)beforeExisting[row.Id]=await snapshot(row.Id);
  const actions=[];
  for(const row of await rows()) {
    if(row.P09_Key__c.endsWith('HIDDEN') || prior.some(x=>x.Id===row.Id && (x.P09_AssignedAt__c || x.P09_Incident__c))) continue;
    const r=await invoke('admin','P09_DistributeAction',{leadId:row.Id});success(r);actions.push(r);
  }
  const current=await rows(); requireThat(current.length===KEYS.length,'Carga incompleta.');
  requireThat(current.filter(x=>x.P09_Key__c.endsWith('NO-MATCH'))[0].P09_Incident__c==='NO_MATCH','Falta la incidencia sin coincidencia.');
  const preservedExisting={};for(const row of prior){const after=await snapshot(row.Id);preservedExisting[row.Id]=equal(beforeExisting[row.Id],after);if(row.P09_AssignedAt__c || row.P09_Incident__c || row.P09_Key__c.endsWith('HIDDEN'))requireThat(preservedExisting[row.Id],'La recarga alteró un ficticio ya establecido.');}
  save('persistent-seed',{created,actions,leads:current,optionalContactGuards,noEmailOrPhoneProvided:true,beforeExisting,preservedExisting}); console.log(JSON.stringify({passed:true,leads:current.length,inserted:created.length,hiddenNotProcessed:true}));
}
async function negatives() {
  const cases=[];
  async function denied(name,role,action,body,row,pattern) {
    const before=await snapshot(row.Id); const response=await invoke(role,action,body); const after=await snapshot(row.Id);save('persistent-negative-last-case',{name,role,action,body,response,before,after});
    requireThat(response && response.isSuccess===false && Array.isArray(response.errors) && response.errors.length && pattern.test(JSON.stringify(response.errors)), 'El rechazo no acredita la causa esperada: '+name);
    requireThat(equal(before,after),'Un rechazo dejó efectos persistidos: '+name);
    requireThat(!JSON.stringify(response).includes('P09 FICTICIO') && !JSON.stringify(response).includes('P09-RACE-ISO-HIDDEN') && !JSON.stringify(response).includes(NAMES.HIDDEN), 'El rechazo filtró datos comerciales.');
    cases.push({name,role,response,unchanged:true});save('persistent-negative-progress',{identities,cases,complete:false});
  }
  const other=await lead('OTHER-QUEUE'), own=await lead('JOURNEY'), eligible=await lead('INELIGIBLE'), hidden=await lead('HIDDEN');
  requireThat(own.OwnerId===users['commercial-a'].id && own.P09_AcceptanceValid__c,'Completar primero aceptación y seguimiento A desde interfaz.');
  await denied('other-queue','commercial-a','P09_AcceptAction',screen(other),other,/no est|acceso|equipo|cola|elegib/i);
  const setting=(await query(admin,`SELECT Id,Enabled__c FROM P09_Commercial__c WHERE User__c='${users['commercial-a'].id}'`))[0];
  requireThat(setting.Enabled__c,'La prueba parte de A habilitado.');
  try {
    const updated=await request(admin,'/sobjects/P09_Commercial__c/'+setting.Id,'PATCH',{Enabled__c:false});requireThat(!updated || updated.isSuccess!==false,'No se deshabilitó la configuración ficticia.');
    await denied('ineligible','commercial-a','P09_AcceptAction',screen(eligible),eligible,/elegib|habilit/i);
  } finally { const restored=await request(admin,'/sobjects/P09_Commercial__c/'+setting.Id,'PATCH',{Enabled__c:true});requireThat(!restored || restored.isSuccess!==false,'No se restauró la habilitación.'); }
  await denied('other-owner-followup','commercial-b','P09_FollowupAction',follow(own),own,/no est|propietario|acceso/i);
  for(const action of ['P09_ReviewAction','P09_ReassignAction','P09_DistributeAction']) {
    const body=action==='P09_ReassignAction'?{...screen(own),requestKey:randomUUID().replaceAll('-',''),destinationTeam:'P09_Team_B',reason:'Rechazo de prueba ficticia.'}:{leadId:own.Id};
    await denied('commercial-forbidden-'+action,'commercial-a',action,body,own,/permiso|acceso|access|autoriz|INVALID_TYPE|INVALID_ACTION/i);
  }
  await denied('supervisor-accept','supervisor','P09_AcceptAction',screen(eligible),eligible,/permiso|acceso|access|autoriz|INVALID_TYPE|INVALID_ACTION/i);
  await denied('supervisor-followup','supervisor','P09_FollowupAction',follow(own),own,/permiso|acceso|access|autoriz|INVALID_TYPE|INVALID_ACTION/i);
  await denied('supervisor-distribute','supervisor','P09_DistributeAction',{leadId:eligible.Id},eligible,/permiso|acceso|access|autoriz|INVALID_TYPE|INVALID_ACTION/i);
  for(const role of ['commercial-a','supervisor']) {
    const before=await query(admin,`SELECT Id,User__c,Enabled__c FROM P09_Commercial__c WHERE Id='${setting.Id}'`);
    const response=await request(connections[role],'/sobjects/P09_Commercial__c/'+setting.Id,'PATCH',{Enabled__c:false});
    const after=await query(admin,`SELECT Id,User__c,Enabled__c FROM P09_Commercial__c WHERE Id='${setting.Id}'`);
    requireThat(response && response.isSuccess===false && equal(before,after),'La configuración administrativa no está protegida.');
    cases.push({name:'commercial-configuration-denied',role,response,unchanged:true});
  }
  await denied('spoof-actor','commercial-a','P09_AcceptAction',{...screen(eligible),actorId:users['commercial-b'].id},eligible,/actor|parameter|input|unexpected|invalid/i);
  for(const [name,patch] of Object.entries({owner:{OwnerId:users['commercial-b'].id},acceptedDate:{P09_AcceptedAt__c:new Date().toISOString()},assignedDate:{P09_AssignedAt__c:new Date().toISOString()}})) {
    const before=await snapshot(own.Id); const response=await request(connections['commercial-a'],'/sobjects/Lead/'+own.Id,'PATCH',patch);
    requireThat(response && response.isSuccess===false && /INVALID_FIELD|CUSTOM_VALIDATION|FIELD_INTEGRITY|INSUFFICIENT_ACCESS/i.test(JSON.stringify(response.errors)), 'Falta rechazo de escritura directa: '+name);
    requireThat(equal(before,await snapshot(own.Id)),'La escritura directa dejó efectos.');cases.push({name:'direct-'+name,role:'commercial-a',response,unchanged:true});
  }
  const auditBefore=await snapshot(own.Id);
  const d=await request(connections['commercial-a'],'/sobjects/P09_Decision__c','POST',{Lead__c:own.Id,Operation__c:'ACCEPT',Actor__c:users['commercial-b'].id});
  requireThat(d && d.isSuccess===false,'Se permitió insertar auditoría externa.');requireThat(equal(auditBefore,await snapshot(own.Id)),'La inserción de auditoría dejó efectos.');cases.push({name:'direct-history-insert',role:'commercial-a',response:d});
  const decisionBefore=await snapshot(own.Id);const originalDecision=decisionBefore.decisions[0];
  requireThat(originalDecision,'Falta historial previo para probar su inmutabilidad.');
  const edited=await request(connections['commercial-a'],'/sobjects/P09_Decision__c/'+originalDecision.Id,'PATCH',{Reason__c:'Cambio externo rechazado.'});
  requireThat(edited && edited.isSuccess===false && equal(decisionBefore,await snapshot(own.Id)),'La auditoría pudo modificarse externamente.');cases.push({name:'direct-history-update',role:'commercial-a',response:edited,unchanged:true});
  for(const role of ['commercial-a','commercial-b']) {
    const before=await snapshot(hidden.Id);
    const effective=await query(admin,`SELECT RecordId,HasReadAccess,HasEditAccess FROM UserRecordAccess WHERE UserId='${users[role].id}' AND RecordId='${hidden.Id}'`);
    requireThat(effective.length===1 && !effective[0].HasReadAccess && !effective[0].HasEditAccess,'El Lead de prueba no es realmente privado.');
    const direct=await request(connections[role],'/sobjects/Lead/'+hidden.Id+'?fields=Id,Company,P09_Key__c');requireThat(direct.isSuccess===false,'La consulta privada devolvió datos.');
    const visible=await query(connections[role],`SELECT Id FROM Lead WHERE Id='${hidden.Id}'`);requireThat(!visible.length,'La consulta USER_MODE revela el Lead oculto.');
    for(const action of ['P09_PrepareAction','P09_AcceptAction','P09_FollowupAction','P09_ReviewAction','P09_ReassignAction','P09_DistributeAction']) {
      let body={leadId:hidden.Id};
      if(action==='P09_AcceptAction')body=screen(hidden);
      if(action==='P09_FollowupAction')body=follow(hidden);
      if(action==='P09_ReassignAction')body={...screen(hidden),requestKey:randomUUID().replaceAll('-',''),destinationTeam:'P09_Team_A',reason:'Prueba de acceso privado.'};
      await denied('hidden-'+action,role,action,body,hidden,/no est|acceso|access|permiso|autoriz|INVALID_TYPE|INVALID_ACTION/i);
    }
    requireThat(equal(before,await snapshot(hidden.Id)),'La batería del Lead oculto dejó efectos.');
    cases.push({name:'hidden-effective-query',role,existsForAdmin:true,effective,direct,visible,unchanged:true});
  }
  save('persistent-negative-matrix',{identities,cases,passed:true});console.log(JSON.stringify({passed:true,cases:cases.length,hiddenExists:true,hiddenCommercialAccess:false}));
}
async function positive() {
  const row=await lead('INELIGIBLE');requireThat(!row.P09_AcceptedAt__c && row.P09_Situation__c==='QUEUED','El ficticio API ya está consumido.');
  const stages=[];
  async function repeated(role,action,body,expected) {
    const first=await invoke(role,action,body);success(first,expected);const before=await snapshot(row.Id);
    const repeat=await invoke(role,action,body);success(repeat,'PRESERVED');const after=await snapshot(row.Id);
    requireThat(equal(before,after),'La repetición API alteró el resultado: '+action);stages.push({role,action,body,first,repeat,unchanged:true});
  }
  await repeated('commercial-a','P09_AcceptAction',screen(row),'ACCEPTED');
  const firstFollow=follow(await lead('INELIGIBLE'));await repeated('commercial-a','P09_FollowupAction',firstFollow,'RECORDED');
  const beforeConflict=await snapshot(row.Id);const conflict=await invoke('commercial-a','P09_FollowupAction',{...firstFollow,outcome:'SIN_RESPUESTA'});
  requireThat(conflict.isSuccess===false && /conflicto/i.test(JSON.stringify(conflict.errors)) && equal(beforeConflict,await snapshot(row.Id)),'La clave reutilizada con otro contenido no se rechazó sin efectos.');
  const review=await invoke('supervisor','P09_ReviewAction',{leadId:row.Id});success(review,'PRESERVED');
  const reassign={...screen(await lead('INELIGIBLE')),requestKey:randomUUID().replaceAll('-',''),destinationTeam:'P09_Team_B',destinationUserId:users['commercial-b'].id,reason:'Traslado ficticio para contrastar sesiones API separadas.'};
  await repeated('supervisor','P09_ReassignAction',reassign,'REASSIGNED');
  await repeated('commercial-b','P09_AcceptAction',screen(await lead('INELIGIBLE')),'ACCEPTED');
  await repeated('commercial-b','P09_FollowupAction',follow(await lead('INELIGIBLE')),'RECORDED');
  const final=await snapshot(row.Id);requireThat(final.tasks.length===2 && final.tasks.every(t=>t.IsClosed) && final.tasks.some(t=>t.OwnerId===users['commercial-a'].id && t.CreatedById===users['commercial-a'].id) && final.tasks.some(t=>t.OwnerId===users['commercial-b'].id && t.CreatedById===users['commercial-b'].id),'La secuencia API no conserva las dos actuaciones separadas.');
  save('persistent-positive-api',{identities,stages,conflict,review,final,passed:true});console.log(JSON.stringify({passed:true,repeatedOperations:stages.length,tasks:2,actors:3}));
}
async function checkpoint() {
  const suffix=option('--lead','JOURNEY');requireThat(KEYS.includes('P09-RACE-ISO-'+suffix),'Ficticio no permitido.');
  const row=await lead(suffix);const state=await snapshot(row.Id); const label=option('--label','checkpoint');requireThat(/^[a-z0-9-]+$/.test(label),'Etiqueta no válida.');
  save(label,state); console.log(JSON.stringify({key:row.P09_Key__c,situation:row.P09_Situation__c,acceptance:row.P09_AcceptanceState__c,revision:row.P09_Revision__c,tasks:state.tasks.length,operations:state.decisions.map(x=>x.Operation__c)}));
}
async function repeatAcceptance() {
  const row=await lead('ACCEPT');const role=Object.keys(users).find(k=>users[k].id===row.OwnerId);requireThat(role && role.startsWith('commercial'),'La carrera no acredita ganador comercial.');
  const before=await snapshot(row.Id);const response=await invoke(role,'P09_AcceptAction',screen(row));success(response,'PRESERVED');const after=await snapshot(row.Id);requireThat(equal(before,after),'La repetición alteró la aceptación.');
  save('persistent-race-repeat',{winner:role,response,before,after,passed:true});console.log(JSON.stringify({passed:true,winner:role,unchanged:true}));
}
async function reviewSeed() {
  const suffix=option('--lead','JOURNEY');requireThat(['JOURNEY','SCHEDULE'].includes(suffix),'Solo ficticios reservados para revisión.');const row=await lead(suffix);
  let changed=false;
  if(row.P09_Territory__c!=='SUR'){
    const response=await request(admin,'/sobjects/Lead/'+row.Id,'PATCH',{P09_Territory__c:'SUR'});requireThat(!response || response.isSuccess!==false,'No se preparó el cambio comercial.');changed=true;
  }
  save('review-seed-'+suffix.toLowerCase(),{before:row,after:await lead(suffix),changed});console.log(JSON.stringify({prepared:suffix,changedOnlyBusinessTerritory:changed}));
}

async function journey() {
  const final=await snapshot((await lead('JOURNEY')).Id);const a=users['commercial-a'].id,b=users['commercial-b'].id,s=users.supervisor.id;
  requireThat(final.lead.OwnerId===b && final.lead.P09_AcceptedBy__c===b && final.lead.P09_AcceptanceValid__c,'Falta aceptación final B.');
  requireThat(final.tasks.length===2 && final.tasks.every(x=>x.IsClosed),'Deben existir dos Tasks completadas.');
  requireThat(final.tasks.some(x=>x.OwnerId===a && x.CreatedById===a) && final.tasks.some(x=>x.OwnerId===b && x.CreatedById===b),'Se alteró el autor o propietario de un seguimiento.');
  for(const [op,actor,count] of [['ACCEPT',a,1],['REVIEW',s,1],['REASSIGN',s,1],['ACCEPT',b,1]]) requireThat(final.decisions.filter(x=>x.Operation__c===op && x.Actor__c===actor).length===count,'Falta una decisión del recorrido: '+op);
  const visible=await query(connections['commercial-b'],`SELECT Id,Operation__c,Actor__c FROM P09_Decision__c WHERE Lead__c='${final.lead.Id}' ORDER BY CreatedDate,Id`);
  requireThat(visible.length===final.decisions.length,'B no puede consultar el historial anterior.');
  const before=await snapshot(final.lead.Id); const response=await invoke('commercial-b','P09_AcceptAction',screen(final.lead));success(response,'PRESERVED');requireThat(equal(before,await snapshot(final.lead.Id)),'La repetición B cambió historial o fechas.');
  save('persistent-journey',{final,historyVisibleForB:visible,repeatAcceptance:response,passed:true});console.log(JSON.stringify({passed:true,tasks:2,history:visible.length,previousTaskOwnerPreserved:true}));
}
async function supervisorReview() {
  const row=await lead('OTHER-QUEUE');const before=await snapshot(row.Id);
  if(row.P09_Territory__c!=='NORTE'){
    const patch=await request(admin,'/sobjects/Lead/'+row.Id,'PATCH',{P09_Territory__c:'NORTE'});requireThat(!patch || patch.isSuccess!==false,'No se preparó el cambio comercial ficticio.');
  }
  const response=await invoke('supervisor','P09_ReviewAction',{leadId:row.Id});const receipt=success(response);
  requireThat(['REVIEWED','PRESERVED'].includes(receipt.status),'Respuesta de revisión inesperada.');
  const after=await snapshot(row.Id);
  requireThat(after.lead.P09_ReviewCauses__c==='DATA_CHANGED' && after.decisions.some(x=>x.Operation__c==='REVIEW' && x.Actor__c===users.supervisor.id),'No existe detección persistida atribuible al responsable.');
  for(const field of ['OwnerId','P09_AssignedAt__c','P09_AssignmentAt__c','P09_AssignmentKey__c','P09_AcceptanceDue__c','P09_AcceptedAt__c'])requireThat(before.lead[field]===after.lead[field],'La revisión alteró asignación o plazos.');
  requireThat(equal(before.tasks,after.tasks),'La revisión alteró actuaciones.');
  const repeated=await invoke('supervisor','P09_ReviewAction',{leadId:row.Id});success(repeated,'PRESERVED');requireThat(equal(after,await snapshot(row.Id)),'La revisión repetida dejó efectos adicionales.');
  save('persistent-supervisor-detection',{before,after,response,repeated,passed:true});console.log(JSON.stringify({passed:true,realSupervisorDetection:true,cause:'DATA_CHANGED',assignmentAndDeadlinesPreserved:true,repeatUnchanged:true}));
}
async function history() {
  const suffix=option('--lead','INELIGIBLE');requireThat(KEYS.includes('P09-RACE-ISO-'+suffix),'Ficticio no permitido.');const row=await lead(suffix);
  const role=Object.keys(users).find(x=>users[x].id===row.OwnerId);requireThat(role && role.startsWith('commercial-'),'Se requiere un propietario comercial real.');
  const state=await snapshot(row.Id);
  const decisions=await query(connections[role],`SELECT Id,Operation__c,Actor__c FROM P09_Decision__c WHERE Lead__c='${row.Id}' ORDER BY Id`);
  const tasks=await query(connections[role],`SELECT Id,OwnerId,CreatedById,WhoId,IsClosed,P09_AssignmentKey__c,P09_CompletedAt__c,P09_NextAt__c FROM Task WHERE WhoId='${row.Id}' ORDER BY Id`);
  requireThat(equal(decisions.map(x=>x.Id).sort(),state.decisions.map(x=>x.Id).sort()),'El propietario no ve todo el historial de decisiones.');
  requireThat(equal(tasks.map(x=>x.Id).sort(),state.tasks.map(x=>x.Id).sort()),'El propietario no ve todas las actuaciones históricas.');
  requireThat(equal(state,await snapshot(row.Id)),'La consulta histórica alteró datos.');
  save('persistent-history-'+suffix.toLowerCase(),{role,decisions,tasks,adminState:state,passed:true});console.log(JSON.stringify({passed:true,role,decisions:decisions.length,tasks:tasks.length,previousTaskVisible:tasks.some(x=>x.OwnerId!==row.OwnerId)}));
}
async function executorAudit() {
  const person=(await query(admin,`SELECT Id,IsActive,UserType,TimeZoneSidKey,Profile.UserLicense.Name FROM User WHERE Id='${cfg.administratorUserId}'`))[0];
  requireThat(person.IsActive && person.UserType==='Standard' && person.Profile.UserLicense.Name==='Salesforce','El ejecutor no es compatible.');
  const scope=await query(admin,"SELECT Id,P09_Key__c FROM Lead WHERE P09_Key__c LIKE 'P09-%' AND IsConverted=false AND P09_Closed__c=false ORDER BY Id");
  requireThat(scope.length>0 && scope.length<=200,'Ámbito inesperado para la demostración.');
  const ids=scope.map(x=>`'${x.Id}'`).join(',');
  const access=await query(admin,`SELECT RecordId,HasReadAccess,HasEditAccess FROM UserRecordAccess WHERE UserId='${cfg.administratorUserId}' AND RecordId IN (${ids})`);
  requireThat(access.length===scope.length && access.every(x=>x.HasReadAccess && x.HasEditAccess),'El ejecutor no cubre el ámbito previsto.');
  save('persistent-executor-scope',{person,scope,access,passed:true});console.log(JSON.stringify({passed:true,scope:scope.length,readable:access.filter(x=>x.HasReadAccess).length,editable:access.filter(x=>x.HasEditAccess).length,timeZone:person.TimeZoneSidKey}));
}
async function scheduleVerdict() {
  const observation=read(path.join(output,'scheduled-observation.json'));const before=read(path.join(output,'schedule-before-probe.json'));
  const probes=observation.jobs.filter(x=>x.CronJobDetail.Name.startsWith('P09_ReviewProbe_') && x.TimesTriggered>=1 && x.PreviousFireTime && x.OwnerId===cfg.administratorUserId);
  requireThat(probes.length>=1,'No se acredita un disparo real de la sonda.');
  const probe=probes.at(-1);
  // Cron retains milliseconds; Apex business timestamps and job creation have second precision.
  const atSecond=value=>Math.floor(Date.parse(value)/1000);
  const batches=observation.batches.filter(x=>x.JobType==='BatchApex' && x.Status==='Completed' && x.NumberOfErrors===0 && x.TotalJobItems>0 && x.TotalJobItems===x.JobItemsProcessed && x.CreatedById===cfg.administratorUserId && atSecond(x.CreatedDate)>=atSecond(probe.PreviousFireTime));
  requireThat(batches.length>=1,'No se acredita terminación correcta del lote después del disparo.');
  const state=observation.state;const oldIds=new Set(before.decisions.map(x=>x.Id));const fresh=state.decisions.filter(x=>!oldIds.has(x.Id));
  requireThat(fresh.length===1 && fresh[0].Operation__c==='REVIEW' && fresh[0].Actor__c===cfg.administratorUserId && /DATA_CHANGED/.test(fresh[0].Reason__c) && atSecond(fresh[0].OccurredAt__c)>=atSecond(probe.PreviousFireTime),'Falta un efecto de revisión programada trazable.');
  for(const field of ['OwnerId','P09_AssignedAt__c','P09_AssignmentAt__c','P09_AssignmentKey__c','P09_AcceptanceDue__c','P09_AcceptedAt__c','P09_AcceptedBy__c','P09_NextFollowupAt__c'])requireThat(before.lead[field]===state.lead[field],'La revisión alteró asignación o plazos.');
  requireThat(equal(before.tasks,state.tasks),'La revisión creó o alteró actuaciones.');
  const daily=observation.jobs.filter(x=>x.CronJobDetail.Name==='P09_DailyReview' && !['DELETED','COMPLETE','ERROR'].includes(x.State));
  requireThat(daily.length===1 && daily[0].OwnerId===cfg.administratorUserId && daily[0].CronExpression==='0 0 7 * * ?','La planificación diaria no es única o no tiene el ejecutor previsto.');
  const current=await snapshot(state.lead.Id);const repeated=await invoke('supervisor','P09_ReviewAction',{leadId:state.lead.Id});success(repeated,'PRESERVED');requireThat(equal(current,await snapshot(state.lead.Id)),'La repetición supervisada alteró la detección.');
  save('scheduled-verdict',{probe,batches,daily,review:fresh[0],before,after:state,supervisorRepeat:repeated,passed:true});console.log(JSON.stringify({passed:true,realProbeFired:true,completedBatches:batches.length,errors:0,newReviewDecisions:1,assignmentAndDeadlinesPreserved:true,dailyJobs:1,supervisorRepeatUnchanged:true}));
}
async function schedule() {
  const jobs=await query(admin,"SELECT Id,CronJobDetail.Name,OwnerId,State,CronExpression,TimeZoneSidKey,TimesTriggered,PreviousFireTime,NextFireTime FROM CronTrigger WHERE CronJobDetail.Name='P09_DailyReview' OR CronJobDetail.Name LIKE 'P09_ReviewProbe_%' ORDER BY CreatedDate");
  const batches=await query(admin,"SELECT Id,JobType,Status,NumberOfErrors,JobItemsProcessed,TotalJobItems,CreatedById,CreatedDate,CompletedDate,ApexClass.Name FROM AsyncApexJob WHERE ApexClass.Name IN ('P09_ReviewSchedule','P09_ReviewBatch') ORDER BY CreatedDate");
  const row=await lead('SCHEDULE');const state=await snapshot(row.Id);save('scheduled-observation',{jobs,batches,state});console.log(JSON.stringify({jobs,batches,state:{incident:row.P09_Incident__c,causes:row.P09_ReviewCauses__c,operations:state.decisions.map(x=>x.Operation__c)}}));
}
(async()=>{requireThat(['audit','seed','negative','api-positive','checkpoint','race-repeat','review-seed','journey','schedule','executor-audit','schedule-verdict','history','supervisor-review'].includes(operation),'Operación no admitida.');await connect();await ({audit,seed,negative:negatives,'api-positive':positive,checkpoint,'race-repeat':repeatAcceptance,'review-seed':reviewSeed,journey,schedule,'executor-audit':executorAudit,'schedule-verdict':scheduleVerdict,history,'supervisor-review':supervisorReview}[operation])();})().catch(e=>{console.error(JSON.stringify({passed:false,errorType:e.name,message:/oauth|token|password|frontdoor|session/i.test(e.message||'')?'Error de autenticación; revisar la CLI sin mostrar secretos.':e.message}));process.exitCode=1;});
