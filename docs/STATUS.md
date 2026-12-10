# Estado V1

Cierre técnico de V1: 3 de diciembre de 2026. Revisión editorial y local más reciente: 10 de diciembre de 2026. La revisión de la referencia publicada `84d71a4` contrasta la validación aislada y la matriz C1–C9, sin pendientes materiales dentro del alcance V1. Quedan acreditadas primera instalación, actores persistentes separados, interfaz restringida, carrera A/B y Lead realmente privado. [Resultados y matriz C1–C9](evidence/isolated-validation-results.md).

## Referencia y destinos

Repositorio `distribucion-seguimiento-leads`, rama `main`, remoto `https://github.com/AlexC-0/distribucion-seguimiento-leads.git`. La validación aislada partió de `89d9503a4639f900ecc9f23ea0aa92583751edf0`, con árbol e índice iniciales limpios. La referencia publicada que sustenta el cierre es `84d71a4381228c96b624a5b36133481a59cb7932`, coincidente con HEAD y origin/main al iniciar la formalización histórica del cierre; árbol e índice también estaban limpios.

La Developer Edition compartida `p09-leads-dev` se identificó expresamente y actuó como Dev Hub en la validación histórica. Lead tenía acceso interno `ReadWriteTransfer`; las pruebas de Lead privado, tres actores restringidos, carrera entre comerciales y 31 casos negativos corresponden a la scratch org aislada. La activación nativa de Dev Hub fue el único cambio de configuración compartida requerido. No se habilitaron empaquetado ni otras funciones. `.local/target.json` conserva exactamente su contenido y sigue designando el entorno compartido.

La scratch org **p09-validation**, Enterprise de 30 días, se creó una sola vez desde definición mínima, sin copiar datos ni metadatos de la Developer Edition. Su registro nativo del Dev Hub acredita identidad diferente, actividad y **caducidad el 2 de enero de 2027**. Cinco licencias Salesforce provisionadas: cuatro usadas y una libre. Lead privado interna/externamente, dos comerciales al mismo nivel y un responsable separado, todos con perfil mínimo Salesforce. Administración/observación/ejecución utiliza una cuarta identidad.

## Comportamiento y comprobaciones

Distribución por regla propia inactiva, incidencias sin coincidencia/elegibles, conservación al repetir, aceptación expresa, Task completada, supervisión y reasignación motivada con nueva generación. Apex conserva bloqueo, USER_MODE y comprobación de permisos efectivos; Flow proporciona las pantallas nativas. La planificación solo revisa y no reasigna automáticamente ni envía comunicaciones.

- Primera instalación: **162 componentes, 46 métodos Apex, cero errores**. Los fixtures se corrigieron para Lead privado y estados de cierre del destino. La lógica productiva de autorización no se relajó.
- Regresión final nativa: **46/46** métodos en cuatro clases secuenciales; cobertura propia **673/686 líneas, 98,10 %**. Un intento paralelo previo tuvo un bloqueo de GroupMember en preparación; la ejecución secuencial evita esa colisión sin cambiar ajustes globales.
- Verificación local: **56 pruebas Python**, sintaxis de **27 archivos Apex**, conversión correcta de **85 archivos y 162 miembros** del manifiesto.
- Cuatro sesiones API contrastadas con sus identidades reales; tres perfiles restringidos sin administración ni acceso general a datos. **31 casos negativos** con estado conservado, incluida consulta/acciones por ID sobre un Lead existente inaccesible a ambos comerciales.
- Chrome en la sesión histórica: aceptación y seguimiento A; revisión y reasignación del responsable; nueva aceptación y seguimiento B. Identidad de página contrastada antes de actuar. Denegaciones comerciales y del supervisor, más Lead privado, observadas por interfaz.
- Carrera de aceptación A/B: dos solicitudes independientes inicialmente elegibles, una aceptación nueva, un propietario y una decisión coherentes; ganó A y el otro recibió conflicto recuperable. Repetir por el ganador conservó fechas e historial.
- Recorrido gráfico JOURNEY: dos Tasks cerradas de actores distintos y cinco decisiones; B puede consultar ambas actuaciones y todas las decisiones. Recorrido API separado con cinco reenvíos conservados y conflicto de clave con contenido diferente rechazado.

## Planificación y conservación

En la scratch org hay un único `P09_DailyReview`, a las 07:00 **America/Los_Angeles**, zona comprobada de su ejecutor; equivalía a las 16:00 de Madrid en aquella sesión. La instalación repetida conserva su ID. La sonda nativa disparó a las 14:26:29 UTC y terminó su lote a las 14:26:30. El horario diario disparó también por sí mismo el 3 de diciembre a las 15:00:01,978 UTC; su lote terminó a las 15:00:04, un fragmento de uno y cero errores. Siguiente fecha observada: 4 de diciembre a las 15:00 UTC. No son llamadas manuales presentadas como programación.

La observación histórica de la Developer Edition compartida acreditó **17 Leads y 12 Tasks**, política, membresías, habilitaciones, permisos asignados, reglas, estados, OWD y licencias. En esa observación, el horario de revisión diaria permaneció exactamente igual. Las definiciones de todos los trabajos ajenos permanecen iguales; dos trabajos de plataforma avanzaron naturalmente sus contadores y fechas durante la observación. Esa evolución se distingue de una modificación de configuración.

## Límites y revisión

El cierre técnico se limita al alcance V1, con C1–C9 verificados y sin pendientes materiales. La formalización histórica se apoya en los resultados publicados. La revisión local del 08/12/2026 actualiza presentación, muestras y guías, sin ejecutar operaciones en organizaciones, datos o entornos. La caducidad registrada de la scratch org es el 02/01/2027; no se ha consultado su estado vivo en esta revisión y no se garantiza conservar sus datos después. [Recreación y pruebas](ISOLATED_VALIDATION.md), [evidencia pública estructurada](evidence/isolated-validation-summary.json) y resultados privados excluidos de Git sostienen la revisión posterior.

No se afirma implantación productiva, espera natural de todos los vencimientos, auditoría completa de accesibilidad/dispositivos ni todos los intercalados de concurrencia. Los límites temporales y lotes de 200 se verifican con tests; el solapamiento cliente no mide contención interna del servidor. Las evidencias de [instalación y demostración final](evidence/phase4-results.md) conservan su contexto histórico y no sustituyen los resultados aislados.

## Revisión local del 8 de diciembre de 2026

Base revisada: `9210a81828310ee0ddc2e12d3561885c35661f92`, rama `main`. El estado inicial no tenía cambios versionados; `.vscode/` estaba sin seguimiento y se conserva. No se modificaron el índice ni el historial Git.

La aplicación local se denomina **Distribución y seguimiento de leads**; sus pantallas son **Gestión comercial** y **Supervisión de leads**. Se alinearon pestañas, listas, colas, permisos, acciones, mensajes y guías. Los interviewLabel conservan `{!$Flow.CurrentDateTime}`. Estas etiquetas corresponden al paquete local; las fuentes de `docs/evidence` conservan exactamente sus etiquetas y resultados históricos.

Los nombres ficticios nuevos se separan de `P09_Key__c`. La carga y la recuperación conservan claves, nombres de acceso, asignaciones e historial anteriores. Se comprobaron los límites `P09-` y la selección de limpieza por cuatro claves exactas más Company = `P09 FICTICIO`, con exclusión de datos ajenos. Los nombres API, la regla inactiva invocada expresamente, las tres colas, los permisos, bloqueos y contratos comerciales permanecen. La revisión diaria sigue prevista a las 07:00 en la zona del instalador, con plazos 24/72 y Flow diario Draft.

Comprobaciones ejecutadas con Node.js 24.13.0 y Python 3.12.10:

- `npm ci --ignore-scripts --no-audit --no-fund`: correcto.
- `npm test`: 65 pruebas Python aprobadas (56 previas y nueve de compatibilidad y referencias); 27 archivos Apex sin errores de sintaxis. El generador aislado se ejecutó con transportes locales simulados, sin autenticación ni llamadas remotas.
- `python scripts/check_package.py`: conversión local correcta, 85 archivos y 162 miembros del manifiesto comprobados.
- XML, referencias de Flow/permisos, enlaces y anclas locales: correctos. Comparación de evidencia histórica y contratos con la base y `git diff --check`: correctos.

La CLI intentó inicialmente abrir su log fuera del espacio permitido. La conversión se completó con `SF_DISABLE_LOG_FILE=true`, telemetría y actualización automática deshabilitadas; no requirió acceso a una organización. No hubo bloqueos de validación local pendientes.

Pendiente para publicar las nuevas etiquetas: compilación, despliegue, pruebas Apex nativas y comprobación de interfaz en un desarrollo expresamente identificado, fuera de esta revisión local. No se ejecutaron cargas, limpiezas, creación, renovación o apertura de organizaciones. Las 46/46 pruebas Apex y la cobertura 673/686 son históricas, del cierre aislado del 03/12/2026; no acreditan una ejecución de estas fuentes modificadas.

## Revisión local del 10 de diciembre de 2026

Base publicada revisada: `67a45248d385a2d066d2d9ba834821aa8aa0df42`. El árbol inicial estaba limpio. Esta revisión completa las cuatro etiquetas de relación, el rótulo de la regla de acceso aislado y los mensajes de rechazo, habilitación, limpieza delimitada y programación de revisión diaria. Las guías identifican roles y operaciones concretos y mantienen un único dictamen de cierre técnico aislado, sin afirmar disponibilidad actual del entorno.

Las comparaciones con la base conservan `relationshipName`, nombres API, referencias, grupo destinatario, criterios de compartición, condiciones de error y marcadores diagnósticos. El prefijo persistido `P09-`, las cuatro claves permitidas y Company = `P09 FICTICIO` permanecen. La comprobación editorial diferencia rótulos y mensajes libres de identificadores instalados, consultas y claves procesadas.

Resultados ejecutados con Node.js 24.13.0 y Python 3.12.10:

- `npm ci --ignore-scripts --no-audit --no-fund`: correcto.
- `npm test`: **71 pruebas Python aprobadas**, frente a las 65 de la referencia previa; **27 archivos Apex** sin errores de sintaxis. Las seis comprobaciones añadidas cubren relaciones y acceso aislado, mensajes de triggers, textos de operación, Apex generado con transportes simulados, coherencia documental e integridad histórica.
- `python scripts/check_package.py`: conversión local correcta, **85 archivos y 162 miembros** del manifiesto verificados. Se deshabilitaron el archivo de log de la CLI, la telemetría y la actualización automática; no se seleccionó ni consultó una organización.
- Enlaces y anclas locales afectados: correctos. Las seis fuentes originales de `docs/evidence` conservan su contenido frente a la base; sus huellas SHA-256 de texto UTF-8 con saltos normalizados quedan verificadas en la comprobación editorial.
- `git diff --check`: correcto. Índice e historial Git sin modificaciones.

No se ejecutaron despliegues, cargas, limpiezas ni accesos a Salesforce. No hay verificaciones locales pendientes. La compilación, las pruebas Apex nativas y la observación de estas etiquetas en una interfaz desplegada quedan fuera de esta revisión local. Las 46/46 pruebas Apex, la cobertura 673/686, C1–C9 y la caducidad registrada del 02/01/2027 conservan su procedencia histórica; la disponibilidad actual de la scratch org no se comprobó.
