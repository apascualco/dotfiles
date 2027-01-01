local uv = vim.uv or vim.loop

local function load_profile()
	local path = uv.os_homedir() .. "/.local_nvim_rust.lua"
	if not uv.fs_stat(path) then
		return {}
	end
	local ok, profile = pcall(dofile, path)
	if ok and type(profile) == "table" then
		return profile
	end
	vim.schedule(function()
		vim.notify("rustproject: no se pudo cargar " .. path .. "\n" .. tostring(profile), vim.log.levels.ERROR)
	end)
	return {}
end

local profile = load_profile()

local M = {}

function M.formatters(bufnr)
	if profile.rust_formatters then
		return profile.rust_formatters(bufnr)
	end
	return { "rustfmt" }
end

function M.analyzer_settings(root)
	if profile.rust_analyzer_settings then
		return profile.rust_analyzer_settings(root)
	end
end

function M.test_env(path)
	if profile.test_env then
		return profile.test_env(path) or {}
	end
	return {}
end

function M.neotest_args(path, args)
	args = args or {}
	local env = M.test_env(path)
	if next(env) then
		args.env = vim.tbl_extend("force", env, args.env or {})
	end
	if profile.neotest_args then
		return profile.neotest_args(path, args)
	end
	return args
end

function M.run_defaults(dir)
	if profile.run_defaults then
		return profile.run_defaults(dir)
	end
end

return M
