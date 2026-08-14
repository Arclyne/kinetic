# Kinetic

Animación basada en física de resortes para Roblox, sobre objetos **vanilla**.

Inspirada en [react-spring](https://www.react-spring.dev) y
[roact-spring](https://www.chrisc.dev/roact-spring/docs/intro/), pero sin depender de
React ni de Roact: Kinetic escribe directamente sobre instancias, atributos o callbacks.

---

## Idea

```lua
local Kinetic = require(ReplicatedStorage.Packages.Kinetic)

local api = Kinetic.animate(button, {
	Size = UDim2.fromOffset(200, 50),
	config = Kinetic.config.wobbly,
})

button.MouseEnter:Connect(function()
	api:start({ Size = UDim2.fromOffset(220, 60) })
end)

button.MouseLeave:Connect(function()
	api:start({ Size = UDim2.fromOffset(200, 50) })
end)
```

Nada de duraciones ni de curvas: `tension`, `friction` y `mass`. Interrumpir una
animación a mitad conserva la velocidad, así que el movimiento nunca salta.

Los tres niveles de la API:

```lua
Kinetic.animate(instance, props)  -- propiedades de una instancia
Kinetic.controller(props)         -- valores nombrados, tú decides dónde escribirlos
Kinetic.value(initial, config)    -- un solo valor
```

Y encima de eso: `trail`, `sequence`, `parallel`, `transition` e interpolaciones
derivadas con `map`.

> **Segundos, no milisegundos.** `delay` y `duration` van en segundos, a diferencia de
> react-spring. El resto del ecosistema de Roblox usa segundos y mezclar unidades es
> una fuente segura de bugs; Kinetic avisa por consola si detecta un valor
> sospechosamente alto.

El diseño completo, con el porqué de cada decisión, está en
[`docs/DESIGN.md`](docs/DESIGN.md).

---

## Estado

Fases 1 a 3 completas. **131 tests en 11 suites, todos en verde.** Falta publicar en
Wally. Ver [`docs/ROADMAP.md`](docs/ROADMAP.md).

---

## Desarrollo

```bash
rokit install && wally install
```

Servir el place de pruebas a Studio, con los ejemplos y las suites montados:

```bash
rojo serve dev.project.json
```

Construir la biblioteca como modelo:

```bash
rojo build default.project.json -o Kinetic.rbxm
```

Formato y lint:

```bash
stylua src tests examples plugin && selene src tests examples plugin
```

## Tests

Jest-Lua. Se ejecutan desde la **Command Bar** de Studio (Jest necesita permisos de
plugin para leer el `.Source` de los módulos):

```lua
local rs = game:GetService("ReplicatedStorage")
local tests = rs.KineticTests
require(rs.DevPackages.jest).runCLI(tests, { verbose = true }, { tests }):awaitStatus()
```

Más detalle en [`tests/README.md`](tests/README.md).

## Ejemplos

`rojo serve dev.project.json`, dale a Play y usa la barra superior: `hover`,
`progress`, `list`, `drag` y `benchmark`. Ver [`examples/README.md`](examples/README.md).

## Inspector

Un plugin de Studio muestra resortes activos y coste por frame. Constrúyelo con:

```bash
rojo build plugin.project.json -o ~/Documents/Roblox/Plugins/KineticInspector.rbxm
```

Y enciende la telemetría desde el juego:

```lua
Kinetic.setDebugEnabled(true)
```

## Documentación

La API está anotada con [Moonwave](https://eryn.io/moonwave/):

```bash
npx moonwave dev --code src
```

Validar los doc comments sin construir el sitio (esto corre en CI):

```bash
moonwave-extractor extract src
```

## Licencia

MIT
