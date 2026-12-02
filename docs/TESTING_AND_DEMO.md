# Pruebas y demostración

## Evidencia local ejecutada

La ejecución local registrada en `docs/evidence/local-checks.txt` incluye contratos XML, manifiesto acotado, dominios y obligatoriedad, permisos, claves únicas, notificaciones, referencias Flow, versiones y protección del destino. `scripts/check_apex.cjs` analiza clases, triggers y scripts anónimos. La conversión Salesforce genera un paquete Metadata API en `.local/mdapi`.

Estas comprobaciones no compilan Apex, no ejecutan reglas ni demuestran permisos reales o carreras. Los resultados de Salesforce continúan pendientes según `STATUS`.

```powershell
npm test
sf project convert source --root-dir force-app --output-dir .local/mdapi --manifest manifest/package.xml
```

## Pruebas Apex preparadas

| Caso | Cobertura preparada | Verificación Salesforce |
| --- | --- | --- |
| Rutas A/B y sin coincidencia | fixtures de negocio + prueba separada de regla real inactiva en update | Pendiente |
| Datos ausentes/fuera de dominio | inserciones rechazadas | Pendiente |
| Equipo vacío, deshabilitado e inactivo | fixtures seguros, sin cambiar usuarios reales | Pendiente |
| Repetición y recuperación | propietario, fechas, ausencia de nuevas tareas/eventos | Pendiente |
| Cambio de regla/datos | no reinvocar rutas para asignados; fórmula de diferencia y revisión | Pendiente |
| Propietario discrepante | bypass administrativo simulado, revisión y aceptación incompatible eliminada | Pendiente |
| Acceso no autorizado/FLS/propietario | perfil mínimo, Describe, DML USER_MODE y DML de sistema protegido por trigger | Pendiente |
| Lote 200 mixto | 134 distribuidos, 66 sin coincidencia, repetición sin duplicados | Pendiente |
| Fallo de lote y ajenos | rechazo atómico, ningún cambio en el registro ajeno | Pendiente |

No se usa SeeAllData para datos de negocio. Las pruebas dependen de los metadatos P09 desplegados y de perfiles mínimos reales, pero crean sus propios usuarios y leads transaccionales. Los fixtures de rutas no se presentan como evidencia de configuración real. La prueba `deployedInactiveRuleOnUpdate` usa la regla desplegada sin sustitución y comprueba sus destinos y que permanezca inactiva.

```powershell
python scripts/p09.py test --org ALIAS_P09
```

Los resultados se guardan en `.local/apex-tests` y `.local/test-result.json`. Comprobar éxito y cobertura efectiva; la sintaxis local no garantiza compilación. Añadir en el destino pruebas reales de registros inaccesibles, Flow por interfaz, transferencias por vías administrativas, campos obligatorios adicionales, duplicados y automatizaciones recuperadas. Verificar explícitamente Lead convertido con una conversión de datos ficticios en un entorno sin comunicaciones; el caso local de cierre comercial no demuestra conversión.

## Recorrido repetible

Solo tras completar instalación, revisión de comunicaciones e identidades:

```powershell
python scripts/p09.py seed --org ALIAS_P09
python scripts/p09.py seed --org ALIAS_P09
```

Debe haber exactamente cuatro claves `P09-DEMO-A`, `P09-DEMO-B`, `P09-DEMO-NONE` y `P09-DEMO-EMPTY`, todas con Company = P09 FICTICIO. La segunda carga no altera los existentes. A y EMPTY comparten ruta para probar disponibilidad en momentos diferentes; no representan una tercera regla.

1. Habilitar un comercial elegible en cada equipo. Procesar A desde Flow y B desde Flow o el servicio. Verificar cola A/B, QUEUED, fecha de distribución y un evento con propietario final efectivo, actor y versión.
2. Procesar NONE: combinación NORTE/SERVICIOS, PENDING y NO_MATCH, propietario incidencias, candidato vacío. Una especialidad inexistente debe rechazarse al guardar y no convertirse en NO_MATCH.
3. Deshabilitar temporalmente **la habilitación P09** de todos los miembros elegibles de A, sin desactivar usuarios. Procesar EMPTY: incidencias, PENDING, NO_ELIGIBLE y candidato A. Repetir dos veces: debe seguir en incidencias con una sola decisión de ese resultado.
4. Rehabilitar los registros P09 anteriores y repetir EMPTY. Debe pasar a cola A con una nueva decisión, sin duplicar la decisión pendiente anterior.
5. Repetir A y B. Comparar OwnerId, situación, asignación, aceptación e historial: sin cambios funcionales. No deben aparecer tareas ni comunicaciones.
6. Cambiar datos de un asignado o cambiar la regla/versionar la política. El asignado conserva propietario y fechas; las diferencias de datos se ven inmediatamente y el procesamiento las marca para revisión. Restaurar los datos resuelve la revisión sin traslado.
7. Deshabilitar de nuevo la habilitación del propietario/equipo de un asignado. Reconciliar: incidencia ELIGIBILITY y mismo propietario, sin asignaciones nuevas a ese equipo mientras siga indisponible.
8. Rechazar cambios ordinarios de OwnerId y campos protegidos. Para una vía administrativa que ejecute asignaciones después del trigger, demostrar la fórmula de discrepancia inmediatamente y la reconciliación posterior. No interpretar la fecha anterior como aceptación vigente si la fórmula es falsa.
9. Repetir como usuario sin permiso de procesamiento, con FLS restringido y sin acceso a registros. Guardar denegaciones reales, sin usar administración como sustituto.
10. Comparar registros de control ajenos a P09 antes/después, así como Task, avisos y automatizaciones aplicables. La falta de tareas creadas por el código propio no prueba ausencia de efectos de terceros.

Consulta operativa exacta (con `--target-org ALIAS_P09 --api-version 65.0`):

```sql
SELECT P09_Key__c, OwnerId, P09_Situation__c, P09_Incident__c,
       P09_Candidate__c, P09_Reason__c, P09_AssignedAt__c,
       P09_AcceptedAt__c, P09_AcceptanceValid__c, P09_Revision__c,
       P09_DataChanged__c, P09_RequiresReview__c
FROM Lead
WHERE P09_Key__c IN ('P09-DEMO-A','P09-DEMO-B','P09-DEMO-NONE','P09-DEMO-EMPTY')
```

El historial debe incluir Lead, operación, fecha, actor, criterio, valores evaluados, versión, candidato, propietario previo y final, resultado y motivo. Revisarlo desde la pestaña Decisiones P09 con una identidad supervisora que tenga acceso.

## Concurrencia real

Crear un único lead ficticio nuevo con clave `P09-RACE-...`, criterios válidos e historial vacío. Ejecutar el ensayo con una identidad autorizada, acceso a la cola final y automatizaciones revisadas:

```powershell
python scripts/concurrency.py --org ALIAS_P09 --lead-id ID_LEAD
```

Se lanzan dos procesos Salesforce CLI, con una barrera de arranque y dos transacciones servidor independientes. Se exige que ambas ejecuciones concluyan y que exista una sola revisión/evento coherente con el propietario final. Un timeout de bloqueo o error hace la prueba fallida/inconclusa; no se presenta como éxito. Conservar `.local/concurrency.json` y repetir con nuevos ficticios si se necesita explorar otros intercalados. No se usa isParallel ni una repetición secuencial como prueba de carrera.

**Resultado actual:** no ejecutada; no existe todavía destino P09 confirmado.
