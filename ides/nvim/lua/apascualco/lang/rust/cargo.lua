local M = {}

function M.root(buf)
	return vim.fs.root(buf or 0, { "Cargo.toml" }) or vim.fn.getcwd()
end

function M.run(args, prompt)
	local runner = require("apascualco.util.runner")
	runner.with_input(prompt, function(extra)
		runner.run(M.root(), runner.join({ "cargo", args, extra }))
	end)
end

local function realpath(path)
	return vim.uv.fs_realpath(path) or vim.fs.normalize(path)
end

M.realpath = realpath

function M.metadata(dir)
	local ok, res = pcall(function()
		return vim.system({ "cargo", "metadata", "--no-deps", "--format-version", "1" }, { cwd = dir, text = true })
			:wait()
	end)
	if not ok then
		return nil, "no se pudo ejecutar `cargo` (¿está en el PATH?)"
	end
	if res.code ~= 0 then
		return nil, res.stderr
	end
	local decoded, data = pcall(vim.json.decode, res.stdout)
	if not decoded then
		return nil, "cargo metadata devolvió JSON inválido"
	end
	return data
end

function M.target_dir(dir)
	local data = M.metadata(dir)
	return data and data.target_directory or (dir .. "/target")
end

function M.workspace_root(dir)
	local data = M.metadata(dir)
	return data and data.workspace_root or dir
end

function M.binaries(dir)
	local data, err = M.metadata(dir)
	if not data then
		return nil, err
	end
	local bins = {}
	for _, pkg in ipairs(data.packages or {}) do
		for _, target in ipairs(pkg.targets or {}) do
			local kind = vim.tbl_contains(target.kind or {}, "bin") and "bin"
				or vim.tbl_contains(target.kind or {}, "example") and "example"
				or nil
			if kind then
				table.insert(bins, {
					name = target.name,
					kind = kind,
					package = pkg.name,
					src = realpath(target.src_path),
					manifest = pkg.manifest_path,
					root = vim.fs.dirname(pkg.manifest_path),
				})
			end
		end
	end
	table.sort(bins, function(a, b)
		if a.kind ~= b.kind then
			return a.kind == "bin"
		end
		return a.src < b.src
	end)
	return bins, data.workspace_root
end

function M.target_args(bin)
	return { "--manifest-path", bin.manifest, "--" .. bin.kind, bin.name }
end

function M.executables(opts, on_done)
	local cmd = { "cargo", "build", "--message-format=json" }
	vim.list_extend(cmd, opts.args or {})
	local want_test = opts.test == true
	local spawned = pcall(vim.system, cmd, { text = true, cwd = opts.cwd }, function(res)
		local exes = {}
		if res.code == 0 then
			for line in (res.stdout or ""):gmatch("[^\n]+") do
				local ok, msg = pcall(vim.json.decode, line)
				if
					ok
					and type(msg) == "table"
					and msg.reason == "compiler-artifact"
					and msg.executable
					and msg.executable ~= vim.NIL
					and (not opts.name or (msg.target and msg.target.name == opts.name))
				then
					local is_test = msg.profile ~= nil and msg.profile.test == true
					if want_test == is_test then
						table.insert(exes, msg.executable)
					end
				end
			end
		end
		local code, stderr = res.code, res.stderr
		vim.schedule(function()
			if code ~= 0 then
				vim.notify("[rust dap] cargo build falló:\n" .. (stderr or ""), vim.log.levels.ERROR)
			end
			on_done(exes)
		end)
	end)
	if not spawned then
		vim.schedule(function()
			vim.notify("[rust dap] no se pudo ejecutar `cargo` (¿está en el PATH?)", vim.log.levels.ERROR)
			on_done({})
		end)
	end
end

function M.has_dependency(name, root)
	local manifest = (root or M.root()) .. "/Cargo.toml"
	if vim.fn.filereadable(manifest) == 0 then
		return false
	end
	local escaped = vim.pesc(name)
	for _, line in ipairs(vim.fn.readfile(manifest)) do
		if line:match("^%s*" .. escaped .. "%s*[=.]") or line:match("^%s*%[.-dependencies%." .. escaped .. "%]") then
			return true
		end
	end
	return false
end

return M
