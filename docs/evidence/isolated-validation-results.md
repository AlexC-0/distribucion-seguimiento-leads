# Validación aislada V1

Fecha de validación: 3 de diciembre de 2026. Estado al finalizar aquella ejecución: **V1 candidata al cierre.** Referencia publicada inicial `89d9503a4639f900ecc9f23ea0aa92583751edf0`, rama `main`, índice inicialmente limpio. Los resultados nuevos corresponden a la scratch org y se separan de [entrega 4](phase4-results.md).

El [resumen estructurado](isolated-validation-summary.json) conserva métodos ejecutados, matriz negativa, actores funcionales, recuentos y observación programada sin IDs, identidades personales ni autenticación. La [guía reproducible](../ISOLATED_VALIDATION.md) describe creación, permisos, instalación y repetición.

## Entorno y primera instalación

Se identificó la Developer Edition personal designada por ID, edición y configuración explícita. Tras activar nativamente Dev Hub, la consulta real confirmó tres plazas activas y seis creaciones diarias disponibles antes de crear. Un rechazo local de caché isDevHub no consumió una creación; actualizar el inventario oficial corrigió la caché. Se provisionó **una única Enterprise de 30 días**, alias **p09-validation**, con **caducidad nativa 2 de enero de 2027** y cinco licencias Salesforce. Cuatro están ocupadas y una queda libre.

La línea base confirmó cero clases/objetos P09 y cero Lead/Task. No se copiaron datos ni metadatos del entorno compartido. Se revisaron comunicaciones y automatizaciones antes de cargar ficticios sin email ni teléfono. Lead está Private interna y externamente; la regla de acceso del responsable se instala en un paquete de validación separado del manifiesto habitual.

Lead.Status dispone de Open, Contacted, Unqualified y Qualified convertido. La copia de instalación adapta la política a versión 4-isolated y usa P09_Closed__c porque no existe el cierre nativo del entorno compartido. Task dispone de Completed cerrado. No se modifican los estados globales ni la política fuente habitual.

La compilación inicial no tuvo errores de componentes, pero las pruebas detectaron fixtures dependientes de compartición amplia y un estado nativo fijo. Se corrigieron comparticiones limitadas de preparación, cierre portable y presupuestos de test. Los actores de negocio siguen siendo mínimos y ejecutan el servicio real; el observador administrativo transaccional solo prepara fixtures. La instalación correcta registró **162 componentes y 46 métodos Apex, cero errores**. La dependencia LightningExperienceUser se añadió a los cuatro conjuntos de interfaz y se verificó en las sesiones reales, sin ampliar CRUD ni permisos administrativos.

## Pruebas finales

| Comprobación | Resultado |
| --- | --- |
| Regresiones locales | 56 pruebas Python correctas |
| Sintaxis Apex | 27 archivos, cero errores; análisis, no compilación |
| Conversión del manifiesto | 85 archivos, 17 clases, 162 miembros comprobados |
| P09_DistributionTest | 8/8 correctos |
| P09_SecurityTest | 5/5 correctos |
| P09_EngagementTest | 15/15 correctos |
| P09_SupervisionTest | 18/18 correctos |
| Cobertura propia agregada | 673/686 líneas, 98,10 % |
| Carga de siete ficticios repetida | Cero inserciones, conservación de los siete estados e historial |

Un intento de pruebas paralelas encontró UNABLE_TO_LOCK_ROW en GroupMember durante un único testSetup. La regresión final ejecuta las cuatro clases síncronas secuencialmente y valida cada método, sin cambiar ajustes globales. Incluye lotes mixtos y de 200, atomicidad, límites temporales, resolución de causas y acceso USER_MODE. No se confunden con 200 actores persistentes o con una espera temporal real.

## Actores, interfaz y acceso privado

Las cuatro sesiones API devuelven el mismo Organization.Id y cuatro User.Id distintos. A/B solo tienen P09_Receiver y P09_ApiAccess; el responsable solo P09_Supervisor y P09_ApiAccess. Los tres usan Minimum Access - Salesforce, están activos, sin rol jerárquico y sin View All/Modify All por objeto, View All Data, Modify All Data, Author Apex, administración de usuarios ni grupos de permisos adicionales. Administración tiene P09_Administrator y P09_Automation, sin recepción/supervisión comercial.

A/B son miembros directos de la cola A; B también de B. El responsable pertenece a las colas necesarias y P09_Supervisors; solo A/B tienen habilitación comercial. Las identidades se crearon sin duplicados al recuperar la autorización nativa retenida después del error inicial API disabled del perfil mínimo.

En el Chrome existente se verificó la identidad real de cada página. A aceptó JOURNEY y registró su actuación; el responsable detectó DATA_CHANGED y reasignó con motivo; B aceptó la nueva generación y registró su actuación. Las pantallas nativas confirmaron cada resultado. La navegación corresponde a su función. La lista P09 Criterios modificados del responsable mostró JOURNEY, equipo A, propietario A, aceptación, causa, plazos, última actuación, decisión y revisión; no permite modificación en línea de controles.

La matriz API acredita **31 denegaciones**: otra cola, no elegible, seguimiento ajeno, supervisión/reasignación/distribución comercial, recepción/seguimiento/distribución del responsable, configuración administrativa, suplantación de actor, propietario/fechas y creación/edición externa de auditoría. Cada caso conserva el estado. Por interfaz se observaron además denegaciones de otra cola/supervisión desde A, seguimiento ajeno desde B, recepción desde el responsable y supervisión/reasignación desde B.

HIDDEN existe y lo acredita administración. UserRecordAccess niega lectura/edición a A/B, la consulta SOQL devuelve cero y la consulta REST no devuelve el registro. Se rechazaron seis acciones por ID con cada comercial, sin datos ni escrituras. La interfaz A/B también rechazó su acceso. La revisión programada autorizada posterior puede materializar su incidencia; eso se distingue de las solicitudes comerciales rechazadas y conservadas.

## Carrera y recorridos

La carrera usó A/B reales y elegibles en la misma cola, con observación administrativa solo de lectura. Las solicitudes se solaparon en cliente: **una nueva aceptación, una decisión y un propietario final coherentes con A**; B recibió conflicto recuperable. La pérdida de acceso posterior no se corrigió ampliando permisos. La repetición por A conservó fechas y eventos. Dos solicitudes no acreditan todos los intercalados ni contención de servidor medida.

JOURNEY completó distribución → aceptación A → seguimiento A → revisión del responsable → reasignación motivada a B → aceptación B → seguimiento B. Hay **dos Tasks cerradas**, una de cada comercial, y **cinco decisiones**; el seguimiento es Task y no se duplica como decisión. B puede consultar todo el historial anterior por su sesión real. Las Tasks mantienen propietario/autor y claves de sus generaciones. Repetir aceptación por B conserva el resultado.

El ficticio INELIGIBLE completa un segundo recorrido por API con los tres actores. Cinco operaciones se reenviaron con la misma solicitud y respondieron PRESERVED sin cambios; reutilizar la clave de seguimiento con contenido diferente se rechazó sin efectos. Hay dos Tasks cerradas y el historial de A es legible por B. La revisión real DATA_CHANGED del responsable sobre OTHER-QUEUE conservó propietario, asignación, plazos y Tasks; repetir no añadió efectos.

## Planificación observada

El ejecutor administrativo tiene lectura/edición de los siete P09 abiertos. Instalar y repetir conserva un único P09_DailyReview: 07:00 America/Los_Angeles, zona real de ese ejecutor, equivalente actualmente a 16:00 Madrid.

- Sonda nativa: disparo 3 de diciembre **14:26:29,190 UTC**, lote terminado **14:26:30 UTC**, un fragmento de uno, cero errores. SCHEDULE obtuvo una revisión DATA_CHANGED del ejecutor, sin transferencia ni reinicio de fechas/Tasks; repetir manualmente como responsable respondió PRESERVED.
- Horario diario real: disparo **15:00:01,978 UTC**, lote creado **15:00:02 UTC** y terminado **15:00:04 UTC**, un fragmento de uno, cero errores. Permanece WAITING para **4 de diciembre 15:00 UTC**. La raíz ScheduledApex recurrente Queued corresponde a futuras ejecuciones y no a un lote sin terminar.

La sonda y el horario diario dispararon nativamente. La lectura administrativa y la revisión manual posterior no se presentan como disparos programados. No hubo reasignación automática ni comunicaciones.

## Conservación compartida

Antes/después coinciden los **17 Leads y 12 Tasks** P09 compartidos, política, membresías, habilitaciones, permisos asignados, estados, reglas, OWD y licencias. Los recuentos ajenos permanecen iguales. `.local/target.json` conserva su hash y el horario P09 compartido conserva exactamente su registro y configuración. Las definiciones de todos los trabajos ajenos son iguales; dos trabajos nativos de plataforma avanzaron naturalmente contadores/fechas. No se afirma igualdad de esos valores de ejecución a lo largo del tiempo.

## Matriz C1–C9

| Criterio | Evidencia aislada | Estado |
| --- | --- | --- |
| C1. Distribución | Primera instalación, regla inactiva real, rutas A/B y lotes mixtos | Verificado |
| C2. Sin coincidencia | NO-MATCH persistido y resolución/repetición en Apex | Verificado |
| C3. No elegibles | Exclusión/recuperación en Apex y rechazo real con habilitación temporalmente desactivada/restaurada | Verificado |
| C4. Repetición | Carga conservada, cinco reenvíos API, carrera A/B y repetición del ganador | Verificado |
| C5. Aceptación/seguimiento | A y B mínimos por interfaz/API; dos generaciones y Tasks conservadas | Verificado |
| C6. Supervisión/reasignación | Responsable separado, detección real, traslado con motivo, horario nativo y límites temporales en tests | Verificado |
| C7. Permisos | Cuatro identidades, permisos efectivos, 31 casos negativos, Lead existente privado y denegaciones de interfaz | Verificado |
| C8. Vista explicativa | Navegación por función, lista comercial A y criterios modificados del responsable con fila visible JOURNEY | Verificado |
| C9. Instalación/demo | Primera instalación vacía 162/46, regresión final, recorrido completo y recreación documentada | Verificado |

No quedan pendientes materiales de este encargo. La candidatura queda acotada al entorno de desarrollo y a los ensayos descritos: no declara producción, auditoría completa de accesibilidad/móviles, todos los intercalados ni vencimientos naturales todavía no observados. La scratch org se conserva hasta su caducidad; sus datos posteriores no están garantizados.

## Superficies revisadas

Fuentes y pruebas afectadas, AGENTS.md, README, documentación, configuración, manifiestos, permisos, scripts, comentarios y materiales de evidencia/propuesta de cambio con redacción técnica neutral. No se incorporan conversaciones ni datos de autenticación. Al terminar aquella ejecución, el remoto observado aún conservaba la referencia inicial `89d9503a4639f900ecc9f23ea0aa92583751edf0` y los cambios de validación permanecían locales. Esos cambios ya están publicados en `84d71a4381228c96b624a5b36133481a59cb7932`; la situación anterior describe únicamente el estado de aquella ejecución. El [estado V1](../STATUS.md) registra el cierre técnico del 3 de diciembre de 2026. Las evidencias históricas mantienen su fecha y alcance.
