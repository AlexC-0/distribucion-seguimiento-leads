# Ficha técnica de evidencia

Revisión: 3 de diciembre de 2026. Estado: V1 implementada con validación pendiente. [Resultados y matriz](evidence/phase4-results.md).

## Problema y usuarios

Un circuito de leads necesita explicar a qué equipo se envió cada registro, quién aceptó su gestión, qué actuación completó y por qué se cambió de responsable. Operación, comerciales, responsable y administración tienen autorizaciones diferenciadas.

## Funcionalidades y tecnologías

Clasificación y distribución por regla estándar inactiva; exclusión de receptores no elegibles; incidencias resolubles; aceptación expresa; Task completada y próxima fecha; supervisión de causas simultáneas; reasignación con motivo y nueva aceptación; historial conservado; revisión diaria y carga ficticia repetible.

Salesforce Lead, Task, colas, AssignmentRule, Screen Flow, listas y pestañas Lightning nativas, Apex e invocables, triggers, Custom Metadata, Permission Sets, Custom Permissions, compartición Apex, Schedulable/Batchable, Salesforce CLI, Python y un analizador Apex de desarrollo. No incluye LWC.

## Decisiones relevantes

- Una regla estándar es la única fuente de rutas; Apex controla elegibilidad, acceso y transacción.
- Bloqueo del Lead y lectura USER_MODE posterior evitan decidir con una pantalla obsoleta; historial y resumen se confirman juntos.
- Clave de solicitud y huella de contenido permiten reenviar sin duplicar; una asignación nueva tiene otra generación y exige aceptación.
- Task constituye el historial de seguimiento; no se duplica como decisión comercial ni se cambia su autor al reasignar.
- La planificación Apex usa una identidad P09 explícita. El Flow diario permanece Draft porque el ejecutor global pertenece a otro ámbito; no se cambia ese ajuste compartido.
- La instalación no amplía OWD ni sustituye perfiles; las comprobaciones pendientes no se acreditan con una sesión administrativa.

## Pruebas y resultados

Las evidencias históricas de entrega 3 registran 162 componentes, 46 métodos Apex, 27 pruebas locales y siete ensayos REST con solicitudes independientes del mismo actor. La entrega 4 amplía las regresiones locales a 32 y la verificación de todo el contenido convertido. La matriz final registra por separado la validación desde copia limpia, la actualización, la demo final y sus resultados efectivos.

El 3 de diciembre el trabajo diario disparó a las 07:05:53 Europe/Paris y el lote terminó a las 07:06:00, un fragmento y cero errores. Se contrastaron 12 P09 abiertos visibles/editables y la instalación repetida conservó un único trabajo correcto. El conjunto final añade una demostración independiente con cinco Leads ficticios; el detalle y la repetición constan en la evidencia final.

## Limitaciones

No es una implantación de producción ni representa clientes o actividad comercial real. La licencia Salesforce está agotada en el destino compartido y Lead tiene ReadWriteTransfer. Permanecen pendientes interfaz comercial mínima persistente, dos comerciales distintos concurrentes, denegación sobre un Lead inaccesible, separación persistente completa y primera instalación sobre un desarrollo vacío autorizado. La demo administrativa y los usuarios transaccionales Apex no sustituyen esos casos. No se afirma contención de servidor por el mero solapamiento CLI ni la cobertura de todos los intercalados.

## Referencias

- [Repositorio](https://github.com/AlexC-0/distribucion-seguimiento-leads)
- [Instalación](INSTALLATION.md)
- [Demostración final](TESTING_AND_DEMO.md#demostración-final-independiente)
- [Permisos](PERMISSIONS.md)
- [Matriz de resultados](evidence/phase4-results.md)

## Descripción breve para portfolio

Circuito Salesforce de distribución y seguimiento de leads con aceptación expresa, actuaciones trazables, supervisión y reasignación controlada. Utiliza componentes nativos, Apex transaccional y revisión diaria, con fuentes reproducibles, datos ficticios y límites de validación documentados.

## Puntos técnicos para CV

- Implementación de distribución sobre Lead mediante colas y reglas estándar con comprobación de elegibilidad.
- Servicios Apex con bloqueo, USER_MODE, permisos por función y reenvíos sin duplicación.
- Seguimiento mediante Task y conservación del historial entre generaciones de asignación.
- Supervisión y planificación diaria mediante Schedulable/Batchable, con pruebas masivas y de concurrencia delimitadas.
- Verificación de manifiesto, configuración explícita de desarrollo y demostración ficticia repetible.

## Preguntas de entrevista

1. ¿Por qué una regla inactiva invocada por ID resuelto por nombre? Centraliza rutas y conserva la regla global existente.
2. ¿Por qué releer después del bloqueo? El estado que se confirma debe reflejar las transacciones terminadas antes de adquirirlo.
3. ¿Qué diferencia hay entre permiso de negocio y acceso efectivo? El primero autoriza la operación; CRUD/FLS y compartición limitan objetos, campos y registros.
4. ¿Cómo se distingue un reenvío de una nueva actuación? Clave por actor/Lead/solicitud, huella de contenido y generación de asignación.
5. ¿Por qué reasignar exige aceptar de nuevo? Propiedad y aceptación son hechos distintos; la gestión necesita confirmación expresa del destinatario.
6. ¿Por qué Batch Apex en lugar de activar el Flow diario? Permite designar el ejecutor propio sin cambiar el usuario global compartido.
7. ¿Qué acredita una carrera REST? Las respuestas y efectos persistidos de transacciones independientes; no todos los intercalados ni contención interna medida.
8. ¿Qué falta para cerrar la V1? Recursos persistentes mínimos, acceso por registro realmente denegado y primera instalación aislada con resultados separados.
