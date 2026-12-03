# Estado V1

Revisión: 3 de diciembre de 2026. **Cierre técnico de V1 formalizado en esta fecha.** La revisión de la referencia publicada `84d71a4` contrasta la validación aislada y la matriz C1–C9, sin pendientes materiales dentro del alcance V1. Quedan acreditadas primera instalación, actores persistentes separados, interfaz restringida, carrera A/B y Lead realmente privado. [Resultados y matriz C1–C9](evidence/isolated-validation-results.md).

## Referencia y destinos

Repositorio `distribucion-seguimiento-leads`, rama `main`, remoto `https://github.com/AlexC-0/distribucion-seguimiento-leads.git`. La validación aislada partió de `89d9503a4639f900ecc9f23ea0aa92583751edf0`, con árbol e índice iniciales limpios. La referencia publicada que sustenta el cierre es `84d71a4381228c96b624a5b36133481a59cb7932`, coincidente con HEAD y origin/main al iniciar esta formalización documental; árbol e índice también estaban limpios.

La Developer Edition compartida `p09-leads-dev` se identificó expresamente y actúa como Dev Hub. La activación nativa de Dev Hub fue el único cambio de configuración compartida requerido. No se habilitaron empaquetado ni otras funciones. `.local/target.json` conserva exactamente su contenido y sigue designando el entorno compartido.

La scratch org **p09-validation**, Enterprise de 30 días, se creó una sola vez desde definición mínima, sin copiar datos ni metadatos de la Developer Edition. Su registro nativo del Dev Hub acredita identidad diferente, actividad y **caducidad el 2 de enero de 2027**. Cinco licencias Salesforce provisionadas: cuatro usadas y una libre. Lead privado interna/externamente, dos comerciales al mismo nivel y un responsable separado, todos con perfil mínimo Salesforce. Administración/observación/ejecución utiliza una cuarta identidad.

## Comportamiento y comprobaciones

Distribución por regla propia inactiva, incidencias sin coincidencia/elegibles, conservación al repetir, aceptación expresa, Task completada, supervisión y reasignación motivada con nueva generación. Apex conserva bloqueo, USER_MODE y comprobación de permisos efectivos; Flow proporciona las pantallas nativas. La planificación solo revisa y no reasigna automáticamente ni envía comunicaciones.

- Primera instalación: **162 componentes, 46 métodos Apex, cero errores**. Los fixtures se corrigieron para Lead privado y estados de cierre del destino. La lógica productiva de autorización no se relajó.
- Regresión final nativa: **46/46** métodos en cuatro clases secuenciales; cobertura propia **673/686 líneas, 98,10 %**. Un intento paralelo previo tuvo un bloqueo de GroupMember en preparación; la ejecución secuencial evita esa colisión sin cambiar ajustes globales.
- Verificación local: **56 pruebas Python**, sintaxis de **27 archivos Apex**, conversión correcta de **85 archivos y 162 miembros** del manifiesto.
- Cuatro sesiones API contrastadas con sus identidades reales; tres perfiles restringidos sin administración ni acceso general a datos. **31 casos negativos** con estado conservado, incluida consulta/acciones por ID sobre un Lead existente inaccesible a ambos comerciales.
- Chrome actual: aceptación y seguimiento A; revisión y reasignación del responsable; nueva aceptación y seguimiento B. Identidad de página contrastada antes de actuar. Denegaciones comerciales y del supervisor, más Lead privado, observadas por interfaz.
- Carrera de aceptación A/B: dos solicitudes independientes inicialmente elegibles, una aceptación nueva, un propietario y una decisión coherentes; ganó A y el otro recibió conflicto recuperable. Repetir por el ganador conservó fechas e historial.
- Recorrido gráfico JOURNEY: dos Tasks cerradas de actores distintos y cinco decisiones; B puede consultar ambas actuaciones y todas las decisiones. Recorrido API separado con cinco reenvíos conservados y conflicto de clave con contenido diferente rechazado.

## Planificación y conservación

En la scratch org hay un único `P09_DailyReview`, a las 07:00 **America/Los_Angeles**, zona comprobada de su ejecutor; equivale actualmente a las 16:00 de Madrid. La instalación repetida conserva su ID. La sonda nativa disparó a las 14:26:29 UTC y terminó su lote a las 14:26:30. El horario diario disparó también por sí mismo el 3 de diciembre a las 15:00:01,978 UTC; su lote terminó a las 15:00:04, un fragmento de uno y cero errores. Siguiente fecha observada: 4 de diciembre a las 15:00 UTC. No son llamadas manuales presentadas como programación.

La Developer Edition compartida conserva **17 Leads y 12 Tasks**, política, membresías, habilitaciones, permisos asignados, reglas, estados, OWD y licencias. Su horario P09 permanece exactamente igual. Las definiciones de todos los trabajos ajenos permanecen iguales; dos trabajos de plataforma avanzaron naturalmente sus contadores y fechas durante la observación. Esa evolución se distingue de una modificación de configuración.

## Límites y revisión

El cierre técnico se limita al alcance V1, con C1–C9 verificados y sin pendientes materiales. Esta formalización documental se apoya en los resultados publicados: no añade funcionalidades ni nuevas ejecuciones de pruebas o cambios en organizaciones, datos o entornos. El entorno queda disponible hasta su caducidad; no se garantiza conservar sus datos después. [Recreación y pruebas](ISOLATED_VALIDATION.md), [evidencia pública estructurada](evidence/isolated-validation-summary.json) y resultados privados excluidos de Git sostienen la revisión posterior.

No se afirma implantación productiva, espera natural de todos los vencimientos, auditoría completa de accesibilidad/dispositivos ni todos los intercalados de concurrencia. Los límites temporales y lotes de 200 se verifican con tests; el solapamiento cliente no mide contención interna del servidor. Las evidencias de [entrega 4](evidence/phase4-results.md) conservan su contexto histórico y no sustituyen los resultados aislados.
