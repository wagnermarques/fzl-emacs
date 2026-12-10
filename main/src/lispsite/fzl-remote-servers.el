;;; fzl-remote-servers.el --- Registry of remote servers accessed via SSH/TRAMP -*- lexical-binding: t; -*-

;;; Commentary:
;; Generalizes `fzl-remote-unesp' into a registry of frequently used remote
;; machines.  Every server in `fzl/remote-servers' gets, both from the
;; "Desktoping > Servidores Remotos (TRAMP)" menu and from the `C-c d h' prefix:
;;
;;   - Dired remoto (home or chosen dir) and Dired as root (ssh|sudo multi-hop)
;;   - find-file remoto
;;   - Magit status in a remote repository
;;   - Terminal SSH (term) and remote M-x shell
;;   - Add a remote directory as a project in the Treemacs workspace
;;   - Reachability check (TCP port 22) and `ssh-copy-id' helper
;;
;; Commands invoked from the keyboard prompt for the server (defaulting to the
;; last one used); the menu has one submenu per server.

;;; Code:

(require 'tramp)
(require 'subr-x)
(require 'seq)

(declare-function term-mode "term")
(declare-function term-char-mode "term")
(declare-function treemacs "treemacs")
(declare-function treemacs-current-visibility "treemacs")
(declare-function treemacs-current-workspace "treemacs")
(declare-function treemacs-do-add-project-to-workspace "treemacs")
(declare-function treemacs-workspace->projects "treemacs")
(declare-function treemacs-project->path "treemacs")
(declare-function treemacs--remove-project-from-current-workspace "treemacs")
(declare-function treemacs--persist "treemacs")
(declare-function treemacs--rerender-after-workspace-change "treemacs")

(defgroup fzl-remote-servers nil
  "Servidores remotos acessados via SSH / TRAMP."
  :group 'tools)

(defcustom fzl/remote-servers
  '((:id unesp
     :name "UNESP (200.145.9.174)"
     :host "200.145.9.174"
     :user "wgn"
     :dir "/home/wgn/"
     :vpn t)
    (:id lan
     :name "Servidor LAN (192.168.3.79)"
     :host "192.168.3.79"
     :user "wgn"
     :dir "/home/wgn/"
     :vpn nil))
  "Remote servers available in the TRAMP menus.
Each entry is a plist with keys:
  :id    symbol identifying the server
  :name  label shown in menus and prompts
  :host  hostname, IP or ~/.ssh/config alias
  :user  SSH user
  :dir   default remote directory
  :port  optional SSH port (default 22)
  :vpn   non-nil if the server needs the UNESP VPN (tun0)
  :projects optional list of remote directories offered as Treemacs projects."
  :type '(repeat plist)
  :group 'fzl-remote-servers)

(defvar fzl/remote--last-server nil
  "Name of the last server selected, used as default in prompts.")

;;; ----------------------------------------------------------------------------
;;; TRAMP tuning
;;; ----------------------------------------------------------------------------

(setq tramp-default-method "ssh"
      ;; Don't create .#lock files on remote machines.
      remote-file-name-inhibit-locks t)

;; Use the remote user's own PATH (e.g. ~/.local/bin) so magit/git are found.
(add-to-list 'tramp-remote-path 'tramp-own-remote-path)

;; VC (mode-line git info) over TRAMP makes every remote file open slow.
;; Magit does not depend on VC, so remote Magit keeps working.
(setq vc-ignore-dir-regexp
      (format "\\(%s\\)\\|\\(%s\\)" vc-ignore-dir-regexp tramp-file-name-regexp))

;;; ----------------------------------------------------------------------------
;;; Helpers
;;; ----------------------------------------------------------------------------

(defun fzl/remote--server (id-or-name)
  "Return the server plist matching ID-OR-NAME (symbol id or name string)."
  (seq-find (lambda (s)
              (or (eq (plist-get s :id) id-or-name)
                  (equal (plist-get s :name) id-or-name)))
            fzl/remote-servers))

(defun fzl/remote--read-server (&optional prompt)
  "Ask for a server with PROMPT and return its plist."
  (let* ((names (mapcar (lambda (s) (plist-get s :name)) fzl/remote-servers))
         (choice (if (= (length names) 1)
                     (car names)
                   (completing-read (or prompt "Servidor remoto: ")
                                    names nil t nil nil
                                    (or fzl/remote--last-server (car names))))))
    (setq fzl/remote--last-server choice)
    (fzl/remote--server choice)))

(defun fzl/remote--resolve (server)
  "Return SERVER as a plist; prompt when SERVER is nil."
  (cond ((null server) (fzl/remote--read-server))
        ((symbolp server) (or (fzl/remote--server server)
                              (user-error "Servidor desconhecido: %s" server)))
        (t server)))

(defun fzl/remote--prefix (server &optional sudo)
  "TRAMP prefix (no local path) for SERVER; via sudo when SUDO is non-nil."
  (let* ((host (plist-get server :host))
         (port (plist-get server :port))
         (hop (format "/ssh:%s@%s%s" (plist-get server :user) host
                      (if port (format "#%s" port) ""))))
    (if sudo
        (format "%s|sudo:root@%s:" hop host)
      (concat hop ":"))))

(defun fzl/remote--path (server &optional dir sudo)
  "Full TRAMP path to DIR (default :dir) on SERVER, optionally via SUDO."
  (let ((d (or dir (plist-get server :dir) "/")))
    (unless (string-prefix-p "/" d) (setq d (concat "/" d)))
    (concat (fzl/remote--prefix server sudo) d)))

(defun fzl/remote--reachable-p (server &optional timeout)
  "Return non-nil if SERVER's SSH port answers within TIMEOUT seconds (default 2)."
  (zerop (call-process "timeout" nil nil nil (number-to-string (or timeout 2))
                       "bash" "-c"
                       (format "exec 3<>/dev/tcp/%s/%s"
                               (plist-get server :host)
                               (or (plist-get server :port) 22)))))

(defun fzl/remote--ensure-reachable (server)
  "Signal a helpful error if SERVER is not reachable."
  (unless (fzl/remote--reachable-p server)
    (user-error "%s inacessível na porta SSH.%s"
                (plist-get server :name)
                (if (plist-get server :vpn)
                    " Conecte a VPN UNESP primeiro (C-c d v c)."
                  " Verifique se a máquina está ligada e na rede."))))

;;; ----------------------------------------------------------------------------
;;; Commands
;;; ----------------------------------------------------------------------------

;;;###autoload
(defun fzl/remote-dired (&optional server ask-dir)
  "Open Dired on SERVER's default directory.
With prefix ASK-DIR, prompt for the remote directory."
  (interactive (list nil current-prefix-arg))
  (let ((s (fzl/remote--resolve server)))
    (fzl/remote--ensure-reachable s)
    (dired (if ask-dir
               (read-directory-name "Diretório remoto: " (fzl/remote--path s))
             (fzl/remote--path s)))))

;;;###autoload
(defun fzl/remote-dired-root (&optional server)
  "Open Dired at / on SERVER as root (ssh + sudo multi-hop)."
  (interactive)
  (let ((s (fzl/remote--resolve server)))
    (fzl/remote--ensure-reachable s)
    (dired (fzl/remote--path s "/" t))))

;;;###autoload
(defun fzl/remote-find-file (&optional server)
  "Run `find-file' starting in SERVER's default directory."
  (interactive)
  (let ((s (fzl/remote--resolve server)))
    (fzl/remote--ensure-reachable s)
    (let ((default-directory (fzl/remote--path s)))
      (call-interactively #'find-file))))

;;;###autoload
(defun fzl/remote-magit (&optional server)
  "Run `magit-status' on a Git repository chosen on SERVER."
  (interactive)
  (unless (require 'magit nil t)
    (user-error "Magit não está disponível"))
  (let ((s (fzl/remote--resolve server)))
    (fzl/remote--ensure-reachable s)
    (magit-status (read-directory-name "Repositório Git remoto: "
                                       (fzl/remote--path s)))))

;;;###autoload
(defun fzl/remote-terminal (&optional server)
  "Open (or switch to) an SSH terminal on SERVER."
  (interactive)
  (let* ((s (fzl/remote--resolve server))
         (name (format "ssh-%s" (plist-get s :host)))
         (buf (get-buffer (format "*%s*" name))))
    (if (and buf (get-buffer-process buf))
        (pop-to-buffer buf)
      (let ((args (append (when-let* ((p (plist-get s :port)))
                            (list "-p" (format "%s" p)))
                          (list (format "%s@%s" (plist-get s :user) (plist-get s :host))))))
        (pop-to-buffer (apply #'make-term name "ssh" nil args))
        (term-mode)
        (term-char-mode)))))

;;;###autoload
(defun fzl/remote-shell (&optional server)
  "Open an Emacs `shell' running on SERVER (via TRAMP)."
  (interactive)
  (let ((s (fzl/remote--resolve server)))
    (fzl/remote--ensure-reachable s)
    (let ((default-directory (fzl/remote--path s)))
      (shell (format "*shell-%s*" (plist-get s :host))))))

;;;###autoload
(defun fzl/remote-check (&optional server)
  "Report whether SERVER answers on its SSH port."
  (interactive)
  (let ((s (fzl/remote--resolve server)))
    (if (fzl/remote--reachable-p s)
        (message "[OK] %s acessível (%s)." (plist-get s :name) (fzl/remote--prefix s))
      (message "[FALHA] %s não responde na porta SSH.%s" (plist-get s :name)
               (if (plist-get s :vpn) " VPN UNESP ativa? (C-c d v s)" "")))))

;;;###autoload
(defun fzl/remote-copy-ssh-id (&optional server)
  "Run `ssh-copy-id' for SERVER in a terminal, to stop password prompts."
  (interactive)
  (let ((s (fzl/remote--resolve server)))
    (unless (executable-find "ssh-copy-id")
      (user-error "ssh-copy-id não encontrado"))
    (pop-to-buffer
     (apply #'make-term (format "ssh-copy-id-%s" (plist-get s :host)) "ssh-copy-id" nil
            (append (when-let* ((p (plist-get s :port))) (list "-p" (format "%s" p)))
                    (list (format "%s@%s" (plist-get s :user) (plist-get s :host))))))
    (term-mode)
    (term-char-mode)
    (message "Digite a senha do servidor uma última vez; depois o TRAMP usará a chave SSH.")))

;;;###autoload
(defun fzl/remote-cleanup-connections ()
  "Close all TRAMP connections and buffers (useful after network/VPN changes)."
  (interactive)
  (tramp-cleanup-all-connections)
  (message "Conexões TRAMP encerradas."))

;;; ----------------------------------------------------------------------------
;;; Treemacs integration
;;; ----------------------------------------------------------------------------

;;;###autoload
(defun fzl/remote-treemacs-add-project (&optional server dir)
  "Add remote DIR on SERVER as a project of the current Treemacs workspace."
  (interactive)
  (require 'treemacs)
  (let* ((s (fzl/remote--resolve server))
         (_ (fzl/remote--ensure-reachable s))
         (path (directory-file-name
                (or dir
                    (if (plist-get s :projects)
                        (completing-read "Projeto remoto: "
                                         (mapcar (lambda (d) (fzl/remote--path s d))
                                                 (plist-get s :projects)))
                      (read-directory-name "Diretório remoto para o Treemacs: "
                                           (fzl/remote--path s))))))
         (name (format "%s:%s" (plist-get s :host)
                       (file-name-nondirectory path))))
    (pcase (treemacs-do-add-project-to-workspace path name)
      (`(success . ,_) (message "Projeto remoto adicionado ao Treemacs: %s" name))
      (`(duplicate-project . ,_) (message "Diretório já está no workspace do Treemacs."))
      (`(duplicate-name . ,_) (message "Já existe um projeto chamado %s." name))
      (other (message "Treemacs não adicionou o projeto: %S" other)))
    (unless (eq (treemacs-current-visibility) 'visible)
      (treemacs))))

;;;###autoload
(defun fzl/remote-treemacs-remove-projects ()
  "Remove every remote (TRAMP) project from the current Treemacs workspace."
  (interactive)
  (require 'treemacs)
  (let ((removed 0))
    (dolist (p (treemacs-workspace->projects (treemacs-current-workspace)))
      (when (file-remote-p (treemacs-project->path p))
        (treemacs--remove-project-from-current-workspace p)
        (setq removed (1+ removed))))
    (when (> removed 0)
      (treemacs--persist)
      (when (eq (treemacs-current-visibility) 'visible)
        (treemacs--rerender-after-workspace-change)))
    (message "%d projeto(s) remoto(s) removido(s) do Treemacs." removed)))

;;; ----------------------------------------------------------------------------
;;; Menu (one submenu per server, built on demand)
;;; ----------------------------------------------------------------------------

(defun fzl/remote--server-submenu (s)
  "Return the easy-menu submenu for server plist S."
  (let ((id (plist-get s :id)))
    (list (plist-get s :name)
          (vector "Dired Remoto (home)" `(fzl/remote-dired ',id)
                  :help (fzl/remote--path s))
          (vector "Dired Remoto (escolher diretório)..." `(fzl/remote-dired ',id t))
          (vector "Dired como root (sudo, /)" `(fzl/remote-dired-root ',id))
          (vector "Abrir Arquivo Remoto..." `(fzl/remote-find-file ',id))
          (vector "Magit em Repositório Remoto..." `(fzl/remote-magit ',id))
          "---"
          (vector "Terminal SSH" `(fzl/remote-terminal ',id))
          (vector "Shell Remoto (M-x shell)" `(fzl/remote-shell ',id))
          "---"
          (vector "Adicionar Projeto Remoto ao Treemacs..." `(fzl/remote-treemacs-add-project ',id))
          "---"
          (vector "Verificar Conexão" `(fzl/remote-check ',id))
          (vector "Copiar Chave SSH (ssh-copy-id)" `(fzl/remote-copy-ssh-id ',id)))))

(defun fzl/remote--menu-filter (_items)
  "Build the remote-servers menu from `fzl/remote-servers'."
  (append (mapcar #'fzl/remote--server-submenu fzl/remote-servers)
          (list "---"
                ["Remover Projetos Remotos do Treemacs" fzl/remote-treemacs-remove-projects
                 :keys "C-c d h R"]
                ["Encerrar Conexões TRAMP" fzl/remote-cleanup-connections :keys "C-c d h x"]
                ["Configurar Servidores..." (customize-variable 'fzl/remote-servers)])))

(provide 'fzl-remote-servers)
;;; fzl-remote-servers.el ends here
