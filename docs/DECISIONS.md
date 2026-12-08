# Decisiones técnicas

## Una regla estándar y un servicio acotado

La única configuración de rutas es `Lead.P09_Distribution`, inactiva. El manifiesto usa el tipo singular `AssignmentRule` con ese miembro concreto, sin reemplazar el contenedor global de reglas. El servicio resuelve su ID por nombre y objeto, sin IDs incrustados, y usa `Database.DMLOptions.assignmentRuleHeader.assignmentRuleId` en una actualización explícita. No se usa la regla activa por defecto.

La documentación oficial admite reglas activas o inactivas y operaciones insert/update. La invocación real en la organización se prueba separadamente mediante `deployedInactiveRuleOnUpdate`; no se da por demostrada por el analizador local.

Apex se limita a autorización, elegibilidad, bloqueo, invocación de la regla, conservación de asignaciones y escritura atómica del resultado. Un Screen Flow ofrece confirmación y resultado; no hay LWC, motor genérico ni segunda configuración de rutas. La ruta simulada de las pruebas está en un punto de sustitución privado visible únicamente durante pruebas.

## Orden y transacción

1. Comprobar permiso de negocio y CRUD; bloquear hasta 200 leads con `FOR UPDATE`.
2. Comprobar lectura mediante `WITH USER_MODE` y edición de cada registro con `UserRecordAccess` después de adquirir los bloqueos.
3. Excluir cerrados/convertidos y rechazar un lote con leads ajenos o datos inválidos.
4. Invocar la regla solo para pendientes sin asignación válida. Las asignaciones existentes se conservan y reconcilian.
5. Leer propietarios posteriores a las reglas. Comprobar disponibilidad y devolver a incidencias cuando corresponda.
6. Escribir campos de control; releer el propietario final y comprobar que otros automatismos no alteraron los criterios durante el recorrido.
7. Insertar historial y compartirlo en lectura con `P09_Supervisors`. Confirmar todo conjuntamente.

Los triggers anteriores a reglas no se toman como prueba del propietario final. Un cambio posterior realizado por otra transacción requiere reconciliación. Antes de instalar, inspeccionar todos los automatismos existentes y verificar este orden de ejecución con sus efectos reales.

El lote es **atómico**: un error técnico o de acceso revierte todas sus escrituras, incluidas las decisiones. No se admite éxito parcial de distribución. La inserción externa de leads puede usar resultados parciales por registro; solo los válidos deben enviarse después al servicio. Los errores se propagan a la acción y al resultado CLI; no se registra una decisión de éxito tras un fallo. Los detalles técnicos de Salesforce se consultan en el resultado fallido y en logs de depuración autorizados, sin guardar secretos.

El bloqueo se mantiene hasta insertar el historial. Cada lead conserva una firma de estado y un contador de revisión; el historial usa la clave única lead/revisión. No se usa un indicador estático de «ya procesado» que descarte registros: la protección estática rechaza recursión y se limpia al salir. Los ensayos concurrentes utilizan transacciones REST independientes; sus resultados y alcance se registran en TESTING_AND_DEMO.

## Modos de acceso y protección

API fuente 65.0, fijada para las capacidades utilizadas; no se adopta automáticamente la versión máxima del entorno. La Developer Edition compartida seleccionada expresamente mediante p09-leads-dev ofrece hasta 68.0.

La entrada invocable declara `with sharing`. El servicio interno declara `without sharing` porque necesita consultar membresía, permisos y colas y transferir propiedad. No depende de esa declaración para autorizar: comprueba permiso de negocio, CRUD y acceso a los registros antes de toda distribución. La lectura operativa usa USER_MODE; las escrituras elevadas se limitan a esos leads bloqueados y a campos de control. El cliente solo proporciona identificadores, nunca su propia elegibilidad o un destino de propiedad.

Los triggers rechazan escrituras externas de propietario, claves y campos de auditoría de leads P09, así como edición, borrado o creación libre de historial. La autorización interna compara el valor esperado de cada campo protegido para el registro concreto. La configuración de habilitación exige `P09_Admin`. El historial es privado: su actor tiene acceso y se comparte en lectura al grupo propio de supervisión; ese grupo no concede por sí solo CRUD.

Las reglas que actúan después de triggers pueden superar la protección ordinaria de OwnerId. Las fórmulas detectan esa diferencia y deshabilitan la interpretación de aceptación vigente; el procesamiento de reconciliación conserva el propietario real, marca OWNER_MISMATCH y elimina la aceptación incompatible. La revisión se invoca desde la acción supervisada o desde P09_ReviewBatch mediante la planificación propia; no reasigna automáticamente.

No se otorga Modify All, View All ni transferencia global para facilitar el recorrido. Los perfiles operativos mínimos se verifican con Describe y DML USER_MODE, además de runAs. El acceso efectivo real y las restricciones por registro requieren pruebas en el destino.

## Datos y límites

La carga de demostración consulta cuatro claves externas únicas y solo inserta las ausentes: no restablece asignaciones ni criterios existentes. Dos cargas simultáneas pueden producir un error por clave única; no crean duplicados y la segunda puede repetirse. Esto es independiente de la idempotencia del procesamiento.

No se crean comunicaciones, tareas ni usuarios durante la carga. La ausencia de direcciones y teléfonos reales, las colas sin avisos y EmailHeader reducen efectos propios; no neutralizan Flows, triggers, workflows ni integraciones existentes. Su inspección es obligatoria antes de insertar.

La limpieza elevada requiere `P09_Admin` y solo elimina historial y los cuatro leads de claves exactas de demo, además de exigir Company = P09 FICTICIO. No elimina configuraciones, usuarios, otros leads P09 ni datos ajenos. No se ofrece borrado general.

## Referencias oficiales

- [AssignmentRuleHeader](https://developer.salesforce.com/docs/platform/api/guide/sforce-api-header-assignmentruleheader.html).
- [Opciones DML Apex](https://developer.salesforce.com/docs/platform/apex-dev/references/apex-dev/langcon-apex-dml-database-dmloptions.html).
- [Seguridad Apex: acceso a registros, objetos y campos](https://developer.salesforce.com/docs/platform/lwc/guide/apex-security).
- [Metadatos AssignmentRules y miembro singular](https://developer.salesforce.com/docs/platform/api-metadata/references/meta-types/metadata-assignmentrules.html).
- [Licencias estándar](https://help.salesforce.com/s/articleView?id=users_license_types_available.htm&language=en_US&type=0).
- [PermissionSetAssignment](https://developer.salesforce.com/docs/platform/object-reference/references/standard-objects/object-permissionsetassignment.html).
- [LeadStatus y conversión](https://developer.salesforce.com/docs/platform/object-reference/references/standard-objects/object-leadstatus.html).


## Aceptación y seguimiento transaccionales

La misma clase que controla distribución mantiene la autoridad de escritura sobre propiedad y campos protegidos. Las nuevas acciones públicas separan aceptación, preparación de pantalla y seguimiento; no hay otro motor de asignación. Cada operación bloquea primero los Leads por ID, relee estado y comprueba acceso después de adquirir el bloqueo. Los valores esperados de propietario/revisión detectan pantallas obsoletas; no constituyen autorización.

La regla estándar produce una actualización de propietario adicional. Durante esa invocación únicamente, el guard permite destinos dentro de las tres colas propias y en los Leads pendientes que el servicio está procesando; mantiene protegidos los demás campos. Ese permiso privado se limpia al salir, incluso si falla. La aceptación no abre esa excepción: solo permite transferir al actor validado. La prueba de regla real es independiente de los fixtures de rutas.

Las fechas se normalizan a segundos antes de persistir, calcular plazos o comparar resultados. Esto evita confundir la precisión de almacenamiento Salesforce con una modificación externa. Las repeticiones no recalculan fechas. El servicio verifica el estado efectivo después del DML y revierte si un automatismo altera propietario, actor, estado o vencimiento.

Se usa Task estándar para la actuación completada. CreatedById conserva al actor, el estado se resuelve desde TaskStatus.IsClosed, WhoId identifica el Lead y los campos propios guardan resultado, momento, siguiente fecha y huella. No se crean estados globales de Task ni de Lead. Una Task nativa ajena al contrato no se promociona automáticamente. No se duplica la misma actuación en P09_Decision__c; ese objeto registra decisiones de propiedad y revisión.

La idempotencia de seguimiento combina actor, Lead y nonce de solicitud, y comprueba una huella del contenido. Activity no necesita una clave externa única: todas las escrituras del circuito se serializan sobre el mismo Lead, y el trigger impide falsificar o editar sus registros controlados. Una nueva pantalla obtiene otra clave; un reenvío conserva la anterior. También se conserva la distribución que precede a la aceptación.

Todos los efectos de un lote de hasta 200 Leads son atómicos. Si falla Task, Lead, historial o compartición, la operación completa vuelve al savepoint. No se devuelve éxito parcial. Los conflictos de bloqueo se devuelven como recuperables, con indicación de actualizar y volver a intentar; no existen bucles de reintento ilimitado.

## Carreras e invocación directa

Los ensayos usan las acciones REST nativas `/services/data/v65.0/actions/custom/apex/CLASE`, disponibles por InvocableMethod. Se respeta el acceso a la clase y todos los controles del servicio. No se añade otro endpoint ni se concede Author Apex a las identidades comerciales. El conjunto opcional P09_ApiAccess solo habilita la API y se combina con sus derechos operativos.

`scripts/engagement_race.py` lanza dos procesos de Salesforce CLI con solicitudes REST independientes y simultáneas con una barrera de arranque. Comprueba solapamiento, propietarios, eventos, Tasks y fechas. Salesforce CLI gestiona la autenticación; los scripts no recuperan tokens y no se escriben credenciales en evidencias. Los alias deben estar identificados para el mismo desarrollo P09, nunca tomados por defecto.

Se distinguen repetición del mismo actor, dos comerciales diferentes, distribución frente a aceptación, y seguimiento frente a un intento administrativo de transferir. Una transferencia ordinaria rechazada también es un resultado de integridad; no se presenta como un cambio administrativo permitido. La detección de una vía que eluda los triggers sigue necesitando reconciliación y prueba específica.

Referencias: [bloqueo FOR UPDATE](https://developer.salesforce.com/docs/atlas.en-us.apexcode.meta/apexref/langCon_apex_locking_statements.htm), [acciones Apex REST](https://developer.salesforce.com/docs/platform/api-action/guide/actions-obj-apex.html), [campos compartidos Activity](https://help.salesforce.com/s/articleView?id=How-do-I-create-custom-fields-for-tasks-or-events&language=en_US&type=1).


## Regla nativa e interfaz desplegada

La prueba real detectó que el guardado de NO_ELIGIBLE podía volver a aplicar la regla y devolver el Lead al equipo sin elegibles. La primera entrada de la misma regla conserva esa incidencia en P09_Incidents. Al reevaluar un pendiente se retira solo NO_ELIGIBLE antes de invocar la regla, sin borrar NO_MATCH ni reiniciar asignaciones existentes. La corrección se introdujo en la versión 2 y la regresión se prueba invocando la regla desplegada, además de los fixtures.

La aplicación usa una pestaña web nativa P09_CommercialActions con URL relativa /flow/P09_CommercialDesk. El Flow selecciona Lead y operación y llama a los dos Screen Flows. Las listas están en la pestaña Candidatos y el historial en Decisiones de leads y Tareas. No se asignan layouts compartidos ni se incorpora LWC.

Referencia: [distribuir un Flow mediante una pestaña web](https://help.salesforce.com/s/articleView?id=platform.automate_flow_distribute_internal_url_web_tab.htm&language=en_US&type=5).

La política versión 3 configura el estado nativo de cierre no convertido comprobado en el destino. La fórmula P09_Active__c usa esa misma lista delimitada por punto y coma, evitando que la vista ofrezca un Lead que el servicio ya considera cerrado. Una prueba específica comprueba exclusión de distribución y aceptación, bloqueo del seguimiento y ausencia de Task o desplazamiento del vencimiento. No se modifican valores globales de Status.


## Supervisión, repetición y reasignación

P09_Distribution conserva la autoridad de escritura. La revisión y la reasignación utilizan el mismo bloqueo de Lead que aceptación y seguimiento. Tras adquirirlo se relee el estado mediante USER_MODE y se comprueban de nuevo autorización, edición y elegibilidad cuando corresponde. Una pantalla obsoleta produce conflicto recuperable; no hay reintentos ilimitados.

La revisión guarda todas las causas aplicables y una firma de estado. Sin cambio real no escribe otra decisión ni mueve fechas. La discrepancia de propietario queda pendiente de regularización aun cuando desaparezca accidentalmente la diferencia física. Se retira la aceptación incompatible; los vencimientos históricos se conservan en el evento de detección. Actor y momento identifican al detector, no al autor desconocido del cambio externo.

La reasignación guarda una clave única actor/Lead/solicitud y una huella de destino y motivo. Reenviar conserva el resultado original; cambiar contenido con la misma clave es conflicto. Una nueva solicitud requiere revisión actual y diferencia real. Propietario, equipo efectivo, nueva fecha límite, invalidación de aceptación, evento y comparticiones se confirman juntos o se revierten.

Los criterios y el candidato de la distribución inicial se conservan. La asignación vigente tiene su propia clave y sus criterios de referencia. Los seguimientos conservan esa clave, de modo que reenviar una actuación de una asignación anterior no cuenta como seguimiento de la actual. No se duplica la Task como decisión de seguimiento.

## Evaluación del Flow diario y alternativa

En API 65, los Flows desencadenados por programación utilizan Default Workflow User. Se inspeccionó el ajuste existente en Setup y sus asignaciones: es otra identidad compartida, sin asignaciones P09. La acción invocable exige negocio, CRUD/FLS y acceso actual; activarla bajo esa identidad no satisface el contrato. No se cambia el usuario global, no se conceden permisos a identidades ajenas y no se desactivan comprobaciones.

P09_DailyReview conserva el diseño diario en Draft. La alternativa P09_ReviewSchedule crea solo P09_DailyReview como trabajo Apex a las 07:00 en la zona del instalador. En el destino comprobado es Europe/Paris, coincidente con la hora de Madrid en las fechas verificadas. La instalación repetida conserva el trabajo; una configuración distinta obliga a revisión y no se sustituye automáticamente.

El Schedulable verifica ejecución programada, identidad y nombre de su CronTrigger. Inicia P09_ReviewBatch con scope 200. El lote vuelve a comprobar P09_Automation, su contexto y AsyncApexJob; selecciona únicamente P09 abiertos y visibles, relee cada lote bajo bloqueo y nunca reasigna, reinicia plazos o crea Tasks. Los cambios de política no recalculan fechas comprometidas. Si falta un control, registra la inconsistencia.

P09_ReviewProbe permite una comprobación real de planificación, una sola vez, mediante el mismo Schedulable, dos minutos después. Sus resultados se distinguen de la primera ejecución diaria. Un debug o invocación manual no se presenta como ejecución programada. Los resultados efectivos se mantienen en STATUS y evidencias.

Referencias oficiales: [ejecutor de Flows programados](https://help.salesforce.com/s/articleView?id=002471425&language=en_US&type=1), [contexto Flow](https://help.salesforce.com/s/articleView?id=platform.flow_distribute_context.htm&language=en_US), [planificación Apex](https://developer.salesforce.com/docs/platform/apex-dev/references/apex-dev/apex-scheduler.html), [metadatos Flow](https://developer.salesforce.com/docs/platform/api-metadata/references/meta-types/metadata-flow.html).

## Evaluación estricta de carreras

El evaluador anterior de followup-ownerchange admitía ambas solicitudes fallidas y ninguna Task. La versión actual exige respuesta válida de seguimiento, exactamente una nueva Task coherente, conservación de propietario/aceptación y rechazo explícito de la transferencia ordinaria. Respuestas vacías o malformadas son inconclusas; bloqueos y pantallas obsoletas son conflictos recuperables; otros errores son fallos técnicos.

Las carreras de reasignación autorizada utilizan otro evaluador y contrastan decisiones, Tasks, aceptación y generación de asignación. Una carrera solo se acredita con un resultado permitido y efectos persistidos coherentes. El solapamiento observado incluye inicio de CLI y no demuestra contención del bloqueo servidor ni todos los intercalados.

Las escrituras REST nativas de Lead y la carga ficticia de colección desactivan la asignación implícita mediante Sforce-Auto-Assign: FALSE, sin modificar reglas globales. La acción de distribución conserva su invocación Apex explícita de la regla propia; no recibe ese encabezado de supresión. Referencia: [encabezado de asignación REST](https://developer.salesforce.com/docs/platform/api-rest/guide/headers-autoassign.html).


## Instalación, actualización y demostración final

La conversión local se comprueba por contenido. El convertidor expande los campos y las razones de compartición de los objetos propios incluidos en el manifiesto; el verificador contrasta esa expansión con las fuentes y examina también los subcomponentes dentro de los XML de objeto. La presencia de package.xml o de una única clase no acredita integridad del paquete.

La carga final utiliza cinco claves P09-FINAL independientes de las demos anteriores. Inserta solo ausentes y conserva fases consumidas. La falta de elegibles se obtiene deshabilitando brevemente la habilitación propia, con precondición de ser el único elegible y restauración en finally; no modifica usuarios, licencias o terceros. El historial persistente permite repetir la consulta sin depender de un informe privado previo.

La habilitación inicial inserta solo si falta y conserva una disponibilidad existente. Los conjuntos de operación/administración muestran Lead y recepción muestra Lead/Task explícitamente, para evitar depender de la visibilidad de un perfil previo. Esta configuración sigue necesitando demostración con sesiones mínimas persistentes.

El disparo diario se observa separadamente del lote. La raíz ScheduledApex de un horario recurrente permanece en espera para el siguiente día; CronTrigger y el Batch terminado aportan evidencias distintas. El número de fragmentos terminados no se presenta como un contador individual de Leads. La comparación administrativa, USER_MODE y UserRecordAccess concreta el alcance actual; no se extrapola a otra compartición.

La primera instalación sobre un destino vacío y las sesiones persistentes restringidas requieren recursos propios autorizados. Convertir o actualizar en un entorno existente no sustituye esas comprobaciones. Esa carencia limitó la validación histórica compartida. La validación aislada posterior del 03/12/2026 acreditó primera instalación, actores separados, interfaz restringida y Lead privado; [STATUS](STATUS.md) conserva el cierre C1–C9 y sus límites.
