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

La cola otorga acceso a sus miembros según la configuración nativa. La organización comprobada tiene Lead con InternalSharingModel ReadWriteTransfer: no es posible demostrar allí un caso de Lead inaccesible por compartir menos que esa base, sin cambiar una configuración global. La implementación comprueba acceso; esa prueba negativa específica necesita otro entorno con acceso más restrictivo. No se cambia OWD para fabricarla.

Las pruebas aisladas utilizan Minimum Access - Salesforce y comprueban Describe, consultas USER_MODE y escrituras directas; no usan un administrador como sustituto de restricciones. La interfaz comercial persistente y la carrera entre dos identidades distintas requieren plazas/identidades compatibles disponibles.
