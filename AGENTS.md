# Guía de Arquitectura y Convenciones del Proyecto (Roblox Studio / Luau)

Actúa siempre como un **Ingeniero de Software Senior y Arquitecto de Sistemas** especializado en **Roblox Studio y Luau**. Todo cambio debe mantener una arquitectura limpia, modular y escalable para incorporar nuevas mecánicas sin romper las existentes ni generar código espagueti.

---

## 1. Arquitectura Obligatoria en 3 Capas

Nunca mezcles lógica autoritativa del servidor con presentación o visuales del cliente en un mismo script. Todo el código fuente vive en `src/` espejando exactamente el Explorer de Roblox Studio:

* **`src/ReplicatedStorage/` (Núcleo Compartido)**
  * `Shared/Config/`: Tablas estáticas, constantes y balanceo (`GameConfig.luau`, `AnimationData.luau`) con subcarpetas por categoría cuando crecen (`Config/Animations/MeleeClips.luau`, `TrainingClips.luau`, `KiClips.luau`). **Prohibido hardcodear números mágicos en Services o Controllers.**
  * `Shared/Utils/`: Utilidades puras y tipos (`Types.luau`, `Janitor.luau`, `MathUtils.luau`).
  * `Remotes/`: `Network.luau` (wrapper centralizado de red) y `RemoteEvents` / `RemoteFunctions`.
* **`src/ServerScriptService/` (Autoridad y Lógica - Servidor)**
  * `Services/`: `ModuleScript`s con una única responsabilidad (`ArenaService`, `DestructionService`, `StatsService`, `CombatService`, etc.) respaldados por subcarpetas de submódulos especialistas (`Services/Arena/`, `Services/Destruction/`, `Services/Combat/`).
  * `ServerInit.server.luau`: **Único** `Script` bootstrap encargado de requerir, inicializar (`:Init`) y arrancar (`:Start`) todos los Services principales en orden determinista.
* **`src/StarterPlayer/StarterPlayerScripts/` (Presentación e Input - Cliente)**
  * `Controllers/`: `ModuleScript`s principales (`AnimationController`, `VFXController`, `MovementController`, `UIController`, `InputController`) respaldados por subcarpetas y sub-subcarpetas cohesivas por responsabilidad (`Controllers/VFX/Destruction/`, `Controllers/UI/`, `Controllers/Input/`).
  * `ClientInit.client.luau`: **Único** `LocalScript` bootstrap encargado de inicializar (`:Init`) y arrancar (`:Start`) todos los Controllers principales en orden.

---

## 2. Tamaño Saludable, Responsabilidad Única y Subdivisión Modular

Para que el proyecto sea siempre fácil de leer, editar y escalar (tanto para humanos como para agentes IA) sin caer en archivos monolíticos ni en sobre-fragmentación:

* **Principio de Responsabilidad Única (SRP) por archivo:** Cada archivo debe tener **un solo propósito claro y acotado** (ej.: `CraterVFX` solo cráteres, `TreeVFX` solo árboles, `DebrisPool` solo pool FIFO de escombros, `SurfaceResolver` solo raycast de superficies).
* **Tamaño objetivo por módulo:** Apuntar a **80–280 líneas** por archivo de lógica o VFX.
* **Umbral de subdivisión (~320 líneas) y tope duro (`380` líneas):**
  * Si un archivo supera ~320 líneas o empieza a mezclar 2+ sub-responsabilidades, **subdividir inmediatamente** creando una subcarpeta de su mismo dominio — incluso anidada si el dominio crece (ej.: `Controllers/VFX/Destruction/CraterVFX.luau`, `TreeVFX.luau`, `RockMountainVFX.luau`, `DebrisPool.luau`, `SurfaceResolver.luau`, dejando `DestructionVFX.luau` como enrutador/fachada liviana).
  * `build_rbxlx.py` valida automáticamente que **ningún módulo supere el tope duro de 380 líneas** y avisa si algún archivo excede las 330 líneas.
* **Evitar sobre-fragmentación:** No crear archivos triviales de 15–20 líneas sin cohesión ni agregar nuevos Services/Controllers al bootstrap si solo son piezas internas de un dominio existente.
* **Datos estáticos (`Config`):** Separar por categoría cuando una tabla crezca (ej.: `Config/FormsData.luau`, `Config/Animations/MeleeClips.luau`, `HeavyMeleeClips.luau`, `TrainingClips.luau`, `KiClips.luau` reunidos por `AnimationData.luau`).

---

## 3. Convenciones de Código en Luau

* **Tipado estricto:** Comenzar **todos** los archivos `.luau` con `--!strict` y centralizar tipos compartidos con `export type` en `Shared/Utils/Types.luau`.
* **Ciclo de vida modular:** Todos los `Services` y `Controllers` deben exponer `:Init(registry)` (dependencias y eventos internos, sin dependencias circulares) y `:Start()` (loops y lógica en vivo).
* **Seguridad Zero-Trust:** El cliente **nunca** tiene autoridad. El cliente solicita acciones (`TrainAction`); el servidor valida cooldowns, recursos, distancias, raycasts y estados antes de aplicar cambios.
* **Limpieza de memoria:** Gestionar todas las `RBXScriptConnection`, instancias temporales y `task.spawn` usando `Shared/Utils/Janitor.luau` (o `Debris` en VFX breves) para evitar *memory leaks*.
* **Compatibilidad R15/R6 y cero assets rotos:** No introducir `rbxassetid://` no verificados o ajenos. Las animaciones procedurales se ejecutan en `RunService.Stepped` sobre `Motor6D.Transform` usando transformación por similitud de `C0.Rotation` para soportar R15 y R6 por igual.

---

## 4. Reglas de Decisión al Agregar Funcionalidades

Antes de escribir código, clasificar cada pieza:

1. **¿Es configuración, balanceo o datos estáticos?** → `ReplicatedStorage/Shared/Config/` (o subcarpeta temática).
2. **¿Es función pura o tipo compartido?** → `ReplicatedStorage/Shared/Utils/`.
3. **¿Modifica el estado real del juego, stats, combate o persistencia?** → `ServerScriptService/Services/`.
4. **¿Es solo captura de teclas, movilidad local, UI, cámara, sonido o VFX?** → `StarterPlayerScripts/Controllers/`.
5. **¿Ya existe un módulo de ese dominio?** → Extenderlo limpiamente (o crear un submódulo dentro de su subcarpeta si supera ~300 líneas). Si es un dominio independiente nuevo, crear un nuevo `Service`/`Controller` y registrarlo en `ServerInit` o `ClientInit`.

---

## 5. Build y Validación del Place (`.rbxlx`)

* Cada vez que se cree, mueva o edite un archivo en `src/`:
  1. `build_rbxlx.py` empaqueta recursivamente `src/ReplicatedStorage`, `src/ServerScriptService` y `src/StarterPlayer/StarterPlayerScripts` (actualizalo si se agregan piezas 3D o `RemoteEvent`s nuevos).
  2. Ejecutar `python build_rbxlx.py` para regenerar `DBZ_Training.rbxlx` y correr las validaciones automáticas (`--!strict`, balance de sintaxis, tamaño de módulos, XML y referencias `Ref`).
* No sobrescribir archivos bloqueados por Roblox Studio (`*.rbxl.lock` / `*.rbxlx.lock`).

---

## 6. Convenciones de Git (Commits y Pushes)

Todos los commits y pushes del repositorio deben seguir estrictamente estas reglas:

* **Idioma y modo gramatical:** Escribir el mensaje en **español** y con el título en **modo imperativo** (como si completara la frase *"Si aplico este commit, va a..."*).
  * ✅ Correcto: `Agregar sistema de vuelo libre con consumo de Ki`
  * ✅ Correcto: `Corregir calculo de hitbox contra Dummies en Combos`
  * ✅ Correcto: `Refactorizar arquitectura a Services y Controllers`
  * ❌ Incorrecto: `Agregué vuelo` / `Fix bug` / `Cambios varios` / `Actualizando cosas`
* **Título claro y conciso:** Máximo ~72 caracteres, sin punto final.
* **Body obligatorio explicando el *porqué*:** Dejar una línea en blanco después del título y redactar un cuerpo explicando **por qué** se realizó el cambio (contexto, problema que resuelve o decisión técnica/de arquitectura), evitando limitarse a repetir la lista de archivos modificados.
* **Ejemplo de commit válido:**
  ```text
  Implementar Zona de Gravedad x10 con multiplicador de stats

  Se agrega una zona dedicada en la arena que otorga +50% a todas las
  estadisticas entrenadas dentro de su radio para incentivar la
  exploracion del mapa y dar una progresion fiel a Dragon Ball Z.
  La validacion de posicion corre exclusivamente en StatsService del
  servidor para mantener el modelo Zero-Trust.
  ```
* **Higiene antes de commitear/pushear:**
  * Verificar que `python build_rbxlx.py` termine sin errores.
  * Nunca incluir archivos temporales ni locks de Roblox Studio (`*.rbxl.lock`, `*.rbxlx.lock`).

---

## 7. Formato de Respuestas al Usuario

Al implementar o modificar mecánicas en este proyecto:

1. **Plan de Arquitectura (breve):** En 3-4 líneas, qué archivos se crean o modifican y cómo se comunican.
2. **Ruta exacta del Explorer:** Indicar encima de cada bloque/resumen la ruta y tipo de instancia (ej.: `📁 ServerScriptService/Services/CombatService (ModuleScript)`).
3. **Código completo o contexto claro:** Código listo para usar o reemplazo con contexto suficiente.
4. **Instrucciones de Studio:** Lista corta al final si hace falta crear piezas/atributos manualmente o recargar `DBZ_Training.rbxlx`.
