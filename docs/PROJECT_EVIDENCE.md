# Ficha técnica de evidencia

Revisión: 3 de diciembre de 2026. **Cierre técnico de V1 formalizado en esta fecha**, sustentado en la revisión de la referencia publicada `84d71a4`, la validación aislada y C1–C9 verificados, sin pendientes materiales dentro del alcance V1. [Resultados y matriz](evidence/isolated-validation-results.md).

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
- La revisión diaria Apex usa una cuenta ejecutora expresamente designada. El Flow diario permanece Draft porque el ejecutor global pertenece a otro ámbito; no se cambia ese ajuste compartido.
- El manifiesto habitual no amplía OWD ni sustituye perfiles; el acceso Private se instala por separado únicamente en la scratch org comprobada. Las restricciones se acreditan con actores mínimos reales.

## Pruebas y resultados

Las evidencias históricas de supervisión registran 162 componentes, 46 métodos Apex, 27 pruebas locales y siete ensayos REST con solicitudes independientes del mismo actor. La validación de instalación amplía las regresiones locales a 35 y la verificación de todo el contenido convertido. La matriz final registra por separado la validación desde copia limpia, la actualización, la demo final y sus resultados efectivos.

En la Developer Edition compartida, el 3 de diciembre el trabajo diario disparó a las 07:05:53 Europe/Paris y el lote terminó a las 07:06:00, un fragmento y cero errores. Se contrastaron 12 leads abiertos del circuito visibles/editables y la instalación repetida conservó un único trabajo correcto. El conjunto final añade una demostración independiente con cinco Leads ficticios; el detalle y la repetición constan en la evidencia final.

La validación aislada posterior verifica 162 componentes, 46 métodos Apex y 56 pruebas locales; cobertura propia 673/686. Cuatro identidades API y tres actores por interfaz completan recorrido e historial, con 31 denegaciones y aceptación concurrente A/B. El lote diario real del nuevo destino terminó con un fragmento y cero errores. La Developer Edition compartida conserva 17 Leads, 12 Tasks y su horario.

## Limitaciones

No es una implantación de producción ni representa clientes o actividad comercial real. El entorno compartido conserva sus límites de licencias/ReadWriteTransfer. Una scratch org Enterprise independiente permitió completar primera instalación, interfaz A/responsable/B, carrera entre comerciales y denegación sobre un Lead realmente privado, con sesiones persistentes diferentes. No se afirma contención interna por el solapamiento cliente, todos los intercalados ni vencimientos naturales aún no observados. La caducidad registrada de la scratch org es el 02/01/2027; su disponibilidad actual no se comprobó en esta revisión y se conservan fuentes y evidencia pública para recrear la validación.

## Referencias

- [Repositorio](https://github.com/AlexC-0/distribucion-seguimiento-leads)
- [Instalación](INSTALLATION.md)
- [Demostración final](TESTING_AND_DEMO.md#demostración-final-independiente)
- [Permisos](PERMISSIONS.md)
- [Matriz de resultados](evidence/isolated-validation-results.md)
- [Recreación aislada](ISOLATED_VALIDATION.md)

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
8. ¿Qué sostiene el cierre técnico de V1? La referencia publicada `84d71a4` reúne primera instalación 162/46, 56 regresiones locales, actores persistentes separados, recorrido por interfaz/API, 31 denegaciones, carrera A/B y planificación observada en la scratch org. La matriz C1–C9 no mantiene pendientes materiales dentro del alcance V1; se conservan las limitaciones declaradas.

## Revisión editorial local

El 08/12/2026 se comprobaron las etiquetas del paquete local, la compatibilidad de claves y nombres de acceso, los enlaces y los contratos de metadatos: 65 pruebas Python, 27 archivos Apex sin errores de sintaxis y conversión de 85 archivos/162 miembros. No se ejecutaron pruebas nativas ni acciones en Salesforce. Las etiquetas nuevas no se atribuyen a las sesiones históricas; `docs/evidence` conserva sus fuentes originales. La cobertura 673/686 y las 46/46 pruebas Apex corresponden exclusivamente al cierre aislado del 03/12/2026. [Resultados y pendientes locales](STATUS.md#revisión-local-del-8-de-diciembre-de-2026).

La revisión local del 10/12/2026 completa las etiquetas de relación y los mensajes de interfaz y operación: 71 pruebas Python aprobadas, 27 archivos Apex sin errores de sintaxis y conversión de 85 archivos/162 miembros. Conserva condiciones, identificadores y las seis fuentes históricas de evidencia. No incluye una nueva ejecución nativa ni consulta la disponibilidad del entorno. [Resultados de esta revisión](STATUS.md#revisión-local-del-10-de-diciembre-de-2026).
