# MacroTrack 2.0: guía completa

## 1. Qué hay en la carpeta

```
MacroTrack/
├─ docs/                      ← la app (HTML + JS). Es lo que se ve dentro del iPhone
├─ ios/
│  ├─ project.yml             ← descripción del proyecto Xcode (lo genera XcodeGen)
│  └─ MacroTrack/
│     ├─ MacroTrackApp.swift  ← envoltorio nativo: guardado, compartir, vibración, recordatorios
│     ├─ Health.swift         ← lectura de Apple Salud
│     ├─ MacroTrack.entitlements  ← permiso de Salud (solo para la versión "-Salud")
│     └─ Assets.xcassets      ← icono
└─ .github/workflows/build-ipa.yml  ← receta que compila el .ipa en un Mac de GitHub
```

Apple solo permite compilar apps de iPhone en macOS. Como no tienes Mac, **GitHub Actions** te presta uno gratis: subes la carpeta y él genera el `.ipa`. Después lo instalas con **AltServer**, como haces normalmente.

---

## 2. Generar el .ipa con GitHub (una sola vez, unos 10 minutos)

### 2.1 Crear el repositorio
1. Entra en https://github.com y crea una cuenta si no tienes.
2. Arriba a la derecha pulsa **+ → New repository**.
3. Nombre: `macrotrack`. Visibilidad:
   - **Public**: compilaciones ilimitadas y gratis. El código y el menú base serán visibles, pero **tus registros nunca se suben**: viven solo en el iPhone.
   - **Private**: gratis hasta unos 200 minutos de Mac al mes, lo que da para unas 30 compilaciones.
4. No marques nada más. Pulsa **Create repository**.

### 2.2 Subir los archivos (sin instalar nada)
1. En la página del repositorio recién creado pulsa el enlace **uploading an existing file**.
2. Abre en el Explorador de Windows la carpeta
   `C:\Users\mario\Downloads\Telegram Desktop\Libros gym y correr\MacroTrack`
3. Selecciona **todo lo que hay dentro** (`docs`, `ios`, `.github` y `LEEME.md`) y arrástralo a la página de GitHub. Usa Chrome o Edge, que permiten arrastrar carpetas.
4. Abajo pulsa **Commit changes**.
5. **Comprobación importante:** en el repositorio debe aparecer la carpeta `.github`. Si no aparece, porque a veces el navegador ignora las carpetas que empiezan por punto:
   - Pulsa **Add file → Create new file**.
   - En el nombre escribe exactamente `.github/workflows/build-ipa.yml`. Al escribir las barras se crean las carpetas.
   - Abre el archivo `.github\workflows\build-ipa.yml` con el Bloc de notas, copia todo y pégalo.
   - Pulsa **Commit changes**.

### 2.3 Compilar
1. Ve a la pestaña **Actions** del repositorio. Si te pide permiso, pulsa **I understand my workflows, go ahead and enable them**.
2. Cada vez que subes cambios, la compilación arranca sola. También puedes lanzarla a mano: **Build IPA → Run workflow → Run workflow**.
3. Espera unos 5–8 minutos hasta que salga el ✅ verde.
4. Entra en esa ejecución. Abajo, en **Artifacts**, descarga **MacroTrack-ipa**. Es un `.zip`.
5. Descomprímelo. Dentro hay **dos** archivos:

| Archivo | Qué es |
|---|---|
| `MacroTrack-Salud.ipa` | Incluye el permiso de **Apple Salud**: importa automáticamente pasos, kcal del Watch, sueño, peso y entrenos. **Prueba primero este.** |
| `MacroTrack.ipa` | La misma app **sin** Salud. Úsala si AltServer da error con la otra. Todo lo demás funciona igual y los datos se apuntan a mano. |

> Si aparece una ❌ roja: entra en la ejecución, abre el paso que ha fallado, copia las últimas líneas del error y pásamelas.

---

## 3. Instalar con AltServer (Windows)

Ya sabes usar AltServer. Estos son los pasos concretos para un `.ipa` propio:

1. Abre **AltServer** (icono del rombo en la bandeja del sistema, junto al reloj).
2. Conecta el iPhone por cable y desbloquéalo. iTunes e iCloud deben ser las versiones de la **web de Apple**, no las de Microsoft Store (lo mismo que ya usas para AltStore).
3. **Mantén pulsada la tecla Mayús (Shift)** y haz clic en el icono de AltServer.
4. Elige **Install AltStore → [tu iPhone]**. Al tener Mayús pulsada, en lugar de instalar AltStore te deja **elegir un archivo .ipa**.
5. Selecciona `MacroTrack-Salud.ipa` e introduce tu Apple ID si te lo pide.
6. Espera al aviso de *Installation Succeeded*.
7. Si es la primera app que firmas con ese Apple ID: en el iPhone ve a **Ajustes → General → VPN y gestión de dispositivos → [tu Apple ID] → Confiar**.
8. En iOS 16 o posterior, si no lo tenías: **Ajustes → Privacidad y seguridad → Modo de desarrollador → Activar**, reinicia y confirma.

**Alternativa desde el propio iPhone**, si ya tienes AltStore instalado: pasa el `.ipa` al iPhone (por AirDrop, iCloud Drive o desde la app Archivos). Después abre **AltStore → Mis apps → «+»** arriba a la izquierda y elige el `.ipa`.

### Si falla la versión con Salud
Con un Apple ID gratuito, AltServer a veces no acepta el permiso de HealthKit y da un error de *entitlements* o de *provisioning profile*. En ese caso instala `MacroTrack.ipa`, la versión sin Salud. No pierdes nada más.

### Renovación cada 7 días
- Con un Apple ID gratuito, las apps caducan a los **7 días**. AltStore las renueva solo cuando el iPhone y el PC con AltServer están en la **misma wifi**. También puedes forzarlo en **AltStore → Mis apps → Refresh All**.
- Si caduca, la app no abre, pero **tus datos no se pierden**: renuévala y sigue igual.
- Límite de Apple para cuentas gratuitas: **3 apps firmadas a la vez**, y AltStore ya cuenta como una.

### Actualizar a una versión nueva
1. Sube los archivos cambiados a GitHub (**Add file → Upload files**, arrastrar y **Commit**).
2. Descarga el nuevo artifact en **Actions**.
3. Instálalo encima con AltServer, igual que la primera vez. Como el identificador de la app es el mismo, **se conservan tus datos**.
4. Por seguridad, antes de actualizar haz **Más → Exportar copia**.

---

## 4. Primer arranque recomendado

1. **Más → Apple Salud**: pulsa **Importar hoy ahora** y acepta todos los permisos. Desde entonces se importa sola cada vez que abres la app (hoy y ayer). Si la importación de un dato falla, revisa **Ajustes → Salud → Acceso a datos → MacroTrack**.
2. **Más → Recordatorios**: activa el del pesaje (07:30), el de registrar comidas (22:00) y el de planificar el domingo. Acepta las notificaciones.
3. **Plan → Próximos días**: revisa qué días vas a correr.
4. **Más → Alimentos**: cambia los valores medios por los de tus etiquetas reales. Por ejemplo, el yogur proteico y el cacao están sin verificar.
5. **Más → Exportar copia** de vez en cuando, a iCloud Drive.

---

## 5. Novedades de la 2.0

**Interfaz de iPhone**
- Listas agrupadas como en Ajustes y títulos grandes que pasan a la barra superior al hacer scroll.
- Barra de pestañas translúcida, control segmentado para el tipo de día e interruptores iOS.
- Hojas que suben desde abajo y se cierran deslizando hacia abajo. Alertas y menús de acciones de iOS.
- Modo claro y oscuro automáticos.
- Anillos tipo Actividad para kcal, proteína, hidratos y grasas.
- Tira con los 7 días de la semana: desliza para cambiar de semana. Cada día lleva un punto verde, naranja o rojo según lo que comiste.
- Vibración al marcar comidas y otras acciones (solo en la app nativa).

**Funciones nuevas**
- **Apple Salud** (versión `-Salud`): pasos, kcal activas y totales, sueño (sin contar dos veces el iPhone y el Watch), peso y entrenamientos. Las carreras del Watch se añaden solas a Entreno y la fuerza marca «Gimnasio hecho».
- **Recordatorios** locales: pesaje, registrar comidas y planificar el domingo.
- **Registrar solo parte de una comida**: toca un alimento atenuado para apuntar solo ese, con la cantidad real.
- **Platos guardados**: en «···» de una comida eliges «Guardar como plato» y luego lo añades de un toque. Pensado para la comida de la universidad.
- **Lista de la compra** de los próximos 7 días según tu menú y tus entrenos, con casillas para ir marcando.
- **Día completo**: interruptor para marcar que has registrado todo. El mantenimiento real se calcula con esos días, que es más fiable.
- **Racha** 🔥 de días registrados seguidos.
- **Esta semana frente a la anterior**: peso medio, kcal, proteína, sesiones de gimnasio y km.
- **Gráfica de % de grasa** de la báscula.
- **Predicción de carrera** (fórmula de Riegel) para 5K, 10K, media y maratón.
- Selector de fecha en la barra superior para saltar a cualquier día.
- Botón ＋ en Entreno para elegir carrera o fuerza, y ritmo calculado en directo al registrar una carrera.

**Fallos corregidos**
- Los ejercicios con apóstrofo (por ejemplo, *Press d'Arnold*) rompían la pantalla de historial.
- Plurales incorrectos («yogurs» ahora es «yogures»).
- La banda de rango del gráfico de 14 días era fija; ahora usa tus objetivos reales.
- Al crear un alimento desde «Añadir» se perdía lo que estabas haciendo; ahora vuelve directamente a elegir la cantidad.
- El cálculo del mantenimiento contaba el día de hoy, aún a medias; ahora lo excluye.
- Al cambiar la fecha de un pesaje a otra que ya tenía pesaje, se sobrescribía sin avisar; ahora pide confirmación.
- Al borrar el último alimento de una comida marcada, la comida seguía marcada.
- Marcar una comida en la que ya habías registrado algún alimento duplicaba ese alimento.
- Los tiempos de carrera con formato no válido se guardaban; ahora se rechazan.
- Las importaciones de copia no actualizaban los datos antiguos al formato nuevo.
- Los borrados importantes (pesajes, carreras, comidas del menú, alimentos) ahora piden confirmación.
- La hoja inferior podía quedarse abierta si se cerraba justo al abrirse.

---

## 6. Alternativa sin AltServer: app web desde Safari

Si un día no quieres renovar cada 7 días: **Settings → Pages → Branch `main`, carpeta `/docs` → Save** en GitHub (gratis solo en repos públicos). Abre la URL en Safari y elige **Compartir → Añadir a pantalla de inicio**. Es la misma app, pero sin Salud, sin recordatorios y sin vibración. Ojo: sus datos son independientes de los de la app instalada; para pasarlos de una a otra usa Exportar e Importar copia.
