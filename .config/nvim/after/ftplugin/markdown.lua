vim.opt_local.autoindent = true
vim.opt_local.formatoptions:append("ro")
vim.opt_local.comments:remove({ "fb:*", "fb:-", "fb:+" })
vim.opt_local.comments:append({ "b:*", "b:-", "b:+" })

local function continue_list(action)
	local opening_line = action ~= "<CR>"
	-- Clear automatic prefixes and indentation without deleting an empty newline.
	local newline = vim.keycode(action .. " <C-U>0<C-D>")
	local line = vim.api.nvim_get_current_line()
	local indent, marker, spacing, text = line:match("^(%s*)([-+*])(%s+)(.*)$")
	local number, delimiter
	if not marker then
		indent, number, delimiter, spacing, text = line:match("^(%s*)(%d+)([.)])(%s+)(.*)$")
		if number then
			marker = number .. delimiter
		end
	end

	local checkbox, prefix_length
	if marker then
		prefix_length = #indent + #marker + #spacing
		local state, gap, body = text:match("^(%[[^%]]%])(%s*)(.*)$")
		if state and (gap ~= "" or body == "") then
			checkbox = true
			prefix_length = prefix_length + #state + #gap
			text = body
		end
	end

	if marker and (opening_line or vim.fn.col(".") - 1 >= prefix_length) then
		-- A list-looking line inside a code block should remain ordinary text.
		local ok, node = pcall(function()
			local parser = vim.treesitter.get_parser(0, "markdown")
			if parser then
				parser:parse()
				return vim.treesitter.get_node({
					pos = { vim.fn.line(".") - 1, #indent },
					ignore_injections = true,
				})
			end
		end)
		while ok and node do
			if node:type() == "fenced_code_block" or node:type() == "indented_code_block" then
				return newline .. indent
			end
			node = node:parent()
		end

		if not opening_line and text:match("^%s*$") then
			-- Stay on the now-empty line instead of adding another blank line.
			return vim.keycode("<End><C-U>0<C-D>")
		end
		local next_marker = marker
		if number then
			local step = action == "O" and -1 or 1
			next_marker = tostring(math.max(1, tonumber(number) + step)) .. delimiter
		end
		-- New tasks always start unchecked, even after a completed or custom-state task.
		local next_prefix = indent .. next_marker .. " " .. (checkbox and "[ ] " or "")
		-- Finish inserting the prefix before evaluating a second Enter.
		return newline .. next_prefix .. vim.keycode("<Ignore>")
	end

	if opening_line then
		return action
	end

	-- Resolve this at keypress time: ultimate-autopair loads on InsertEnter.
	for _, mapping in ipairs(vim.api.nvim_get_keymap("i")) do
		if mapping.lhs == "<CR>" and mapping.expr == 1 then
			return mapping.callback and mapping.callback() or vim.fn.eval(vim.keycode(mapping.rhs))
		end
	end
	return vim.keycode("<CR>")
end

vim.keymap.set("i", "<CR>", function()
	return continue_list("<CR>")
end, {
	buffer = true,
	expr = true,
	replace_keycodes = false,
	desc = "Continue Markdown list or finish an empty item",
})

vim.keymap.set("n", "o", function()
	return continue_list("o")
end, {
	buffer = true,
	expr = true,
	replace_keycodes = false,
	desc = "Open a line below and continue Markdown list",
})

vim.keymap.set("n", "O", function()
	return continue_list("O")
end, {
	buffer = true,
	expr = true,
	replace_keycodes = false,
	desc = "Open a line above and continue Markdown list",
})

vim.b.undo_ftplugin = (vim.b.undo_ftplugin or "")
	.. " | setlocal autoindent< | silent! iunmap <buffer> <CR>|silent! nunmap <buffer> o|silent! nunmap <buffer> O"
