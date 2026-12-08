"""Convert the explicit manifest and reject missing files or nested components."""
from pathlib import Path
import json
import tempfile
import xml.etree.ElementTree as ET
from leads import sf, LOCAL, ROOT

NS = {'m': 'http://soap.sforce.com/2006/04/metadata'}
FILES = {
    'ApexClass': ('classes', '.cls'), 'ApexTrigger': ('triggers', '.trigger'),
    'Flow': ('flows', '.flow'), 'PermissionSet': ('permissionsets', '.permissionset'),
    'CustomPermission': ('customPermissions', '.customPermission'),
    'CustomApplication': ('applications', '.app'), 'CustomTab': ('tabs', '.tab'),
    'QuickAction': ('quickActions', '.quickAction'),
    'Layout': ('layouts', '.layout'), 'Queue': ('queues', '.queue'),
    'Group': ('groups', '.group'), 'CustomMetadata': ('customMetadata', '.md'),
    'CustomObject': ('objects', '.object'),
}
NESTED = {'CustomField': ('objects', '.object', 'fields'),
          'ListView': ('objects', '.object', 'listViews'),
          'ValidationRule': ('objects', '.object', 'validationRules'),
          'AssignmentRule': ('assignmentRules', '.assignmentRules', 'assignmentRule'),
          'SharingReason': ('objects', '.object', 'sharingReasons')}


def entries(path):
    r = ET.parse(path).getroot()
    return {t.findtext('m:name', namespaces=NS): {m.text for m in t.findall('m:members', NS)}
            for t in r.findall('m:types', NS)}


def verify(folder, manifest):
    folder = Path(folder)
    expected = entries(manifest)
    # The converter expands the children of explicitly included custom objects.
    source = Path(manifest).resolve().parents[1] / 'force-app/main/default/objects'
    for obj in expected.get('CustomObject', set()):
        for directory, kind in [('fields', 'CustomField'), ('sharingReasons', 'SharingReason'),
                                ('listViews', 'ListView'), ('validationRules', 'ValidationRule')]:
            children = {obj + '.' + p.name.split('.')[0] for p in (source / obj / directory).glob('*-meta.xml')}
            if children:
                expected.setdefault(kind, set()).update(children)
    if entries(folder / 'package.xml') != expected:
        raise RuntimeError('El manifiesto convertido no coincide con el explícito.')
    count = 0
    for kind, members in expected.items():
        for member in members:
            if kind in FILES:
                directory, suffix = FILES[kind]
                path = folder / directory / (member + suffix)
                if not path.is_file() or path.stat().st_size == 0:
                    raise RuntimeError('Componente ausente o vacío: ' + kind + ':' + member)
                if kind in {'ApexClass', 'ApexTrigger'} and not path.with_name(path.name + '-meta.xml').is_file():
                    raise RuntimeError('Descriptor Apex ausente: ' + member)
            elif kind in NESTED:
                directory, suffix, tag = NESTED[kind]
                obj, name = member.split('.', 1)
                path = folder / directory / (obj + suffix)
                r = ET.parse(path).getroot()
                names = {x.findtext('m:fullName', namespaces=NS) for x in r.findall('m:' + tag, NS)}
                if name not in names:
                    raise RuntimeError('Subcomponente ausente: ' + kind + ':' + member)
            else:
                raise RuntimeError('Tipo sin verificación de contenido: ' + kind)
            count += 1
    return count


def main():
    with tempfile.TemporaryDirectory(prefix='p09-metadata-') as folder:
        sf('project', 'convert', 'source', '--root-dir', 'force-app', '--output-dir', folder,
           '--manifest', 'manifest/package.xml')
        count = verify(folder, ROOT / 'manifest/package.xml')
        files = [p for p in Path(folder).rglob('*') if p.is_file()]
        report = {'success': True, 'fileCount': len(files), 'verifiedManifestMembers': count,
                  'apexClasses': len(list((Path(folder) / 'classes').glob('*.cls'))),
                  'containsFlow': bool(list((Path(folder) / 'flows').glob('*.flow')))}
        LOCAL.mkdir(exist_ok=True)
        (LOCAL / 'package-check.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
        print(json.dumps(report))


if __name__ == '__main__':
    main()
