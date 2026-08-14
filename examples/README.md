# Ejemplos

Escenas de demostración para el place de desarrollo.

```bash
rojo serve dev.project.json
```

Conecta Studio, dale a Play y usa la barra superior para cambiar de escena.

| Escena | Qué muestra |
|---|---|
| `hover` | `Kinetic.animate` sobre un botón. Entrar y salir rápido no salta, porque cada `start` continúa desde la velocidad que llevaba. |
| `progress` | Un solo resorte moviendo tres cosas mediante `map`: ancho, color y texto. Los derivados no cuestan un resorte propio. |
| `list` | `Kinetic.transition`: al quitar un elemento, su instancia vive hasta que termina la animación de salida. |
| `drag` | Arrastre con inercia. Durante el gesto se usa `set` (sin física); al soltar, la velocidad del gesto entra en el resorte vía `config.velocity`. |
| `benchmark` | Mide ms/frame contra número de resortes activos. Es de donde salieron los números de `docs/DESIGN.md` §3.7. |

Cada escena es un módulo que recibe un contenedor y devuelve su función de limpieza:

```lua
return function(parent: Instance)
	-- construir
	return function()
		-- limpiar
	end
end
```

Para añadir una, crea el módulo en `scenes/` y añade su nombre a `ORDER` en
`runner.client.luau`.
