"""Two independent Salesforce transactions; never a sequential race substitute."""
from concurrent.futures import ThreadPoolExecutor
import argparse
import json
from pathlib import Path
import re
import tempfile
from threading import Barrier
from leads import query, sf, target, LOCAL

def run(org,lead_id):
    target(org,'process')
    rows=query(org,"SELECT Id,P09_Key__c,P09_AssignedAt__c FROM Lead WHERE Id='"+lead_id+"'")
    if not rows or not (rows[0]['P09_Key__c'] or '').startswith('P09-RACE-') or rows[0]['P09_AssignedAt__c']:
        raise RuntimeError('Use un lead ficticio P09-RACE- nuevo, válido y todavía sin distribuir.')
    if query(org,"SELECT COUNT(Id) n FROM P09_Decision__c WHERE Lead__c='"+lead_id+"'")[0]['n']:
        raise RuntimeError('La prueba requiere historial inicialmente vacío.')
    gate=Barrier(2)
    with tempfile.TemporaryDirectory(prefix='p09-race-') as folder:
        script=Path(folder)/'process.apex'
        script.write_text("P09_Distribution.process(new List<Id>{'"+lead_id+"'});\n",encoding='utf-8')
        def request():
            gate.wait(timeout=30)
            result=sf('apex','run','--target-org',org,'--file',str(script),'--api-version','65.0')
            return {'compiled':result.get('compiled'),'success':result.get('success'),'exceptionMessage':result.get('exceptionMessage')}
        with ThreadPoolExecutor(max_workers=2) as pool:
            futures=[pool.submit(request) for _ in range(2)]
            outcomes=[future.result() for future in futures]
    final=query(org,"SELECT Id,OwnerId,P09_Situation__c,P09_Incident__c,P09_AssignedAt__c,P09_Revision__c FROM Lead WHERE Id='"+lead_id+"'")[0]
    history=query(org,"SELECT FinalOwner__c,Result__c,EventKey__c FROM P09_Decision__c WHERE Lead__c='"+lead_id+"'")
    passed=all(o['compiled'] and o['success'] for o in outcomes) and len(history)==1 and history[0]['FinalOwner__c']==final['OwnerId'] and final['P09_Revision__c']==1
    LOCAL.mkdir(exist_ok=True)
    (LOCAL/'concurrency.json').write_text(json.dumps({'requests':outcomes,'lead':final,'history':history,'passed':passed},indent=2)+'\n',encoding='utf-8')
    if not passed:raise RuntimeError('Carrera fallida o inconclusa; consulte .local/concurrency.json.')
    print('Dos transacciones independientes completadas; un evento y propietario final coherente. No demuestra todos los intercalados posibles.')

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--org',required=True);parser.add_argument('--lead-id',required=True);args=parser.parse_args()
    if not re.fullmatch(r'00Q[A-Za-z0-9]{12}(?:[A-Za-z0-9]{3})?',args.lead_id):parser.error('Identificador de Lead no válido.')
    run(args.org,args.lead_id)
