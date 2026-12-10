# Pruebas y demostración

## Resultados y alcance

La [validación aislada](evidence/isolated-validation-results.md) registra el estado actual. Los [resultados de instalación y demostración final](evidence/phase4-results.md) conservan su alcance compartido; los resultados de [aceptación y seguimiento](evidence/phase2-results.md) y [supervisión y planificación](evidence/phase3-results.md) conservan sus fechas y alcance. [STATUS](STATUS.md) distingue el cierre técnico acreditado, las verificaciones locales y sus límites. Los informes completos de Salesforce, IDs, identidades y capturas se conservan en `.local`, excluida de Git.

```powershell
npm test
python scripts/check_package.py
```

Resultado local de supervisión y planificación: 27 pruebas Python y análisis de 25 archivos Apex, sin errores. La conversión se realiza fuera de `.local` y comprueba contenido real: 85 archivos, 17 clases y Flows. Estas comprobaciones no sustituyen la compilación ni la ejecución de Salesforce.

## Pruebas Apex ejecutadas

La ejecución histórica de aceptación y seguimiento verificó tres clases y 28 métodos. La regresión de supervisión y planificación añade P09_SupervisionTest: cuatro clases, 46 métodos y sin SeeAllData para datos de negocio. El detalle de la ampliación figura más abajo:

| Grupo | Verificado en Salesforce |
| --- | --- |
| Distribución | Rutas A/B, NO_MATCH, NO_ELIGIBLE, recuperación, repetición y discrepancias |
| Configuración real | `deployedInactiveRuleOnUpdate` invoca la regla desplegada, incluida falta de elegibles y repetición; no utiliza el gateway simulado |
| Masivo | Distribución mixta de 200: 134 distribuidos y 66 sin coincidencia; aceptación y seguimiento de 200 con reenvío |
| Aceptación | Elegible, repetición, otro propietario, revisión obsoleta, no miembro con acceso y comercial deshabilitado |
| Seguimiento | Task completada, actor real, fecha y resultado, reenvío, contenido modificado con misma clave y nueva actuación similar |
| Plazos y cierre | Fechas inválidas, vencimientos, cierre comercial, estado nativo cerrado configurado y conversión real aislada de Lead |
| Seguridad | Permiso de negocio, CRUD Task separado, Describe y USER_MODE para FLS, invocables directos y escritura externa protegida |
| Integridad | Inmutabilidad de decisiones y Tasks de seguimiento, autoridad de borrado limitada y reversión tras fallo intermedio |
| Disponibilidad | Deshabilitar recepción no elimina la gestión existente ni altera el historial |

Los fixtures utilizan Minimum Access - Salesforce, no un perfil administrativo como sustituto de restricciones. Los usuarios y datos son transaccionales y desaparecen al terminar. Las pruebas de rutas simuladas se distinguen expresamente de la prueba de regla real. El caso de falta de acceso por registro no pudo acreditarse en el entorno compartido por su OWD ReadWriteTransfer; posteriormente se verificó en la scratch org aislada con Lead privado y actores restringidos; runAs por sí solo no se presenta como prueba de CRUD/FLS.

Para repetir solo cuando haya cambios relevantes:

```powershell
python scripts/leads.py test --org ALIAS_P09
```

## Datos ficticios y distribución

```powershell
python scripts/leads.py seed --org ALIAS_P09
python scripts/leads.py seed --org ALIAS_P09
```

Se conservan cuatro claves estables, Company = P09 FICTICIO, sin correos ni teléfonos. Cargar de nuevo inserta solo ausentes; no restaura criterios, asignaciones ni actuaciones.

En datos inicialmente nuevos:

1. Procesar A (NORTE/SOFTWARE) y B (SUR/SERVICIOS) mediante `/flow/P09_ProcessLead?recordId=ID_LEAD`; verificar cola A/B, QUEUED, fecha e historial.
2. Procesar NONE (NORTE/SERVICIOS): PENDING, NO_MATCH y cola de incidencias.
3. Deshabilitar temporalmente solo las habilitaciones comerciales propias del equipo A, conservando su valor previo. Procesar EMPTY: PENDING, NO_ELIGIBLE, candidato A y propietario incidencias. Repetir y comparar revisión/historial.
4. Restaurar las habilitaciones comerciales propias y procesar EMPTY: cola A, una nueva decisión de resolución, sin duplicados al repetir.
5. Repetir distribuidos: propietario, fechas e historial permanecen. Revisar cambios de datos/elegibilidad sin reasignación automática.

En esta ejecución se verificaron esas rutas y la recuperación conservando datos. Después, NONE se corrigió a SOFTWARE para resolver NO_MATCH y ensayar distribución frente a aceptación; su historial anterior sigue disponible. El estado actual de las cuatro demos refleja su recorrido, no una carga vacía.

## Demostración por interfaz

Usar un comercial con P09_Receiver directo, licencia compatible, membresía directa y habilitación, conforme a [PERMISSIONS](PERMISSIONS.md). Las cuatro demos actuales ya están aceptadas y conservan cuatro Tasks completadas en total. Para observar una transición nueva, crear un ficticio con Company = P09 FICTICIO, clave P09- única, territorio NORTE y especialidad SOFTWARE, sin datos de contacto; procesarlo mediante el Flow de distribución y conservarlo identificado para su revisión. La carga repetida no restablece las cuatro demos. Con un Lead distribuido aún no aceptado:

1. Abrir **Distribución y seguimiento de leads → Candidatos → Pendientes de aceptar**. Las listas respetan la visibilidad nativa; la autorización de cola se vuelve a comprobar al guardar. La base ReadWriteTransfer puede mostrar registros de más equipos sin autorizar su aceptación.
2. Abrir **Gestión comercial**, elegir Lead y **Aceptar gestión**. Leer el estado y confirmar en la siguiente pantalla. Comprobar propiedad, actor, fecha y primer vencimiento.
3. Volver a **Gestión comercial**, elegir el mismo Lead y **Registrar seguimiento completado**. Seleccionar tipo, resultado y fecha futura hasta el máximo configurado; observación opcional. Para Cierre comercial dejar vacía la próxima fecha.
4. Comprobar éxito; consultar **Mis leads aceptados**, su último resultado y vencimiento, **Tareas** para la actuación y **Decisiones de leads** para distribución/aceptación. Una Task sin marcas del circuito no altera el resumen.
5. Reabrir aceptación ya realizada: no debe reiniciar fechas. Una pantalla obsoleta o una operación indebida debe mostrar rechazo sin efectos parciales.

La pestaña web usa `/flow/P09_CommercialDesk`, sin dominio incrustado ni LWC. También se pueden abrir los Flows individuales con `recordId`. No hace falta modificar páginas Lead compartidas.

Se completó este recorrido con B desde el Chrome existente: aceptación y seguimiento, además del rechazo visible de resultado vacío. La captura privada es `.local/ui-followup.png`. El marco nativo requirió activar su botón mediante el evento del elemento durante la automatización. La sesión era administrativa; la experiencia persistente restringida se acreditó posteriormente en la scratch org aislada. Los avisos CSP/unload de la plataforma/extensiones se conservaron como contexto, sin cambiar CSP global. No se declara una auditoría completa de accesibilidad o dispositivos móviles.

## Demostración técnica complementaria

```powershell
python scripts/demo_engagement.py --org ALIAS_P09
```

Utiliza la identidad administrativa explícita para la carga técnica y acciones REST nativas para el circuito. Reutiliza las cuatro claves, conserva asignaciones existentes y no reinicia ni borra datos. Comprueba carga repetida, rutas, falta de elegibles y recuperación cuando siguen pendientes, aceptación repetida, seguimiento, reenvío y solicitudes inválidas. Si ya existe una Task en A, conserva esa actuación y no pretende repetir los casos nuevos que ya no pueden reconstruirse sin borrar. El informe indica el alcance real de cada ejecución. No sustituye a la interfaz comercial restringida.

## Concurrencia mediante transacciones independientes

Las acciones REST no requieren Author Apex en los comerciales. Para ensayos restringidos, asignar P09_ApiAccess y registrar expresamente ambos alias en `.local/target.json`, correspondientes al mismo desarrollo.

```powershell
python scripts/engagement_race.py --mode accept --org-a COMERCIAL_A --org-b COMERCIAL_B --lead-id ID_LEAD
python scripts/engagement_race.py --mode followup --org-a COMERCIAL_A --org-b COMERCIAL_A --lead-id ID_LEAD_ACEPTADO
python scripts/engagement_race.py --mode distribution-accept --org-a OPERADOR --org-b COMERCIAL_A --lead-id ID_LEAD_PENDIENTE
python scripts/engagement_race.py --mode followup-ownerchange --org-a COMERCIAL_A --org-b ADMINISTRACION --lead-id ID_LEAD_ACEPTADO
```

Cada ensayo usa un ficticio identificado P09-RACE o una de las cuatro demos; acepta solo Company P09 FICTICIO. Dos procesos CLI inician solicitudes REST distintas desde una barrera y verifican solapamiento temporal de las solicitudes. El intervalo incluye inicio de CLI: no demuestra por sí solo contención efectiva del bloqueo servidor ni todos los intercalados. Se contrastan las escrituras reales después de ambas respuestas.

Para aceptación, con dos actores distintos debe haber una transición y un conflicto; con el mismo actor, dos respuestas correctas y un solo evento. Para seguimiento repetido debe existir una sola Task. Distribución frente a aceptación debe conservar propietario y aceptación. El último modo intenta una transferencia ordinaria protegida: su rechazo acredita ese guard, no una reasignación supervisada autorizada ni un bypass administrativo.

Los resultados históricos figuran por modo en las evidencias. La carrera histórica del entorno compartido usó el mismo actor. La validación aislada posterior sí acredita A/B persistentes distintos, con un ganador y un conflicto recuperable. El procedimiento `scripts/concurrency.py` anterior sigue destinado solo a distribución con administración; no sustituye estos escenarios de aceptación y seguimiento.

## Conservación de la organización

Se compararon antes/después los registros Lead/Task ajenos al circuito, regla nativa Standard, estados Lead, OWD y licencias Salesforce. Permanecen iguales. Se revisaron automatizaciones antes de cargar, con Flow nativo previo inactivo, sin triggers/workflows Lead/Task aplicables anteriores. Los datos no tienen destinatarios reales y las colas no envían notificaciones. No se ejecutó retirada de demos; las opciones de limpieza requieren una decisión expresa de retirada en el entorno compartido.


## Recorrido supervisado

Con P09_Supervisor y acceso efectivo al Lead:

1. Revisar **Supervisión de leads abiertos**, **Aceptaciones vencidas**, **Seguimientos vencidos**, **Sin coincidencia**, **Sin elegibles**, **Elegibilidad perdida**, **Criterios modificados** y **Propiedad por regularizar**. Las vistas muestran propietario, equipo operativo, causas, vencimientos, actividad vigente/histórica, última decisión y revisión.
2. Abrir **Supervisión de leads**, elegir Lead y **Revisar incidencias**. Confirmar; repetir y comprobar que no se duplica una situación persistida sin cambios. No confundir la última detección con las fórmulas consultadas en este instante.
3. Elegir **Reasignar con motivo**. Seleccionar equipo; dejar comercial vacío para su cola o elegir uno de los elegibles devueltos por el servidor. Escribir motivo de hasta 255 caracteres y confirmar. Una pantalla obsoleta, destino equivalente o destinatario no elegible debe rechazarse sin efectos parciales.
4. Comprobar aceptación pendiente, nueva fecha límite y ausencia de vencimiento operativo anterior. La decisión mantiene origen, destino, autor, momento, motivo y fechas históricas. El fundamento de distribución no cambia.
5. Con el destinatario, abrir **Gestión comercial**, aceptar expresamente y registrar una nueva actuación completada. Una asignación directa a persona tampoco equivale a aceptación. Comprobar que Tasks previas conservan actor/propietario y que el seguimiento vigente tiene otra clave de asignación.

Demostración técnica complementaria, conservando datos:

```powershell
python scripts/demo_supervision.py --org ALIAS_P09
```

Usa el ficticio estable P09-RACE-F3-DEMO. Demuestra distribución → aceptación → seguimiento → pérdida de elegibilidad propia detectada sin reasignación automática → restauración de habilitación → reasignación con motivo → nueva aceptación → nuevo seguimiento. No fabrica un vencimiento temporal ni cambia usuarios ajenos. Restaura la habilitación propia mediante finally y conserva las dos Tasks. Si el recorrido ya fue reasignado, no lo reinicia; remite a su historial. Es una demo administrativa, su alcance se distingue de la experiencia restringida acreditada posteriormente en la scratch org aislada.

## Pruebas de supervisión

P09_SupervisionTest añade casos de revisión antes, exactamente en y después del vencimiento; resolución y repetición; causas simultáneas; controles ausentes; política nueva sin mover fechas previas; pérdida de elegibilidad; discrepancia externa; reasignación a cola y persona; motivo vacío/largo; destinatario inválido; pantalla obsoleta; reenvío histórico; Task de generación anterior; nueva aceptación por otro actor aislado; consulta Task con USER_MODE; escritura directa; reversión y lote de 200. Incluye contextos Batch y Schedulable nativos de prueba y configuración repetida.

Los fixtures de reloj/fechas y bypass de propietario son privados de tests: no demuestran una vía administrativa real que eluda el trigger ni un reloj alterado en la organización. La comprobación de FLS utiliza Describe y el cargador USER_MODE real, separada de las comprobaciones de permiso de negocio; no se da por demostrada por runAs. El contexto programado en Test.stopTest tampoco sustituye la observación de una planificación real fuera de tests.

## Evaluador corregido y carreras autorizadas

Las cinco regresiones locales de tests/test_race.py evitan que ambas operaciones fallidas y cero Tasks acrediten followup-ownerchange. Ese escenario exige seguimiento correcto, una nueva Task coherente y conservación de propietario/aceptación, con transferencia ordinaria explícitamente rechazada. Respuestas sin estructura válida son inconclusas; conflictos y fallos técnicos se distinguen.

Para el intento ordinario protegido:

```powershell
python scripts/engagement_race.py --mode followup-ownerchange --org-a COMERCIAL --org-b ADMINISTRACION --lead-id ID_LEAD_ACEPTADO
```

Las carreras de reasignación permitida usan otro procedimiento:

```powershell
python scripts/seed_supervision_races.py --org ALIAS_P09
python scripts/supervision_race.py --mode reassign --org-a RESPONSABLE_A --org-b RESPONSABLE_B --lead-id ID_PENDIENTE
python scripts/supervision_race.py --mode reassign-repeat --org-a RESPONSABLE_A --org-b RESPONSABLE_A --lead-id ID_PENDIENTE
python scripts/supervision_race.py --mode reassign-accept --org-a RESPONSABLE_A --org-b COMERCIAL --lead-id ID_PENDIENTE
python scripts/supervision_race.py --mode followup-reassign --org-a COMERCIAL --org-b RESPONSABLE_A --lead-id ID_ACEPTADO
python scripts/supervision_race.py --mode review-followup --org-a RESPONSABLE_A --org-b COMERCIAL --lead-id ID_ACEPTADO
python scripts/supervision_race.py --mode review-accept --org-a RESPONSABLE_A --org-b COMERCIAL --lead-id ID_PENDIENTE
```

Cada fixture se conserva; no se restablece una asignación consumida. Las seis claves e IDs quedan en .local/supervision-race-leads.json. La carrera de reasignación nueva admite un ganador y un conflicto; repetir la misma clave conserva un único evento y resultado. Frente a seguimiento o aceptación, los efectos deben corresponder a la asignación ganadora. Ambas solicitudes fallidas nunca acreditan el recorrido.

Las carreras de revisión REST usan la entrada manual del servicio que comparte la lógica y el bloqueo con el lote. Se distinguen de observar el disparo Cron real: no acreditan por sí solas un solapamiento real del trabajo programado con una actuación. Un intervalo CLI solapado tampoco demuestra contención del bloqueo ni todos los intercalados servidor. Resultados y limitaciones efectivamente observados figuran en las evidencias históricas de supervisión.


## Demostración final independiente

El conjunto `P09-FINAL-A`, `B`, `NONE`, `EMPTY` y `WAIT`, todos Company = P09 FICTICIO y sin contactos, se mantiene separado de las cuatro demos y de las carreras anteriores. El procedimiento no borra registros, no recrea actuaciones ni escribe fechas protegidas.

```powershell
python scripts/demo_final.py --org ALIAS_P09 --allow-own-availability-toggle
python scripts/demo_final.py --org ALIAS_P09
python scripts/demo_final.py --org ALIAS_P09 --observe
```

La primera ejecución necesita una cuenta técnica expresamente designada para la demostración, con permisos de operación, recepción, supervisión y configuración; no demuestra separación restringida. Debe ser el único elegible de la cola A de demostración. La opción permite deshabilitar temporalmente **solo su propia habilitación comercial**, comprobar el caso sin elegibles y restaurarla en finally. Si hay otros elegibles, el procedimiento se detiene y no los modifica. No usarlo para deshabilitar comerciales ajenos ni durante una operación comercial real.

| Paso | Registro y resultado que consultar |
| --- | --- |
| Clasificar | A y WAIT → equipo A; B → equipo B, pendientes de aceptación |
| Sin coincidencia | NONE → NO_MATCH; corrección explícita de especialidad → cola A; se conserva el evento anterior |
| Aceptar | A → propietario/actor de sesión, fecha y primer compromiso; repetir conserva el control |
| Seguir | A → Task completada ligada a la asignación inicial |
| Sin elegibles | EMPTY → NO_ELIGIBLE mientras está deshabilitado el único elegible; repetir conserva revisión; restaurar y procesar → cola A |
| Detectar | A → ELIGIBILITY persistido sin mover propietario, aceptación o vencimientos; repetir no duplica |
| Reasignar | A → cola B con motivo, nueva clave, aceptación pendiente y vencimiento nuevo; reenvío conserva la decisión |
| Gestionar de nuevo | A → aceptación expresa y segunda Task completada; se conservan ambos actores/fechas y claves históricas |
| Consultar | Última decisión desde Lead; Decisiones de leads y Task para origen, destino, motivo y dos asignaciones |
| Repetir carga | Cero inserciones y conservación del recorrido ya completado; no se recrean los pasos consumidos |

Las nuevas ejecuciones escriben los informes privados `lead-journey-initial.json` y `lead-journey-latest.json`, con checkpoints, estados, Tasks y decisiones. El segundo se actualiza al observar; el primero conserva la ejecución inicial. Los informes históricos `phase4-demo-initial.json` y `phase4-demo-latest.json` no se trasladan ni sobrescriben. Si existe el inicial histórico, se conserva como fuente de esa ejecución. La carga no depende de esos archivos para resolver identidades o preservar el estado: utiliza claves persistentes del destino. Si el recorrido se interrumpe, conserva lo completado y reanuda las fases restantes; los fallos no se presentan como demo terminada.

### Vencimientos: prueba controlada y observación real

Los métodos `acceptanceBoundaryRepeatedReviewAndResolution` y `followupBoundaryAndEligibilityRemainSeparate` de P09_SupervisionTest usan un reloj privado visible solo para tests: un segundo antes, exactamente en la fecha y un segundo después. Comprueban la comparación estricta, las causas, la repetición, la resolución y la conservación de fechas. Sus fixtures y usuarios son transaccionales; no alteran el reloj ni las fechas de los Leads persistentes.

WAIT conserva su plazo real desde la distribución. Para observar posteriormente un vencimiento natural, consultar Aceptaciones vencidas y revisar WAIT después de esa fecha, sin editar su control. La observación de hoy y los tests temporales se registran por separado en las evidencias finales. La detección real ELIGIBILITY del recorrido no se etiqueta como ACCEPTANCE_OVERDUE o FOLLOWUP_OVERDUE.

### Guía breve por interfaz

1. Abrir **Distribución y seguimiento de leads → Candidatos → Supervisión de leads abiertos**, localizar `P09-FINAL-A` y comprobar en su fila equipo operativo, propietario, aceptación y última decisión. B, NONE, EMPTY y WAIT explican los casos complementarios.
2. Abrir **Decisiones de leads** y filtrar por el Lead A: distribución, aceptaciones, revisión y reasignación con motivo. NONE y EMPTY conservan los eventos de incidencia y resolución.
3. Consultar las Tasks de A: dos actuaciones completadas con claves de asignación diferentes; la anterior conserva propietario, autor y fecha.
4. Abrir **Supervisión de leads** para revisar estado/causas. Una reasignación adicional es otra decisión real: necesita motivo y nueva aceptación; no es necesaria para repetir la carga.
5. Para demostrar restricciones reales, utilizar sesiones comerciales/responsable separadas y repetir las denegaciones directas de C7. La sesión administrativa compartida conserva su alcance histórico; la validación aislada posterior acredita las sesiones restringidas.

La aceptación de los nueve criterios, la planificación observada y los límites de concurrencia están en [resultados históricos de instalación](evidence/phase4-results.md).


## Validación aislada completada

La [guía reproducible](ISOLATED_VALIDATION.md) utiliza siete ficticios P09-RACE-ISO-, cuatro identidades reales y acceso privado propio de la scratch org. No requiere reconvertir usuarios ni modificar la compartición compartida.

Resultados: 56 pruebas locales, 27 fuentes Apex sin errores de sintaxis, conversión 85 archivos/162 miembros; primera instalación 162 componentes/46 métodos y regresión final 46/46, cobertura propia 673/686. Las cuatro clases finales se ejecutan secuencialmente para evitar la colisión observada de GroupMember en testSetup. Los fixtures mínimos realizan las acciones de negocio; una identidad transaccional administrativa solo prepara compartición acotada de esos fixtures.

JOURNEY se completó por interfaz A → responsable → B con dos Tasks cerradas; INELIGIBLE completa el circuito API con cinco reenvíos conservados. La matriz negativa contiene 31 casos y un Lead existente inaccesible a ambos comerciales. La carrera A/B deja una aceptación y un evento; B puede perder acceso legítimamente sin ampliar sus permisos. La planificación aislada disparó tanto una sonda como su horario diario real y ambos lotes terminaron sin errores. [Matriz C1–C9 y evidencia pública](evidence/isolated-validation-results.md).

## Etiquetas locales y muestras compatibles

Los metadatos locales usan **Distribución y seguimiento de leads**, **Gestión comercial** y **Supervisión de leads**. Las evidencias de `docs/evidence` conservan las etiquetas observadas en sus sesiones originales; esta revisión no acredita una actualización de interfaz en Salesforce. Las guías actuales usan `scripts/leads.py` y `config/leads-validation-scratch-def.json`; las rutas antiguas de las evidencias se reproducen desde sus referencias Git históricas.

| Clave estable de demo | Nombre de una muestra nueva |
| --- | --- |
| `P09-DEMO-A` | Alba Serrano |
| `P09-DEMO-B` | Bruno Molina |
| `P09-DEMO-NONE` | Clara Vega |
| `P09-DEMO-EMPTY` | Diego Santos |

El recorrido independiente usa Elena Rivas (A), Fabio Montes (B), Gloria Vidal (NONE), Hugo Campos (EMPTY) e Inés Soler (WAIT), manteniendo `P09-FINAL-` como prefijo. La carga supervisada usa Sofía Torres con sus claves históricas. Consultar por la clave o por el ID conservado, ya que las muestras existentes pueden seguir mostrando la clave como nombre. Cargar de nuevo solo inserta ausentes y nunca renombra ni reinicia registros existentes.

`P09_Integrity` y `P09_Distribution` conservan el prefijo `P09-` como límite del circuito. La limpieza exige simultáneamente una de las cuatro claves exactas de demo y Company = `P09 FICTICIO`; el nombre visible no participa. Los conjuntos FINAL y RACE, una clave diferente o una compañía ajena quedan fuera de esa limpieza. Esta selección se comprueba localmente; no se ejecutaron cargas ni retiradas en esta revisión.
