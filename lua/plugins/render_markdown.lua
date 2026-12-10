-- 여러 줄짜리 $$ ... $$ 블록은 render-markdown 기본 동작으로는 원문 위에 결과를 덧붙이기만 한다.
-- 블록 원문을 숨기고 그 자리에 렌더링 결과를 보여주는 커스텀 핸들러.
-- bin/latex2unicode: 모르는 명령도 지우지 않는 자체 변환기 (uv 필요). 실패 시 latex2text로 대체.
local converters = { vim.fn.stdpath("config") .. "/bin/latex2unicode", "latex2text" }
local cache = {}

local function convert(input)
  if cache[input] then
    return cache[input]
  end
  for _, cmd in ipairs(converters) do
    if vim.fn.executable(cmd) == 1 then
      local out = vim.system({ cmd }, { stdin = input, text = true }):wait()
      if out.code == 0 and out.stdout then
        local lines = vim.split(vim.trim(out.stdout), "\n", { plain = true })
        cache[input] = lines
        return lines
      end
    end
  end
  cache[input] = { input }
  return cache[input]
end

local function latex_blocks(ctx)
  local root = ctx.root
  local text = vim.treesitter.get_node_text(root, ctx.buf)
  if not text:match("^%$%$") then
    return {} -- inline 수식은 기본 핸들러(position = center)가 처리
  end
  local sr, sc, er, ec = root:range()
  local input = vim.trim(text:match("^%$*(.-)%$*$") or text)
  local lines = convert(input)
  local hl = "RenderMarkdownMath"

  if er == sr then
    -- 한 줄짜리 $$...$$: 원문을 숨기고 그 자리에 결과를 inline으로 표시
    return {
      {
        conceal = true,
        start_row = sr,
        start_col = sc,
        opts = { end_row = er, end_col = ec, conceal = "", virt_text = { { lines[1], hl } }, virt_text_pos = "inline" },
      },
    }
  end
  -- 여러 줄 블록: 블록 줄 전체를 숨기고(conceal_lines) 결과 줄로 대체.
  -- 커서가 블록 안 어느 줄에 있든 anti-conceal로 원문 전체가 다시 보인다.
  local replace = {}
  for _, line in ipairs(lines) do
    replace[#replace + 1] = { { string.rep(" ", sc) .. line, hl } }
  end
  return {
    {
      conceal = true,
      start_row = sr,
      start_col = sc,
      opts = { end_row = er, end_col = ec, conceal_lines = "" },
      replace = replace,
    },
  }
end

return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    -- dependencies = { "nvim-treesitter/nvim-treesitter", "echasnovski/mini.nvim" }, -- if you use the mini.nvim suite
    -- dependencies = { "nvim-treesitter/nvim-treesitter", "echasnovski/mini.icons" }, -- if you use standalone mini plugins
    dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" }, -- if you prefer nvim-web-devicons
    ft = { "markdown", "rmd", "pandoc" },
    ---@module 'render-markdown'
    ---@type render.md.UserConfig
    opts = {
      file_types = { "markdown", "rmd", "pandoc" },
      -- 수식($...$, $$...$$)을 유니코드로 치환해서 렌더링 (treesitter latex 파서 + bin/latex2unicode)
      latex = {
        enabled = true,
        converter = converters,
        position = "center",
        block = false, -- 블록 수식은 아래 커스텀 핸들러가 처리
      },
      custom_handlers = {
        latex = { extends = true, parse = latex_blocks },
      },
    },
  },
}
