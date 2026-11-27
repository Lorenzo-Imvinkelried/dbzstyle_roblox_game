--!strict
-- ReplicatedStorage/Shared/Utils/Janitor.luau
-- Utilidad ligera de limpieza de memoria (conexiones, instancias, threads y callbacks).

local Janitor = {}
Janitor.__index = Janitor

export type CleanupItem = RBXScriptConnection | Instance | thread | () -> () | { Destroy: (any) -> () }

export type JanitorObject = typeof(setmetatable({} :: {
	_tasks: { CleanupItem },
	_named: { [string]: CleanupItem },
}, Janitor))

local function cleanupSingle(item: CleanupItem)
	local t = typeof(item)
	if t == "RBXScriptConnection" then
		local conn = item :: RBXScriptConnection
		if conn.Connected then
			conn:Disconnect()
		end
	elseif t == "Instance" then
		local inst = item :: Instance
		if inst.Parent then
			inst:Destroy()
		end
	elseif t == "thread" then
		local th = item :: thread
		if coroutine.status(th) ~= "dead" then
			pcall(task.cancel, th)
		end
	elseif t == "function" then
		(item :: () -> ())()
	elseif t == "table" then
		local tbl = item :: { Destroy: ((any) -> ())? }
		if tbl.Destroy then
			tbl:Destroy()
		end
	end
end

function Janitor.new(): JanitorObject
	return setmetatable({
		_tasks = {} :: { CleanupItem },
		_named = {} :: { [string]: CleanupItem },
	}, Janitor)
end

function Janitor:Add<T>(item: T, name: string?): T
	local anyItem = (item :: any) :: CleanupItem
	if name then
		self:Remove(name)
		self._named[name] = anyItem
	else
		table.insert(self._tasks, anyItem)
	end
	return item
end

function Janitor:Remove(name: string)
	local existing = self._named[name]
	if existing then
		self._named[name] = nil
		cleanupSingle(existing)
	end
end

function Janitor:Cleanup()
	for i = #self._tasks, 1, -1 do
		local item = self._tasks[i]
		self._tasks[i] = nil
		cleanupSingle(item)
	end
	for key, item in pairs(self._named) do
		self._named[key] = nil
		cleanupSingle(item)
	end
end

function Janitor:Destroy()
	self:Cleanup()
end

return Janitor
