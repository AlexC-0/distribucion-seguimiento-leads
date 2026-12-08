# Alcance y contrato V1

El circuito de distribución y seguimiento mantiene repositorio, metadatos y datos propios. La V1 implementa distribución, aceptación, seguimiento, supervisión y reasignación sobre Lead estándar. El cierre técnico de V1, acreditado el 03/12/2026, y sus límites se mantienen en [STATUS](STATUS.md).

## Distribución inicial

Los territorios ficticios admitidos son NORTE y SUR; las especialidades, SOFTWARE y SERVICIOS. Ambos datos son obligatorios cuando existe una clave P09. Las listas restringidas y la validación rechazan ausencias y valores fuera de dominio.

La regla inactiva `P09_Distribution` se evalúa en orden, primera coincidencia:

| Orden | Territorio | Especialidad | Destino candidato |
| --- | --- | --- | --- |
| 1 | Incidencia interna NO_ELIGIBLE | Cualquiera | P09_Incidents |
| 2 | NORTE | SOFTWARE | P09_Team_A |
| 3 | SUR | SERVICIOS | P09_Team_B |
| 4 | Cualquier combinación válida restante | | P09_Incidents |

La entrada inicial conserva en incidencias el resultado interno de falta de elegibles cuando Salesforce vuelve a evaluar su regla durante el guardado. Antes de reevaluar un pendiente NO_ELIGIBLE, el servicio retira exclusivamente esa marca para obtener otra vez su candidato. La marca NO_MATCH se conserva hasta que cambien las condiciones. La política desplegada tiene versión 4: conserva las rutas y configura el cierre nativo comprobado.

NORTE/SERVICIOS y SUR/SOFTWARE son combinaciones válidas sin coincidencia comercial. No son errores de formato.

Una cola candidata disponible conserva la propiedad y queda pendiente de aceptación. Si no tiene comerciales elegibles, el lead termina en `P09_Incidents` y conserva el equipo candidato. No hay asignación a una persona de respaldo, reparto por carga, turnos ni presencia.

## Elegibilidad

Se exige usuario activo de tipo Standard con licencia **Salesforce**, miembro directo de la cola, asignación directa y vigente de `P09_Receiver` y registro `P09_Commercial__c` habilitado. V1 admite conservadoramente esa licencia; Salesforce Platform, Chatter e identidades de integración no se consideran equivalentes.

El servicio verifica que el conjunto dedicado conserve lectura y edición de Lead, lectura de los campos operativos y permiso de recepción. Excluye asignaciones derivadas de grupos, caducadas y conjuntos que exijan activación de sesión. El permiso directo aditivo evita inferir acceso a partir de grupos con permisos silenciados. Las identidades reales siguen requiriendo prueba de acceso efectivo en el destino.

## Estados y repetición

`Lead.Status` mantiene el estado comercial estándar. `P09_Situation__c` distingue QUEUED y PENDING; `P09_Incident__c` distingue NO_MATCH, NO_ELIGIBLE, OWNER_MISMATCH, ELIGIBILITY y DATA_CHANGED. El resultado PRESERVED se devuelve al repetir una asignación válida; REVIEW indica revisión sin traslado.

Una asignación válida conserva propietario, distribución, aceptación y estado al repetir. No se crean tareas ni eventos funcionales idénticos. Un pendiente puede resolverse tras corregir datos o habilitación. Los cambios de reglas no redistribuyen asignaciones existentes. Cada transición significativa incrementa una revisión y crea un evento; repetir el mismo estado no lo hace.

Los cambios de territorio/especialidad y las discrepancias de propietario son visibles mediante fórmulas inmediatamente. La pérdida de elegibilidad se detecta al reconciliar. La fórmula de aceptación vigente deja de ser verdadera si cambia el propietario; la reconciliación elimina una fecha de aceptación incompatible. La aceptación expresa registra actor y fecha, conserva la distribución anterior y establece el primer seguimiento.

Los leads convertidos, los marcados `P09_Closed__c` y los estados de cierre configurados se excluyen también de las listas activas. La configuración inicial incluye el valor API `Closed - Not Converted` comprobado en el destino. `ClosedStatuses__c` permite añadir los valores API comerciales cerrados ya existentes, separados por punto y coma. Su correspondencia debe revisarse en el destino; no se inventa una equivalencia universal entre Status y cierre.

## Plazos y evolución

- Aceptación expresa de un comercial elegible, con transferencia y registro coherentes. Cambiar OwnerId manualmente no constituye aceptación.
- Aceptación inicial en 24 horas naturales desde distribución; primer seguimiento en 72 horas naturales desde aceptación.
- Seguimientos posteriores con fecha comprometida, como máximo 72 horas desde la última actuación válida.
- Actuación válida con resultado y siguiente fecha, salvo cierre.
- Reasignación individual o a cola mediante acción supervisada, motivo obligatorio, historial y nueva aceptación.
- Plazos configurables en `P09_Policy__mdt`; sin calendarios laborales en V1.

La aceptación, el registro de actuaciones completadas y sus vencimientos están implementados. La supervisión y planificación incorpora revisión diaria acotada y reasignación supervisada con motivo. No hay avisos comerciales automáticos, reparto por carga ni reasignación automática. Las transferencias ordinarias permanecen protegidas.

## Contrato de aceptación y seguimiento

`P09_AcceptanceState__c` mantiene PENDING, ACCEPTED o REVIEW, separado de `Lead.Status` y de la situación de distribución. Las listas utilizan `P09_Active__c` para excluir cerrados y convertidos. El vencimiento de aceptación nace de la distribución; aceptar fuera de plazo no lo reinicia ni bloquea automáticamente la gestión.

La aceptación bloquea el Lead, comprueba de nuevo derechos, cola, incidencia, criterios, membresía directa y habilitación; transfiere al actor del contexto y registra un evento ACCEPT en la misma transacción. Repetir por el mismo propietario devuelve lo existente. Otro propietario o una revisión distinta de la pantalla produce un conflicto sin traslado.

Cada seguimiento válido crea una Task completada con WhoId del Lead, propietario/actor reales, tipo, resultado, fecha efectiva y fecha comprometida. Los tipos admitidos son LLAMADA, REUNION y OTRA; los resultados, CONTACTADO, SIN_RESPUESTA y CERRADO. CERRADO marca el cierre comercial P09 y no admite próxima fecha; no altera los valores globales de Lead.Status.

La siguiente fecha debe ser futura y no superar el límite configurado desde la actuación. Se trabaja en UTC con precisión de segundos y la interfaz presenta la zona del usuario. La fecha es de compromiso, no una tarea pendiente ni un aviso automático.

Una clave de solicitud se mantiene durante la misma pantalla. Su huella combina actor, Lead y contenido normalizado; el bloqueo evita dos Tasks por el mismo reenvío. Cambiar contenido con esa clave produce conflicto. Una nueva actuación legítima utiliza otra clave, aunque su contenido sea parecido. La Task constituye el historial de seguimiento; no se duplica como decisión comercial.

Deshabilitar nuevas asignaciones no elimina la aceptación ni el derecho de gestión del propietario que conserve permisos. Puede registrar seguimientos aunque la reconciliación muestre ELIGIBILITY. Una discrepancia de propietario invalida la aceptación y bloquea actuaciones. Reenviar una solicitud de cierre ya completada devuelve su resultado; no admite una actuación nueva sobre el cerrado.


## Supervisión y asignación vigente

Los vencimientos mantienen comparación estricta: la fecha límite debe ser anterior al instante de evaluación. Las fórmulas se consultan en tiempo real; las causas detectadas y su fecha son la última evaluación persistida y pueden quedar pendientes de actualizar hasta la siguiente revisión. No son un temporizador al segundo.

La revisión conserva simultáneamente causas de propietario, elegibilidad, criterios y vencimiento aplicables. OWNER_MISMATCH tiene prioridad de presentación, sin sustituir el conjunto de causas. Una aceptación incompatible se invalida sin legitimar al nuevo propietario externo. La fecha es de detección; no atribuye autor ni momento desconocidos del cambio. Las fechas anteriores quedan en la decisión.

La distribución original conserva candidato, valores evaluados, versión y fecha. La asignación vigente añade equipo efectivo, inicio, clave y criterios de su propia decisión. Un traslado de equipo es explícitamente supervisado; no cambia el fundamento anterior ni la regla nativa. El seguimiento histórico conserva Task, actor, fecha y resultado; el seguimiento vigente se identifica por la nueva asignación.

La reasignación a cola elegible o persona elegible requiere motivo de 1 a 255 caracteres, propietario/revisión esperados y una clave de solicitud. Cambia la asignación, deja aceptación pendiente, fija el nuevo plazo con la política actual y retira el vencimiento operativo anterior. Un destino equivalente no renueva plazos. Reenviar la solicitud devuelve su resultado original, incluso después de otra asignación posterior.

La supervisión, configuración y recepción usan permisos separados. La revisión programada tiene otra autorización específica y contexto de lote verificable. Ninguna de estas operaciones concede recepción o administración global implícitas.
