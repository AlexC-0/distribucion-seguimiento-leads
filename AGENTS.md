# Instrucciones del proyecto

- Este directorio corresponde exclusivamente a P09 (distribución y seguimiento de leads). No modificar proyectos vecinos ni reutilizar sus configuraciones, identidades o datos por suposición.
- Mantener los nombres API y las claves persistidas propios identificados con P09; usar nombres funcionales en la interfaz, las muestras y las guías. Lead es el objeto comercial; no sustituirlo por un objeto propio.
- Antes de actuar sobre Salesforce, identificar expresamente un entorno de desarrollo para distribución y seguimiento de leads y consultar `docs/INSTALLATION.md`. No usar el destino predeterminado como autorización.
- Usar únicamente `manifest/package.xml` para el despliegue habitual. El paquete MDAPI `validation-access/mdapi` se aplica por separado solo después de comprobar en vivo el ID de scratch org contra su registro del Dev Hub; nunca al destino compartido ni desde el manifiesto habitual. La recuperación de inspección se conserva en `.local`, separada del código desplegable.
- No reemplazar reglas globales activas, perfiles, jerarquías ni políticas de acceso compartidas. No modificar valores globales de Lead.Status.
- No enviar comunicaciones reales ni crear o desactivar usuarios ajenos. Comprobar automatizaciones antes de cargar datos.
- La propiedad y la auditoría se modifican mediante el servicio controlado. Conservar bloqueo, comprobaciones USER_MODE, permisos de negocio y comprobación del propietario final.
- La regla estándar es la única configuración de rutas; la política versiona configuración y plazos, sin repetir criterios de asignación.
- Diferenciar comprobaciones locales, compilación, despliegue, pruebas y demostración. Mantener `docs/STATUS.md` con resultados reales y pendientes explícitos.
- La documentación, comentarios, interfaz y propuestas de cambios describen objetivos, decisiones y resultados técnicos en lenguaje neutral, sin atribuciones de elaboración ni reparto personal de tareas.
- No almacenar secretos, sesiones, conversaciones, volcados de usuarios ni evidencias privadas en archivos versionados.
- Convención de cambios: `tipo: descripción breve`, sin identificador del proyecto en el título; descripción basada en comportamiento implementado y validación real, sin firmas añadidas.
- No ejecutar operaciones de publicación ni modificar el índice o historial Git sin una instrucción específica posterior.

- Entregar siempre título y descripción en bloques de texto copiables separados.

Verificación local: `npm test` y conversión Salesforce del manifiesto. Las pruebas Apex se ejecutan solamente en el destino de desarrollo identificado.
