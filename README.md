# P09 · Distribución y seguimiento de leads

Proyecto Salesforce independiente para clasificar leads ficticios y distribuirlos a colas de equipo. Entregas 1 y 2: distribución inicial, elegibilidad, incidencias, aceptación expresa, seguimiento completado y trazabilidad. No requiere servicios adicionales de ejecución.

**Estado:** entorno compartido Developer Edition identificado mediante `p09-leads-dev`. Las verificaciones y limitaciones reales de ambas entregas se mantienen en [STATUS](docs/STATUS.md).

## Requisitos

- Salesforce CLI; Node.js 22 o superior; Python 3.12 o superior.
- Developer Edition o sandbox con Apex, Lead, colas, Flow y API 65.0 o posterior.
- Identidades Salesforce de acceso mínimo para operación y recepción, más una identidad administrativa. No se crean usuarios ni se reasignan licencias automáticamente.

## Comprobaciones locales

```powershell
npm ci --ignore-scripts --no-audit --no-fund
npm test
python scripts/check_package.py
```

El analizador Apex es una dependencia de desarrollo. Comprobar sintaxis o convertir metadatos no equivale a compilar ni ejecutar en Salesforce.

## Instalación y recorrido

Siga [INSTALLATION](docs/INSTALLATION.md) para inspeccionar y preparar el destino, desplegar solo el manifiesto P09 y configurar identidades. Después ejecute [TESTING_AND_DEMO](docs/TESTING_AND_DEMO.md).

1. Crear datos ficticios con claves estables.
2. Procesar desde la acción Flow o el procedimiento de demostración.
3. Revisar las listas **P09 Distribuidos**, **P09 Incidencias** y la pestaña **Decisiones P09** de la aplicación **P09 Distribución de leads**.
4. Repetir y comprobar conservación de propietario, fechas e historial.
5. Corregir una causa pendiente y volver a procesar; una asignación existente solo se revisa.
6. Abrir **Gestión comercial P09**, elegir un lead y aceptar su gestión expresamente.
7. Registrar un seguimiento con resultado y siguiente fecha; consultar la Task y el vencimiento.
8. Revisar listas de supervisi?n y causas detectadas; los vencimientos calculados son visibles antes de la revisi?n diaria.
9. Reasignar con motivo a cola o comercial elegible; comprobar nueva aceptaci?n y seguimiento sin alterar el historial.

La mesa operativa utiliza componentes estándar y Flows, sin LWC. La aceptación y el seguimiento tienen acciones propias desde el registro o la mesa; consulte [PERMISSIONS](docs/PERMISSIONS.md). La supervisión de desatención y la reasignación con motivo corresponden a la siguiente entrega.

## Mapa del proyecto

- `force-app/main/default`: componentes exclusivamente P09 y extensiones P09 de Lead.
- `manifest/package.xml`: despliegue explícito; `manifest/inspection.xml`: recuperación previa aislada.
- `scripts`: operaciones delimitadas, datos ficticios y comprobaciones.
- `tests`: contratos locales de metadatos y protección del destino.
- `docs`: alcance, decisiones, instalación, pruebas y estado.
- `.local`: evidencias y configuración local excluidas de Git.
