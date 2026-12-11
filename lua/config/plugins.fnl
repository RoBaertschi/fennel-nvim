(local data (vim.fn.stdpath :data))
(local config (vim.fn.stdpath :config))
(local loop (or vim.uv vim.loop))
(local plugins [])
(local pack-dir (.. data "/site/pack"))

(fn mkdir [dir]
  (when (not (loop.fs_stat dir))
    (let [d (vim.schedule_wrap (lambda [] vim.fn.mkdir "p" dir) 0)]
      (d)
      ))
  nil)

(mkdir pack-dir)

(fn plugin-path [plugin]
  (.. (.. (.. (.. pack-dir "/") plugin) "/start/") plugin))

(fn installed [plugin]
  (if (loop.fs_stat (plugin-path plugin))
      true
      false))

(fn add-plugin-to-rtp [plugin]
  (assert (installed plugin))
  (vim.opt.rtp:append (plugin-path plugin)))

(fn clone-plugin [src to branch?]
  (mkdir to)
  (let [result
         (let [sync-output
                (vim.system [:git :clone
                                  (if branch?
                                      (.. "--branch=" branch?)
                                      nil)
                                  src to])]
           (sync-output:wait)
           )]
    (if (= result.code 0) nil result)
    ))

(fn add-plugin [name src branch?]
  (when (not (installed name))
    (case (clone-plugin src (plugin-path name) (or branch? nil))
      failed (error (vim.inspect failed))
      nil nil)))


(add-plugin :tokyonight "https://github.com/folke/tokyonight.nvim.git")
(add-plugin :nvim-treesitter "https://github.com/RoBaertschi/nvim-treesitter" :main)
(add-plugin :which-key "https://github.com/folke/which-key.nvim")
(add-plugin :mason "https://github.com/mason-org/mason.nvim")
(add-plugin :lsp-config "https://github.com/neovim/nvim-lspconfig")
(add-plugin :mini "https://github.com/echasnovski/mini.nvim")
(add-plugin :plenary "https://github.com/nvim-lua/plenary.nvim") ; for harpoon
(add-plugin :harpoon "https://github.com/ThePrimeagen/harpoon" :harpoon2)
(add-plugin :blink.cmp "https://github.com/saghen/blink.cmp" :v1.7.0)
(add-plugin :conform "https://github.com/stevearc/conform.nvim")
(add-plugin :todo-comments "https://github.com/folke/todo-comments.nvim")
(add-plugin :rivial "https://github.com/robaertschi/rivial")

(vim.cmd "packl!")

(vim.cmd "colorscheme tokyonight-night")


(local group (vim.api.nvim_create_augroup "vimrc-treesitter" { :clear true }))
(vim.api.nvim_create_autocmd
  "User"
  {
  :pattern "TSUpdate"
  : group
  :callback
  (lambda [args]
    (tset (. (require :nvim-treesitter.parsers) :odin)
          :install_info {
            :url "https://github.com/RoBaertschi/tree-sitter-odin"
            :branch "master"
          })
    (tset (. (require :nvim-treesitter.parsers) :go)
          :install_info {
           :url "https://github.com/nvlbg/tree-sitter-go"
           :revision "5a6af13a0a5b45bc76cac289c783b315b2b74e13"
          })
    (tset (require :nvim-treesitter.parsers)
          :sjson {
           :install_info {
            :url "https://github.com/RoBaertschi/tree-sitter-sjson"
            :revision "c9b7e606de8ec376a4641e7db1ca5722d5afff2d"
           }
           :maintainers [ "@RoBaertschi" ]
           :tier 2
          }))
  }
  )

(local nvim-treesitter (require :nvim-treesitter))
(nvim-treesitter.setup {})
(vim.cmd "TSUpdate")

(local to_install [:bash :c :diff :html
                         :lua :luadoc :markdown
                         :markdown_inline :query :vim
                         :vimdoc])

(let [installed (nvim-treesitter.get_installed) install {}]
  (each [_ value (ipairs to_install)]
    (var already-installed false)
    (each [_ found (ipairs installed)]
      (when found (set already-installed true)))
    (when (not already-installed)
      (table.insert install value))
    )
  (nvim-treesitter.install install))

(vim.api.nvim_create_autocmd
  "FileType"
  {
  : group
  :callback (lambda
              [args]

              (let [
                    attach (lambda [buf language]
                             (if
                               (not (vim.treesitter.language.add language))
                               false
                               (let []
                                 (vim.treesitter.start buf language)
                                 (set vim.wo.foldlevel 99)
                                 (when (~= language :c)
                                   (set vim.bo.indentexpr "v:lua.require'nvim-treesitter'.indentexpr()"))
                                 (set vim.opt.foldlevelstart -1)
                                 (set vim.opt.foldnestmax 99)
                                 true
                               )
                             ))
                    language (vim.treesitter.language.get_lang args.match)

                    ]
                (when (and language (~= language :odin))
                  (when (and
                          (not (attach args.buf language))
                          (: (vim.iter ((. (require :nvim-treesitter) :get_available))) :any (lambda [item] (= item language))))
                    (let
                      [installing ((. (require :nvim-treesitter.install) :install) language)]
                      (installing:await
                        (lambda [] (attach args.buf language))))))
                ) nil
              )
  })

; Which key

(local which-key (require :which-key))
(which-key.setup {})
(vim.keymap.set "n" "<leader>?" (lambda [] (which-key.show {:global false})))

; Mason
(local mason (require :mason))
(mason.setup {})

; mini icons
((. (require :mini.icons) :setup))

; mini.pick
((. (require :mini.icons) :setup))
(local mini-pick (require :mini.pick))
(mini-pick.setup)

; harpoon
(local harpoon (require :harpoon))
(harpoon:setup)

; mini
((. (require :mini.extra) :setup))
((. (require :mini.files) :setup)
 {
 :windows {
  :preview true
 }
 })
((. (require :mini.align) :setup) {
                                  :modifiers {
                                   ; "=" (lambda [steps opts] (tset opts :split_pattern "%p*=+[<>~]*"))
                                  }
                                  })
((. (require :mini.ai) :setup) { :n_lines 500 })
((. (require :mini.surround) :setup) {})
(local statusline (require :mini.statusline))
(statusline.setup { :use_icons true })
(tset statusline :section_location (lambda [] "%2l:%-2v"))


; conform.nvim
((. (require :conform) :setup) {:notify_on_error false
                                :format_on_save
                                (lambda [bufnr]
                                  (let [disable_filetype { :c true :cpp true }]
                                    (if (. disable_filetype (. (. vim.bo bufnr) :filetype)) nil {:timeout_ms 500 :lsp_format :fallback})))
                                :formatters_by_ft
                                {
                                 :lua { 1 :stylua }
                                 :javascript { 1 "prettier" }
                                 :typescript { 1 "prettier" }
                                 :typescriptreact { 1 "prettier" }
                                }})

(vim.keymap.set :n "<leader>f" (lambda [] ((. (require :conform) :format) { :async true :lsp_format :fallback })))

((. (require :todo-comments) :setup)
 {
  :signs false
  :highlight {
   :pattern [ ".*<(KEYWORDS)\\s*:" ".*<(KEYWORDS)\\s*\\(\\w*\\)\\s*:" ]
   :keyword :bg
  }
  :search {
   :pattern "\\b(KEYWORDS)\\s*(\\(\\w*\\))?\\s*:"
  }
 })

nil
