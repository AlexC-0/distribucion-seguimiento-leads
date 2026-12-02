# Pruebas y demostración

## Resultados y alcance

El [resumen de evidencias](evidence/phase2-results.md) registra el despliegue final y los ensayos reales. [STATUS](STATUS.md) distingue resultados ejecutados y aceptación pendiente. Los informes completos de Salesforce, IDs, identidades y capturas se conservan en `.local`, excluida de Git.

```powershell
npm test
python scripts/check_package.py
```

Resultado local: 18 pruebas Python y análisis de 18 archivos Apex, sin errores. La conversión se realiza fuera de `.local` y comprueba contenido real: 61 archivos, 10 clases y Flows. Estas comprobaciones no sustituyen la compilación ni la ejecución de Salesforce.

## Pruebas Apex ejecutadas

El despliegue ejecutó las tres clases, con 28 métodos correctos y sin SeeAllData para datos de negocio:

| Grupo | Verificado en Salesforce |
| --- | --- |
| Distribución | Rutas A/B, NO_MATCH, NO_ELIGIBLE, recuperación, repetición y discrepancias |
| Configuración real | `deployedInactiveRuleOnUpdate` invoca la regla desplegada, incluida falta de elegibles y repetición; no utiliza el gateway simulado |
| Masivo | Distribución mixta de 200: 134 distribuidos y 66 sin coincidencia; aceptación y seguimiento de 200 con reenvío |
| Aceptación | Elegible, repetición, otro propietario, revisión obsoleta, no miembro con acceso y comercial deshabilitado |
| Seguimiento | Task completada, actor real, fecha y resultado, reenvío, contenido modificado con misma clave y nueva actuación similar |
| Plazos y cierre | Fechas inválidas, vencimientos, cierre comercial, estado nativo cerrado configurado y conversión real aislada de Lead |
| Seguridad | Permiso de negocio, CRUD Task separado, Describe y USER_MODE para FLS, invocables directos y escritura externa protegida |
| Integridad | Inmutabilidad de decisiones y Tasks P09, autoridad de borrado limitada y reversión tras fallo intermedio |
| Disponibilidad | Deshabilitar recepción no elimina la gestión existente ni altera el historial |

Los fixtures utilizan Minimum Access - Salesforce, no un perfil administrativo como sustituto de restricciones. Los usuarios y datos son transaccionales y desaparecen al terminar. Las pruebas de rutas simuladas se distinguen expresamente de la prueba de regla real. El caso de falta de acceso por registro permanece pendiente por OWD; runAs por sí solo no se presenta como prueba de CRUD/FLS.

Para repetir solo cuando haya cambios relevantes:

```powershell
python scripts/p09.py test --org ALIAS_P09
```

## Datos ficticios y distribución

```powershell
python scripts/p09.py seed --org ALIAS_P09
python scripts/p09.py seed --org ALIAS_P09
```

Se conservan cuatro claves estables, Company = P09 FICTICIO, sin correos ni teléfonos. Cargar de nuevo inserta solo ausentes; no restaura criterios, asignaciones ni actuaciones.

En datos inicialmente nuevos:

1. Procesar A (NORTE/SOFTWARE) y B (SUR/SERVICIOS) mediante `/flow/P09_ProcessLead?recordId=ID_LEAD`; verificar cola A/B, QUEUED, fecha e historial.
2. Procesar NONE (NORTE/SERVICIOS): PENDING, NO_MATCH y cola de incidencias.
3. Deshabilitar temporalmente solo las habilitaciones P09 propias del equipo A, conservando su valor previo. Procesar EMPTY: PENDING, NO_ELIGIBLE, candidato A y propietario incidencias. Repetir y comparar revisión/historial.
4. Restaurar las habilitaciones P09 propias y procesar EMPTY: cola A, una nueva decisión de resolución, sin duplicados al repetir.
5. Repetir distribuidos: propietario, fechas e historial permanecen. Revisar cambios de datos/elegibilidad sin reasignación automática.

En esta ejecución se verificaron esas rutas y la recuperación conservando datos. Después, NONE se corrigió a SOFTWARE para resolver NO_MATCH y ensayar distribución frente a aceptación; su historial anterior sigue disponible. El estado actual de las cuatro demos refleja su recorrido, no una carga vacía.

## Demostración por interfaz

Usar un comercial con P09_Receiver directo, licencia compatible, membresía directa y habilitación, conforme a [PERMISSIONS](PERMISSIONS.md). Las cuatro demos actuales ya están aceptadas y conservan cuatro Tasks completadas en total. Para observar una transición nueva, crear un ficticio con Company = P09 FICTICIO, clave P09- única, territorio NORTE y especialidad SOFTWARE, sin datos de contacto; procesarlo mediante el Flow de distribución y conservarlo identificado para su revisión. La carga repetida no restablece las cuatro demos. Con un Lead distribuido aún no aceptado:

1. Abrir **P09 Distribución de leads → Candidatos → P09 Pendientes de aceptar**. Las listas respetan la visibilidad nativa; la autorización de cola se vuelve a comprobar al guardar. La base ReadWriteTransfer puede mostrar registros de más equipos sin autorizar su aceptación.
2. Abrir **Gestión comercial P09**, elegir Lead y **Aceptar gestión**. Leer el estado y confirmar en la siguiente pantalla. Comprobar propiedad, actor, fecha y primer vencimiento.
3. Volver a **Gestión comercial P09**, elegir el mismo Lead y **Registrar seguimiento completado**. Seleccionar tipo, resultado y fecha futura hasta el máximo configurado; observación opcional. Para Cierre comercial dejar vacía la próxima fecha.
4. Comprobar éxito; consultar **P09 Mis leads aceptados**, su último resultado y vencimiento, **Tareas** para la actuación y **Decisiones P09** para distribución/aceptación. Una Task sin marcas del circuito no altera el resumen.
5. Reabrir aceptación ya realizada: no debe reiniciar fechas. Una pantalla obsoleta o una operación indebida debe mostrar rechazo sin efectos parciales.

La pestaña web usa `/flow/P09_CommercialDesk`, sin dominio incrustado ni LWC. También se pueden abrir los Flows individuales con `recordId`. No hace falta modificar páginas Lead compartidas.

Se completó este recorrido con B desde el Chrome existente: aceptación y seguimiento, además del rechazo visible de resultado vacío. La captura privada es `.local/ui-followup.png`. El marco nativo requirió activar su botón mediante el evento del elemento durante la automatización. La sesión era administrativa; la experiencia persistente restringida queda pendiente. Los avisos CSP/unload de la plataforma/extensiones se conservaron como contexto, sin cambiar CSP global. No se declara una auditoría completa de accesibilidad o dispositivos móviles.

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

Los resultados actuales figuran por modo en las evidencias. La carrera con dos comerciales distintos sigue pendiente por falta de identidades compatibles disponibles. El procedimiento `scripts/concurrency.py` anterior sigue destinado solo a distribución con administración; no sustituye estos escenarios de la entrega 2.

## Conservación de la organización

Se compararon antes/después los registros no P09 de Lead/Task, regla nativa Standard, estados Lead, OWD y licencias Salesforce. Permanecen iguales. Se revisaron automatizaciones antes de cargar, con Flow nativo previo inactivo, sin triggers/workflows Lead/Task aplicables anteriores. Los datos no tienen destinatarios reales y las colas no envían notificaciones. No se ejecutó retirada de demos; las opciones de limpieza requieren una decisión expresa de retirada en el entorno compartido.
