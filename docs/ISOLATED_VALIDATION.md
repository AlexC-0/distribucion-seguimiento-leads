# Validación en scratch org aislada

V1 cerrada técnicamente el **03/12/2026**, con **C1–C9 acreditados**. La caducidad registrada de la scratch org es el **02/01/2027**. Su disponibilidad actual no se comprobó en esta revisión local del 10/12/2026. La [matriz histórica](evidence/isolated-validation-results.md) y el [resumen público estructurado](evidence/isolated-validation-summary.json) conservan los resultados del cierre. Los comandos siguientes documentan la reproducción en un entorno expresamente identificado; no se ejecutaron en esta revisión.

## Alcance e identidades

El destino previsto es Enterprise, 30 días, sin datos de ejemplo, snapshot ni copia de otro entorno. La definición `config/leads-validation-scratch-def.json` fija Lead privado. No se presupone el número de plazas: antes de instalar se exige capacidad real para administración y tres identidades Salesforce adicionales.

| Función | Alias previsto | Permisos |
| --- | --- | --- |
| Instalación, observación y ejecutor | p09-validation | Administración nativa, P09_Administrator y P09_Automation; sin recepción ni supervisión comercial |
| Comercial A | p09-validation-a | Minimum Access - Salesforce, P09_Receiver y P09_ApiAccess |
| Comercial B | p09-validation-b | Minimum Access - Salesforce, P09_Receiver y P09_ApiAccess |
| Responsable | p09-validation-supervisor | Minimum Access - Salesforce, P09_Supervisor y P09_ApiAccess |

Los tres usuarios restringidos se crean sin rol jerárquico, al mismo nivel, sin contraseñas generadas y con datos ficticios. El perfil se resuelve y verifica en el destino. Las sesiones CLI se autentican mediante el procedimiento nativo de creación de usuarios de scratch org. No se muestran ni guardan sus secretos en fuentes o evidencias públicas.

## Dev Hub y creación

El Dev Hub previsto es la Developer Edition expresamente identificada por la configuración de desarrollo compartido del circuito. No se selecciona una organización predeterminada. Se comprueba su ID real antes de consultar capacidad o crear.

```powershell
python scripts/isolated_env.py preflight --dev-hub p09-leads-dev
python scripts/isolated_env.py create --dev-hub p09-leads-dev --org p09-validation
```

Si Dev Hub está desactivado, la preparación se conserva y no se solicita ninguna creación. La activación se realiza únicamente en Setup → Dev Hub → Enable. Salesforce indica que después no puede desactivarse. No se habilitan empaquetado, namespaces ni capacidades adicionales. [Guía oficial de Dev Hub](https://developer.salesforce.com/docs/platform/sfdx-dev/guide/sfdx-setup-enable-devhub.html).

El comando de creación usa el Dev Hub explícito, `--definition-file`, `--alias`, `--duration-days 30` y `--wait 30`, sin cambiar destinos predeterminados. Comprueba alias existentes, solicitudes de creación del circuito activas/pendientes y cuota activa/diaria. Un intento queda registrado antes de pedir la creación para impedir duplicados si se interrumpe el proceso. No se borran organizaciones para liberar cuota.

Si una solicitud queda incompleta, identificar su registro ScratchOrgInfo por OrgName, fecha e ID del intento guardado. Reanudar **esa misma** solicitud con `sf org resume scratch --job-id ID_VERIFICADO --wait 30`, después de contrastarla con el Dev Hub explícito. No usar la opción de solicitud más reciente ni encadenar nuevas creaciones. Si ya existe un alias sin configuración local, recuperar su identidad/autenticación antes de adoptar el destino; el procedimiento no lo sobrescribe.

La definición no añade features de licencias por suposición. Si las plazas reales no bastan, conservar la organización y consultar únicamente opciones documentadas antes de otra solicitud. [Definición de scratch org](https://developer.salesforce.com/docs/platform/sfdx-dev/guide/sfdx-dev-scratch-orgs-def-file.html) y [usuarios y licencias](https://developer.salesforce.com/docs/platform/sfdx-dev/guide/sfdx-dev-scratch-orgs-users.html).

## Configuración privada y prueba de aislamiento

`.local/target.json` continúa identificando el entorno compartido. La nueva configuración se registra en `.local/isolated/target.json`. Cada comando destinado a la scratch org selecciona ese archivo explícitamente:

```powershell
python scripts/leads.py inspect --org p09-validation --target-config .local/isolated/target.json
```

No se admite un destino porque su alias incluya validation. Antes de escribir se contrasta Organization.Id, ID compartido diferente, identidad del Dev Hub y su registro vivo ScratchOrgInfo: organización, nombre técnico `P09 Validation V1`, Enterprise, estado Active, duración 30 y caducidad. La operación de acceso exige además la identidad administrativa registrada. Los informes se guardan junto a la configuración seleccionada. Sin la opción se conserva el comportamiento compartido anterior.

La inspección inicial registra ausencia de clases/objetos P09, Lead/Task, licencias, OWD y valores API de Lead.Status y Task.Status. Revisar automatizaciones, workflows y posibles comunicaciones antes de marcar `automationReviewComplete` y `noRealCommunicationsVerified` como true en **el archivo aislado**. Nunca copiar esos indicadores por suposición desde el entorno compartido.

## Primera instalación y configuración

```powershell
python scripts/isolated_env.py inspect --dev-hub p09-leads-dev --org p09-validation
python scripts/isolated_env.py install --dev-hub p09-leads-dev --org p09-validation
python scripts/isolated_env.py access --dev-hub p09-leads-dev --org p09-validation
python scripts/isolated_env.py users --dev-hub p09-leads-dev --org p09-validation
python scripts/isolated_env.py configure --dev-hub p09-leads-dev --org p09-validation
```

La instalación usa una copia temporal de force-app, manifiesto y configuración fuente; no copia datos, sesiones o configuración del entorno compartido. Conserva el manifiesto explícito. Contrasta los cierres configurados con los valores API del destino. Si alguno no existe, adapta solo la copia: elimina valores no válidos y registra versión 4-isolated; sin estado nativo coincidente utiliza el cierre explícito P09_Closed__c. No altera Lead.Status global ni la política fuente habitual. La compilación y cuatro clases Apex se ejecutan contra esa copia final. Un resultado fallido bloquea los pasos posteriores.

`validation-access/mdapi` queda fuera de las packageDirectories y del manifiesto habitual. Su despliegue separado mantiene Lead privado y comparte los leads del circuito en lectura/escritura con P09_Supervisors mediante una regla de criterios. Nunca se aplica al entorno compartido. Se empaquetan únicamente sus tres archivos en un ZIP con package.xml en la raíz y singlePackage explícito. El valor API de lectura/escritura de SharingCriteriaRule es Edit; no es el literal OWD ReadWrite. [Metadata API SharingRules](https://developer.salesforce.com/docs/platform/api-metadata/references/meta-types/metadata-sharingrules.html).

Los usuarios se crean después de comprobar plazas y perfil mínimo. A y B pertenecen directamente a la cola A; B también a B. El responsable pertenece a las colas necesarias y al grupo P09_Supervisors. Solo A/B reciben habilitación comercial. Las membresías y habilitaciones se insertan si faltan, sin reiniciar disponibilidades; las escrituras de Setup y de datos comerciales utilizan transacciones diferentes. La administración no recibe P09_Receiver ni P09_Supervisor.

La CLI comprobada autentica al usuario antes de asignar permsets y puede devolver API is disabled for this User con el perfil mínimo. Ese error no se trata como ausencia de usuario: se resuelve el registro ya creado y se comprueba su Username único previsto, CreatedById, perfil, licencia, actividad, ausencia de rol y autorización nativa retenida del mismo orgId. Desde la administración se asignan únicamente los conjuntos previstos mediante org assign permset --on-behalf-of; después userinfo acredita la identidad real y se vincula el alias. No se modifica el perfil, no se genera contraseña y no se repite la creación. Si falta esa autorización retenida o cambia la identidad, el procedimiento se detiene para recuperar la sesión.

Los conjuntos de interfaz incluyen LightningExperienceUser además de sus autorizaciones funcionales; el perfil mínimo permanece intacto. Ese permiso habilita la interfaz y no concede administración de datos ni Setup. [Acceso oficial a Lightning Experience](https://help.salesforce.com/s/articleView?id=sf.lex_enable_intro.htm&language=en_US&type=5).

El primer org open puede pedir completar el formulario nativo inicial. Se resuelve en Chrome con contraseña y respuesta ficticia aleatorias, conservadas solo por el mecanismo nativo. No se muestran, no se incorporan a capturas y no se guardan en resultados ni archivos del proyecto. Después se comprueban de nuevo la sesión CLI y la identidad visible; no se presenta la página inicial como una acción comercial completada.

Antes de la demostración, registrar permisos efectivos por perfil y todas las asignaciones, incluidas las adicionales; comprobar que no haya View All, Modify All, View All Data, Modify All Data ni Author Apex en los restringidos. Contrastar USER_MODE, acceso por registro, membresías y sesiones reales. Crear usuarios o asignar conjuntos no acredita por sí solo esa separación. [Definiciones de usuario oficiales](https://developer.salesforce.com/docs/platform/sfdx-dev/guide/sfdx-dev-scratch-orgs-users-def-file.html).

## Datos y pruebas persistentes

Usar solo ficticios nuevos con Company P09 FICTICIO y claves P09-RACE-ISO-, separados de las demostraciones anteriores. Reservar:

- ACCEPT: cola A, disponible inicialmente para A/B; aceptación concurrente.
- JOURNEY: distribución → aceptación A → seguimiento A → supervisión → reasignación motivada → aceptación B → seguimiento B.
- OTHER-QUEUE: cola B; intento de A que no pertenece a ella.
- INELIGIBLE: accesible en cola A; deshabilitación comercial temporal de A, rechazo y restauración propia del destino aislado.
- HIDDEN: propiedad de instalación, sin compartir con A/B; objeto real, con existencia acreditada por administración.

Cargar de nuevo inserta solo ausentes. No borrar ni reiniciar asignaciones para repetir pruebas consumidas. Registrar IDs y checkpoints únicamente en la configuración/evidencia privada del destino.

### Procedimiento con sesiones persistentes

`scripts/isolated_validation.cjs` utiliza el SDK oficial incluido en la CLI instalada y conserva su gestión de autenticación; nunca recupera ni imprime tokens o contraseñas. En Windows resuelve la instalación global habitual; si la CLI está en otra ubicación, definir SF_CLI_ROOT con el directorio de @salesforce/cli. Cada operación ejecuta primero el control vivo Python del destino, contrasta las cuatro identidades reales mediante userinfo y guarda evidencia privada junto al archivo seleccionado.

```powershell
node scripts/isolated_validation.cjs audit --target-config .local/isolated/target.json
node scripts/isolated_validation.cjs seed --target-config .local/isolated/target.json
node scripts/isolated_validation.cjs checkpoint --lead JOURNEY --label journey-initial
```

La carga incorpora también NO-MATCH, para la incidencia de combinación sin ruta, y SCHEDULE, reservado a la observación del horario. No escribe fechas protegidas ni reinicia datos existentes. `audit` comprueba perfil, licencia, permisos globales y de objetos, asignaciones adicionales, membresías exactas y habilitaciones.

Completar aceptación y seguimiento A desde Chrome con su sesión real y contrastar el checkpoint. Después ejecutar `negative`. Después de la matriz negativa, api-positive consume el ficticio INELIGIBLE con aceptación y seguimiento A, reasignación supervisada, aceptación y seguimiento B, y repetición de cada solicitud sin duplicaciones. La matriz negativa solo usa ficticios reservados; deshabilita temporalmente la habilitación comercial de A para un rechazo y la restaura en finally. No desactiva el usuario ni modifica licencias. Contrasta cada rechazo con Lead, Tasks y decisiones antes/después.

```powershell
node scripts/isolated_validation.cjs negative
node scripts/isolated_validation.cjs api-positive
node scripts/isolated_validation.cjs review-seed --lead JOURNEY
```

El cambio de territorio de JOURNEY prepara una causa real DATA_CHANGED sin falsificar plazos. Revisar y reasignar desde la interfaz del responsable; aceptar y registrar seguimiento desde la interfaz de B. `journey` contrasta actores, generaciones, dos Tasks cerradas, conservación de autor/propietario anteriores, historial legible por B y repetición de aceptación sin duplicaciones. `checkpoint` guarda estados intermedios sin ejecutar acciones comerciales.

```powershell
node scripts/isolated_validation.cjs journey
node scripts/isolated_validation.cjs history --lead JOURNEY
node scripts/isolated_validation.cjs supervisor-review
node scripts/isolated_validation.cjs race-repeat
node scripts/isolated_validation.cjs review-seed --lead SCHEDULE
node scripts/isolated_validation.cjs executor-audit
node scripts/isolated_validation.cjs schedule
node scripts/isolated_validation.cjs schedule-verdict
```

Las opciones sin --target-config usan exclusivamente .local/isolated/target.json. Para otra scratch org seleccionar siempre su archivo. Una prueba consumida no se reinicia ni se presenta una repetición como primera aceptación.

### Carrera con observación separada

```powershell
python scripts/engagement_race.py --mode accept --org-a p09-validation-a --org-b p09-validation-b --observer-org p09-validation --lead-id ID_RACE --target-config .local/isolated/target.json
```

A/B realizan las dos acciones. La sesión observadora lee el antes/después y las decisiones; no ejecuta acciones por ellos. Se exige acceso de ambos antes de lanzar, una única aceptación, propietario/actor/fechas coherentes y un conflicto recuperable para el otro. La pérdida de acceso posterior es legítima: no se amplían permisos para inspeccionarlo. Repetir después con el ganador debe conservar fechas y decisión. Dos solicitudes independientes no acreditan todos los intercalados ni contención interna medida.

### Matriz directa e interfaz

Con A/B, comprobar consulta disponible, aceptación, seguimiento propio, rechazo por no elegible, seguimiento ajeno, supervisión/reasignación comercial denegadas, suplantación de actor rechazada y escritura directa de propietario, fechas y auditoría protegida. Con el responsable, supervisar y reasignar, y rechazar recepción/seguimiento/configuración administrativa. Identificar realmente la sesión de cada interacción; los usuarios transaccionales Apex no la sustituyen.

Para HIDDEN, acreditar existencia desde instalación, lectura/edición efectivas denegadas a A/B y rechazo de consulta y acciones por ID sin datos filtrados. Contrastar que permanecen propietario, revisión, fechas, Tasks e historial. Un ID inexistente no sustituye este caso.

Después del traslado, B debe consultar el historial anterior sin cambiar propietario/autor de Tasks previas. La lista operativa explica estado vigente y última decisión. Las pruebas masivas del paquete y las comprobaciones persistentes se registran por separado.

## Planificación y vigencia

```powershell
python scripts/leads.py install-review --org p09-validation --target-config .local/isolated/target.json
```

Solo se instala el horario del nuevo destino. Comprobar actor, lectura/edición del ámbito de leads del circuito y repetición que mantiene un único trabajo correcto. Reutilizar la sonda propia disponible después de comprobar que no exista una pendiente. Observar CronTrigger y ScheduledApex por separado del Batch terminado, errores y efectos; una llamada manual no acredita el disparo. El horario compartido no se modifica.

La caducidad real se obtiene del registro ScratchOrgInfo, no se calcula como promesa a partir de la fecha local. Al expirar, no se garantiza conservar registros o sesiones. Conservar configuración fuente, resultados públicos suficientes y evidencias privadas. No eliminar la scratch org al terminar.

Para recrear tras la caducidad, mantener el expediente anterior y usar otro alias propio y otro archivo local con `--target-config`, comprobar cuota y crear una nueva org desde las mismas fuentes. Revisar cualquier registro aún activo antes de solicitar otra. Nunca reutilizar IDs de usuarios/organización, claves de sesión o datos de la org anterior.

## Sesiones de interfaz y regresión

Al cambiar de actor, org open puede abrir una pestaña fuera del grupo controlado; una página ya cargada puede mantener en memoria la identidad previa. Recargar y contrastar el usuario real de Salesforce antes de cada bloque de acciones. Si persiste una sesión anterior, usar cierre nativo y, cuando sea necesario, Chrome → Configuración → Privacidad y seguridad → datos del sitio. Eliminar únicamente los dominios exactos de la scratch org comprobada (My Domain, Lightning, Visualforce y archivos), verificando el nombre en cada confirmación. Conservar Dev Hub y los demás sitios. No borrar todos los datos ni un grupo de dominios más amplio. Esta operación solo cambia la sesión local del navegador; no elimina usuarios ni la organización.

La extensión observada no permite escribir cookies ni crear contextos aislados. El cambio entre A, responsable y B se completó mediante ajustes nativos por sitio, apertura oficial y recarga. Una solicitud bloqueada por identidad no acredita una acción de ese actor; solo cuentan las interacciones con identidad comprobada.

```powershell
python scripts/leads.py test --org p09-validation --target-config .local/isolated/target.json
```

La regresión final ejecuta las cuatro clases de forma síncrona y secuencial. Evita la colisión observada de GroupMember en testSetup sin desactivar pruebas paralelas globalmente. Exige resultado Passed, todos los métodos correctos y sin omitidos. Los informes mantienen la separación entre análisis local, instalación y ejecución nativa.

Para observar la sonda, reutilizar el procedimiento de [instalación y observación programada](INSTALLATION.md#actualización-de-supervisión-y-planificación): guardar un archivo Apex privado que invoque P09_ReviewSchedule.scheduleProbe(), ejecutarlo con el alias aislado verificado y observar sus trabajos nativos. Conservar antes el checkpoint schedule-before-probe. `schedule-verdict` contrasta el disparo nativo, lote terminado, errores y revisión persistida; las marcas Cron en milisegundos se comparan por segundo con CreatedDate Apex, sin aceptar un lote anterior en otro segundo. No volver a preparar una sonda si hay una pendiente. La fecha del trabajo diario se interpreta en la zona comprobada del ejecutor.

## Nombres visibles e identidad conservada

La revisión local del 10/12/2026 completa rótulos de relaciones y mensajes de operación; no crea, renueva ni abre organizaciones. Las etiquetas locales no se presentan como observadas en una nueva sesión de Salesforce.

Las muestras nuevas tienen nombres ficticios comprensibles. Los siete sufijos y el prefijo persistido `P09-RACE-ISO-` siguen identificando los mismos casos; repetir o recuperar consulta `P09_Key__c`, sin depender de LastName. Las muestras anteriores conservan sus nombres e historial. En `config/validation-users`, FirstName y LastName son presentación; Username, Email ficticio y Alias conservan los valores históricos utilizados para reconocer creaciones existentes y sesiones retenidas. `P09 Validation V1` sigue siendo el nombre técnico contrastado con el registro del Dev Hub.
