# P09 · Distribución y seguimiento de leads

Proyecto Salesforce independiente para clasificar leads ficticios y distribuirlos a colas de equipo. Entrega 1: distribución inicial, elegibilidad, incidencias, repetición y trazabilidad. No requiere servicios adicionales de ejecución.

**Estado:** implementación local preparada. Contratos XML y sintaxis comprobables sin organización. Compilación, despliegue, pruebas Apex y demostración necesitan un entorno de desarrollo P09 identificado; consulte [STATUS](docs/STATUS.md).

## Requisitos

- Salesforce CLI; Node.js 22 o superior; Python 3.12 o superior.
- Developer Edition o sandbox con Apex, Lead, colas, Flow y API 65.0 o posterior.
- Identidades Salesforce de acceso mínimo para operación y recepción, más una identidad administrativa. No se crean usuarios ni se reasignan licencias automáticamente.

## Comprobaciones locales

```powershell
npm ci --ignore-scripts --no-audit --no-fund
npm test
sf project convert source --root-dir force-app --output-dir .local/mdapi --manifest manifest/package.xml
```

El analizador Apex es una dependencia de desarrollo. Comprobar sintaxis o convertir metadatos no equivale a compilar ni ejecutar en Salesforce.

## Instalación y recorrido

Siga [INSTALLATION](docs/INSTALLATION.md) para inspeccionar y preparar el destino, desplegar solo el manifiesto P09 y configurar identidades. Después ejecute [TESTING_AND_DEMO](docs/TESTING_AND_DEMO.md).

1. Crear datos ficticios con claves estables.
2. Procesar desde la acción Flow o el procedimiento de demostración.
3. Revisar las listas **P09 Distribuidos**, **P09 Incidencias** y la pestaña **Decisiones P09** de la aplicación **P09 Distribución de leads**.
4. Repetir y comprobar conservación de propietario, fechas e historial.
5. Corregir una causa pendiente y volver a procesar; una asignación existente solo se revisa.

La aceptación y los seguimientos posteriores quedan definidos en [PROJECT_BRIEF](docs/PROJECT_BRIEF.md). Sus acciones se implementarán en entregas posteriores.

## Mapa del proyecto

- `force-app/main/default`: componentes exclusivamente P09 y extensiones P09 de Lead.
- `manifest/package.xml`: despliegue explícito; `manifest/inspection.xml`: recuperación previa aislada.
- `scripts`: operaciones delimitadas, datos ficticios y comprobaciones.
- `tests`: contratos locales de metadatos y protección del destino.
- `docs`: alcance, decisiones, instalación, pruebas y estado.
- `.local`: evidencias y configuración local excluidas de Git.
