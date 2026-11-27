# dbzstyle_roblox_game

Juego estilo **Dragon Ball Z** de entrenamiento, combate, transformaciones y destrucción ambiental desarrollado para **Roblox Studio (Luau estricto)** con arquitectura modular en 3 capas y modelo de seguridad **Zero-Trust**.

## Características principales

* **100 Transformaciones (10 Tiers):** desde *Kaio-Ken* y *Super Saiyajin* hasta *Ultra Instinto*, *Ultra Ego*, *Ángel Supremo* y *Saiyajin Absoluto*, multiplicando todos los stats efectivos de combate y el poder total.
* **Sistema de Habilidades (`[G]` + barra `[1–5]`):** *Kamehameha* cargable con cámara libre 360° en tercera persona, seguimiento corporal 3D, rayo perforante y explosiones por objetivo.
* **Entrenamiento y Combate:** combos cuerpo a cuerpo (`Click / F`) y Ondas de Ki (`X`) acelerados por *Agilidad*, Guardia Férrea (`Q`) con bloqueo activo, Dash Zanzoken (`E`), Flexiones (`R`), Carga de Ki (`C`) y Zona de Gravedad x10.
* **Destrucción Ambiental Optimizada:** cráteres 3D en suelo y montañas, 52 árboles reactivos empujados por el aura según fase y poder, 32 rocas y 32 montañas destructibles con integridad estructural y regeneración automática.
* **Mundo Abierto (`2048 × 2048`) con PvE Cooperativo:** 5 Dummies escalados, 14 enemigos patrullando en 7 niveles y 3 Bosses solitarios en sus propios santuarios con recompensas compartidas en multijugador.
* **Animaciones 100% Procedurales (R15/R6):** cero dependencias de `rbxassetid://` externos; motor unificado en `RunService.Stepped` sobre `Motor6D.Transform`.

## Estructura del Proyecto

* `src/ReplicatedStorage/`: configuración estática (`GameConfig`, `ProgressionData`, `Forms/`, `AbilitiesData`, `EnemiesData`, `Animations/`), utilidades (`Types`, `Janitor`, `MathUtils`) y capa de red (`Network`).
* `src/ServerScriptService/`: único bootstrap (`ServerInit.server.luau`) y servicios autoritativos (`ArenaService`, `DestructionService`, `StatsService`, `EnemyService`, `CombatService`).
* `src/StarterPlayer/StarterPlayerScripts/`: único bootstrap (`ClientInit.client.luau`) y controladores de cliente (`AnimationController`, `MovementController`, `VFXController`, `UIController`, `InputController`).
* `build_rbxlx.py`: empaquetador y validador automático que genera `DBZ_Training.rbxlx` comprobando `--!strict`, sintaxis, modularidad (`<= 380` líneas por módulo), XML y referencias `Ref`.
* `AGENTS.md`: guía de arquitectura, convenciones Luau y reglas de commits del repositorio.

## Cómo abrir y compilar en Roblox Studio

1. Abrí directamente `DBZ_Training.rbxlx` en Roblox Studio y presioná **F5 (Play)**.
2. Si editás scripts en `src/`, regenerá y validá el place ejecutando:

```bash
python build_rbxlx.py
```
