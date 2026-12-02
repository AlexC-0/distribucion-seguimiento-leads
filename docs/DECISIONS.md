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

El bloqueo se mantiene hasta insertar el historial. Cada lead conserva una firma de estado y un contador de revisión; el historial usa la clave única lead/revisión. No se usa un indicador estático de «ya procesado» que descarte registros: la protección estática rechaza recursión y se limpia al salir. El ensayo concurrente usa dos llamadas de ejecución Apex independientes y queda pendiente hasta ejecutarse en Salesforce.

## Modos de acceso y protección

API fuente 65.0, fijada para las capacidades utilizadas; no se adopta automáticamente la versión máxima del entorno. La organización inspeccionada de referencia ofrece hasta 68.0, pero no es el destino P09.

La entrada invocable declara `with sharing`. El servicio interno declara `without sharing` porque necesita consultar membresía, permisos y colas y transferir propiedad. No depende de esa declaración para autorizar: comprueba permiso de negocio, CRUD y acceso a los registros antes de toda distribución. La lectura operativa usa USER_MODE; las escrituras elevadas se limitan a esos leads bloqueados y a campos de control. El cliente solo proporciona identificadores, nunca su propia elegibilidad o un destino de propiedad.

Los triggers rechazan escrituras externas de propietario, claves y campos de auditoría de leads P09, así como edición, borrado o creación libre de historial. La autorización interna compara el valor esperado de cada campo protegido para el registro concreto. La configuración de habilitación exige `P09_Admin`. El historial es privado: su actor tiene acceso y se comparte en lectura al grupo propio de supervisión; ese grupo no concede por sí solo CRUD.

Las reglas que actúan después de triggers pueden superar la protección ordinaria de OwnerId. Las fórmulas detectan esa diferencia y deshabilitan la interpretación de aceptación vigente; el procesamiento de reconciliación conserva el propietario real, marca OWNER_MISMATCH y elimina la aceptación incompatible. No existe aún un trabajo programado de reconciliación: debe invocarse expresamente en esta entrega.

No se otorga Modify All, View All ni transferencia global para facilitar el recorrido. Los perfiles operativos mínimos se verifican con Describe y DML USER_MODE, además de runAs. El acceso efectivo real y las restricciones por registro requieren pruebas en el destino.

## Datos y límites

La carga de demostración consulta cuatro claves externas únicas y solo inserta las ausentes: no restablece asignaciones ni criterios existentes. Dos cargas simultáneas pueden producir un error por clave única; no crean duplicados y la segunda puede repetirse. Esto es independiente de la idempotencia del procesamiento.

No se crean comunicaciones, tareas ni usuarios durante la carga. Los indicadores de no contacto, la ausencia de direcciones reales, las colas sin avisos y EmailHeader reducen efectos propios; no neutralizan Flows, triggers, workflows ni integraciones existentes. Su inspección es obligatoria antes de insertar.

La limpieza elevada requiere `P09_Admin` y solo elimina historial y los cuatro leads de claves exactas de demo, además de exigir Company = P09 FICTICIO. No elimina configuraciones, usuarios, otros leads P09 ni datos ajenos. No se ofrece borrado general.

## Referencias oficiales

- [AssignmentRuleHeader](https://developer.salesforce.com/docs/platform/api/guide/sforce-api-header-assignmentruleheader.html).
- [Opciones DML Apex](https://developer.salesforce.com/docs/platform/apex-dev/references/apex-dev/langcon-apex-dml-database-dmloptions.html).
- [Seguridad Apex: acceso a registros, objetos y campos](https://developer.salesforce.com/docs/platform/lwc/guide/apex-security).
- [Metadatos AssignmentRules y miembro singular](https://developer.salesforce.com/docs/platform/api-metadata/references/meta-types/metadata-assignmentrules.html).
- [Licencias estándar](https://help.salesforce.com/s/articleView?id=users_license_types_available.htm&language=en_US&type=0).
- [PermissionSetAssignment](https://developer.salesforce.com/docs/platform/object-reference/references/standard-objects/object-permissionsetassignment.html).
- [LeadStatus y conversión](https://developer.salesforce.com/docs/platform/object-reference/references/standard-objects/object-leadstatus.html).
