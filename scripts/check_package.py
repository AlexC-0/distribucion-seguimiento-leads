"""Convert the explicit package to a temporary directory and verify real contents."""
from pathlib import Path
import json
import tempfile
from p09 import sf,LOCAL

def main():
    with tempfile.TemporaryDirectory(prefix='p09-metadata-') as folder:
        result=sf('project','convert','source','--root-dir','force-app','--output-dir',folder,'--manifest','manifest/package.xml')
        files=[p.relative_to(folder).as_posix() for p in Path(folder).rglob('*') if p.is_file()]
        if 'package.xml' not in files or not any(p.startswith('classes/') and p.endswith('.cls') for p in files):
            raise RuntimeError('La conversión no contiene los componentes esperados.')
        report={'success':True,'fileCount':len(files),'apexClasses':sum(p.startswith('classes/') and p.endswith('.cls') for p in files),'containsFlow':any(p.startswith('flows/') for p in files)}
        LOCAL.mkdir(exist_ok=True);(LOCAL/'package-check.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8');print(json.dumps(report))

if __name__=='__main__':main()
