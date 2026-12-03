# Entrega 4: instalación y validación conjunta

Fecha: 3 de diciembre de 2026, Europe/Madrid. **Veredicto: V1 implementada con validación pendiente.**

## Referencia y alcance

Carpeta `C:/Users/kaosk/source/repos/distribucion-seguimiento-leads`, rama main, remoto `https://github.com/AlexC-0/distribucion-seguimiento-leads.git`. HEAD, origin/main y main de GitHub coincidían con `2699f5202e36b186220828b0cb2d239bfaf79e31`; árbol e índice iniciales limpios. Se conservó el trabajo publicado y no se reconstruyeron sus componentes. Las clases y triggers de negocio mantienen el contenido de esa referencia.

Destino explícito p09-leads-dev, Developer Edition compartida, contrastado con `.local/target.json` mediante Organization.Id y edición. Solo una identidad persistente tiene asignaciones P09 y combina administración, recepción, supervisión y automatización para los ensayos técnicos. Licencias Salesforce 4/4 usadas; Salesforce Platform no sustituye Lead. No se identificó un destino P09 aislado autorizado en la configuración/alias revisados.

## Correcciones y preparación

README refleja el recorrido completo y la arquitectura actual. Se reparó la codificación de README, PROJECT_BRIEF, DECISIONS, PERMISSIONS y STATUS, conservando URLs, expresiones Cron y signos funcionales. Se revisaron las etiquetas propias; no se encontraron más palabras dañadas. STATUS se contextualiza en la referencia publicada de entrega 3.

Operación/administración muestran Lead explícitamente y recepción muestra Lead/Task. La habilitación inicial inserta solo si falta y conserva la disponibilidad existente. El verificador convertido contrasta los 162 miembros, incluida la expansión de hijos de objetos propios, en lugar de aceptar package.xml y alguna clase como prueba suficiente.

El primer dry-run encontró el bloqueo de despliegue por el horario Apex existente: 36 incidencias de componente, sin ejecutar tests. Se añadió pausa y reinstalación delimitadas al procedimiento existente. La pausa exige permisos P09 y comprueba propietario, expresión, zona, WAITING y ausencia de lotes/sondas P09 pendientes. Se retiró exclusivamente el trabajo diario propio y se restauró después; los trabajos ajenos no se tocaron. No se cambió ningún ajuste global para permitir despliegues con trabajos Apex.

La primera pasada de la demo se interrumpió al interpretar como error un PATCH REST sin representación cuyo cuerpo era cadena vacía. Se corrigió esa interpretación y se verificó el estado guardado; la reanudación conservó los cinco registros y lo ya completado. Las acciones invocables siguen rechazando respuestas vacías, malformadas o de otro Lead. No se rebajó ninguna aserción de negocio.

## Instalación: resultados diferenciados

| Comprobación | Resultado y alcance |
| --- | --- |
| Copia limpia de fuentes | Sin .local ni node_modules previos; dependencias instaladas con npm ci --ignore-scripts --no-audit --no-fund |
| Batería local final | 35 pruebas Python correctas; analizador de 27 archivos Apex sin errores |
| Conversión | 85 archivos reales, 17 clases y Flows; 162 miembros verificados, incluidos campos y compartición propios |
| Validación de despliegue | Dry-run desde la copia limpia: 162 componentes, 46 métodos Apex, cero errores |
| Actualización real | Manifiesto explícito sobre el destino existente: 162 componentes, 46 métodos Apex, cero errores |
| Cobertura de esa ejecución | 674 de 686 ubicaciones: 98,25%; no sustituye criterios de aceptación |
| Configuración existente | Política 4, horas 24/72, cierre nativo, permisos asignados, miembros y habilitaciones conservados |
| Primera instalación vacía | Pendiente: no se dispone de un destino aislado autorizado para demostrarla |

Versiones comprobadas: CLI 2.158.7, Node.js 24.13.0 y Python 3.12.10; API fuente 65.0. El analizador de desarrollo queda fijado por package-lock.json. Los últimos ajustes del cliente de demo se comprobaron en la copia limpia; sus metadatos coinciden con los validados/desplegados. La configuración privada de validación se creó expresamente tras comprobar el destino; no se copió una sesión ni un archivo .local previo.

Evidencias privadas: phase4-clean-check.json, phase4-clean-tests.txt, phase4-validate.json y phase4-deploy.json. La guía pública detalla autenticación, inspección, configuración, dependencias, actualización, diagnóstico, repetición y retirada.

## Ejecución diaria observada y mantenimiento

El CronTrigger original registró TimesTriggered = 1 y PreviousFireTime = 2026-12-03T06:05:53.083Z: 07:05:53 Europe/Paris. El BatchApex P09_ReviewBatch comenzó a las 06:05:55Z y terminó a las 06:06:00Z, estado Completed, un fragmento procesado de uno y cero errores; su trabajador también terminó. ScheduledApex de la programación recurrente permanecía Queued, con CompletedDate vacío. El disparo y la terminación del lote se comprueban por separado. La asociación con ese lote se establece por clase, ejecutor y ventana temporal; ParentJobId del Batch no enlaza directamente el CronTrigger.

No se observó un nuevo evento REVIEW esa mañana: las causas existentes permanecían iguales y no había vencimientos aplicables. Esto es compatible con revisión sin duplicaciones. JobItemsProcessed cuenta fragmentos, no acredita por sí solo cuántos Leads individuales se inspeccionaron. La sonda histórica del 2 de diciembre se distingue de esta ejecución diaria y no se creó otra.

Antes del mantenimiento se contrastaron 12 P09 abiertos: selección administrativa, selección USER_MODE y HasReadAccess/HasEditAccess dieron 12/12/12. Tras la demo final dieron 17/17/17. Este alcance corresponde a la identidad administrativa designada y a la compartición actual; no se extrapola a otra instalación.

La actualización retiró el CronTrigger diario anterior y creó otro con la misma identidad, expresión `0 0 7 * * ?` y zona Europe/Paris. Queda exactamente uno activo, WAITING, con próxima fecha 4 de diciembre de 2026 a las 07:00. El nuevo trabajo aún no ha disparado: TimesTriggered = 0. La ejecución comprobada de esta mañana pertenece al anterior, conservada en la evidencia. La repetición ordinaria de installDaily después de reinstalar devolvió el mismo ID. El cambio de ID durante mantenimiento no se presenta como conservación del CronTrigger original.

Evidencias privadas: phase4-baseline.json, pause-review-result.json, install-review-result.json, phase4-scope.json y phase4-final-conservation.json. Flow P09_DailyReview sigue Draft; Default Workflow User no se modifica.

## Demostración final conservada

Cinco claves nuevas P09-FINAL-A/B/NONE/EMPTY/WAIT, Company P09 FICTICIO, sin datos de contacto reales. Las cuatro demos antiguas y los ocho fixtures de entrega 3 permanecen intactos. La reanudación tras el error del cliente insertó cero registros; el contraste de la línea base confirma cinco nuevos en total.

| Caso | Resultado real |
| --- | --- |
| A y B | Rutas iniciales a las colas A/B, contrastadas por propietario y candidato |
| NONE | Decisión PENDING por combinación sin ruta; corrección explícita de especialidad y decisión QUEUED; historial anterior conservado |
| EMPTY | PENDING sin elegibles al deshabilitar solo la habilitación propia; propietario incidencias, candidato A; repetir conserva estado; restaurar y procesar resuelve a cola A |
| A, primera gestión | Aceptación expresa, repetición que conserva control y primera Task completada |
| A, detección | ELIGIBILITY persistido sin mover propietario, aceptación o plazos; repetición sin duplicar |
| A, reasignación | Cola B con motivo, nueva generación, aceptación pendiente y plazo nuevo; reenvío conserva la decisión |
| A, nueva gestión | Segunda aceptación expresa y segunda Task completada; dos claves de asignación, actores/fechas históricos conservados |
| WAIT | Permanece pendiente con vencimiento real futuro para una observación natural posterior |
| Repetición documentada | python scripts/demo_final.py --org p09-leads-dev: cero inserciones; Leads, Tasks e historial exactamente iguales |

Los vencimientos se verificaron en las pruebas Apex antes, exactamente en y después de su instante mediante reloj privado aislado. No se falsearon fechas protegidas de los registros persistentes ni se presenta ELIGIBILITY como vencimiento temporal real. Hoy no se acredita un vencimiento natural de WAIT.

El Chrome existente mostró la aplicación, la mesa de supervisión y la lista nativa de 17 abiertos. La fila A mostraba equipo B, ACCEPTED, seguimiento vigente/histórico, última decisión y revisión; los otros cuatro casos finales también eran consultables. Son comprobaciones administrativas. Las capturas/identidades se conservan privadas y no se publican como demostración de permisos mínimos.

Evidencias privadas: phase4-demo-initial.json, phase4-demo-latest.json, phase4-demo-conservation.json y phase4-ui.json.

## Matriz de los nueve criterios

| Criterio | Implementación | Prueba y resultado | Evidencia | Pendiente |
| --- | --- | --- | --- | --- |
| C1. Distribución válida | Regla nativa inactiva, colas, elegibilidad y transacción | Rutas A/B reales y prueba de regla desplegada; correctas | Demo final y 46 Apex | Ninguno en el alcance técnico ejecutado |
| C2. Sin coincidencia | Incidencia y reevaluación tras corregir datos | NONE PENDING → QUEUED; ambas decisiones conservadas | Historial final NONE | Ninguno en el alcance técnico ejecutado |
| C3. No elegibles | Licencia, permisos, membresía y habilitación | EMPTY excluido y recuperado; habilitación propia restaurada | Checkpoint NO_ELIGIBLE y Apex | Sesiones persistentes separadas se contemplan en C7 |
| C4. Repetición íntegra | Bloqueo, revisiones, claves de solicitud y generación | Carga repetida exacta, revisión/reasignación repetidas y evaluadores correctos | Conservación final; carreras históricas | Carrera entre comerciales distintos |
| C5. Aceptación/seguimiento | Acciones autorizadas y Task completada | Dos aceptaciones y dos Tasks en generaciones distintas; batería mínima aislada | Demo final y Apex | Interfaz persistente de mínimo acceso |
| C6. Desatención/reasignación | Causas simultáneas, revisión diaria y traslado motivado | ELIGIBILITY real, límites temporales aislados, lote diario y reasignación trazable | Demo, planificación y Apex | Vencimiento natural de WAIT aún futuro; no se afirma observado |
| C7. Permisos por función | Permiso de negocio, CRUD/FLS, USER_MODE y acceso de registro | Controles aislados correctos; demo administrativa insuficiente para cierre | SecurityTest, EngagementTest, SupervisionTest | Material: comercial/responsable persistentes separados y Lead realmente inaccesible |
| C8. Vista explicativa | Listas y Flows con estado, causas, fechas y última decisión | Vista nativa y fila final comprobadas en Chrome | Evidencia UI privada y guía | Experiencia con sesiones restringidas |
| C9. Instalación/demo repetibles | Manifiesto, comprobación de contenido, configuración, mantenimiento y carga estable | Copia limpia, validación, actualización y repetición correctas | Evidencias de instalación/demo | Primera instalación en destino vacío autorizado |

La batería Apex incluye distribución, aceptación y seguimiento masivos de 200 y revisión/reasignación masivas. Se revisaron los siete ensayos REST históricos: transferencia ordinaria protegida y seis carreras de supervisión, con un mismo actor y transacciones independientes. Clases/triggers de negocio y evaluadores de carrera no cambiaron en esta entrega; se conservan esas evidencias con su fecha en phase3-results.md. No se presentan como carreras nuevas ni como dos comerciales distintos. Solapamiento CLI no equivale a contención efectiva del servidor; no se exige ni afirma cubrir todos los intercalados posibles.

## Conservación, límites y cierre

Contraste final correcto: los 12 Leads y 10 Tasks anteriores no cambian; quedan 17 Leads y 12 Tasks P09 en total. Se mantienen política, miembros de colas/grupo, asignaciones de permisos, habilitación restaurada, regla Standard activa y regla propia inactiva, estados Lead, OWD y licencias. Lead/Task ajenos permanecen en cero. Los tres trabajos ajenos conservan ID, nombre, propietario, zona y expresión; sus fechas pueden avanzar por ejecuciones naturales.

Persisten bloqueos materiales de C7 y de la primera instalación de C9. Intervención mínima: desarrollo aislado autorizado con plazas Salesforce compatibles para dos comerciales y un responsable separado, más la identidad de instalación; un escenario de Lead privado verdaderamente inaccesible al comercial. Permitiría interfaz mínima, aceptación entre actores distintos, denegación directa y separación efectiva, además de instalación vacía. No se reutilizan usuarios ajenos ni se cambia la compartición del destino compartido para simular esas condiciones.

Se revisaron los 226 archivos propios actuales: documentación, AGENTS, configuración, scripts, tests, comentarios, interfaz, metadatos y automatizaciones. Las evidencias privadas y dependencias de terceros quedan fuera de la publicación. Se conservan licencias/créditos e identificadores funcionales. La revisión del árbol actual no reescribe el historial; la referencia remota se contrastó solo mediante lectura.

La [ficha técnica](../PROJECT_EVIDENCE.md) incluye descripción de portfolio, puntos de CV y preguntas técnicas. La [guía de demostración](../TESTING_AND_DEMO.md#demostración-final-independiente) permite consultar el recorrido conservado. La V1 no se declara candidata al cierre mientras sigan los pendientes materiales.
