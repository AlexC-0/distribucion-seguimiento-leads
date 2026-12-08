# Distribución y seguimiento de leads

Circuito Salesforce para clasificar leads ficticios, enviarlos a una cola elegible y mantener una gestión comercial verificable: aceptación expresa, actuaciones completadas, vencimientos, supervisión y reasignación con motivo.

**Estado V1: cierre técnico formalizado el 3 de diciembre de 2026.** La revisión de la referencia publicada `84d71a4` confirma la validación aislada y C1–C9 sin pendientes materiales dentro del alcance V1. La primera instalación y validación se completaron en `p09-validation`, scratch org Enterprise independiente con Lead privado y tres actores restringidos separados de administración. Caduca el 2 de enero de 2027. Se conservan los límites declarados; véanse [estado](docs/STATUS.md) y [matriz de los nueve criterios](docs/evidence/isolated-validation-results.md).

## Usuarios y recorrido

Operación distribuye; el comercial acepta y registra seguimientos; el responsable revisa incidencias y reasigna; administración configura habilitaciones y planificación. Los permisos son aditivos y las acciones comprueban los derechos efectivos al guardar.

1. Operación abre **Distribución y seguimiento de leads → Candidatos**, selecciona el Lead y ejecuta **Procesar lead** mediante `/flow/P09_ProcessLead?recordId=ID_LEAD`. Un Lead con territorio y especialidad válidos se distribuye a equipo A o B mediante una regla estándar propia e inactiva, invocada expresamente.
2. Sin coincidencia o sin destinatario elegible queda en incidencias. Corregir la causa permite resolverlo; repetir conserva la asignación existente.
3. El comercial acepta expresamente desde **Gestión comercial**. Cada seguimiento válido crea una Task completada con actor, resultado y compromiso siguiente.
4. Las listas y **Supervisión de leads** explican estado, causas, plazos y última decisión. La revisión diaria detecta incidencias sin transferir ni crear comunicaciones.
5. En **Supervisión de leads**, el responsable selecciona **Reasignar con motivo**. Reasignar exige destino elegible y motivo. Inicia otra asignación pendiente de aceptación, conserva las Tasks anteriores y exige una nueva actuación del destinatario.

6. Administración configura la disponibilidad desde **Habilitaciones comerciales**, asigna permisos y membresías propios e instala la revisión diaria conforme a [instalación](docs/INSTALLATION.md#configurar-identidades-y-acceso).

## Arquitectura real

| Componente | Responsabilidad |
| --- | --- |
| Lead y campos P09 | Datos comerciales, asignación vigente, plazos y resumen operativo |
| Colas y regla estándar `Lead.P09_Distribution` | Única configuración de rutas; resolución por nombre estable |
| Screen Flow, pestañas y listas nativas | Distribución, aceptación, seguimiento y supervisión, sin LWC |
| Task | Historial de actuaciones completadas, ligado a su generación de asignación |
| `P09_Distribution` y triggers de integridad | Autorización, CRUD/FLS, USER_MODE, bloqueo, escritura atómica y reenvíos |
| Decisiones y habilitaciones propias | Motivo y trazabilidad inmutables; disponibilidad de recepción |
| Política versionada | Plazos naturales 24/72 horas y estados de cierre del destino |
| `P09_ReviewSchedule` y `P09_ReviewBatch` | Revisión diaria a las 07:00 en la zona del instalador; Flow diario conservado Draft |

No hay reparto por carga, reasignación automática, avisos comerciales ni servicios externos de ejecución. La instalación conserva los ajustes compartidos del destino.

## Instalar y demostrar

Requisitos declarados: Node.js 22+, Python 3.12+, Salesforce CLI y Developer Edition o sandbox con Lead, Apex, Flow, colas y API 65.0. La licencia operativa admitida es Salesforce; Salesforce Platform no sustituye el acceso a Lead.

```powershell
npm ci --ignore-scripts --no-audit --no-fund
npm test
python scripts/check_package.py
```

[INSTALLATION](docs/INSTALLATION.md) explica autenticación explícita, inspección, configuración inicial, actualización, repetición y retirada. No se incluye configuración privada en las fuentes.

La [guía aislada](docs/ISOLATED_VALIDATION.md) reproduce las pruebas con siete ficticios `P09-RACE-ISO-` y tres actores mínimos separados. El conjunto histórico de cinco claves `P09-FINAL-` conserva su [procedimiento](docs/TESTING_AND_DEMO.md#demostración-final-independiente). Repetir cargas conserva asignaciones, actuaciones e historial. Los vencimientos controlados utilizan tests; no se falsifican fechas protegidas persistentes.

## Verificaciones y límites

Las evidencias distinguen comprobaciones locales, validación de despliegue, actualización sobre el destino existente y primera instalación. Una conversión local o una actualización correcta no acreditan una primera instalación en una organización vacía. La demostración administrativa tampoco acredita permisos restringidos.

Los resultados históricos de cierre —162 componentes, 46 métodos Apex, 56 pruebas locales, carrera A/B, interfaz por función y 31 denegaciones persistentes— y sus límites figuran en [validación aislada](docs/evidence/isolated-validation-results.md). Las evidencias históricas conservan sus fechas. La [ficha técnica](docs/PROJECT_EVIDENCE.md) reúne decisiones, resultados y material de presentación.

## Mapa

- `force-app/main/default`: componentes propios y extensiones P09 de Lead/Activity.
- `manifest/package.xml`: despliegue explícito; `inspection.xml`: recuperación previa separada.
- `scripts` y `tests`: operaciones delimitadas, demostración y comprobaciones.
- `docs`: contrato, permisos, instalación y evidencias.
- `.local`: configuración, resultados e identidades privadas, excluidos de Git.


La [guía de scratch org](docs/ISOLATED_VALIDATION.md) permite recrear el entorno Enterprise e identidades mínimas. Sus resultados se mantienen separados de la Developer Edition compartida `p09-leads-dev`, que conserva 17 Leads, 12 Tasks y su planificación. Los metadatos Private exclusivos de validación no forman parte del manifiesto habitual.

Revisión local del 08/12/2026: 65 pruebas Python, 27 archivos Apex sin errores de sintaxis y conversión de 85 archivos/162 miembros. No incluye una nueva compilación, ejecución Apex, instalación ni sesión de interfaz en Salesforce. El [estado detallado](docs/STATUS.md#revisión-local-del-8-de-diciembre-de-2026) separa estos resultados del cierre histórico.
