# Permisos y acceso operativo

| Función | Conjunto | Permiso de negocio | Alcance |
| --- | --- | --- | --- |
| Distribuir y reconciliar | P09_Operator | P09_Process | Leads P09 accesibles y editables; no acepta por otro usuario |
| Configurar habilitaciones | P09_Administrator | P09_Admin y P09_Process | Configuración propia P09 y limpieza delimitada; no confiere recepción |
| Aceptar | P09_Receiver | P09_Receive | Actor activo Salesforce, miembro directo de la cola y habilitado |
| Gestionar seguimiento propio | P09_Receiver | P09_Followup | Propietario con aceptación íntegra; Lead y Task con derechos efectivos |
| Invocar por API | P09_ApiAccess, opcional y adicional | ApiEnabled nativo | No concede CRUD, negocio ni Author Apex |

Los conjuntos son aditivos: revisar los permisos efectivos del perfil y de las otras asignaciones. No se modifican perfiles ni se conceden permisos globales de acceso a datos. P09_Administrator es un rol de negocio; no equivale al perfil Administrador del sistema.

La acción de aceptación no recibe una identidad confiable: usa el actor de la sesión. La supervisión y la visibilidad de un botón no autorizan aceptar por otra persona. El indicador Enabled del registro comercial se consulta para nuevas recepciones, no para revocar gestión o historial de un propietario existente.

La entrada invocable declara with sharing. Antes de escribir, se comprueban permisos de negocio, CRUD y acceso efectivo a Lead/Task. La lectura operativa usa USER_MODE y verifica edición por UserRecordAccess; las escrituras elevadas están acotadas al Lead bloqueado, sus campos de control y las Tasks validadas. Las observaciones de Task requieren permiso efectivo de escritura en Description. Los campos P09 de auditoría se conceden en lectura.

Los triggers protegen propiedad, clave, fechas, aceptación y resumen de seguimiento del Lead. Rechazan creación externa, edición, borrado y restauración de un seguimiento P09 completado. Una Task ordinaria sin marcas P09 no actualiza la última actuación ni el vencimiento. Los campos de Activity se despliegan como Activity, y sus permisos para este recorrido se refieren a Task.

El historial de decisiones es privado y de solo lectura operativa. El grupo P09_Supervisors recibe lectura de los eventos; el responsable actual recibe acceso al historial previo mediante una razón de compartición propia. Esa compartición se sincroniza en aceptación/reconciliación. Una vía externa que eluda las protecciones exige reconciliación para revisar propiedad y compartición. Cada actor conserva el acceso nativo que corresponda a los eventos de los que sea propietario.

La cola otorga acceso a sus miembros según la configuración nativa. La organización compartida comprobada tiene Lead con InternalSharingModel ReadWriteTransfer: no es posible demostrar allí un caso de Lead inaccesible por compartir menos que esa base, sin cambiar una configuración global. La implementación comprueba acceso; esa prueba negativa específica se acreditó posteriormente en la scratch org aislada con Lead privado. No se cambia OWD para fabricarla.

Las pruebas aisladas utilizan Minimum Access - Salesforce y comprueban Describe, consultas USER_MODE y escrituras directas; no usan un administrador como sustituto de restricciones. La interfaz comercial persistente y la carrera entre dos identidades distintas quedaron acreditadas en la scratch org aislada, con plazas e identidades propias.


## Supervisión y planificación

| Función | Conjunto | Negocio y alcance |
| --- | --- | --- |
| Responsable comercial | P09_Supervisor | P09_Supervise y P09_Reassign; revisión y reasignación de Leads accesibles/editables |
| Revisión automática | P09_Automation | P09_Automation; contexto Batch verificado, Leads abiertos P09 visibles para el ejecutor |
| Configurar planificación | P09_Administrator + P09_Automation | P09_Admin y P09_Automation; instalación idempotente del trabajo propio |

P09_Supervisor no concede P09_Receive, P09_Followup ni P09_Admin. Ver una acción o pertenecer a P09_Supervisors no sustituye permisos de negocio, CRUD/FLS o acceso al Lead. El grupo concede lectura de decisiones según sus comparticiones; configurar sus miembros y el acceso nativo al Lead de forma explícita.

La planificación usa la identidad designada, activa, Standard y con licencia Salesforce. La selección de lotes y la lectura posterior al bloqueo usan USER_MODE. No hay View All, Modify All ni acceso global nuevo. En un entorno con compartición restrictiva, comprobar qué Leads ve y puede editar el ejecutor antes de declarar cobertura completa; no se eleva silenciosamente esa visibilidad.

Las nuevas columnas Lead, vínculos de última decisión y campos históricos son de lectura. Solo las acciones autorizadas escriben controles. El indicador protegido de regularización permite su valor inicial false y rechaza una inicialización externa true. Los campos nuevos de Task mantienen la inmutabilidad del seguimiento y distinguen la asignación a la que pertenece.

El responsable nuevo recibe lectura del historial de decisiones a través de la razón propia ya existente; se retiran los accesos propios del responsable anterior cuando corresponde. No se cambia propietario ni autor de Tasks o decisiones anteriores. La visibilidad de Task sigue las capacidades nativas y se prueba con USER_MODE.

El Default Workflow User actual está fuera del circuito designado y no tiene asignaciones P09. No se le conceden derechos ni se cambia el ajuste compartido. El Flow diario permanece inactivo. La identidad administrativa de demostración combina roles propios expresamente asignados; esa combinación no acredita la experiencia restringida, comprobada posteriormente en el destino aislado.


## Verificación histórica en el entorno compartido

La configuración observada el 3 de diciembre mantiene cuatro licencias Salesforce usadas de cuatro; las plazas Salesforce Platform restantes no habilitan Lead para este contrato. Solo una identidad persistente tiene asignaciones P09 y combina roles para la demostración técnica. Los alias de otros proyectos no autorizan reutilizar sus organizaciones o usuarios. Esta limitación corresponde al entorno compartido; la validación aislada posterior usa otro destino autorizado.

Los fixtures Minimum Access de Apex comprueban roles, CRUD/FLS e invocaciones directas; no se presentan como sesiones persistentes. La demostración restringida, completada posteriormente en la scratch org aislada, requiere dos comerciales Salesforce distintos, un responsable sin recepción/administración y el acceso de instalación separado; además, un desarrollo aislado autorizado con un Lead realmente inaccesible al comercial. Allí se verifican aceptación concurrente, interfaz mínima, denegación directa y separación efectiva. No se cambian OWD, perfiles ni usuarios de la organización compartida.

El ejecutor actual coincide con la identidad técnica designada. Se comparan la selección administrativa de P09 abiertos, la selección USER_MODE y HasReadAccess/HasEditAccess. El resultado actual no otorga al permission set P09_Automation derechos globales ni acredita cobertura en otra compartición; cada instalación necesita contrastar su ámbito.


## Validación aislada efectiva

El 3 de diciembre se verificaron cuatro identidades diferentes en la misma scratch org Enterprise, Lead privado y cinco licencias Salesforce (cuatro usadas). A/B y responsable tienen perfil mínimo, sin rol jerárquico ni acceso general o administración. A/B reciben únicamente P09_Receiver + P09_ApiAccess; responsable P09_Supervisor + P09_ApiAccess. Instalación/observación/ejecución es una cuarta identidad sin roles comerciales. Los conjuntos de interfaz incluyen LightningExperienceUser sin ampliar permisos sobre datos o Setup.

A/B comparten elegibilidad directa en cola A; B pertenece además a B. Solo esos dos tienen habilitación P09. La regla de criterios del responsable se instala por separado desde validation-access/mdapi, tras acreditar en vivo el ID y tipo de scratch org; no forma parte del manifiesto habitual ni cambia el entorno compartido.

Se contrastaron permisos efectivos, incluidas todas las asignaciones y derechos por objeto. Treinta y un casos API negativos conservan datos e historial: permisos por función, otra cola/no elegible, suplantación, escritura directa y consulta/acciones por ID sobre HIDDEN existente. A/B no tienen lectura/edición efectiva de HIDDEN. Chrome confirmó identidades reales y operaciones/denegaciones por función; el recorrido completo deja dos Tasks de actores diferentes y todo el historial legible por B sin cambiar su autoría.

La experiencia restringida, la carrera entre comerciales y el acceso realmente denegado ya están verificados en ese destino. Los fixtures transaccionales y la demostración administrativa compartida conservan su alcance histórico. [Detalle y límites actuales](evidence/isolated-validation-results.md).
