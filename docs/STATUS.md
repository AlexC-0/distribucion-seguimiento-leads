# Estado V1

Revisión: 3 de diciembre de 2026. **V1 implementada con validación pendiente.**

## Referencia y destino

Proyecto independiente: `C:/Users/kaosk/source/repos/distribucion-seguimiento-leads`, rama `main`, remoto `https://github.com/AlexC-0/distribucion-seguimiento-leads.git`. Al iniciar entrega 4, HEAD y origin/main correspondían a `2699f5202e36b186220828b0cb2d239bfaf79e31`; árbol e índice estaban limpios. La entrega 3 ya estaba publicada. Las frases de estado anteriores sobre cambios sin publicar describían el inicio de aquella fase y se sustituyen por esta referencia actual.

Destino explícito `p09-leads-dev`, contrastado con `.local/target.json`: misma Developer Edition compartida. API fuente 65.0. Licencias Salesforce: cuatro usadas de cuatro; las plazas Salesforce Platform restantes no sustituyen Lead. OWD Lead: ReadWriteTransfer. Solo una identidad persistente tiene asignaciones P09; combina los roles técnicos de demostración. Los alias de otros proyectos no autorizan reutilizar esos destinos o identidades.

## Funcionalidad implementada

Distribución por regla estándar propia inactiva, incidencias sin coincidencia/elegibles, conservación al repetir, aceptación expresa, actuaciones Task completadas y plazos naturales, supervisión de causas simultáneas, reasignación con motivo y nueva aceptación. La asignación vigente mantiene otra generación sin cambiar Tasks, actores, fundamento original o fechas históricas. Las listas explican propietario, equipo, estado, causas, vencimientos y última decisión.

Apex mantiene autoridad transaccional, bloqueo, lectura USER_MODE posterior y permisos efectivos. Flow ofrece las operaciones guiadas y el servicio vuelve a comprobar al guardar. Supervisión, recepción, administración y automatización tienen permisos separados. La planificación diaria revisa, sin reasignación automática ni comunicaciones.

## Entrega 4

- README actualizado a la arquitectura y recorrido implementados; codificación reparada en documentación afectada y revisión de etiquetas propias.
- Navegación nativa Lead/Task explícita por función; habilitación inicial que conserva una disponibilidad existente.
- Verificación de todos los miembros del paquete convertido, incluidos los hijos de los objetos propios; rechazo de paquetes incompletos.
- Procedimiento de actualización que pausa únicamente el horario P09 verificado, distingue validación/despliegue y restaura la planificación.
- Cinco claves P09-FINAL independientes de las demos anteriores, carga repetible y recorrido conservado.
- Matriz C1–C9 y ficha técnica de evidencia. Resultados actuales en [phase4-results](evidence/phase4-results.md); evidencias históricas en [entrega 2](evidence/phase2-results.md) y [entrega 3](evidence/phase3-results.md).

## Planificación observada

La primera ejecución diaria ya se observó: CronTrigger registró un disparo el 3 de diciembre de 2026 a las 07:05:53 Europe/Paris y el Batch terminó a las 07:06:00, un fragmento de uno y cero errores. La raíz ScheduledApex recurrente permanecía Queued para futuras ejecuciones; no se interpreta como lote pendiente. La siguiente fecha observada era el 4 de diciembre a las 07:00. El disparo y la terminación del lote se documentan por separado de la sonda histórica.

Antes de la demostración final se compararon 12 P09 abiertos en selección administrativa, USER_MODE y acceso de lectura/edición: 12/12/12. Repetir instalación devolvió el mismo trabajo. Este resultado corresponde al ejecutor administrativo designado y a la compartición actual; no se extrapola a otra instalación. Después de la demo se contrastaron 17/17/17, con igual lectura y edición efectivas. La actualización retiró el trabajo propio anterior y reinstaló otro con la misma configuración; queda uno activo y su repetición conserva el nuevo ID. La ejecución de esta mañana pertenece al trabajo anterior; el nuevo espera al 4 de diciembre a las 07:00.

Default Workflow User pertenece a otro ámbito compartido y no recibe permisos P09. P09_DailyReview Flow permanece Draft; el horario operativo corresponde a P09_ReviewSchedule/P09_ReviewBatch. Los trabajos ajenos se conservan.

## Pendientes materiales

1. Interfaz con comercial persistente de mínimo acceso.
2. Aceptación concurrente entre dos comerciales distintos, elegibles en la misma cola.
3. Denegación directa y por interfaz sobre un Lead realmente inaccesible.
4. Separación persistente efectiva entre comercial, responsable y administración.
5. Primera instalación en un desarrollo vacío autorizado, diferenciada de conversión y actualización del destino actual.

Intervención mínima: un destino de desarrollo aislado expresamente autorizado con identidades Salesforce compatibles disponibles para dos comerciales y un responsable separado, además del acceso administrativo de instalación. Debe permitir un escenario de Lead privado inaccesible al comercial. No se reconvierten usuarios ajenos, compran licencias ni cambian perfiles/OWD del entorno compartido para fabricar las condiciones.

Los fixtures Minimum Access de Apex comprueban roles, CRUD/FLS e invocables directos y desaparecen al terminar; no son sesiones persistentes. Las carreras REST históricas verifican efectos de transacciones independientes del mismo actor; no acreditan dos comerciales, contención interna medida ni todos los intercalados. El bypass externo de propietario se prueba en fixtures, sin atribuir un autor o momento desconocido a un cambio externo real.

Los vencimientos de la demostración temporal utilizan reloj aislado de tests. No se han alterado fechas protegidas del entorno para simular una espera real. La falta de esos recursos no elimina criterios del contrato ni convierte cobertura alta en cierre.


## Resultado final comprobado de entrega 4

Copia limpia: npm ci, 35 pruebas locales, sintaxis de 27 archivos Apex y conversión de 85 archivos/162 miembros correctos. Validación y actualización real: 162 componentes y 46 métodos Apex, cero errores; cobertura 674/686 (98,25%). Son actualizaciones del destino existente, sin demostrar primera instalación vacía.

Demo final: cinco Leads P09-FINAL y dos Tasks en dos asignaciones de A; repetición con cero inserciones y conservación exacta de Leads, Tasks e historial. Los 12 Leads y 10 Tasks anteriores permanecen iguales; total actual 17/12. Política, membresías, permisos asignados, licencias, OWD, estados, reglas y trabajos ajenos conservados. La matriz completa, el mantenimiento del horario y la corrección del cliente REST se registran en las evidencias finales. C7 y la primera instalación de C9 mantienen pendientes materiales.
