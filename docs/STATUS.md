# Estado de las entregas 1 y 2

Revisión: 2 de diciembre de 2026.

## Proyecto y destino

Carpeta independiente `distribucion-seguimiento-leads`, rama `main`, remoto `https://github.com/AlexC-0/distribucion-seguimiento-leads.git`. La base publicada es `2f506e4`; los cambios de esta fase permanecen en el árbol de trabajo. El índice y el historial no se han modificado.

El alias explícito `p09-leads-dev` identifica la Developer Edition abierta en Chrome, compartida con desarrollos anteriores. El ID comprobado y las identidades se conservan únicamente en `.local/target.json` y evidencias privadas. No se usa un destino predeterminado. API fuente 65.0; máxima disponible 68.0.

Las cuatro plazas Salesforce están ocupadas. Salesforce Platform no sustituye la licencia necesaria para Lead. La configuración persistente P09 utiliza solo la identidad administrativa designada, sus permisos propios, membresías y habilitación P09. Los usuarios comerciales de pruebas Apex son aislados y no permanecen después de ejecutarlas. No se han creado, desactivado ni reconvertido usuarios de otros proyectos.

## Entrega 1

Distribución y repetición comprobadas en Salesforce: rutas A/B, NO_MATCH, NO_ELIGIBLE, recuperación de pendientes, propietario final e historial. La regla propia permanece inactiva y se invoca por su ID resuelto por nombre; Standard sigue activa. El lote mixto de 200 y las denegaciones se ejecutaron en pruebas Apex.

La revisión detectó defectos de compilación/metadatos que las comprobaciones estructurales iniciales no habían acreditado: nombres de excepciones, relaciones lookup, FLS no admitidos, columna de propietario, esquema de campos de Screen Flow y acciones rápidas. Se corrigieron y el despliegue compila los componentes.

La ejecución nativa detectó además una reevaluación de asignación al guardar NO_ELIGIBLE. Se corrigió dentro de la misma regla con una entrada inicial de incidencias y retirada selectiva de esa marca al reintentar. Se conserva NO_MATCH y se verificó la regresión real, además de los fixtures. La corrección se introdujo en la política 2. La versión final 3 configura además el cierre nativo comprobado y alinea listas e indicadores de vencimiento, sin cambiar los plazos 24/72.

Veredicto: núcleo funcional verificado. La aceptación completa conserva pendientes las pruebas de experiencia comercial restringida y denegación por registro inaccesible indicadas abajo; no se declara cerrada sin ellas.

## Entrega 2

Implementados aceptación expresa y transferencia al actor, evento de aceptación, fechas protegidas, vencimiento inicial de 72 horas, seguimiento mediante Task estándar completada, resultados controlados, fecha futura limitada por política y excepción de cierre. No se duplica el seguimiento en el historial de decisiones.

Las acciones verifican permisos de negocio, CRUD/FLS, acceso al registro, propietario, estado y revisión después del bloqueo. La aceptación comprueba además elegibilidad actual. Deshabilitar nuevas asignaciones no retira derechos de gestión de un Lead ya aceptado. Los reenvíos conservan efectos y fechas; una nueva solicitud puede registrar una actuación legítima similar.

La aplicación incorpora una pestaña web nativa con Screen Flow, listas de pendientes/propios, consulta de decisiones y Tasks. Se ha completado aceptación y seguimiento desde el Chrome conectado con la identidad administrativa; también se comprobó resultado obligatorio. Esta demostración complementa las pruebas aisladas y no certifica una interfaz comercial restringida.

## Resultados ejecutados

- Despliegue final correcto: 109 componentes, 28 pruebas Apex, cero errores de componentes o pruebas. Cobertura por componente y resultados en [evidencias](evidence/phase2-results.md).
- Pruebas locales: 18 contratos Python, 18 archivos Apex analizados sin errores y conversión con 61 archivos reales, incluidas 10 clases y Flows.
- Doble carga ficticia conserva cuatro claves. Distribución, aceptación repetida y seguimiento repetido comprobados; en la demo A se conserva una sola Task.
- Ensayos REST independientes y simultáneos: sus resultados por escenario se detallan en las evidencias. No equivalen a probar todos los intercalados posibles.
- Comparación antes/después: Lead y Task ajenos a P09 siguen en cero; regla Standard, cuatro estados nativos, OWD Lead y uso de licencias permanecen iguales. No se modificaron configuraciones globales ni se enviaron comunicaciones reales.

## Pendientes concretos

1. Interfaz con una identidad comercial persistente de acceso mínimo y carrera de aceptación entre dos comerciales distintos. Se necesitan identidades Salesforce compatibles expresamente disponibles para P09; no se reutilizan usuarios ajenos para resolver el límite de plazas.
2. Denegación por Lead realmente inaccesible: la base global actual es ReadWriteTransfer. Se necesita un entorno de desarrollo con acceso más restrictivo; no se cambia OWD en esta organización compartida.
3. Un cambio de propietario por una vía que eluda los triggers y todos los intercalados de concurrencia no se dan por demostrados por un intento de transferencia ordinaria rechazado. Hay detección y reconciliación explícita, sin automatismo de supervisión todavía.

Las pruebas con Minimum Access - Salesforce comprueban Describe y USER_MODE, además de runAs. Acreditan los controles de permisos indicados en TESTING_AND_DEMO, sin sustituir esos pendientes de entorno. La segunda entrega queda implementada y desplegada con verificación técnica y demostración administrativa; su aceptación completa depende de las comprobaciones pendientes.

## Siguiente entrega

Supervisión de vencimientos, tratamiento de desatención y reasignación supervisada con motivo obligatorio, nueva aceptación y plazos coherentes. No hay temporizadores, avisos automáticos, reparto por carga ni reasignación automática en esta fase.
