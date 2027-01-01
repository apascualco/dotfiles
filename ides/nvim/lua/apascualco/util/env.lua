local M = {}

local name = ".env.local"

function M.find(file, root)
	return vim.fs.find(name, { upward = true, path = vim.fs.dirname(file), stop = vim.fs.dirname(root) })[1]
end

function M.path(file, root)
	return M.find(file, root) or (root .. "/" .. name)
end

local function declared_keys(path)
	local keys = {}
	for line in io.lines(path) do
		local key = line:gsub("^%s*export%s+", ""):match("^%s*([%a_][%w_]*)=")
		if key then
			keys[key] = true
		end
	end
	return keys
end

function M.vars(path)
	if not path then
		return nil
	end
	local keys = declared_keys(path)
	if not next(keys) then
		return nil
	end
	local script = 'set -a && source "$1" >/dev/null && env -0'
	local res = vim.system({ vim.o.shell, "-c", script, "env", path }, { cwd = vim.fs.dirname(path), timeout = 5000 })
		:wait()
	if res.code ~= 0 then
		vim.notify("No se pudo cargar " .. vim.fn.fnamemodify(path, ":~"), vim.log.levels.ERROR)
		return nil
	end
	local vars = {}
	for _, entry in ipairs(vim.split(res.stdout or "", "\0", { plain = true })) do
		local key, value = entry:match("^([^=]+)=(.*)$")
		if key and keys[key] then
			vars[key] = value
		end
	end
	return next(vars) and vars or nil
end

function M.source(path)
	if not path then
		return ""
	end
	return "set -a && source " .. vim.fn.shellescape(path) .. " && set +a &&"
end

return M
