;;; init.el --- Configuration file -*- lexical-binding: t -*-
;;; Package -- Summary:
;;; Commentary:

;;; Code:

;;; shows errors details in buffer (only in interactive mode)
(unless noninteractive
  (setq debug-on-error t))
;(require 'edebug)


;; configuring emacs load-path
;; add this file dir to load-path
;; it is needed to require another .el files that lives in this same dir and from its subdir
;; to make its works, when you start emacs using this init.el as configuration follow this rule:
;; "cd $this_dir && emacs -q -l init.el &"
(normal-top-level-add-to-load-path '("."))
(normal-top-level-add-subdirs-to-load-path)

;; configuring melpa repo and install usepackage
;; the use-package is need by other lisp module like 'config-emacs-environment-variables below
(require 'pkgconfig-usepackage)

;; Atualiza catalogo apenas se o cache local estiver vazio (sem travar a inicialização em caso de falha de rede)
(unless package-archive-contents
  (ignore-errors (package-refresh-contents)))

;;This package synchronizes Emacs's internal exec-path with your shell's PATH.
(use-package exec-path-from-shell
  :ensure t
  :config
  (dolist (var '("SSH_AUTH_SOCK" "SSH_AGENT_PID" "GPG_AGENT_INFO"))
    (add-to-list 'exec-path-from-shell-variables var))
  (exec-path-from-shell-initialize))


;;if you behind a proxy uncomment this line
;;(require 'config-proxy)

(use-package which-key
  :ensure t
  :config
  (setq which-key-idle-delay 0.5)  ; Set the delay before which-key popup appears
  (setq which-key-side-window-location 'right)  ; Show which-key popup on the right side
  (which-key-mode))  ; Enable which-key mode



;;tryin to make emacs understand brazilian portuguese language
;;it's not works a lot of time

;; config-emacs-defaults-language nao ta funcionando legal ainda
(require 'config-emacs-defaults-language)

;;define all global variables
(require 'config-emacs-environment-variables) ;;this file calls pkgconfig-load-vars

;;load centralized user preferences and configurations
(require 'config)

;;changing some emacs defaulst config
(require 'config-emacs-defaults)

(require 'config-mode-dired)
(require 'config-mode-ibuffer)


;;;;;;;;;;;;;;;;;;;;;;;;;
;;; SqlI ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;
(require 'sql-connections)


;;;;;;;;;;;;;;;;;;;;;;;;;
;;; conding languages ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;

;;for html/css/js coding
;;it will open the html in the browser using emacs simple http-server 
(require 'config-mode-impatient-mode) 

(require 'coding-lang-java)
(require 'coding-lang-ccpp)
;(require 'coding-lang-json)
;(require 'coding-lang-markdown)
;(require 'coding-lang-xml)
;(require 'coding-lang-yaml)
;(require 'coding-lang-kotlin)
;(require 'coding-R)


(require 'pkgconfig-ess)
(require 'pkgconfig-restclient)




;;; configuring langtool if java is available  ;;;;
;;; https://languagetool.org/download/
;; Java verification and conditional langtool loading
(when (and (fboundp 'fzl-java-executable-find)
           (fzl-java-executable-find))
  (condition-case err
      (progn
        (require 'config-langtool)
        (message "LanguageTool loaded successfully"))
    (error
     (message "Failed to load LanguageTool: %s" (error-message-string err))
     nil))) ; Return nil on failure



;;for some reason edit markdown raise polymode not updated errors
(use-package polymode
  :ensure t
  :defer t)



;;some util functions
(require 'fzl-util-shell)
(require 'fzl-util-path)



;;all-the-icons is dependency pkg for treemacs, company and maybe others
;;to make it works was needed to M-x package-delete all-the-icons RET to delete pre installed all-the-icons
;;and restart emacs with this configuration to completelly reintall all-the-icons
;;install nerd font
;;https://www.nerdfonts.com/font-downloads
;;mkdir -p ~/.local/share/fonts
;;mv FiraCodeTemp/*.ttf ~/.local/share/fonts/
;;fc-cache -f -v
;;fc-list | grep -i "FiraCode"
(require 'pkgconfig-all-the-icons)
(use-package nerd-icons
  :ensure t
  :defer t)
(require 'config-theme)
(require 'pkgconfig-projectile)
(require 'pkgconfig-treemacs)
(require 'pkgconfig-antigravity)
(require 'pkgconfig-helm)



(require 'pkgconfig-docker)




;;;;;;;;;;;;;;;;;
;;controlling emacs buffers
;;;;;;;;;;;;;;;;;
(require 'fzl-views-strategies)

;;this makes .log files buffer works as tail -f its contents
(require 'config-buffer-for--logs)


(require 'fzl-emacs-hooks-startup)
(require 'fzl-ide-feat-grep)
(require 'fzl-ide-feat-keys)
(require 'fzl-ide-feat-menus)
(require 'desktoping-apps)
(require 'fzl-remote-unesp)
(require 'fzl-remote-servers)
(require 'fzl-dashboard)
;(require 'fzl-ide-feat-warp)

;; Iniciar servidor do Emacs na inicialização para comunicação com a extensão de navegador e emacsclient
(unless noninteractive
  (require 'server)
  (unless (server-running-p)
    (server-start)
    (message "Emacs server started for browser extension and emacsclient.")))

(require 'pkgconfig-magit)

(require 'pkgconfig-company)
(require 'coding-lang-server-provider-docker)
(require 'coding-lang-sql)

(require 'coding-lang-lisp)
(require 'coding-lang-php)
(require 'coding-lang-shellscript)
(require 'coding-yaml)

;;its is the basic for angular
(require 'coding-lang-typescript)
(require 'coding-lang-angular)

(require 'coding-lang-python)
(require 'coding-lang-rust)

;;its specific format for angular

;;orgmode configuration
(require 'config-mode-orgmode)
(require 'ox-material)

(require 'files-special-files)
(require 'pkgconfig-undo-tree)

(unless noninteractive
  (require 'pkgconfig-copilot))

(require 'fzl-menu-ias)

(require 'pkgconfig-org-zotxt)
(require 'pkgconfig-helm-bibtex)




;;abre alguns buffers de interesse
;;(fzl/view/open-this-buffers)

;;escolhe uma estrategia de view (aplicada no fim de init.el)
;;(fzl-views--open-ibuffer-and-dired)


;; Set default coding system to UTF-8
(prefer-coding-system 'utf-8)
(set-default-coding-systems 'utf-8)
(set-terminal-coding-system 'utf-8)
(set-keyboard-coding-system 'utf-8)
(setq default-buffer-file-coding-system 'utf-8)

;; If you use Windows
(setq locale-coding-system 'utf-8)

;; For older Emacs versions
(unless (boundp 'buffer-file-coding-system)
  (defvar buffer-file-coding-system 'utf-8))

;; If you use a graphical interface
(setq x-select-request-type '(UTF8_STRING COMPOUND_TEXT TEXT STRING))



;; Define the Nerd Font to be used for icons/symbols fallback
(let ((nerd-font-name (or (and (boundp 'fzl/font-family) fzl/font-family) "FiraCode Nerd Font Mono")))
  (when (find-font (font-spec :name nerd-font-name))
    (set-fontset-font t 'unicode (font-spec :family nerd-font-name) nil 'append)
    (set-fontset-font t 'symbol nerd-font-name nil 'append)
    (message "Font fallback set to %s for icons/symbols." nerd-font-name)))

;; Set the default font using the explicit font-spec form
;; (It's vital that the name here matches the name used above)
(let ((font-name (or (and (boundp 'fzl/font-family) fzl/font-family) "FiraCode Nerd Font Mono"))
      (font-size (or (and (boundp 'fzl/font-height) fzl/font-height) 120)))
  (set-face-attribute 'default nil :family font-name :height font-size))

;;(open_dot_env_defined_buffers)
;;(teste)


;;(require 'fzl_menus)

;(require 'emacs-onstart)
;;programming languages integrations

;;;;;;;;;;;;;;;;;
;; some os facilities
;;;;;;;;;;;;;;;;;
(if (file-exists-p "/etc/debian_version")
    (progn
      (require 'linux-debian)
      (require 'linux-debian-install-fonts))
  (require 'linux-fedora))

;;;;;;;;;;;;;;;;;
;; fzlbpms utilities to work with stack of containers as bpms
;;;;;;;;;;;;;;;;;
(require 'fzlbpms)


(require 'edu-tools)

;;(require 'tesaurus_from_json)


;;;;;;;;;;;;;;;;;
;; Startup files & layout (configured in config.el)
;;;;;;;;;;;;;;;;;
(when (boundp 'fzl/startup-files)
  (dolist (file fzl/startup-files)
    (when (and file (file-exists-p file))
      (find-file file))))

;; Apply configured view strategy
(if (fboundp 'fzl-views-apply-startup-strategy)
    (fzl-views-apply-startup-strategy)
  (fzl-views--open-ibuffer-and-dired))

;; Display features health dashboard on startup if enabled
(when (and (not noninteractive)
           (bound-and-true-p fzl/dashboard-show-on-startup)
           (fboundp 'fzl/dashboard-show))
  (fzl/dashboard-show))


