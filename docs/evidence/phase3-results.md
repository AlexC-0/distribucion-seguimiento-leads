# Evidencias de la entrega 3

Fecha: 2 de diciembre de 2026. Destino explícito p09-leads-dev, Developer Edition compartida. Los IDs, identidades, respuestas completas y capturas se conservan únicamente en .local.

## Despliegue y regresión

Despliegue Succeeded, completado 2026-12-02T20:30:18.000Z: 162 componentes, cero errores. 46 pruebas Apex correctas: ocho de distribución, cinco de seguridad, quince de aceptación/seguimiento y dieciocho de supervisión.

Cobertura agregada propia: 674/686 líneas ejecutables (98.25%). Cada componente cumple el mínimo exigido por RunSpecifiedTests. Esta medida no sustituye los pendientes de entorno.

| Componente | Cubiertas / ejecutables |
| --- | --- |
| P09_AcceptAction | 1 / 1 |
| P09_CommercialGuard | 3 / 3 |
| P09_DecisionGuard | 5 / 5 |
| P09_DestinationsAction | 1 / 1 |
| P09_DistributeAction | 9 / 9 |
| P09_Distribution | 567 / 576 |
| P09_Eligibility | 33 / 35 |
| P09_FollowupAction | 1 / 1 |
| P09_Integrity | 19 / 19 |
| P09_LeadGuard | 3 / 3 |
| P09_PrepareAction | 3 / 3 |
| P09_PrepareSupervisionAction | 1 / 1 |
| P09_ReassignAction | 1 / 1 |
| P09_ReviewAction | 1 / 1 |
| P09_ReviewBatch | 3 / 3 |
| P09_ReviewSchedule | 14 / 15 |
| P09_TaskGuard | 9 / 9 |

Origen privado: .local/phase3-deploy.json. La comparación de P09_Distribution con ApexClass.Body confirmó coincidencia del código desplegado, ignorando únicamente espacio final de línea. No se contabilizan como éxitos los intentos fallidos previos.

Comprobaciones locales finales: 27 pruebas Python, análisis de 25 archivos Apex sin errores y conversión con 85 archivos reales, 17 clases y Flows. Detalle en local-checks.txt.

## Falso positivo corregido

El modo followup-ownerchange exige respuesta correcta del seguimiento, exactamente una nueva Task válida, correspondencia con el recibo, propietario y aceptación conservados y rechazo explícito de transferencia ordinaria. Ambas solicitudes fallidas o respuestas vacías/malformadas no pasan. Las regresiones locales comprueban estos casos y distinguen fallo técnico, conflicto recuperable e inconcluso.

## Solicitudes REST independientes

| Escenario | Mismo actor | Nuevas reasignaciones | Nuevas aceptaciones | Nuevas Tasks | Resultado |
| --- | --- | --- | --- | --- | --- |
| Transferencia ordinaria rechazada frente a seguimiento | Sí | 0 | 0 | 1 | VERIFIED |
| reassign | Sí | 1 | 0 | 0 | VERIFIED_CONFLICT |
| reassign-repeat | Sí | 1 | 0 | 0 | VERIFIED |
| reassign-accept | Sí | 0 | 1 | 0 | VERIFIED_CONFLICT |
| followup-reassign | Sí | 0 | 0 | 1 | VERIFIED_CONFLICT |
| review-followup | Sí | 0 | 0 | 1 | VERIFIED |
| review-accept | Sí | 0 | 1 | 0 | VERIFIED |

Los siete ensayos pasaron. Cada par utilizó transacciones REST independientes y procesos CLI temporalmente solapados. La reasignación nueva obtuvo un ganador y un conflicto; repetir su clave produjo un único evento y dos resultados conservados. Se contrastaron efectos persistidos e historial previo. El intento ordinario rechazado se mantiene separado de la reasignación permitida.

Todos los ensayos reales utilizaron el mismo actor designado. No acreditan dos comerciales o responsables distintos. El intervalo incluye inicio de CLI; no demuestra contención efectiva del bloqueo ni todos los intercalados posibles. Las carreras de revisión REST usan la entrada manual de la lógica común; no acreditan un Cron solapado con actuación.

Orígenes privados: .local/race-followup-ownerchange-ID.json, .local/supervision-race-MODO-ID.json y .local/phase3-race-leads.json.

## Demostración por acciones e interfaz

La demo técnica P09-RACE-F3-DEMO completó distribución, aceptación, seguimiento, pérdida temporal de elegibilidad propia detectada sin traslado ni cambio de vencimiento, restauración de la habilitación, reasignación a cola B con motivo, nueva aceptación y nuevo seguimiento. Conservó dos Tasks de asignaciones diferentes. No fabricó un vencimiento temporal. Origen: .local/phase3-demo.json.

Después, el ensayo ordinario añadió su actuación real de prueba. En el Chrome existente se realizó otra reasignación, esta vez individual al equipo A, seguida de aceptación expresa y seguimiento desde Screen Flow. La lista nativa muestra el caso programado con causa, equipo, propietario, vencimiento, última decisión y revisión. La sesión era administrativa; no acredita experiencia comercial restringida.

Evidencias privadas: phase3-ui-reassign.txt, phase3-ui-accept.txt, phase3-ui-followup.txt, phase3-ui-followup.png y phase3-ui-supervision-list.txt en .local. Los avisos CSP/unload de plataforma/extensiones no se eliminaron cambiando configuración global.

## Planificación real observada

El Default Workflow User existente no tenía asignaciones P09 ni los nuevos permisos de negocio en su perfil. Se conservó sin cambios. P09_DailyReview está Draft; se utilizó la alternativa P09_ReviewSchedule con identidad designada y permisos propios.

La instalación diaria repetida devolvió el mismo trabajo. Frecuencia diaria, CronExpression 0 0 7 * * ?, zona Europe/Paris. Próxima ejecución diaria observada: 2026-12-03T06:00:00.000+0000 (07:00 local de Madrid en esa fecha). La primera ejecución del horario diario sigue siendo futura; no se presenta como ya ejecutada.

La comprobación única sí fue disparada por la planificación nativa:

| Control | Resultado real |
| --- | --- |
| Cron de la sonda | 1 disparo; estado DELETED al finalizar |
| ScheduledApex de la sonda | Completed, sin errores |
| BatchApex | Completed; 1 / 1 lotes; 0 errores |
| Caso preparado | DATA_CHANGED persistido con fecha real de detección |
| Propietario y fechas previas | Conservados |
| Tasks del caso programado | 0 |
| Revisión manual posterior | PRESERVED, sin segundo evento |

La sonda se programó dos minutos después y se adquirió con demora de plataforma. El horario es de planificación, no una garantía de ejecución exacta. La comparación con el reloj de Salesforce se conservó; no se sustituyó el disparo por una llamada manual o debug. La revisión manual posterior solo comprobó repetición.

Orígenes privados: phase3-schedule-fixture.json, phase3-schedule-observed.json, phase3-clock-and-cron.json y phase3-final-controls.json en .local.

## Conservación y criterios pendientes

Se contrastaron las cuatro demos y sus cuatro Tasks de la entrega anterior: mismos propietarios, actores, fechas, resultados, revisiones y estados. Solo se recuperaron los vínculos nuevos de última decisión desde eventos existentes. No hubo eventos duplicados por esa recuperación.

Lead y Task ajenos a P09 permanecen en cero. Regla Standard activa, regla P09 inactiva, cuatro estados nativos, OWD ReadWriteTransfer y licencias Salesforce 4/4 se conservaron. Los tres cron ajenos conservaron identidad, propietario y zona. El índice no se modificó; .vs/slnx.sqlite queda retirado del árbol y .vs/ excluida.

Estado final de los ficticios: 12 Leads P09 y 10 Tasks completadas. Se conservan para inspección, sin reinicio o retirada automática.

Continúan pendientes: interfaz comercial persistente de mínimo acceso, carrera entre dos comerciales distintos y denegación sobre un Lead realmente inaccesible. También faltan sesiones de responsables distintos y prueba directa de solapamiento Cron/actuación; los límites de identidad y compartición no se sustituyen con una demo administrativa. El bypass externo de propietario es un fixture de tests, no una vía externa real certificada. La instalación y verificación conjunta de V1 corresponden a la siguiente entrega.

## Actualización observada el 3 de diciembre de 2026

La ejecución diaria que figuraba como futura en esta evidencia histórica ya tiene un resultado observado. Disparó a las 07:05:53 Europe/Paris y el Batch terminó a las 07:06:00, un fragmento y cero errores. La validación y el mantenimiento posteriores se registran separadamente en [entrega 4](phase4-results.md).
