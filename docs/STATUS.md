# Estado de las entregas 1 a 3

Revisi?n: 2 de diciembre de 2026.

## Carpeta, Git y destino

Proyecto independiente en `C:/Users/kaosk/source/repos/distribucion-seguimiento-leads`, rama main, remoto `https://github.com/AlexC-0/distribucion-seguimiento-leads.git`. Al iniciar esta fase, HEAD, origin/main y main de GitHub coincid?an en `1ccaa2aa6fccd23b4ca27b1486122d338ac01402`, con ?rbol e ?ndice limpios. La entrega 2 ya estaba publicada; la referencia anterior a cambios a?n sin publicar era hist?rica y se corrige aqu?. Los cambios de entrega 3 permanecen en el ?rbol de trabajo.

El destino expl?cito p09-leads-dev se contrast? con .local/target.json: misma Developer Edition compartida. API fuente 65.0. Se mantienen cuatro licencias Salesforce usadas de cuatro y Lead con OWD ReadWriteTransfer. No se crearon ni desactivaron usuarios persistentes, no se cambi? OWD ni el Default Workflow User.

El artefacto .vs/slnx.sqlite era una base SQLite de cach? de IDE, no fuente ni parte del manifiesto. Se conserva copia privada y su retirada del ?rbol queda preparada; .vs/ est? excluida. No se modifica el ?ndice ni se reescribe historial.

## Entregas anteriores

La distribuci?n, aceptaci?n y seguimiento conservan sus evidencias hist?ricas en phase2-results.md: 109 componentes, 28 pruebas Apex y pruebas locales de aquella ejecuci?n. El n?cleo funcional anterior se mantiene en la regresi?n de esta fase.

El evaluador antiguo de followup-ownerchange pod?a acreditar ambas solicitudes fallidas sin Task. Se corrigi?: exige seguimiento correcto, una nueva Task v?lida, conservaci?n de propietario/aceptaci?n y rechazo expl?cito de transferencia. Cinco regresiones locales impiden el falso positivo; otras tres verifican la evaluaci?n de reasignaciones y generaciones de asignaci?n. Una respuesta vac?a o malformada no es ?xito.

## Entrega 3 implementada

- Ocho listas nativas de supervisi?n para pendientes, vencimientos, incidencias, elegibilidad, criterios y discrepancias. Muestran equipo operativo, propietario, estado, causas, fechas, actividad vigente/hist?rica, ?ltima decisi?n y revisi?n.
- Revisi?n con causas simult?neas, firma de estado, detecci?n/resoluci?n trazable y repetici?n sin duplicaciones. Los vencimientos son visibles por f?rmula sin esperar al lote. Comparaci?n temporal estricta: antes del instante evaluado.
- Reasignaci?n supervisada a cola o comercial elegible, motivo obligatorio, control de pantalla obsoleta y clave de solicitud. Un destino equivalente no renueva plazos. El reenv?o devuelve el resultado original.
- Nueva aceptaci?n obligatoria, incluso para destino individual; nuevo plazo seg?n pol?tica actual, sin recalcular retrospectivamente fechas previas. Se conservan Tasks, actores, fundamento de distribuci?n y fechas hist?ricas.
- Permisos separados de responsable, configuraci?n y automatizaci?n. Lectura USER_MODE posterior al bloqueo y controles de escritura directa.
- Planificaci?n Apex diaria acotada y dise?o de Flow diario conservado inactivo, sin modificar el ejecutor global. No hay reasignaci?n autom?tica ni Tasks o comunicaciones creadas por la revisi?n.
- Compatibilidad con registros anteriores: el v?nculo de ?ltima decisi?n se recupera de eventos reales, sin inventar fecha ni crear otro evento.

## Verificaci?n y ejecuci?n

El resumen final de despliegue, pruebas, demo, carreras y planificaci?n se registra en [phase3-results](evidence/phase3-results.md). Los informes completos e identidades est?n en .local y no se versionan.

Las pruebas Apex incluyen 18 m?todos de supervisi?n adem?s de los 28 anteriores. Las comprobaciones locales incluyen 27 pruebas Python, an?lisis de 25 archivos Apex y conversi?n con 85 archivos reales, 17 clases y Flows. Compilaci?n, tests aislados, demo administrativa y ejecuci?n Cron real se distinguen expresamente en las evidencias.

## Ejecutor y frecuencia

Default Workflow User es otra identidad compartida, sin asignaciones P09. La acci?n Flow exige autorizaci?n de negocio; no se cambia ese ajuste para activarla. P09_DailyReview permanece Draft. La alternativa P09_ReviewSchedule se instala con una identidad P09 expl?cita y P09_Automation.

El horario diario instalado es 07:00 en Europe/Paris, zona de la identidad designada y coincidente con la hora de Madrid en las fechas comprobadas. La comprobaci?n ?nica P09_ReviewProbe_ permite observar un disparo real separado de la primera ejecuci?n diaria. CronTrigger y AsyncApexJob acreditan planificaci?n y lote por separado; la sonda se observó completada y persistió DATA_CHANGED sin mover propietario, fechas ni crear Tasks. La primera ejecución diaria del 3 de diciembre a las 07:00 permanece futura.

## L?mites y pendientes

1. Contin?an pendientes la interfaz con comercial persistente de m?nimo acceso, carrera entre dos comerciales distintos y denegaci?n sobre un Lead realmente inaccesible. Faltan identidades compatibles disponibles y un entorno de desarrollo con compartici?n m?s restrictiva. No se fabrican esos casos cambiando usuarios ajenos u OWD.
2. Una carrera ejecutada con dos solicitudes del mismo actor no acredita dos responsables distintos. Los fixtures Apex aislados comprueban separaci?n de roles; una demo administrativa no sustituye sesiones restringidas.
3. La revisi?n REST concurrente usa la l?gica com?n, pero no acredita por s? sola el disparo Cron solapado con seguimiento/aceptaci?n. Los intervalos CLI tampoco prueban contenci?n efectiva ni todos los intercalados servidor.
4. Un bypass externo de propietario simulado en fixtures no demuestra una v?a administrativa real que eluda el trigger. La detecci?n no inventa autor o momento del cambio y solicita regularizaci?n, sin legitimar autom?ticamente al nuevo propietario.
5. La cobertura del ejecutor respeta acceso nativo al registro. Una instalaci?n con otra compartici?n necesita comprobar su ?mbito efectivo antes de declarar cobertura de todos los P09 abiertos.

No se declara cerrada la V1. La siguiente entrega es instalaci?n reproducible, verificaci?n conjunta, resoluci?n de pendientes y cierre documentado.
