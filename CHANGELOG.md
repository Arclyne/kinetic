# Changelog

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/).

## [Sin publicar]

### Añadido

- Motor de resortes con integrador de paso fijo (2 ms) y acumulador: el mismo
  recorrido produce el mismo resultado a 30, 60 y 240 FPS.
- Tres niveles de API: `Kinetic.animate` (propiedades de una instancia, con `from`
  implícito), `Kinetic.controller` (valores nombrados) y `Kinetic.value`.
- Camino por duración con 30 curvas de easing, además del resorte.
- Tipos animables: `number`, `boolean`, `UDim`, `UDim2`, `Vector2`, `Vector3`,
  `Color3`, `Rect`, `NumberRange`. Registro abierto vía `Kinetic.registerType`.
- Interpolación derivada con `map`, por función o por `range`/`output`, con
  extrapolación `clamp` / `extend` / `identity`.
- Orquestación: `trail` (encadenado por física), `sequence`, `parallel` y
  `transition` (enter/update/leave con destrucción diferida).
- `to` como arreglo de pasos o como función asíncrona.
- Espacios de color `srgb`, `linear` (por defecto) y `oklab`.
- Inspector de resortes activos: plugin de Studio + `Kinetic.setDebugEnabled`.
- Escenas de ejemplo y benchmark reproducible.

### Decisiones que se apartan de react-spring

- `delay`, `duration` y `velocity` van en **segundos**, no en milisegundos, por
  coherencia con el resto del ecosistema de Roblox. Hay una guardia que avisa por
  consola ante valores sospechosamente altos.
- **Sin `CFrame`**: Kinetic está enfocada en GUI. Animar partes en el mundo ya lo
  cubre `TweenService`, y ese caso suele querer curvas predecibles.
- `trail` es la única primitiva de encadenamiento pública. El desfase con retraso
  fijo se resuelve con `delay` en un bucle y se documenta como receta, no como API.
