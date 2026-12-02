-- Minimal assertion helper
local T = { passed = 0, failed = 0, failures = {} }
function T.check(cond: any, msg: string)
	if cond then
		T.passed += 1
	else
		T.failed += 1
		table.insert(T.failures, msg)
		print("  FAIL: " .. msg)
	end
end
function T.eq(a: any, b: any, msg: string)
	T.check(a == b, msg .. string.format(" (got %s, expected %s)", tostring(a), tostring(b)))
end
function T.section(name: string)
	print("-- " .. name)
end
function T.summary(runtime: any): boolean
	if runtime and runtime.errors then
		for _, e in ipairs(runtime.errors) do
			T.failed += 1
			print("  THREAD ERROR: " .. e)
		end
	end
	print(string.format("\n%d passed, %d failed", T.passed, T.failed))
	return T.failed == 0
end
return T
