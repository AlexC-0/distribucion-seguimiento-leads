# Alcance y contrato V1

P09 pertenece a CHAMBA DIARIA y mantiene carpeta, repositorio, metadatos y datos propios. Esta entrega construye el primer recorrido de distribución sobre Lead estándar.

## Distribución inicial

Los territorios ficticios admitidos son NORTE y SUR; las especialidades, SOFTWARE y SERVICIOS. Ambos datos son obligatorios cuando existe una clave P09. Las listas restringidas y la validación rechazan ausencias y valores fuera de dominio.

La regla inactiva `P09_Distribution` se evalúa en orden, primera coincidencia:

| Orden | Territorio | Especialidad | Destino candidato |
| --- | --- | --- | --- |
| 1 | NORTE | SOFTWARE | P09_Team_A |
| 2 | SUR | SERVICIOS | P09_Team_B |
| 3 | Cualquier combinación válida restante | | P09_Incidents |

NORTE/SERVICIOS y SUR/SOFTWARE son combinaciones válidas sin coincidencia comercial. No son errores de formato.

Una cola candidata disponible conserva la propiedad y queda pendiente de aceptación. Si no tiene comerciales elegibles, el lead termina en `P09_Incidents` y conserva el equipo candidato. No hay asignación a una persona de respaldo, reparto por carga, turnos ni presencia.

## Elegibilidad

Se exige usuario activo de tipo Standard con licencia **Salesforce**, miembro directo de la cola, asignación directa y vigente de `P09_Receiver` y registro `P09_Commercial__c` habilitado. V1 admite conservadoramente esa licencia; Salesforce Platform, Chatter e identidades de integración no se consideran equivalentes.

El servicio verifica que el conjunto dedicado conserve lectura y edición de Lead, lectura de los campos operativos y permiso de recepción. Excluye asignaciones derivadas de grupos, caducadas y conjuntos que exijan activación de sesión. El permiso directo aditivo evita inferir acceso a partir de grupos con permisos silenciados. Las identidades reales siguen requiriendo prueba de acceso efectivo en el destino.

## Estados y repetición

`Lead.Status` mantiene el estado comercial estándar. `P09_Situation__c` distingue QUEUED y PENDING; `P09_Incident__c` distingue NO_MATCH, NO_ELIGIBLE, OWNER_MISMATCH, ELIGIBILITY y DATA_CHANGED. El resultado PRESERVED se devuelve al repetir una asignación válida; REVIEW indica revisión sin traslado.

Una asignación válida conserva propietario, distribución, aceptación y estado al repetir. No se crean tareas ni eventos funcionales idénticos. Un pendiente puede resolverse tras corregir datos o habilitación. Los cambios de reglas no redistribuyen asignaciones existentes. Cada transición significativa incrementa una revisión y crea un evento; repetir el mismo estado no lo hace.

Los cambios de territorio/especialidad y las discrepancias de propietario son visibles mediante fórmulas inmediatamente. La pérdida de elegibilidad se detecta al reconciliar. La fórmula de aceptación vigente deja de ser verdadera si cambia el propietario; la reconciliación elimina una fecha de aceptación incompatible. Esta entrega no registra nuevas aceptaciones.

Los leads convertidos y los marcados `P09_Closed__c` se excluyen. `ClosedStatuses__c` permite añadir los valores API comerciales cerrados ya existentes, separados por punto y coma. Su correspondencia debe revisarse en el destino; no se inventa una equivalencia universal entre Status y cierre.

## Contrato de entregas posteriores

- Aceptación expresa de un comercial elegible, con transferencia y registro coherentes. Cambiar OwnerId manualmente no constituye aceptación.
- Aceptación inicial en 24 horas naturales desde distribución; primer seguimiento en 72 horas naturales desde aceptación.
- Seguimientos posteriores con fecha comprometida, como máximo 72 horas desde la última actuación válida.
- Actuación válida con resultado y siguiente fecha, salvo cierre.
- Reasignación individual o a cola mediante acción supervisada, motivo obligatorio, historial y nueva aceptación.
- Plazos configurables en `P09_Policy__mdt`; sin calendarios laborales en V1.

Estas acciones y temporizadores no forman parte del recorrido ejecutable de esta entrega. Las transferencias ordinarias permanecen protegidas hasta disponer de las acciones correspondientes.
