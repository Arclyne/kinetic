# Kinetic — Diseño de la biblioteca

> Animación basada en física de resortes para Roblox, sobre objetos **vanilla**.
> Inspirada en [react-spring](https://www.react-spring.dev) y
> [roact-spring](https://www.chrisc.dev/roact-spring/docs/intro/), pero sin ninguna
> dependencia de React/Roact ni de un ciclo de render declarativo.

---

## 1. Tesis

react-spring resuelve un problema muy concreto: **cómo llevar valores animados a la UI sin
re-renderizar en cada frame**. Su respuesta es el `SpringValue` + el binding animado: React
renderiza una vez, y el frame loop escribe directo al nodo del DOM.

En Roblox no existe el problema del re-render — pero sí existe el problema del que ese diseño
es la solución: **¿quién escribe el valor, cuándo, y quién lo apaga cuando ya no hace falta?**

Kinetic conserva el motor de física y el modelo de props de react-spring, y sustituye la capa
de React por una capa de **sinks**: cualquier cosa que reciba valores por frame (una propiedad
de `Instance`, un atributo, una callback). Eso es todo lo que cambia. El resto de la semántica
—`from`/`to`, colas asíncronas, `loop`, `delay`, `immediate`, presets— se mantiene, porque ya
está bien resuelta y porque quien viene de react-spring debe sentirse en casa.

### No-objetivos

- **No** ser un reemplazo de `TweenService`. Kinetic soporta animaciones por duración
  (`duration` + `easing`) porque a veces las necesitas, pero el caso de uso principal es el resorte.
- **No** ser un motor de física. Un resorte amortiguado por escalar, nada más.
- **No** acoplarse a React/Roact. Si alguien quiere hooks, se construyen *encima* de Kinetic
  en un paquete aparte (`kinetic-react`), nunca dentro.
- **No** replicar nada por la red. Kinetic es puramente local.
- **No** animar `CFrame` ni, en general, objetos en el mundo 3D. Kinetic está enfocada en GUI.
  Mover partes ya lo cubre `TweenService`, y ese caso suele querer curvas predecibles (nadie
  quiere que un ascensor rebote al llegar), no física de resorte. Mantener el alcance en GUI
  también mantiene el conjunto de tipos animables simple: todos son vectores/escalares sin
  restricciones internas, sin necesitar normalización ni casos especiales por tipo.

---

## 2. Arquitectura

```
┌───────────────────────────────────────────────────────────────┐
│  Azúcar y orquestación                                        │
│  animate() · value() · trail() · chain()                      │
│  parallel() · sequence() · transition()                       │
├───────────────────────────────────────────────────────────────┤
│  Controller                                                   │
│  grupo de valores nombrados · cola de props · ciclo de vida   │
├───────────────────────────────────────────────────────────────┤
│  SpringValue            │  Interpolation                      │
│  un valor animable      │  valores derivados (map, range)     │
├───────────────────────────────────────────────────────────────┤
│  Animatable             │  AnimationConfig                    │
│  registro de tipos      │  normalización de config física     │
├───────────────────────────────────────────────────────────────┤
│  FrameLoop  ·  Signal  ·  Completion                          │
│  un único RunService por juego · scheduler · utilidades       │
└───────────────────────────────────────────────────────────────┘
```

Cada capa solo conoce la de abajo. `SpringValue` no sabe qué es una `Instance`;
`FrameLoop` no sabe qué es un resorte.

---

## 3. Decisiones de diseño

### 3.1 Descomposición escalar

El motor solo sabe integrar `number`. Todo tipo animable se **aplana a un arreglo de escalares**
y se recompone al escribir:

```lua
Animatable.decompose(UDim2.fromScale(0.5, 1))  --> { 0.5, 0, 1, 0 }
Animatable.compose("UDim2", { 0.5, 0, 1, 0 })  --> UDim2.fromScale(0.5, 1)
```

Un `SpringValue` mantiene *n* integradores independientes, uno por escalar, y solo se considera
en reposo cuando **todos** lo están. Esto es exactamente lo que hace react-spring con
`getAnimated`/`AnimatedArray`, y es lo que permite que `UDim2`, `Color3` y `Vector3` compartan
un único motor.

Tipos soportados en v0.1: `number`, `boolean`\*, `UDim`, `UDim2`, `Vector2`, `Vector3`, `Color3`,
`Rect`, `NumberRange`.

- \* `boolean` no se interpola: se trata como `immediate`, útil para `Visible`.

Todos comparten una propiedad importante: son vectores planos sin restricción interna entre
componentes, así que descomponer y recomponer por separado nunca produce un valor inválido.
(`CFrame` no tiene esta propiedad — su parte de rotación es ortonormal — y por eso queda fuera
del alcance; ver los no-objetivos en §1.)

Añadir un tipo es registrar un adaptador; el registro es abierto para que el consumidor pueda
registrar los suyos.

### 3.2 Un solo frame loop, con culling de inactivos

Un `RunService` por juego, no uno por animación. `FrameLoop` mantiene un set de nodos activos;
cuando un `SpringValue` llega al reposo se **desregistra** y la conexión se desconecta cuando
el set queda vacío. Coste por frame: O(animaciones activas), cero cuando no hay nada moviéndose.

Se usa `RenderStepped` en cliente (escribimos UI, queremos el último valor posible antes del
render) y `Heartbeat` en servidor.

### 3.3 Integración determinista, independiente del framerate

Portamos el integrador de react-spring: sub-pasos fijos de **2 ms** dentro de cada frame,
trabajando en unidades de ms. Un mismo `dt` produce el mismo resultado a 30, 60 o 240 FPS, que
es la razón principal por la que las animaciones de react-spring se sienten iguales en todas las
máquinas. El `dt` se **capa a 64 ms** para que un hitch no dispare la simulación.

```
springForce   = -tension  * 1e-6 * (position - to)
dampingForce  = -friction * 1e-3 * velocity
acceleration  = (springForce + dampingForce) / mass
velocity     += acceleration
position     += velocity
```

Reposo cuando `|velocity| <= restVelocity` **y** `|to - position| <= precision`.

### 3.4 Sinks: la sustitución de React

Un **sink** es cualquier destino de valores. Tres formas, todas construidas sobre la misma
primitiva `Controller:onChange`:

| Sink | Cómo | Cuándo |
|---|---|---|
| Callback | `ctrl:onChange(fn)` | control total, valores derivados |
| Propiedad de Instance | `Kinetic.animate(inst, props)` | el 90% de los casos |
| Atributo | `Kinetic.animate(inst, { ["@Glow"] = 1 })` | comunicar con otros sistemas |

`Kinetic.animate` es azúcar: lee el valor **actual** de la propiedad como `from` implícito (esto
es lo que hace la API vanilla ergonómica frente a la declarativa), infiere el tipo animable de la
propiedad, y escribe en cada frame.

**Limitación conocida:** el adaptador de cada clave se resuelve una sola vez, en el momento de la
llamada a `animate()`, a partir del valor que la propiedad o el atributo tiene en ese instante —
nunca se revalida después. Para propiedades nativas de Roblox esto nunca importa: `Frame.Size`
siempre es `UDim2`, no puede cambiar de tipo. Pero un **atributo** no tiene tipo fijo por
definición; si el código del consumidor le asigna un valor de otro tipo mientras el controller
sigue vivo (`part:SetAttribute("Progress", Color3.new(...))` cuando Kinetic lo fijó como `number`),
el setter precompilado sigue esperando el tipo original y el resultado es indefinido. No es un
caso que Kinetic intente resolver — es responsabilidad de no cambiar el tipo de un atributo bajo
animación activa.

### 3.5 Ciclo de vida y fugas

El punto débil de cualquier biblioteca de animación vanilla en Roblox es la fuga: la instancia
se destruye y el resorte sigue corriendo, escribiendo en un objeto huérfano.

Reglas:

1. Todo `Controller` creado por `animate()` se conecta a `Instance.Destroying` y se auto-destruye.
2. Escribir una propiedad de una instancia con `Parent == nil` **no** es error, pero si la
   instancia ya fue destruida, la escritura lanzaría; se detecta y se detiene el controller.
3. `Controller:destroy()` desconecta todo, vacía la cola y saca los nodos del `FrameLoop`.
4. Un controller sin referencias y sin sinks es recolectable — el `FrameLoop` guarda los nodos
   activos en una tabla con claves débiles (`__mode = "k"`) para no anclarlos.

### 3.6 Interpolación de color

Color3 se interpola por defecto por canal en RGB lineal (igual que react-spring), no en sRGB,
para evitar el oscurecimiento del punto medio. `Kinetic.setColorSpace("srgb" | "linear" |
"oklab")` permite cambiarlo globalmente; `oklab` es opt-in por coste.

### 3.7 Objetivos de rendimiento

- Cero asignaciones en el hot path del frame loop. Los arreglos de escalares se reutilizan.
- Las escrituras a propiedades pasan por una tabla de setters precompilada, sin `typeof` por frame.
- **Coste medido** (Studio Edit, macOS, 60 muestras por caso tras descartar warm-up):

  | Caso | Activos | Mediana | p95 |
  |---|---|---|---|
  | `number` (1 escalar) | 10 | 0.015 ms | 0.020 ms |
  | `number` (1 escalar) | 100 | 0.155 ms | 0.253 ms |
  | `number` (1 escalar) | 1000 | 0.949 ms | 1.196 ms |
  | `UDim2` (4 escalares) | 250 | 0.281 ms | 0.341 ms |
  | `UDim2` (4 escalares) | 1000 | 1.158 ms | 1.394 ms |

  El coste escala de forma lineal en número de resortes activos, que era la restricción real
  de diseño. La hipótesis original de este documento —1000 resortes escalares por debajo de
  0.5 ms— **no se cumple**: son ~0.95 ms, casi el doble. Se deja escrito en vez de ajustar la
  meta a posteriori.

  En la práctica no es un problema, porque 1000 resortes simultáneos nunca fue el caso de uso:
  una lista con scroll de 20-30 elementos con `trail`, unos cuantos botones con hover y una
  barra de progreso son del orden de 10-100 activos, donde el coste es de 0.015 a 0.155 ms.
  El presupuesto de 0.5 ms se agota alrededor de los **400-500 resortes escalares**, que sigue
  siendo un techo cómodo.

  Números tomados en una sola máquina y en modo Edit; sirven para comparar entre versiones y
  para situar el orden de magnitud, no como garantía en hardware de gama baja.

---

## 4. API pública

### 4.1 Nivel 1 — `Kinetic.animate` (el caso común)

```lua
local Kinetic = require(ReplicatedStorage.Packages.Kinetic)

local api = Kinetic.animate(frame, {
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 0,
	config = Kinetic.config.wobbly,
})

button.MouseEnter:Connect(function()
	api:start({ Size = UDim2.fromOffset(220, 60) })
end)

button.MouseLeave:Connect(function()
	api:start({ Size = UDim2.fromOffset(200, 50) })
end)
```

`from` se toma del valor actual de la instancia salvo que se declare explícito.

### 4.2 Nivel 2 — `Kinetic.controller` (valores nombrados, sink manual)

```lua
local ctrl = Kinetic.controller({
	from = { progress = 0, tint = Color3.new(1, 0, 0) },
	config = { tension = 210, friction = 20 },
})

ctrl:onChange(function(v)
	bar.Size = UDim2.fromScale(v.progress, 1)
	bar.BackgroundColor3 = v.tint
end)

ctrl:start({ progress = 1, tint = Color3.new(0, 1, 0) })
```

### 4.3 Nivel 3 — `Kinetic.value` (un solo escalar/valor)

```lua
local x = Kinetic.value(0, Kinetic.config.stiff)
x:onChange(function(v)
	frame.Position = UDim2.fromOffset(v, frame.Position.Y.Offset)
end)
x:start(200)
```

### 4.4 Props

Idénticas a react-spring salvo lo indicado.

| Prop | Tipo | Descripción |
|---|---|---|
| `to` | `table \| {table} \| (start) -> ()` | destino; arreglo = cadena asíncrona; función = script async |
| `from` | `table` | origen; por defecto, el valor actual |
| `delay` | `number \| (key) -> number` | segundos antes de arrancar (segundos, **no** ms como en react-spring) |
| `loop` | `boolean \| number \| table \| () -> boolean` | repetir; `table` son props del reinicio |
| `reset` | `boolean` | volver a `from` antes de animar |
| `reverse` | `boolean` | intercambia `from` y `to` |
| `immediate` | `boolean \| (key) -> boolean` | saltar la animación, escribir directo |
| `cancel` | `boolean \| string \| {string}` | cancelar claves en vuelo |
| `pause` | `boolean` | congelar sin perder velocidad |
| `config` | `Config \| (key) -> Config` | física; ver §4.5 |
| `onStart` | `(result, ctrl, key) -> ()` | |
| `onChange` | `(values, ctrl) -> ()` | |
| `onRest` | `(result, ctrl, key) -> ()` | |
| `onPause` / `onResume` | `(result, ctrl, key) -> ()` | |

**Desviación deliberada:** `delay` y `duration` van en **segundos**, no milisegundos. En Roblox
todo el resto del ecosistema (`task.wait`, `TweenInfo`) usa segundos; mezclar unidades es una
fuente de bugs garantizada. Se documenta bien alto.

### 4.5 Config

| Opción | Default | Descripción |
|---|---|---|
| `mass` | `1` | más masa, más fricción necesaria para frenar |
| `tension` | `170` | rigidez del resorte |
| `friction` | `26` | amortiguación |
| `clamp` | `false` | terminar en seco al llegar, sin sobrepasar |
| `precision` | auto | distancia mínima para considerar "en el objetivo" |
| `velocity` | `0` | velocidad inicial (número o arreglo por escalar) |
| `restVelocity` | `precision / 10` | velocidad mínima antes de considerar "quieto" |
| `bounce` | `nil` | rebota en vez de sobrepasar; velocidad × `-1 + bounce` |
| `duration` | `nil` | si está, ignora el resorte y usa easing |
| `easing` | `linear` | curva; solo con `duration` |
| `progress` | `0` | punto de arranque dentro del easing |
| `damping` | `1` | razón de amortiguación; solo con `frequency` |
| `frequency` | `nil` | si está, deriva `tension` y `friction` |
| `round` | `nil` | redondear a múltiplo (útil para píxeles enteros) |

Presets (idénticos a react-spring, para que la intuición se transfiera):

| Preset | tension | friction |
|---|---|---|
| `default` | 170 | 26 |
| `gentle` | 120 | 14 |
| `wobbly` | 180 | 12 |
| `stiff` | 210 | 20 |
| `slow` | 280 | 60 |
| `molasses` | 280 | 120 |

### 4.6 Imperativos

```lua
local completion = api:start({ x = 1 })   -- Completion (thenable/awaitable)
api:stop("x")                              -- detiene claves; sin args, todas
api:set({ x = 1 })                         -- salta al valor, sin animar
api:pause() / api:resume()
api:update({ x = 1 })                      -- encola sin arrancar
api:get()                                  -- snapshot de valores actuales
api:velocity("x")                          -- velocidad actual de una clave
api:destroy()
```

`Completion` es un objeto ligero con `:andThen(fn)`, `:await()` y `:cancel()`. No usamos
`Promise` de terceros: cero dependencias es un objetivo.

### 4.7 Interpolación

```lua
local t = Kinetic.value(0)

local grados = t:map(function(v) return v * 360 end)
local color  = t:map({ 0, 0.5, 1 }, { rojo, amarillo, verde })  -- range -> output
local pos    = t:map({ 0, 1 }, { UDim2.new(), UDim2.fromScale(1, 1) }, "clamp")
```

Tercer argumento: `"clamp"` (default), `"extend"`, `"identity"`.

Los valores derivados son perezosos y no se registran en el `FrameLoop`: se recalculan cuando su
fuente cambia. Se pueden encadenar y pasar a cualquier sink.

### 4.8 Orquestación

```lua
-- Escalonado: cada elemento persigue al anterior, con inercia real en la cadena
local apis = Kinetic.trail(#botones, {
	from = { y = 40, alpha = 1 },
	to   = { y = 0,  alpha = 0 },
})

-- Secuencia y paralelo
Kinetic.sequence({ a:start({x=1}), b:start({y=1}) })
Kinetic.parallel({ a:start({x=1}), b:start({y=1}) })
```

`trail` es la única primitiva de encadenamiento que entra en la API pública, porque es la única
que hace algo que no es trivial de escribir a mano: cada elemento lee en vivo la posición del
anterior, frame a frame, no solo copia sus props una vez al arrancar.

**Desfase con retraso fijo (sin física encadenada) no es una función de Kinetic — es una receta**,
porque una vez que `Controller.start` soporta `delay` (§4.4), se resuelve en tres líneas sin
piezas nuevas del motor:

```lua
local apis = {}
for i, boton in botones do
	apis[i] = Kinetic.animate(boton, { to = { alpha = 0 }, delay = (i - 1) * 0.05 })
end
```

No se nombra `Kinetic.stagger` a propósito: cada función pública es una promesa de compatibilidad
a futuro, y esto no lo necesita — es azúcar que el propio usuario ya tiene todo para escribir. Si
con el tiempo se pide mucho, se promueve a función publica sin romper nada, porque es aditivo.

### 4.9 Transiciones

El equivalente vanilla de `useTransition`: gestiona el **ciclo de vida de instancias** en una lista.

```lua
local t = Kinetic.transition({
	key = function(item) return item.id end,
	from  = { alpha = 1, y = 20 },
	enter = { alpha = 0, y = 0 },
	leave = { alpha = 1, y = -20 },
	create = function(item) return template:Clone() end,
	render = function(inst, values, item) ... end,
})

t:update(items)  -- calcula enter/update/leave y destruye al terminar leave
```

Este es el punto donde una biblioteca vanilla aporta más que la versión React, porque en vanilla
la destrucción diferida al terminar la animación de salida es un dolor real y repetitivo.

---

### 4.10 Inspector de resortes activos

Un plugin de Studio y el juego corriendo son **contextos de script distintos**: no
comparten memoria ni caché de `require`, así que el plugin no puede leer las tablas
internas de Kinetic. Lo que sí comparten es el DataModel.

Por eso la telemetría viaja como atributos de una carpeta:

```lua
Kinetic.setDebugEnabled(true)   -- crea ReplicatedStorage.KineticDebug
```

El plugin (`plugin.project.json`) los lee cuatro veces por segundo y muestra resortes
activos, coste por frame y pico. `FrameMs` es el coste **del propio Kinetic**, medido
por el frame loop cronometrándose a sí mismo — no el intervalo entre frames, que a 60
FPS daría siempre ~16.6 ms y no sería comparable con el presupuesto de §3.7.

Está apagado por defecto y mientras lo esté no cuesta nada: sin `setDebugEnabled(true)`
no se crea la carpeta, no se conecta ningún bucle y el frame loop no se cronometra.

---

## 5. Estructura del repositorio

```
kinetic/
├── rokit.toml               herramientas fijadas
├── wally.toml               paquete
├── default.project.json     build de biblioteca (lo que se publica)
├── dev.project.json         place de pruebas
├── docs/
│   ├── DESIGN.md            este documento
│   └── ROADMAP.md           fases de implementación
├── src/
│   ├── init.luau            superficie pública
│   ├── types.luau           tipos compartidos
│   ├── constants/           presets de config + easings
│   ├── animatable/          registro de tipos y adaptadores
│   ├── core/                AnimationConfig, SpringValue, Controller,
│   │                        FrameLoop, Interpolation
│   ├── targets/             adaptador de Instance (propiedades y atributos)
│   ├── orchestration/       trail, sequence, parallel, Transition
│   ├── debug.luau           telemetría opcional para el inspector
│   └── util/                Signal, Completion, merge, tabla de escalares
├── plugin/                  inspector de resortes activos (Studio)
├── examples/                escenas de demostración + benchmark
│   ├── runner.client.luau   selector de escenas
│   └── scenes/              hover, progress, list, drag, benchmark
└── tests/Kinetic/           specs de Jest-Lua
```

---

## 6. Referencias

- react-spring — https://www.react-spring.dev
- roact-spring — https://www.chrisc.dev/roact-spring/docs/intro/
- El integrador y los presets se calibraron contra `roact-spring/src/SpringValue.lua`
  y `src/constants.lua` para que los valores de `tension`/`friction` produzcan movimiento
  idéntico y la intuición sea transferible entre bibliotecas.
