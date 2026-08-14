# Tests

Las pruebas usan [Jest-Lua](https://github.com/jsdotlua/jest-lua) (`*.spec.luau`).

## Cómo ejecutarlas (local, en Studio)

Jest necesita leer el `.Source` de los ModuleScripts, lo cual **solo** está permitido
desde un contexto con permisos de plugin: la **Command Bar** de Studio (no un `Script`).

1. Abre el place en Studio (con `rojo serve dev.project.json` conectado).
2. Abre la **Command Bar** (`View → Command Bar`).
3. Pega y ejecuta:

```lua
local rs = game:GetService("ReplicatedStorage")
local tests = rs.KineticTests
require(rs.DevPackages.jest).runCLI(tests, { verbose = true }, { tests }):awaitStatus()
```

Verás los `PASS`/`FAIL` en el Output.

> Se corre acotado a `ReplicatedStorage.KineticTests`, no a todo el DataModel, así no
> se tocan las suites internas de `DevPackages/`.

## Cómo están escritos

Kinetic es determinista por diseño (integrador de paso fijo con acumulador), así que
las pruebas del motor **pisan el reloj a mano** con `support.step()` en vez de esperar
con `task.wait`. Eso hace que una misma prueba dé el mismo resultado en cualquier
máquina y sin depender del framerate del que corre la suite.

Solo lo asíncrono de verdad —`delay`, cadenas de pasos, `loop`— necesita tiempo de
reloj; para eso está `support.tickReal(segundos)`, que avanza ambos a la vez.

`tests/Kinetic/support.luau` reúne esas ayudas: `step`, `settle`, `tickReal`,
`record` y `peak`.

## Cómo crear un test

Crea un archivo `MiCosa.spec.luau` dentro de `tests/Kinetic/`:

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages["jest-globals"])

local Kinetic = require(ReplicatedStorage.Kinetic)
local support = require(script.Parent.support)

local describe, test, expect = JestGlobals.describe, JestGlobals.test, JestGlobals.expect

describe("MiCosa", function()
	test("hace lo que debe", function()
		local value = Kinetic.value(0)
		value:start(100)
		support.settle(value)

		expect(value:get()).toBe(100)
	end)
end)
```

## Tests de regresión

Dos suites cubren bugs concretos que ya aparecieron una vez. Si alguno vuelve a
romperse, el mensaje del test explica qué se rompió:

- `Controller.spec.luau` → *"from de construcción NO se re-aplica en starts
  posteriores"*. `from` se guardaba como default y cada `start` volvía a saltar al
  valor inicial, lo que rompía las cadenas.
- `Controller.spec.luau` → *"to como arreglo recorre todos los pasos"*. Como
  `task.spawn` es síncrono, los callbacks de una Completion corrían dentro de
  `advance` y re-activaban un resorte que el valor de retorno ya calculado daba de
  baja acto seguido; la cadena se quedaba clavada en el primer paso.

## CI (nube)

`.github/workflows/ci.yml` corre en cada push/PR: `wally install` → `selene` →
`stylua --check` → `luau-lsp analyze` → `moonwave-extractor` → `rojo build`. No
ejecuta Jest (requiere el motor de Roblox); los tests se corren localmente como
arriba.

`tests/run-tests.luau` es un runner headless (con exit codes) listo por si en el
futuro se añade ejecución en CI vía `run-in-roblox` u Open Cloud Luau Execution.
