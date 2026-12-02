# Instalación en desarrollo

Los comandos se ejecutan desde la raíz de P09 y usan un alias explícito. El remoto es `https://github.com/AlexC-0/distribucion-seguimiento-leads.git`. El desarrollo comprobado usa `p09-leads-dev`, alias propio de la Developer Edition abierta y compartida con proyectos anteriores.

## 1. Identificar e inspeccionar

El destino debe estar designado para P09 y ser Developer Edition o sandbox. No usar una organización de otro proyecto solo porque esté autenticada. Si es compartida, confirmar qué identidades propias P09 pueden utilizarse; no crear o desactivar usuarios ajenos ni cambiar sus licencias.

```powershell
sf org list
python scripts/p09.py inspect --org ALIAS_P09
```

La inspección guarda organización, capacidades, licencias, identidades sin direcciones de correo, permisos de Lead, reglas, duplicados, validaciones, triggers y referencias de Flow en `.local/inspection.json`. Conserva los errores de consulta: cualquier consulta fallida necesita resolverse o inspeccionarse desde Setup antes de declarar completa la revisión.

La lista de Flows incluye todos los activos para revisar tanto referencias directas a Lead como subflows y rutas indirectas. Inspeccionar además workflows, auto-respuestas, acciones de correo, integraciones y notificaciones. Leer el código invocado por los triggers; la lista de triggers no demuestra por sí sola ausencia de efectos secundarios. Verificar el acceso por registro y la jerarquía existentes sin modificarlos.

Crear `.local/target.json` a partir de `config/target.example.json`: alias explícito, ID obtenido de Organization, propósito `P09 development` y comprobaciones de automatización/comunicaciones. Dejar los indicadores en falso hasta completar realmente la inspección. Este archivo identifica el destino de las operaciones; no es una credencial ni sustituye la revisión.

Para recuperar el estado pertinente antes de desplegar:

```powershell
python scripts/p09.py snapshot --org ALIAS_P09
```

El manifiesto de inspección recupera reglas y estructura Lead, workflows, Flows, triggers y acceso, exclusivamente a `.local/baseline`. Completar desde Setup la información no soportada por la edición o API y las reglas de duplicados. Nunca copiar esta recuperación completa a `force-app` ni desplegarla. El acceso a perfiles, licencias y permisos reales se revisa en la inspección y Setup, sin reemplazar perfiles.

## 2. Revisar requisitos y colisiones

- API 65.0 disponible; Lead estándar, Apex, Flow, colas, objetos y campos propios admitidos. Edición y límites suficientes.
- Ausencia de colisiones previas con nombres P09. Si existe P09, recuperar sus componentes antes de actualizarlos y conservar sus membresías.
- Al menos una identidad operativa de acceso mínimo y una comercial Salesforce compatible. Administración puede ser una identidad separada con capacidad de instalar metadatos. Para demostrar dos equipos, una misma identidad comercial P09 puede pertenecer directamente a ambos; otra configuración temporal puede dejar uno sin elegibles.
- Ningún perfil operativo tiene escritura sobre los campos protegidos ni administración de metadatos. No usar un administrador como prueba de restricciones.
- Estados comerciales cerrados identificados. La política versión 3 incluye `Closed - Not Converted`, comprobado en este destino. En otro destino verificar su valor API antes de instalar. Actualizar solo `P09_Policy.Default.ClosedStatuses__c` con valores API existentes, separados por `;`; alternativamente, usar expresamente `P09_Closed__c` para los ficticios. No modificar Lead.Status global.
- Ausencia de correos, invitaciones o comunicaciones reales por cualquier automatización aplicable. Los datos no incluyen contactos reales. No cambiar ajustes globales de comunicación para facilitar la prueba.

Si faltan plazas o identidades, no crear ni reconvertir usuarios ajenos. El despliegue y los ensayos ficticios con la identidad administrativa expresamente designada pueden comprobar el comportamiento técnico; no acreditan la experiencia comercial restringida. Mantener pendientes esas pruebas hasta disponer de identidades P09 compatibles.

## 3. Validar y desplegar solo P09

```powershell
npm ci --ignore-scripts --no-audit --no-fund
npm test
python scripts/p09.py validate --org ALIAS_P09
python scripts/p09.py deploy --org ALIAS_P09
```

La validación usa dry-run y pruebas especificadas; no instala. El despliegue usa únicamente `manifest/package.xml`, con `AssignmentRule:Lead.P09_Distribution` singular e inactiva. No se activa ni reemplaza la regla global, ni se cambian permisos globales, OWD o jerarquías. Los resultados completos quedan en `.local/validate-result.json` y `.local/deploy-result.json`. Comprobar éxito, componentes y resultados de pruebas; un archivo de resultado no acredita por sí solo un despliegue correcto.

Las pruebas crean identidades ficticias transaccionales con el perfil mínimo Salesforce. Requieren que exista ese perfil estándar; si está traducido con otro nombre, resolver su identidad mínima comprobada en el fixture, sin sustituirlo por un administrador. Los usuarios de test no se conservan tras las pruebas. Las pruebas que usan rutas simuladas no validan la regla desplegada; existe un método separado que sí la invoca.

## 4. Configurar identidades y acceso

Solo después de comprobar licencias e identidades seleccionadas:

1. Asignar `P09_Operator` a operación, `P09_Administrator` a administración/supervisión y `P09_Receiver` **directamente** a los comerciales elegidos. Este conjunto incluye aceptación, seguimiento, acceso a las clases/Flows y permisos nativos de Task. La administración P09 no sustituye los permisos nativos necesarios para instalar metadatos.
2. Añadir miembros directos a `P09_Team_A` y `P09_Team_B`. Añadir a operación/supervisión a las colas necesarias, incluida `P09_Incidents`, para que mantengan acceso al repetir. Un operador miembro de cola no es elegible si carece del permiso receptor y habilitación.
3. Añadir supervisores al grupo público `P09_Supervisors`. El grupo recibe lectura de historial; sus usuarios también necesitan el conjunto de permisos correspondiente y acceso Lead por las colas existentes.
4. Crear `P09_Commercial__c` con `User__c`, `UserKey__c` igual al ID de usuario de 18 caracteres y `Enabled__c`. Usar la pestaña propia o una copia local de `scripts/apex/enable-commercial.apex` con una identidad P09 explícita. No ejecutar el ejemplo con el ID nulo.
5. Abrir la aplicación **P09 Distribución de leads** y su pestaña **Gestión comercial P09**. La pestaña web nativa contiene selección de Lead y operaciones guiadas; las listas de pendientes/propios se consultan desde Candidatos. Usar sus pestañas Lead, Decisiones P09 y Habilitaciones P09, según rol. Si la organización no asigna automáticamente los layouts nuevos a los objetos propios, asignar los layouts `P09` únicamente para esos dos objetos; no reemplazar layouts de Lead ni perfiles completos.
6. Ejecutar el Flow con una URL de acción estándar `/flow/P09_ProcessLead?recordId=ID_LEAD`, o incorporar la acción rápida `Lead.P09_Process` exclusivamente en una página Lead destinada a P09. Las acciones de aceptación y seguimiento están accesibles desde la mesa operativa propia, que permite demostrar sin modificar una página compartida. Las listas P09 muestran criterios, propietario, estado, incidencias y motivo; las pestañas propias permiten consultar el historial estándar. En Salesforce, la URL del Flow se abre bajo el dominio de la organización autenticada.
7. Con cada identidad real, comprobar lectura/edición Lead, lectura de campos, acceso a clase/Flow y registros accesibles e inaccesibles. El servicio no confía en la visibilidad de la acción.

Conservar las identidades y evidencias privadas en `.local`. Los archivos versionados no contienen IDs de organización ni personas reales.

## 5. Datos, demo y retirada

Seguir [TESTING_AND_DEMO](TESTING_AND_DEMO.md). La retirada de datos se limita a las cuatro claves exactas de demo y a Company = P09 FICTICIO:

```powershell
python scripts/p09.py cleanup --org ALIAS_P09
```

Requiere `P09_Admin`. Elimina sus Tasks P09 completadas, esos leads y sus decisiones, incluidos sus permisos de compartición por borrado del registro padre. No elimina usuarios, membresías, habilitaciones, componentes ni otros datos P09. Las pruebas de carreras usan claves distintas y requieren una retirada específica de sus registros ficticios identificados, con revisión de su historial; no quedan incluidas en la limpieza de demo.


## Actualización a la entrega 2

El manifiesto incluye los nuevos campos Lead y Activity, las acciones de aceptación/seguimiento/preparación, los Flows, la pestaña web propia y los permisos actualizados. La validación ejecuta P09_DistributionTest, P09_SecurityTest y P09_EngagementTest. No usar una copia antigua de un permission set: deben conservar sus campos y accesos de ambas entregas.

Actualizar explícitamente la política y conservar su versión. Los plazos iniciales siguen siendo 24 y 72 horas. Un lead distribuido por una versión anterior sin vencimiento de aceptación utiliza su fecha de distribución para calcularlo al aceptar; nunca se usa el momento del reenvío como nuevo inicio.

Para ensayos API con un comercial restringido, asignar además P09_ApiAccess, autenticar su sesión Salesforce CLI sin compartir credenciales y añadir su alias explícito a `commercialAliases` de `.local/target.json`. Esos alias deben resolver al mismo ID de organización. No asignar Author Apex, perfiles administrativos ni permisos globales de datos.

La carga de demo conserva sus cuatro claves y no restablece los leads ya aceptados. La limpieza de demo elimina también sus Tasks P09 completadas, de forma transaccional, antes del Lead y sus decisiones. Los registros P09-RACE de los ensayos quedan identificados por clave e ID en evidencias privadas y no se incluyen en el borrado de las cuatro demos.

La conversión local se debe realizar a una carpeta temporal situada fuera de `.local`: esa carpeta está excluida por forceignore y puede producir un resultado incompleto si se utiliza como destino del convertidor. Comprobar que el paquete contiene componentes además de package.xml; un estado de salida 0 sin contenido no demuestra instalación.
