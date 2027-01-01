local cargo = require("apascualco.lang.rust.cargo")

local M = {}

local ns = vim.api.nvim_create_namespace("apascualco-rust-coverage")
local group = vim.api.nvim_create_augroup("ApascualcoRustCoverage", { clear = true })
local hits_by_file = {}

local function set_highlights()
	vim.api.nvim_set_hl(0, "ApascualcoCoverageHit", { default = true, link = "DiagnosticOk" })
	vim.api.nvim_set_hl(0, "ApascualcoCoverageMiss", { default = true, link = "DiagnosticError" })
end

local function parse(path)
	local result, current = {}, nil
	for line in io.lines(path) do
		local file = line:match("^SF:(.+)$")
		if file then
			current = cargo.realpath(file)
			result[current] = result[current] or {}
		elseif line == "end_of_record" then
			current = nil
		elseif current then
			local lnum, count = line:match("^DA:(%d+),(%d+)")
			if lnum then
				lnum = tonumber(lnum)
				result[current][lnum] = math.max(result[current][lnum] or 0, tonumber(count))
			end
		end
	end
	return result
end

local function paint(buf)
	if not vim.api.nvim_buf_is_valid(buf) then
		return
	end
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	local name = vim.api.nvim_buf_get_name(buf)
	local hits = name ~= "" and hits_by_file[cargo.realpath(name)]
	if not hits then
		return
	end
	local count = vim.api.nvim_buf_line_count(buf)
	for lnum, n in pairs(hits) do
		if lnum <= count then
			vim.api.nvim_buf_set_extmark(buf, ns, lnum - 1, 0, {
				sign_text = "▎",
				sign_hl_group = n > 0 and "ApascualcoCoverageHit" or "ApascualcoCoverageMiss",
				priority = 5,
			})
		end
	end
end

function M.clear()
	hits_by_file = {}
	vim.api.nvim_clear_autocmds({ group = group })
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_loaded(buf) then
			vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
		end
	end
end

function M.load(path)
	if vim.fn.filereadable(path) == 0 then
		vim.notify("Coverage: no existe " .. path, vim.log.levels.WARN)
		return
	end
	M.clear()
	set_highlights()
	hits_by_file = parse(path)
	vim.api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		pattern = "*.rs",
		callback = function(ev)
			paint(ev.buf)
		end,
	})
	vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = set_highlights })
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "rust" then
			paint(buf)
		end
	end
	vim.notify("Coverage cargado (" .. vim.tbl_count(hits_by_file) .. " ficheros). :RustCoverageClear para quitarlo")
end

function M.run()
	if vim.fn.executable("cargo-llvm-cov") == 0 then
		vim.notify(
			"Falta cargo-llvm-cov: cargo install --locked cargo-llvm-cov && rustup component add llvm-tools-preview",
			vim.log.levels.WARN
		)
		return
	end
	local runner = require("apascualco.util.runner")
	local root = cargo.root()
	local lcov = cargo.target_dir(root) .. "/lcov.info"
	local env = require("apascualco.lang.rust.project").test_env(vim.api.nvim_buf_get_name(0))
	local command = runner.join({
		"cargo llvm-cov && cargo llvm-cov report --lcov --output-path",
		vim.fn.shellescape(lcov),
	})
	runner.run(root, command, {
		label = "cargo llvm-cov",
		env = env,
		on_exit = function(code)
			if code == 0 then
				M.load(lcov)
			end
		end,
	})
end

vim.api.nvim_create_user_command("RustCoverageClear", M.clear, { desc = "Quitar marcas de coverage de Rust" })

return M
