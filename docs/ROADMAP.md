# Roadmap

## Fase 1 — Estructura y diseño ✅

- [x] Toolchain fijado (`rokit.toml`: rojo, wally, stylua, selene, luau-lsp, moonwave)
- [x] Proyectos Rojo: `default.project.json` (biblioteca), `dev.project.json` (place de
      pruebas) y `plugin.project.json` (inspector)
- [x] `docs/DESIGN.md`
- [x] Tipos compartidos (`src/types.luau`)
- [x] Presets de config y easings (`src/constants/`)
- [x] Registro de tipos animables + adaptadores (`src/animatable/`)
- [x] Normalización de config (`src/core/AnimationConfig.luau`)
- [x] Frame loop con culling de inactivos (`src/core/FrameLoop.luau`)
- [x] `Signal` y `Completion` (`src/util/`)

## Fase 2 — Motor ✅

- [x] `SpringValue`: integrador de resorte con sub-paso fijo de 2 ms y acumulador
- [x] `SpringValue`: camino por duración + easing
- [x] `SpringValue`: `bounce`, `clamp`, `round`, `restVelocity`, `precision` automática
- [x] Conservación de velocidad al interrumpir una animación en vuelo
- [x] `Controller`: props, creación perezosa de springs, `onChange` único por frame
- [x] `Controller`: cola asíncrona — `to` como arreglo **y como función**
- [x] `Controller`: `loop` (con guardia anti-cuelgue), `delay`, `reset`, `reverse`,
      `immediate`, `cancel`, `pause`
- [x] `Interpolation`: `map` por función y por `range`/`output`, con extrapolación
- [x] `targets/instance`: `from` implícito, setters memoizados, `Destroying`
- [x] `trail`, `sequence`, `parallel`
- [x] Guardia de unidades segundos-vs-milisegundos (`util/timeGuard`)
- [x] Benchmark reproducible en `examples/scenes/benchmark.luau`; resultados en
      `docs/DESIGN.md` §3.7. La hipótesis de 1000 resortes < 0.5 ms **no se cumplió**
      (~0.95 ms); el techo real del presupuesto está en 400-500 resortes escalares.
- [x] Documentación de la API con Moonwave, validada con `moonwave-extractor`
- [x] Suite de tests con Jest-Lua en `tests/Kinetic/`
- [x] CI (`.github/workflows/ci.yml`) y docs a Pages (`docs.yml`)

### Bugs encontrados y corregidos durante la fase 2

- `Controller` persistía **todas** las opciones de construcción como defaults,
  incluido `from`. Cada `start` posterior volvía a saltar al valor inicial, lo que
  rompía las cadenas de pasos y enmascaraba la guardia de `loop`.
- Reentrada en `advance`: como `task.spawn` ejecuta de forma síncrona, los callbacks
  de una Completion (un `onRest`, el paso siguiente de una cadena) corrían *dentro*
  de `advance` y podían re-activar un resorte que el valor de retorno, ya calculado,
  daba de baja acto seguido. `advance` ahora devuelve el estado posterior a los
  callbacks, y `Controller` recorre una copia de `_active` en vez de la tabla viva.
- La telemetría medía el hueco entre heartbeats, es decir ~16.6 ms a 60 FPS: el coste
  de todo el juego, no el de Kinetic. Ahora el frame loop se cronometra a sí mismo
  (`FrameLoop.setMeasuring`), y solo cuando el inspector está encendido.

## Fase 3 — Superficie completa ✅

- [x] `transition`: ciclo de vida enter/update/leave con destrucción diferida
      (`src/orchestration/Transition.luau`). Diff por clave, no por índice; volver
      mientras se sale cancela la salida sin saltar.
- [x] Espacio de color `oklab` verificado contra los valores de referencia del
      artículo de Björn Ottosson (`tests/Kinetic/color.spec.luau`)
- [x] Escenas de ejemplo en `examples/scenes/`: `hover`, `progress`, `list`, `drag`,
      `benchmark`, con selector en `runner.client.luau`
- [x] Inspector de resortes activos: plugin de Studio (`plugin/`) + telemetría opcional
      (`src/debug.luau`, `Kinetic.setDebugEnabled`)
- [ ] Publicación en Wally — **pospuesta a propósito**

## Estado de verificación

- **131 tests en 11 suites**, todos en verde (Jest-Lua).
- Los dos tests de regresión de fase 2 están verificados **por mutación**:
  reintroduciendo cada bug a mano, la suite falla exactamente donde debe, y en
  pares distintos. Confirma que son bugs independientes.
- Las 5 escenas de ejemplo se ejercitaron en modo Play: montan, animan y limpian.
- `selene`, `stylua` y `moonwave-extractor` pasan sin ningún aviso sobre
  `src`, `tests`, `examples` y `plugin`.

## Fase 4 — Ecosistema

Descartada por ahora.
