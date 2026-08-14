--!strict
-- Runner headless de Jest para CI (ejecutado por run-in-roblox).
-- Se inyecta en un place ya construido; corre con permisos de plugin,
-- por eso SI puede leer el .Source de los ModuleScripts (a diferencia de un Script normal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Jest = require(ReplicatedStorage.DevPackages.jest)

local root = ReplicatedStorage.KineticTests

local status, result = Jest.runCLI(root, {
	verbose = true,
	ci = true,
}, { root }):awaitStatus()

if status ~= "Resolved" then
	-- error() hace que run-in-roblox termine con codigo de salida != 0
	error("Jest no se pudo ejecutar correctamente: " .. tostring(result), 0)
end

local r = result.results
if r.numFailedTests > 0 or r.numFailedTestSuites > 0 then
	error(
		string.format("Pruebas fallidas: %d test(s) y %d suite(s) fallaron", r.numFailedTests, r.numFailedTestSuites),
		0
	)
end

print(string.format("Todas las pruebas pasaron: %d test(s) en %d suite(s)", r.numPassedTests, r.numPassedTestSuites))
