# Proyecto Red Scape 2D

![Godot Engine](https://img.shields.io/badge/Godot_Engine-4.2+-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)
![Git Flow](https://img.shields.io/badge/Workflow-Git_Flow-2088FF?style=for-the-badge&logo=githubactions&logoColor=white)
![Team](https://img.shields.io/badge/Equipo-5_Integrantes-FF6B6B?style=for-the-badge&logo=users&logoColor=white)
![Project Board](https://img.shields.io/badge/Tablero-GitHub_Projects-2EA44F?style=for-the-badge&logo=github&logoColor=white)

> Videojuego 2D roguelike con generación procedural de mazmorras marcianas desarrollado en Godot Engine.

---

## Tablero de Control y Seguimiento

El trabajo se gestiona de forma iterativa y atómica mediante **GitHub Projects**.
 **[Acceder al Tablero del Proyecto](https://github.com/users/Not-Abad/projects/1)**

---

## Arquitectura y Responsables de Módulo

Para evitar conflictos de merge en Git (especialmente en archivos `.tscn` y `.tres`), cada integrante trabaja de forma aislada dentro de su carpeta asignada.

![Estructura de Módulos](docs/assets/modules-diagram.png) *(Plano visual de aislamiento)*

| Módulo | Carpeta | Responsable | Alcance Principal |
| :--- | :--- | :--- | :--- |
| **Personaje** | `res://modules/player/` | **nlovvecc & Not-Abad** | Movimiento, apuntado, armas, balas, entrada de gamepad. |
| **Enemigos** | `res://modules/enemies/` | **Angie & Alan** | IA de persecución, animaciones (Plantong, EnemiesAlan), salud y eventos de muerte. |
| **Mapa / Maze** | `res://modules/map/` | **Not-Abad** | Algoritmo procedural (12 salas), pasillos dinámicos y Spawner de oleadas (pesos 4 a 16). |
| **Menú / UI** | `res://modules/ui/` | **ManuSan11** | Menú principal, menú de opciones (audio, brillo, rebind), menú de pausa y navegación por control. |
| **Documentación** | `res://docs/` | **Not-Abad** | READMEs, diagramas GDD, manuales técnicos y mantenimiento de GitHub Actions. |

> [!IMPORTANT]
> **Regla de Aislamiento:** Está estrictamente prohibido editar archivos `.tscn` o `.gd` que pertenezcan al directorio de otro módulo sin previo acuerdo en una Issue.

---

## Estructura del Repositorio

```text
res://
├── assets/                  # Recurso globales (Audio, Tipografías, Sprites compartidos)
├── modules/
│   ├── player/              # Módulo del Jugador
│   ├── enemies/             # Módulo de Enemigos (Plantong, EnemiesAlan, etc.)
│   ├── map/                 # Módulo de Generación Procedural y Salas
│   └── ui/                  # Módulo de Interfaz y Menús
├── global/                  # Autoloads globales (SignalBus.gd, EventManager.gd)
├── docs/                    # Documentación técnica e imágenes
├── project.godot            # Configuración del proyecto Godot
└── WORKFLOW.md              # Manual de Git, Ramas e Issues
```

---

## Guías Rápidas
Consulta la Guía de Flujo de Trabajo [Guía de Flujo de Trabajo (WORKFLOW.md)](./docs/WORKFLOW.md) para aprender a tomar una Issue, crear ramas y enviar Pull Requests.