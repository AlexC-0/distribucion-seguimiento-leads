/* Execute the isolated seed function against local transports, including legacy names. */
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const root = path.resolve(__dirname, '..');
const source = fs.readFileSync(path.join(root, 'scripts/isolated_validation.cjs'), 'utf8');
const constants = source.slice(source.indexOf('const NAMES ='), source.indexOf('let admin,'));
const seed = source.slice(source.indexOf('async function seed()'), source.indexOf('async function negatives()'));

const harness = `
${constants}
${seed}
(async () => {
  let database = [{Id:'legacy', Company:'P09 FICTICIO', P09_Key__c:KEYS[0],
    LastName:KEYS[0], P09_AssignedAt__c:'preserved', OwnerId:'owner', P09_Revision__c:9}];
  let writes = 0;
  const original = JSON.stringify(database[0]);
  admin = {describe:async()=>({fields:[]})};
  rows = async()=>database.map(row=>({...row}));
  snapshot = async(id)=>JSON.stringify(database.find(row=>row.Id===id));
  request = async(c,url,method,body)=>{
    assert.equal(method,'POST');
    assert.ok(!body.LastName.startsWith('P09-'));
    assert.ok(KEYS.includes(body.P09_Key__c));
    assert.ok(!database.some(row=>row.P09_Key__c===body.P09_Key__c));
    const id='new-'+(++writes); database.push({...body,Id:id});return {success:true,id};
  };
  invoke = async(actor,action,body)=>{
    const row=database.find(row=>row.Id===body.leadId);
    assert.notEqual(row.Id,'legacy');assert.ok(!row.P09_Key__c.endsWith('HIDDEN'));
    row.P09_AssignedAt__c='assigned';
    row.P09_Incident__c=row.P09_Key__c.endsWith('NO-MATCH')?'NO_MATCH':null;
    return {isSuccess:true};
  };
  await seed(); assert.equal(writes,6);assert.equal(JSON.stringify(database[0]),original);
  const after=JSON.stringify(database);await seed();assert.equal(writes,6);assert.equal(JSON.stringify(database),after);
  database.push({Id:'foreign',Company:'OTHER',P09_Key__c:'P09-RACE-ISO-EXTERNAL'});
  await assert.rejects(seed(),/Colisión/);assert.equal(writes,6);
  database.pop();database[1].Company='OTHER';
  await assert.rejects(seed(),/Colisión/);assert.equal(writes,6);
})()
`;
vm.runInNewContext(harness, {
  assert, admin:null, rows:null, request:null, snapshot:null, invoke:null,
  requireThat(value,message) { if (!value) throw new Error(message); },
  success(value) { assert.equal(value.isSuccess,true); },
  equal(a,b) { return JSON.stringify(a)===JSON.stringify(b); },
  save() {}, console:{log() {}},
}).catch(error=>{console.error(error);process.exitCode=1;});
