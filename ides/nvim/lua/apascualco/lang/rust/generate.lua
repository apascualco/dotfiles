local cargo = require("apascualco.lang.rust.cargo")

local M = {}

local serde_names = { Serialize = true, Deserialize = true }

local function text(node, buf)
	return vim.treesitter.get_node_text(node, buf)
end

local function short(name)
	return (name:gsub("^serde::", ""))
end

local function skippable(node)
	return node and (node:type() == "attribute_item" or node:type() == "line_comment")
end

local function target(buf, types)
	vim.treesitter.get_parser(buf, "rust"):parse()
	local node = vim.treesitter.get_node({ bufnr = buf, ignore_injections = true })
	while node do
		if types[node:type()] then
			return node
		end
		if skippable(node) then
			local nxt = node:next_named_sibling()
			while skippable(nxt) do
				nxt = nxt:next_named_sibling()
			end
			if nxt and types[nxt:type()] then
				return nxt
			end
		end
		node = node:parent()
	end
end

local function attributes(item)
	local list = {}
	local prev = item:prev_named_sibling()
	while skippable(prev) do
		if prev:type() == "attribute_item" then
			table.insert(list, 1, prev)
		end
		prev = prev:prev_named_sibling()
	end
	return list
end

local function derive_list(attr_text)
	local inner = attr_text:match("^#%[%s*derive%s*%((.*)%)%s*%]$")
	if not inner then
		return nil
	end
	local names = {}
	for name in inner:gmatch("[^,%s]+") do
		table.insert(names, name)
	end
	return names
end

local function find_derive(buf, item)
	for _, attr in ipairs(attributes(item)) do
		local names = derive_list(text(attr, buf))
		if names then
			return attr, names
		end
	end
end

local function replace(buf, node, new_text)
	local srow, scol, erow, ecol = node:range()
	vim.api.nvim_buf_set_text(buf, srow, scol, erow, ecol, vim.split(new_text, "\n"))
end

local function delete(buf, node)
	local srow, scol, erow, ecol = node:range()
	local first = vim.api.nvim_buf_get_lines(buf, srow, srow + 1, false)[1] or ""
	local last = vim.api.nvim_buf_get_lines(buf, erow, erow + 1, false)[1] or ""
	if first:sub(1, scol):match("^%s*$") and last:sub(ecol + 1):match("^%s*$") then
		vim.api.nvim_buf_set_lines(buf, srow, erow + 1, false, {})
	else
		vim.api.nvim_buf_set_text(buf, srow, scol, erow, ecol, { "" })
	end
end

local function insert_above(buf, item, line)
	local anchor = attributes(item)[1] or item
	local row = anchor:start()
	local indent = (vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""):match("^%s*")
	vim.api.nvim_buf_set_lines(buf, row, row, false, { indent .. line })
end

local function imported(buf, name)
	for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
		if line:match("^%s*use%s+serde") and line:find("%f[%w]" .. name .. "%f[%W]") then
			return true
		end
	end
	return false
end

local function warn_dependency(name, hint)
	if not cargo.has_dependency(name) then
		vim.notify("Cargo.toml no tiene " .. name .. ": añádelo con <leader>Ka (" .. hint .. ")", vim.log.levels.WARN)
	end
end

function M.serde_derive()
	local buf = vim.api.nvim_get_current_buf()
	local item = target(buf, { struct_item = true, enum_item = true, union_item = true })
	if not item then
		vim.notify("Pon el cursor en un struct o enum", vim.log.levels.INFO)
		return
	end
	local wanted = {}
	for _, name in ipairs({ "Serialize", "Deserialize" }) do
		table.insert(wanted, imported(buf, name) and name or ("serde::" .. name))
	end
	local attr, names = find_derive(buf, item)
	if attr then
		local present = {}
		for _, name in ipairs(names) do
			present[short(name)] = true
		end
		local missing = vim.tbl_filter(function(name)
			return not present[short(name)]
		end, wanted)
		if #missing == 0 then
			vim.notify("Ya deriva Serialize y Deserialize", vim.log.levels.INFO)
			return
		end
		vim.list_extend(names, missing)
		replace(buf, attr, "#[derive(" .. table.concat(names, ", ") .. ")]")
	else
		insert_above(buf, item, "#[derive(" .. table.concat(wanted, ", ") .. ")]")
	end
	warn_dependency("serde", "serde --features derive")
end

function M.serde_remove()
	local buf = vim.api.nvim_get_current_buf()
	local item = target(buf, { struct_item = true, enum_item = true, union_item = true })
	if not item then
		vim.notify("Pon el cursor en un struct o enum", vim.log.levels.INFO)
		return
	end
	local edits = {}
	for _, attr in ipairs(attributes(item)) do
		local attr_text = text(attr, buf)
		local names = derive_list(attr_text)
		if names then
			local kept = vim.tbl_filter(function(name)
				return not serde_names[short(name)]
			end, names)
			if #kept ~= #names then
				table.insert(
					edits,
					{ node = attr, text = #kept > 0 and ("#[derive(" .. table.concat(kept, ", ") .. ")]") }
				)
			end
		elseif attr_text:match("^#%[%s*serde%s*%(") then
			table.insert(edits, { node = attr })
		end
	end
	local query = vim.treesitter.query.parse("rust", "(attribute_item) @attr")
	for _, node in query:iter_captures(item, buf) do
		if text(node, buf):match("^#%[%s*serde%s*%(") then
			table.insert(edits, { node = node })
		end
	end
	if #edits == 0 then
		vim.notify("No hay derives ni atributos de serde", vim.log.levels.INFO)
		return
	end
	table.sort(edits, function(a, b)
		local ar, ac = a.node:start()
		local br, bc = b.node:start()
		return ar > br or (ar == br and ac > bc)
	end)
	for _, edit in ipairs(edits) do
		if edit.text then
			replace(buf, edit.node, edit.text)
		else
			delete(buf, edit.node)
		end
	end
end

function M.automock()
	local buf = vim.api.nvim_get_current_buf()
	local item = target(buf, { trait_item = true })
	if not item then
		vim.notify("Pon el cursor en un trait", vim.log.levels.INFO)
		return
	end
	for _, attr in ipairs(attributes(item)) do
		if text(attr, buf):find("automock", 1, true) then
			vim.notify("El trait ya tiene automock", vim.log.levels.INFO)
			return
		end
	end
	insert_above(buf, item, "#[cfg_attr(test, mockall::automock)]")
	warn_dependency("mockall", "mockall --dev")
end

function M.action(patterns, desc)
	return {
		function()
			require("apascualco.lang").code_action(nil, function(action)
				local title = action.title or ""
				for _, pattern in ipairs(patterns) do
					if title:find(pattern) then
						return true
					end
				end
				return false
			end)
		end,
		desc,
	}
end

function M.organize_imports()
	local buf = vim.api.nvim_get_current_buf()
	local function format()
		require("conform").format({ bufnr = buf, async = true, lsp_format = "fallback" })
	end
	local client = vim.lsp.get_clients({ bufnr = buf, name = "rust-analyzer" })[1]
	if not client then
		format()
		return
	end
	local last = vim.api.nvim_buf_line_count(buf)
	local width = #(vim.api.nvim_buf_get_lines(buf, last - 1, last, false)[1] or "")
	local params = vim.lsp.util.make_given_range_params({ 1, 0 }, { last, width }, buf, client.offset_encoding)
	params.context = { only = { "quickfix" }, diagnostics = {} }
	client:request("textDocument/codeAction", params, function(err, actions)
		local found
		for _, action in ipairs(actions or {}) do
			if action.title == "Remove all unused imports" then
				found = action
				break
			end
		end
		if err or not found then
			format()
			return
		end
		client:request("codeAction/resolve", found, function(rerr, resolved)
			if not rerr and resolved and resolved.edit then
				vim.lsp.util.apply_workspace_edit(resolved.edit, client.offset_encoding)
			end
			format()
		end, buf)
	end, buf)
end

return M
