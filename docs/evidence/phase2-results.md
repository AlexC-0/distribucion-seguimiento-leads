# Evidencias de entregas 1 y 2

Ejecución: 2 de diciembre de 2026. Destino explícito `p09-leads-dev`, Developer Edition compartida. Los informes privados completos se conservan en `.local`; no se publican identidades ni sesiones.

## Compilación, despliegue y pruebas

Despliegue final correcto, completado a 2026-12-02T19:16:52.000Z: 109 componentes, cero errores. 28 pruebas Apex correctas; ocho de distribución, quince de aceptación/seguimiento y cinco de seguridad.

Cobertura agregada de los componentes propios incluidos: 480/492 líneas ejecutables (97.56%). Cada componente cumple el mínimo exigido por RunSpecifiedTests. Esta medida no acredita por sí sola los criterios pendientes de entorno.

| Componente | Cubiertas / ejecutables |
| --- | --- |
| P09_AcceptAction | 1 / 1 |
| P09_CommercialGuard | 3 / 3 |
| P09_DecisionGuard | 5 / 5 |
| P09_DistributeAction | 9 / 9 |
| P09_Distribution | 394 / 404 |
| P09_Eligibility | 33 / 35 |
| P09_FollowupAction | 1 / 1 |
| P09_Integrity | 19 / 19 |
| P09_LeadGuard | 3 / 3 |
| P09_PrepareAction | 3 / 3 |
| P09_TaskGuard | 9 / 9 |

Origen privado: `.local/final-deploy.json`. Las validaciones fallidas previas se conservaron para diagnóstico; no se contabilizan como despliegues correctos.

## Distribución y demostración

La prueba de regla real invoca P09_Distribution inactiva, incluye falta de elegibles y repetición. El lote mixto de 200 conserva 134 distribuidos y 66 NO_MATCH. La aceptación y el seguimiento tienen también un lote de 200 con reenvío.

La demostración técnica pasó con cuatro claves estables y una sola Task en A tras reenviar. Verificó rutas A/B, NO_MATCH, NO_ELIGIBLE, repetición, recuperación, aceptación y seguimiento. Origen privado: `.local/demo-engagement.json`. Posteriormente se corrigió la especialidad de NONE para resolver su incidencia, conservando el historial.

En Chrome se completaron aceptación y seguimiento de B mediante Screen Flow; se rechazó el resultado vacío. La lista P09 Mis leads aceptados muestra estado, último resultado y vencimiento. Evidencias privadas: `.local/ui-followup.txt` y `.local/ui-followup.png`. El actor de la demo era administrativo, no una identidad restringida.

## Solicitudes simultáneas

| Escenario | Actor | Solapamiento de solicitudes | Nuevas aceptaciones | Nuevas Tasks | Resultado |
| --- | --- | --- | --- | --- | --- |
| accept | Mismo actor | Sí | 1 | 0 | Correcto |
| followup | Mismo actor | Sí | 0 | 1 | Correcto |
| distribution-accept | Mismo actor | Sí | 1 | 0 | Correcto |
| followup-ownerchange | Mismo actor | Sí | 0 | 1 | Correcto |

Cada fila corresponde a dos transacciones REST independientes, iniciadas desde dos procesos CLI. El intervalo observado incluye el arranque de CLI; no acredita todos los intercalados ni contención efectiva del bloqueo en el servidor.

La transferencia ordinaria del último escenario fue rechazada por la protección P09. No acredita una reasignación supervisada permitida ni un cambio por una vía que eluda triggers. Los informes `.local/race-MODO-ID.json` conservan respuestas, estado y efectos reales. La carrera con dos comerciales distintos continúa pendiente.

## Conservación y limitaciones

Comparación privada `.local/native-before.json` / `.local/native-after.json`:

| Control | Antes / después |
| --- | --- |
| Lead ajenos a P09 | 0 / 0 |
| Tasks ajenas a P09 | 0 / 0 |
| Regla Standard | Misma identidad y activa |
| Estados Lead | Los mismos cuatro valores y atributos |
| OWD Lead | ReadWriteTransfer, conservado |
| Licencias Salesforce | 4 totales / 4 usadas, conservado |

No se retiraron las demos ni se alteraron usuarios ajenos. El proyecto previo conserva árbol e índice limpios.

Pendientes: interfaz comercial persistente de mínimo acceso, carrera entre dos comerciales distintos y denegación por un Lead realmente inaccesible en un entorno con compartición más restrictiva. Las pruebas aisladas de Describe/USER_MODE y permisos de negocio pasaron, pero no sustituyen esos tres criterios. No se declaran ambas entregas completamente aceptadas.

Comprobaciones locales: 18 contratos Python, análisis de 18 archivos Apex y conversión con 61 archivos reales, 10 clases y Flows. Estos valores corresponden a aquella ejecución; `local-checks.txt` mantiene la comprobación actual de entrega 3 y el detalle original permanece en el historial publicado.

La política final es versión 3, con Closed - Not Converted configurado a partir del valor API existente. La regresión configuredStandardClosureExcludesActiveCircuit pasó: excluye distribución/aceptación/seguimiento y desactiva ambos indicadores vencidos al cerrar, conservando el vencimiento anterior. Las carreras y la demo se ejecutaron con la política 2 en leads abiertos; el servicio de concurrencia no cambió en este ajuste de política y fórmulas. La batería final de 28 pruebas sí se ejecutó sobre la política 3.

Estado final persistente: cuatro demos aceptadas con aceptación vigente, cuatro Tasks completadas en total y once decisiones de distribución/aceptación/incidencias. El seguimiento no se duplica como decisión. Consulta privada final: .local/final-circuit.json.

Nota de mantenimiento de entrega 3: el evaluador original de followup-ownerchange era permisivo ante ambas solicitudes fallidas. Sus respuestas y efectos históricos se conservan; la corrección y las nuevas ejecuciones se documentan separadamente en phase3-results.md. Estos resultados son históricos y no equivalen a certificar la implementación actual.
