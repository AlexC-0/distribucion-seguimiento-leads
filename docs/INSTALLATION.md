# Instalación en desarrollo

Los comandos se ejecutan desde la raíz del repositorio de distribución y seguimiento de leads y usan un alias explícito. El remoto es `https://github.com/AlexC-0/distribucion-seguimiento-leads.git`. El desarrollo comprobado históricamente usa `p09-leads-dev`, alias propio de la Developer Edition abierta y compartida con proyectos anteriores.

Para una primera instalación y validación con actores mínimos, seguir la [guía aislada](ISOLATED_VALIDATION.md). Su instalación adapta la política en una copia fuente al destino; no usar el despliegue habitual para reinstalar la política compartida en la scratch org. Los [resultados aislados](evidence/isolated-validation-results.md) acreditan la instalación; [STATUS](STATUS.md) documenta el cierre técnico V1 posterior. Los pasos generales siguientes conservan el procedimiento del destino compartido.

## Identificar e inspeccionar

El destino debe estar designado para distribución y seguimiento de leads y ser Developer Edition o sandbox. No usar una organización de otro proyecto solo porque esté autenticada. Si es compartida, confirmar qué usuarios de operación, comerciales, responsables y administradores pueden utilizarse; no crear o desactivar usuarios ajenos ni cambiar sus licencias.

```powershell
sf org list
python scripts/leads.py inspect --org ALIAS_P09
```

La inspección guarda organización, capacidades, licencias, identidades sin direcciones de correo, permisos de Lead, reglas, duplicados, validaciones, triggers y referencias de Flow en `.local/inspection.json`. Conserva los errores de consulta: cualquier consulta fallida necesita resolverse o inspeccionarse desde Setup antes de declarar completa la revisión.

La lista de Flows incluye todos los activos para revisar tanto referencias directas a Lead como subflows y rutas indirectas. Inspeccionar además workflows, auto-respuestas, acciones de correo, integraciones y notificaciones. Leer el código invocado por los triggers; la lista de triggers no demuestra por sí sola ausencia de efectos secundarios. Verificar el acceso por registro y la jerarquía existentes sin modificarlos.

Crear `.local/target.json` a partir de `config/target.example.json`: alias explícito, ID obtenido de Organization, propósito `P09 development` y comprobaciones de automatización/comunicaciones. Dejar los indicadores en falso hasta completar realmente la inspección. Este archivo identifica el destino de las operaciones; no es una credencial ni sustituye la revisión.

Para recuperar el estado pertinente antes de desplegar:

```powershell
python scripts/leads.py snapshot --org ALIAS_P09
```

El manifiesto de inspección recupera reglas y estructura Lead, workflows, Flows, triggers y acceso, exclusivamente a `.local/baseline`. Completar desde Setup la información no soportada por la edición o API y las reglas de duplicados. Nunca copiar esta recuperación completa a `force-app` ni desplegarla. El acceso a perfiles, licencias y permisos reales se revisa en la inspección y Setup, sin reemplazar perfiles.

## Revisar requisitos y colisiones

- API 65.0 disponible; Lead estándar, Apex, Flow, colas, objetos y campos propios admitidos. Edición y límites suficientes.
- Ausencia de colisiones previas con nombres API `P09_`. Si existen componentes del circuito, recuperarlos antes de actualizarlos y conservar sus membresías.
- Identidades expresamente designadas: operación, comerciales y responsable, con permisos mínimos por función, más administración de instalación. Para probar aceptación concurrente hacen falta dos comerciales Salesforce distintos, ambos elegibles en la misma cola. Para comprobar separación completa, el responsable debe disponer de una sesión sin permisos comerciales ni administración. Una demostración que combine roles se identifica como técnica.
- Ningún perfil operativo tiene escritura sobre los campos protegidos ni administración de metadatos. No usar un administrador como prueba de restricciones.
- Estados comerciales cerrados identificados. La política versión 4 conserva `Closed - Not Converted`, comprobado en este destino. En otro destino verificar su valor API antes de instalar. Actualizar solo `P09_Policy.Default.ClosedStatuses__c` con valores API existentes, separados por `;`; alternativamente, usar expresamente `P09_Closed__c` para los ficticios. No modificar Lead.Status global.
- Ausencia de correos, invitaciones o comunicaciones reales por cualquier automatización aplicable. Los datos no incluyen contactos reales. No cambiar ajustes globales de comunicación para facilitar la prueba.

Si faltan plazas o identidades, no crear ni reconvertir usuarios ajenos. El despliegue y los ensayos ficticios con la identidad administrativa expresamente designada pueden comprobar el comportamiento técnico; no acreditan la experiencia comercial restringida. Mantener pendientes esas pruebas hasta disponer de comerciales y responsables con licencias compatibles.

## Validar y desplegar el circuito

```powershell
npm ci --ignore-scripts --no-audit --no-fund
npm test
python scripts/leads.py validate --org ALIAS_P09
python scripts/leads.py deploy --org ALIAS_P09
```

La validación usa dry-run y pruebas especificadas; no instala. El despliegue usa únicamente `manifest/package.xml`, con `AssignmentRule:Lead.P09_Distribution` singular e inactiva. No se activa ni reemplaza la regla global, ni se cambian permisos globales, OWD o jerarquías. Los resultados completos quedan en `.local/validate-result.json` y `.local/deploy-result.json`. Comprobar éxito, componentes y resultados de pruebas; un archivo de resultado no acredita por sí solo un despliegue correcto.

Las pruebas crean identidades ficticias transaccionales con el perfil mínimo Salesforce. Requieren que exista ese perfil estándar; si está traducido con otro nombre, resolver su identidad mínima comprobada en el fixture, sin sustituirlo por un administrador. Los usuarios de test no se conservan tras las pruebas. Las pruebas que usan rutas simuladas no validan la regla desplegada; existe un método separado que sí la invoca.

## Configurar identidades y acceso

Solo después de comprobar licencias e identidades seleccionadas:

1. Asignar `P09_Operator` a operación, `P09_Administrator` a administración y `P09_Receiver` **directamente** a los comerciales elegidos. Este conjunto incluye aceptación, seguimiento, acceso a las clases/Flows y permisos nativos de Task. El conjunto de administración del circuito no sustituye los permisos nativos necesarios para instalar metadatos.
2. Añadir miembros directos a `P09_Team_A` y `P09_Team_B`. Añadir a operación/supervisión a las colas necesarias, incluida `P09_Incidents`, para que mantengan acceso al repetir. Un operador miembro de cola no es elegible si carece del permiso receptor y habilitación.
3. Añadir supervisores al grupo público `P09_Supervisors`. El grupo recibe lectura de historial; sus usuarios también necesitan el conjunto de permisos correspondiente y acceso Lead por las colas existentes.
4. Crear `P09_Commercial__c` con `User__c`, `UserKey__c` igual al ID de usuario de 18 caracteres y `Enabled__c`. Usar la pestaña propia o una copia local de `scripts/apex/enable-commercial.apex` con un usuario comercial expresamente designado. Resolver el ID en ese destino, nunca copiarlo de otro. El ejemplo inserta solo si falta y conserva una disponibilidad existente, incluso deshabilitada. No ejecutar el ejemplo con el ID nulo.
5. Abrir la aplicación **Distribución y seguimiento de leads** y su pestaña **Gestión comercial**. La pestaña web nativa contiene selección de Lead y operaciones guiadas; las listas de pendientes/propios se consultan desde Candidatos. Usar sus pestañas Lead, Decisiones de leads y Habilitaciones comerciales, según rol. Si la organización no asigna automáticamente los layouts nuevos a los objetos propios, asignar los layouts `P09` únicamente para esos dos objetos; no reemplazar layouts de Lead ni perfiles completos.
6. Ejecutar el Flow con una URL de acción estándar `/flow/P09_ProcessLead?recordId=ID_LEAD`, o incorporar la acción rápida `Lead.P09_Process` exclusivamente en una página Lead destinada al circuito. Las acciones de aceptación y seguimiento están accesibles desde la mesa operativa propia, que permite demostrar sin modificar una página compartida. Las listas de distribución y seguimiento muestran criterios, propietario, estado, incidencias y motivo; las pestañas propias permiten consultar el historial estándar. En Salesforce, la URL del Flow se abre bajo el dominio de la organización autenticada.
7. Con cada identidad real, comprobar lectura/edición Lead, lectura de campos, acceso a clase/Flow y registros accesibles e inaccesibles. El servicio no confía en la visibilidad de la acción.

Conservar las identidades y evidencias privadas en `.local`. Los archivos versionados no contienen IDs de organización ni personas reales.

## Datos, demo y retirada

Seguir [TESTING_AND_DEMO](TESTING_AND_DEMO.md). La retirada de datos se limita a las cuatro claves exactas de demo y a Company = P09 FICTICIO:

```powershell
python scripts/leads.py cleanup --org ALIAS_P09
```

Requiere `P09_Admin`. Elimina sus Tasks de seguimiento completadas, esos leads y sus decisiones, incluidos sus permisos de compartición por borrado del registro padre. No elimina usuarios, membresías, habilitaciones, componentes ni otros datos del circuito. Las pruebas de carreras usan claves distintas y requieren una retirada específica de sus registros ficticios identificados, con revisión de su historial; no quedan incluidas en la limpieza de demo.


## Actualización de aceptación y seguimiento

El manifiesto incluye los nuevos campos Lead y Activity, las acciones de aceptación/seguimiento/preparación, los Flows, la pestaña web propia y los permisos actualizados. El paquete actual ejecuta P09_DistributionTest, P09_SecurityTest, P09_EngagementTest y P09_SupervisionTest. No usar una copia antigua de un permission set: deben conservar sus campos y accesos de distribución, aceptación y seguimiento.

Actualizar explícitamente la política y conservar su versión. Los plazos iniciales siguen siendo 24 y 72 horas. Un control de vencimiento ausente se identifica como inconsistencia y no se completa inventando una fecha. La regularización requiere una decisión autorizada; repetir no crea un nuevo inicio.

Para ensayos API con un comercial restringido, asignar además P09_ApiAccess, autenticar su sesión Salesforce CLI sin compartir credenciales y añadir su alias explícito a `commercialAliases` de `.local/target.json`. Esos alias deben resolver al mismo ID de organización. No asignar Author Apex, perfiles administrativos ni permisos globales de datos.

La carga de demo conserva sus cuatro claves y no restablece los leads ya aceptados. La limpieza de demo elimina también sus Tasks de seguimiento completadas, de forma transaccional, antes del Lead y sus decisiones. Los registros P09-RACE de los ensayos quedan identificados por clave e ID en evidencias privadas y no se incluyen en el borrado de las cuatro demos.

La conversión local se debe realizar a una carpeta temporal situada fuera de `.local`: esa carpeta está excluida por forceignore y puede producir un resultado incompleto si se utiliza como destino del convertidor. Comprobar que el paquete contiene componentes además de package.xml; un estado de salida 0 sin contenido no demuestra instalación.


## Actualización de supervisión y planificación

1. Confirmar destino, copia previa y árbol de trabajo. Desplegar solo manifest/package.xml. Validación/despliegue ejecutan las cuatro clases: DistributionTest, SecurityTest, EngagementTest y SupervisionTest con prefijo P09_.
2. Asignar P09_Supervisor a responsables designados. No confiere recepción ni administración de configuración. Añadirlos al grupo P09_Supervisors para lectura de historial y comprobar acceso nativo al Lead. El grupo no sustituye los permisos de negocio.
3. Asignar P09_Automation al ejecutor designado. Para instalar el trabajo, la identidad de configuración necesita además P09_Admin y sus capacidades nativas de instalación. Verificar identidad activa, licencia Salesforce, zona horaria, lectura/edición Lead y visibilidad del conjunto de leads abiertos del circuito. No usar usuarios ajenos ni conceder permisos globales de datos.
4. Inspeccionar Default Workflow User sin modificarlo. En este destino está designada otra identidad compartida, sin conjuntos de permisos del circuito. P09_DailyReview queda Draft: no activarlo ni cambiar el ajuste global para facilitar el circuito. La alternativa evaluada y utilizada es P09_ReviewSchedule.
5. Ejecutar mediante una identidad administrativa explícita, en un archivo Apex local:

```apex
Id dailyJob = P09_ReviewSchedule.installDaily();
System.debug('Trabajo de revisión diaria: ' + dailyJob);
```

La frecuencia es diaria, 07:00 en la zona del instalador, Europe/Paris en la comprobación actual. CronExpression: `0 0 7 * * ?`. La instalación repetida conserva el mismo trabajo. Si existe otro propietario, expresión o zona para ese nombre, falla sin reemplazarlo. No se abortan ni modifican trabajos ajenos.

6. Para acreditar una ejecución planificada real del mismo Schedulable, se puede instalar una comprobación única propia:

```apex
Id probeJob = P09_ReviewSchedule.scheduleProbe();
System.debug('Sonda de revisión: ' + probeJob);
```

El trabajo P09_ReviewProbe_ se programa dos minutos después. Esperar su ejecución nativa; un debug no acredita el disparo. No instalar nuevas comprobaciones si ya existe una pendiente. Distinguir su ejecución de la primera ejecución del horario diario.

7. Observar desde Setup → Scheduled Jobs / Apex Jobs con la identidad que tenga acceso nativo a esas páginas. Consultar CronTrigger (nombre, propietario, zona, NextFireTime, PreviousFireTime y TimesTriggered) y AsyncApexJob (clase, JobType, Status, NumberOfErrors, JobItemsProcessed y TotalJobItems). Una raíz Schedulable correcta no demuestra por sí sola que terminó su Batch; comprobar ambos. Los fallos del lote son visibles en Apex Jobs y sus diagnósticos autorizados. No se concede View Setup global al responsable únicamente para observarlos.
8. Abrir **Supervisión de leads** y las listas de supervisión de Candidatos. Las fechas calculadas indican vencimiento al consultar; Causas detectadas y Fecha de detección corresponden a la evaluación persistida. La revisión diaria procesa scope 200, no reasigna, no crea Tasks ni comunicaciones y no reinicia fechas. Una inconsistencia de control se identifica sin inventar su fecha.

El ejecutor respeta acceso por registro mediante USER_MODE. En la Developer Edition compartida observada históricamente, ReadWriteTransfer permitía inspeccionar todos los leads abiertos del circuito. En otra instalación, demostrar acceso efectivo al ámbito antes de declarar cobertura; la instalación no cambia OWD ni perfiles.

La actualización conserva las cuatro demos iniciales. Los ejemplos de supervisión y planificación usan claves P09-RACE-F3- y Company P09 FICTICIO; no están incluidos en la limpieza de las cuatro demos ni se eliminan automáticamente. `.vs/` se excluye por ser caché local de IDE; no contiene fuente del despliegue.


## Reproducción desde fuentes limpias

Versiones de la comprobación de instalación y demostración final: Node.js 24.13.0, Python 3.12.10 y Salesforce CLI 2.158.7; API fuente 65.0. Son versiones comprobadas, sin afirmar que sean mínimos absolutos de todas las herramientas. `package-lock.json` fija las dependencias de desarrollo; no se necesita instalar paquetes npm globales del proyecto.

1. Obtener una copia limpia del repositorio y entrar en su raíz. Debe contener `sfdx-project.json`, `package-lock.json`, `force-app`, `manifest`, `scripts` y `tests`; no copiar `.local`, `.sf`, sesiones ni `node_modules` de otra máquina.
2. Ejecutar `npm ci --ignore-scripts --no-audit --no-fund`, `npm test` y `python scripts/check_package.py`. La conversión verifica todos los miembros y los hijos de los objetos propios; rechaza archivos vacíos, clases ausentes y campos omitidos. El convertidor expande campos y razones de compartición de los objetos incluidos: esa expansión se contrasta con las fuentes.
3. Autenticar el desarrollo seleccionado con `sf org login web --alias ALIAS_P09 --instance-url URL_LOGIN_DEL_DESTINO`. Esta es una autenticación de instalación explícita. Las fuentes no contienen un dominio de organización concreto. Comprobar `Organization.Id`, edición y condición sandbox con la inspección; el alias por sí solo no basta.
4. Crear `.local` y copiar `config/target.example.json` como `.local/target.json`. Completar el alias y el ID obtenido del destino. Mantener los indicadores en falso hasta terminar la inspección. Revisar automatizaciones, comunicaciones, colisiones y acceso; registrar después los indicadores reales. Autenticar comerciales por separado y añadir únicamente sus alias autorizados a `commercialAliases` cuando corresponda.
5. Comparar el manifiesto con componentes existentes. En una actualización, recuperar y conservar política, asignaciones de permisos, miembros de las tres colas/grupo y habilitaciones. Comparar `P09_Policy.Default` con las horas, cierre y versión pretendidos: el despliegue actualiza esa configuración. No sobreescribir silenciosamente una política personalizada. Las fechas ya asignadas no se recalculan.
6. Ejecutar validación dry-run y después despliegue. Comprobar ambos resultados por separado. Asignar permisos/membresías y habilitaciones según la sección 4; instalar el ejecutor según la sección de supervisión y planificación; ejecutar la demo final.

### Configuración por función sin IDs transportados

Los permission sets, colas, grupo, regla y política se resuelven por `Name`/`DeveloperName`. Las identidades se eligen expresamente en el destino y se resuelven por su usuario o alias autenticado. `UserKey__c` se genera con el ID local de 18 caracteres; no es una referencia portable entre organizaciones.

Para asignar un conjunto desde la identidad de instalación al usuario comercial expresamente designado:

```powershell
sf org assign permset --name P09_Receiver --on-behalf-of USUARIO_COMERCIAL_P09 --target-org ALIAS_ADMIN_P09
```

La identidad de instalación necesita capacidad nativa para asignarlo; también puede realizarse desde Setup con administración, seleccionando esa identidad explícita. USUARIO_COMERCIAL_P09 es el usuario de ese destino, no un ID transportado. Añadir sus miembros directos desde Setup → Queues → P09_Team_A/B. Para responsables, asignar P09_Supervisor, añadir P09_Supervisors y comprobar el acceso Lead que corresponda. Para el ejecutor, P09_Automation; para instalar el horario, además P09_Administrator. Conservar otras asignaciones y membresías.

Operación y administración tienen visible Lead; recepción también Task y Gestión comercial; supervisión tiene Lead y Supervisión de leads. Los permisos de clase, Flow, objeto y campos siguen siendo necesarios. La pestaña visible no otorga por sí sola autorización al servicio. Las listas públicas propias respetan el acceso nativo al registro.

### Actualización con trabajos Apex existentes

Antes de desplegar consultar el trabajo propio y sus lotes. Salesforce puede rechazar el manifiesto por trabajos pendientes incluso cuando las clases incluidas no cambian. Se observó este rechazo en el dry-run inicial de instalación y demostración final. No habilitar ajustes globales ni abortar trabajos ajenos. Registrar nombre, propietario, zona y expresión; esperar los lotes de revisión en curso y retirar exclusivamente el trabajo de revisión diaria verificado con su propietario autorizado. Después del despliegue reinstalarlo y contrastar la configuración guardada. El procedimiento también restaura la planificación si la validación o el despliegue falla. Una reinstalación tras retirada puede cambiar su ID; una repetición ordinaria sin retirada debe devolver el mismo trabajo.

La pausa es una operación propia delimitada: exige P09_Admin/P09_Automation, comprueba propietario, expresión, zona y WAITING, rechaza sondas pendientes y lotes de revisión en curso. No retira trabajos por una búsqueda amplia ni por IDs transportados. En una primera instalación todavía sin esas clases se ejecuta validación/despliegue sin pausa y se instala el horario al configurar el ejecutor.

Para actualizar un destino donde ya existe el trabajo:

```powershell
$phaseOrg = 'ALIAS_P09'
python scripts/leads.py pause-review --org $phaseOrg
if ($LASTEXITCODE -ne 0) { throw 'No se pudo pausar el trabajo de revisión diaria.' }
try {
    python scripts/leads.py validate --org $phaseOrg
    if ($LASTEXITCODE -ne 0) { throw 'Validación fallida.' }
    python scripts/leads.py deploy --org $phaseOrg
    if ($LASTEXITCODE -ne 0) { throw 'Despliegue fallido.' }
} finally {
    python scripts/leads.py install-review --org $phaseOrg
    if ($LASTEXITCODE -ne 0) { throw 'Revisar y restaurar la programación de la revisión diaria.' }
}
```

Conservar los resultados privados `pause-review-result.json` e `install-review-result.json`, los resultados de validación/despliegue y el inventario Cron anterior/posterior. Si se interrumpe el proceso de consola, comprobar y restaurar el horario propio antes de terminar el mantenimiento.

### Diagnóstico

| Síntoma | Comprobación y corrección delimitada |
| --- | --- |
| Destino rechazado | Alias y Organization.Id frente al archivo local, edición y propósito; no usar el destino predeterminado |
| Sin comunicaciones comprobadas | Resolver errores de inspección y automatizaciones aplicables antes de cargar |
| Error de despliegue | Leer resultado y `last-deploy-failure.json`; resolver el componente propio, sin ampliar el manifiesto |
| Cola sin receptor | Licencia Salesforce, usuario activo, miembro directo, P09_Receiver directo/vigente y habilitación |
| Acción denegada | Rol de negocio, CRUD/FLS, acceso al registro y clase/Flow; revisar derechos efectivos |
| Conflicto de pantalla | Recargar y decidir sobre el estado actual; no reintentar sin límite |
| Planificación sin lote terminado | Separar CronTrigger, ScheduledApex y BatchApex; leer errores y lotes procesados |
| Visibilidad incompleta del ejecutor | Comparar los IDs de leads abiertos del circuito visibles para administración con selección USER_MODE y HasEditAccess del ejecutor |
| Estado API de cierre distinto | Usar valores API realmente existentes y adaptar solo la política propia |

`ScheduledApex` de un horario recurrente puede permanecer Queued con `CompletedDate` vacío después de un disparo. Comprobar `PreviousFireTime`/`TimesTriggered` y el Batch asociado temporalmente; no exigir que la raíz recurrente quede Completed. `JobItemsProcessed` del Batch cuenta fragmentos, no Leads individuales.

### Repetición y retirada

Repetir carga inserta solo ausentes; repetir habilitación conserva su valor; repetir instalación del horario conserva el trabajo correcto. El despliegue de metadatos actualiza la configuración incluida y requiere comparar antes la política y membresías. No repetir carreras consumidas como si fueran escenarios nuevos.

No se ejecuta limpieza para demostrar instalación. `cleanup` sigue limitado a las cuatro claves antiguas exactas; excluye P09-FINAL y P09-RACE. Para retirar esos conjuntos, inventariar primero sus IDs, Tasks y decisiones y preparar una retirada expresamente delimitada. No borrar por un prefijo amplio. La retirada de metadatos requiere otro plan de dependencias y retención; no se incluyen comandos de eliminación global. Retirar la programación de la revisión diaria o los accesos del circuito exige verificar sus identidades y conservar trabajos/asignaciones ajenos.

La instalación y demostración final distingue expresamente en [sus resultados](evidence/phase4-results.md) conversión local, validación, actualización y primera instalación. La primera instalación quedó pendiente en aquella entrega; la [validación aislada posterior](evidence/isolated-validation-results.md) ya la acredita en un destino vacío autorizado.


## Entorno aislado de validación

La creación y primera instalación en scratch org se describen en [ISOLATED_VALIDATION](ISOLATED_VALIDATION.md). Su configuración y metadatos de acceso permanecen separados del destino compartido y de este manifiesto habitual. --target-config selecciona expresamente el archivo privado alternativo y conserva el comportamiento anterior cuando se omite.
