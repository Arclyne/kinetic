--!strict
--[[
	Ayudas compartidas por las suites.

	Todas las pruebas del motor avanzan el frame loop **a mano** con
	`FrameLoop.stepManually`, no con `task.wait`. Kinetic es determinista por
	diseno (paso fijo con acumulador), asi que un test que pisa el reloj a mano
	produce siempre el mismo resultado y no depende del framerate del que corre
	la suite. Solo lo asincrono real (`delay`, cadenas, `loop`) necesita tiempo
	de reloj, y para eso esta `tickReal`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kinetic = require(ReplicatedStorage.Kinetic)

local FrameLoop = Kinetic.internal.FrameLoop

local support = {}

support.FRAME = 1 / 60

--- Avanza `count` frames simulados de duracion fija.
function support.step(count: number?, dt: number?)
	for _ = 1, count or 1 do
		FrameLoop.stepManually(dt or support.FRAME)
	end
end

--- Avanza hasta que `subject` quede en reposo, o hasta agotar `limit` frames.
--- Devuelve cuantos frames hicieron falta.
function support.settle(subject: any, limit: number?): number
	local max = limit or 600
	for i = 1, max do
		if subject:isIdle() then
			return i - 1
		end
		FrameLoop.stepManually(support.FRAME)
	end
	return max
end

--[[
	Avanza tiempo de reloj real y simulado a la vez.

	Necesario solo para lo que pasa por `task.delay` o `task.spawn`: `delay`,
	cadenas asincronas y `loop`. El resto debe usar `step`, que es determinista.
]]
function support.tickReal(seconds: number)
	local start = os.clock()
	while os.clock() - start < seconds do
		task.wait()
		FrameLoop.stepManually(support.FRAME)
	end
end

--- Recoge cada valor emitido por un sink, para poder afirmar sobre la trayectoria
--- y no solo sobre el valor final.
function support.record(subject: any): { any }
	local samples = {}
	subject:onChange(function(value)
		table.insert(samples, value)
	end)
	return samples
end

--- Mayor valor de una muestra de numeros. Para comprobar overshoot.
function support.peak(samples: { number }): number
	local best = -math.huge
	for _, value in samples do
		best = math.max(best, value)
	end
	return best
end

return support
