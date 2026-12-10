;;; desktoping-apps.el --- Desktop applications, host configs, sync, bookmarks, and shortcuts manager -*- lexical-binding: t -*-

;;; Commentary:
;; This package organizes desktop application launchers, cloud synchronization
;; commands, host/system configuration files, Buku bookmark management, and developer utilities.
;; It establishes a dedicated prefix keymap (C-c d) and installs the "Desktoping"
;; menu bar item with shortcut hints for all actions.

;;; Code:

(require 'easymenu)
(require 'subr-x)
(require 'fzl-util-browser nil t)
(require 'fzl-remote-unesp nil t)
(require 'fzl-remote-servers nil t)
(require 'fzl-dashboard nil t)

;;; ============================================================================
;;; Helper Functions
;;; ============================================================================

(defun desktoping--open-file-sudo (file-path)
  "Open FILE-PATH with root/sudo privileges via TRAMP."
  (let ((path (expand-file-name file-path)))
    (if (or (zerop (user-uid))
            (string-prefix-p "/sudo::" path))
        (find-file path)
      (find-file (concat "/sudo::" path)))))

(defun desktoping--open-file-or-sudo (file-path)
  "Open FILE-PATH. If not writable, attempt to open via TRAMP sudo."
  (let ((path (expand-file-name file-path)))
    (if (file-writable-p path)
        (find-file path)
      (desktoping--open-file-sudo path))))

(defun desktoping-open-file-sudo (file)
  "Prompt for a FILE and open it with root/sudo privileges via TRAMP."
  (interactive "fOpen file with sudo: ")
  (desktoping--open-file-sudo file))

(defun desktoping--browse-url (url)
  "Open URL in the default browser."
  (if (fboundp 'fzl-open-url-in-browser)
      (fzl-open-url-in-browser url)
    (browse-url url)))

;;; ============================================================================
;;; Group 1: Productivity & Office Applications
;;; ============================================================================

(defun desktoping-app-chromium ()
  "Launch Chromium Browser in the background."
  (interactive)
  (let ((chromium-bin (or (executable-find "chromium-browser")
                          (executable-find "chromium")
                          "chromium-browser")))
    (start-process "desktoping-chromium" nil chromium-bin)
    (message "Launched Chromium Browser in background.")))

(defun desktoping-app-libreoffice ()
  "Launch LibreOffice in the background."
  (interactive)
  (start-process "desktoping-libreoffice" nil "libreoffice")
  (message "Launched LibreOffice in background."))

(defun desktoping-libreoffice-open-templates-dir ()
  "Open the LibreOffice user templates directory in Dired."
  (interactive)
  (let ((dir (expand-file-name "~/.config/libreoffice/4/user/templates/")))
    (unless (file-directory-p dir)
      (make-directory dir t))
    (dired dir)))

(defun desktoping-libreoffice-open-mytemplates-dir ()
  "Open the LibreOffice custom mytemplates directory in Dired."
  (interactive)
  (let ((dir (expand-file-name "~/.config/libreoffice/4/user/mytemplates/")))
    (unless (file-directory-p dir)
      (make-directory dir t))
    (dired dir)))

(defun desktoping-libreoffice-open-extensions-dir ()
  "Open the LibreOffice extensions directory in Dired."
  (interactive)
  (let ((dir (expand-file-name "~/.config/libreoffice/4/user/uno_packages/")))
    (unless (file-directory-p dir)
      (make-directory dir t))
    (dired dir)))

(defun desktoping-libreoffice-open-templates-web ()
  "Open the LibreOffice templates website in browser."
  (interactive)
  (desktoping--browse-url "https://www.libreofficetemplates.net"))

;;; ============================================================================
;;; Group 2: Cloud & Synchronization Tools
;;; ============================================================================

(defun desktoping-cloud-rclone-gdrive-to-desktop ()
  "Run rclone sync from GDrive_wgn: to ~/Desktop asynchronously."
  (interactive)
  (unless (executable-find "rclone")
    (user-error "O binário 'rclone' não foi encontrado no PATH"))
  (async-shell-command "rclone sync GDrive_wgn:/ ~/Desktop" "*desktoping-rclone-sync*")
  (message "Started rclone sync: GDrive -> Desktop"))

(defun desktoping-cloud-rclone-desktop-to-gdrive ()
  "Run rclone sync from ~/Desktop to GDrive_wgn: asynchronously."
  (interactive)
  (unless (executable-find "rclone")
    (user-error "O binário 'rclone' não foi encontrado no PATH"))
  (async-shell-command "rclone sync ~/Desktop GDrive_wgn:/" "*desktoping-rclone-sync*")
  (message "Started rclone sync: Desktop -> GDrive"))

(defun desktoping-cloud-azure-login ()
  "Run Azure CLI interactive login in a shell buffer."
  (interactive)
  (unless (executable-find "az")
    (user-error "O binário 'az' (Azure CLI) não foi encontrado no PATH"))
  (let ((buf (get-buffer-create "*desktoping-azure-login*")))
    (display-buffer buf)
    (async-shell-command "az login" buf)
    (message "Executed `az login` in buffer *desktoping-azure-login*.")))

;;; ============================================================================
;;; Group 2.1: Ollama
;;; ============================================================================

(defconst desktoping-ollama-models-page-url
  "https://centropaulasouza.sharepoint.com/:fl:/r/contentstorage/x8FNO-xtskuCRX2_fMTHLQ7pLMpBu1FKitYh_0wBEXk/Biblioteca%20de%20Documentos/Copilot/onde%20encontrar%20os%20modelos%20que%20eu%20posso%20rodar%20no%20ol.page?d=w7a6980ead1504a058503ce667b097efc&csf=1&web=1&e=jZYYir&nav=cz0lMkZjb250ZW50c3RvcmFnZSUyRng4Rk5PLXh0c2t1Q1JYMl9mTVRITFE3cExNcEJ1TUZLaXRZaF8wd0JFWGsmZD1iJTIxNkdLMWNNWXYyVWlmeVhMT04zMjRCZU0xSU5Nand0WkptNzRpU0E3SzJ1S2duWFEyZWQzX1Q1SmJZWFFUMzVRQyZmPTAxSEtEWEJNN0tRQlVYVVVHUkFWRklLQTZPTVo1UVM3WDQmYz0lMkYmcD0lNDBmbHVpZHglMkZsb29wLXBhZ2UtY29udGFpbmVy"
  "URL of the organization page listing available Ollama models.")

(defun desktoping--require-ollama ()
  "Signal a user error unless the Ollama executable is available."
  (unless (executable-find "ollama")
    (user-error "Ollama was not found in PATH. Use Desktoping > Ollama > Install Ollama")))

(defun desktoping-ollama-install ()
  "Run Ollama's official Linux installer in an interactive shell."
  (interactive)
  (unless (y-or-n-p "Run Ollama's official installer from ollama.com? ")
    (user-error "Ollama installation cancelled"))
  (let ((buffer (get-buffer-create "*desktoping-ollama-install*")))
    (shell buffer)
    (with-current-buffer buffer
      (goto-char (point-max))
      (insert "curl -fsSL https://ollama.com/install.sh | sh")
      (comint-send-input))
    (pop-to-buffer buffer)
    (message "Started the official Ollama installer in %s." (buffer-name buffer))))

(defun desktoping-ollama-open-models-page ()
  "Open the organization page listing available Ollama models."
  (interactive)
  (desktoping--browse-url desktoping-ollama-models-page-url))

(defun desktoping-ollama-open-library ()
  "Open the official Ollama model library."
  (interactive)
  (desktoping--browse-url "https://ollama.com/library"))

(defun desktoping-ollama-list-models ()
  "Show locally installed Ollama models in an output buffer."
  (interactive)
  (desktoping--require-ollama)
  (async-shell-command "ollama list" "*desktoping-ollama-models*"))

(defun desktoping-ollama-list-running-models ()
  "Show models currently loaded by the Ollama server."
  (interactive)
  (desktoping--require-ollama)
  (async-shell-command "ollama ps" "*desktoping-ollama-running*"))

(defun desktoping-ollama-pull-model (model)
  "Download MODEL from the Ollama library asynchronously."
  (interactive "sOllama model to download (for example llama3.2): ")
  (desktoping--require-ollama)
  (if (string-empty-p (string-trim model))
      (user-error "A model name is required")
    (async-shell-command
     (format "ollama pull %s" (shell-quote-argument (string-trim model)))
     "*desktoping-ollama-pull*")))

(defun desktoping-ollama-open-api-guide ()
  "Open the local guide for calling the Ollama REST API."
  (interactive)
  (let* ((dir (file-name-directory (or load-file-name buffer-file-name
                                       (locate-library "desktoping-apps"))))
         (file (expand-file-name "ollama-rest-api-guide.org" dir)))
    (if (file-exists-p file)
        (find-file file)
      (user-error "Ollama REST API guide not found: %s" file))))

(defun desktoping-ollama-open-api-docs ()
  "Open the official Ollama API documentation."
  (interactive)
  (desktoping--browse-url "https://docs.ollama.com/api"))

;;; ============================================================================
;;; Group 3: Configuration Files (Host, System, AI Harnesses & User)
;;; ============================================================================

;; ----------------------------------------------------------------------------
;; 3.1 Host & System (/etc) configs (Open with sudo via TRAMP)
;; ----------------------------------------------------------------------------

(defun desktoping-config-hosts ()
  "Open /etc/hosts with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/hosts"))

(defun desktoping-config-fstab ()
  "Open /etc/fstab with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/fstab"))

(defun desktoping-config-resolv ()
  "Open /etc/resolv.conf with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/resolv.conf"))

(defun desktoping-config-sshd ()
  "Open /etc/ssh/sshd_config with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/ssh/sshd_config"))

(defun desktoping-config-sudoers ()
  "Open /etc/sudoers with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/sudoers"))

(defun desktoping-config-selinux ()
  "Open /etc/selinux/config with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/selinux/config"))

(defun desktoping-config-dnf ()
  "Open /etc/dnf/dnf.conf with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/dnf/dnf.conf"))

(defun desktoping-config-environment ()
  "Open /etc/environment with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/environment"))

(defun desktoping-config-docker-daemon ()
  "Open /etc/docker/daemon.json with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/docker/daemon.json"))

(defun desktoping-config-crontab ()
  "Open /etc/crontab with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/crontab"))

(defun desktoping-config-limits ()
  "Open /etc/security/limits.conf with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/security/limits.conf"))

(defun desktoping-config-ansible-hosts ()
  "Open /etc/ansible/hosts with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/ansible/hosts"))

(defun desktoping-config-ansible ()
  "Open /etc/ansible/ansible.cfg or ~/.ansible.cfg with sudo if necessary."
  (interactive)
  (let ((file (if (file-exists-p "~/.ansible.cfg")
                  (expand-file-name "~/.ansible.cfg")
                "/etc/ansible/ansible.cfg")))
    (desktoping--open-file-or-sudo file)))

(defun desktoping-config-network-ifcfg ()
  "Open network configuration file or directory with sudo privileges via TRAMP."
  (interactive)
  (let ((ifcfg-file "/etc/sysconfig/network-scripts/ifcfg-enp2s0")
        (nm-dir "/etc/NetworkManager/system-connections")
        (scripts-dir "/etc/sysconfig/network-scripts"))
    (cond
     ((file-exists-p ifcfg-file)
      (desktoping--open-file-sudo ifcfg-file))
     ((file-directory-p nm-dir)
      (desktoping--open-file-sudo nm-dir))
     ((file-directory-p scripts-dir)
      (desktoping--open-file-sudo scripts-dir))
     (t
      (desktoping--open-file-sudo ifcfg-file)))))

;; ----------------------------------------------------------------------------
;; 3.2 Systemd services configs (Open with sudo via TRAMP)
;; ----------------------------------------------------------------------------

(defun desktoping-config-docker-service ()
  "Open systemd docker.service file with sudo privileges via TRAMP."
  (interactive)
  (let ((paths '("/etc/systemd/system/docker.service"
                 "/usr/lib/systemd/system/docker.service"
                 "/lib/systemd/system/docker.service")))
    (desktoping--open-file-sudo
     (or (seq-find #'file-exists-p paths)
         "/usr/lib/systemd/system/docker.service"))))

(defun desktoping-config-docker-storage ()
  "Open docker-storage-setup configuration file with sudo privileges via TRAMP."
  (interactive)
  (desktoping--open-file-sudo "/etc/sysconfig/docker-storage-setup"))

(defun desktoping-config-mariadb-service ()
  "Open systemd mariadb.service file with sudo privileges via TRAMP."
  (interactive)
  (let ((paths '("/etc/systemd/system/mariadb.service"
                 "/usr/lib/systemd/system/mariadb.service"
                 "/lib/systemd/system/mariadb.service")))
    (desktoping--open-file-sudo
     (or (seq-find #'file-exists-p paths)
         "/usr/lib/systemd/system/mariadb.service"))))

;; ----------------------------------------------------------------------------
;; 3.3 AI Harnesses & Agents configurations
;; ----------------------------------------------------------------------------

(defun desktoping-config-gemini-settings (&optional sudo)
  "Open ~/.gemini/settings.json (or ~/.gemini/settings).
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (cond
               ((file-exists-p (expand-file-name "~/.gemini/settings.json"))
                (expand-file-name "~/.gemini/settings.json"))
               ((file-exists-p (expand-file-name "~/.gemini/settings"))
                (expand-file-name "~/.gemini/settings"))
               (t (expand-file-name "~/.gemini/settings.json")))))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-gemini-cli-settings (&optional sudo)
  "Open ~/.gemini/antigravity-cli/settings.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.gemini/antigravity-cli/settings.json")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-gemini-config (&optional sudo)
  "Open ~/.gemini/config/config.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.gemini/config/config.json")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-claude-settings (&optional sudo)
  "Open ~/.claude/settings.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.claude/settings.json")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-claude-desktop (&optional sudo)
  "Open ~/.config/Claude/claude_desktop_config.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.config/Claude/claude_desktop_config.json")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-copilot-config (&optional sudo)
  "Open ~/.copilot/config.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.copilot/config.json")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-copilot-settings (&optional sudo)
  "Open ~/.copilot/settings.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.copilot/settings.json")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-opencode (&optional sudo)
  "Open ~/.config/opencode/opencode.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.config/opencode/opencode.json")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-openclaude (&optional sudo)
  "Open ~/.openclaude/settings.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.openclaude/settings.json")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-kimi (&optional sudo)
  "Open ~/.kimi-code/config.toml.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.kimi-code/config.toml")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-antigravity-argv (&optional sudo)
  "Open ~/.antigravity/argv.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (expand-file-name "~/.antigravity/argv.json")))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

(defun desktoping-config-aider (&optional sudo)
  "Open ~/.aider.conf.yml or ~/.aider/analytics.json.
With prefix arg SUDO, open with sudo privileges."
  (interactive "P")
  (let ((file (cond
               ((file-exists-p (expand-file-name "~/.aider.conf.yml"))
                (expand-file-name "~/.aider.conf.yml"))
               ((file-exists-p (expand-file-name "~/.aider/analytics.json"))
                (expand-file-name "~/.aider/analytics.json"))
               (t (expand-file-name "~/.aider.conf.yml")))))
    (if sudo
        (desktoping--open-file-sudo file)
      (desktoping--open-file-or-sudo file))))

;; ----------------------------------------------------------------------------
;; 3.4 User & Developer configs (~/)
;; ----------------------------------------------------------------------------

(defun desktoping-config-git ()
  "Open global git configuration ~/.gitconfig."
  (interactive)
  (find-file (expand-file-name "~/.gitconfig")))

(defun desktoping-config-bashrc ()
  "Open ~/.bashrc."
  (interactive)
  (find-file (expand-file-name "~/.bashrc")))

(defun desktoping-config-maven ()
  "Open Maven settings.xml."
  (interactive)
  (find-file (expand-file-name "~/.m2/settings.xml")))

(defun desktoping-config-gradle ()
  "Open Gradle properties file."
  (interactive)
  (find-file (expand-file-name "~/.gradle/gradle.properties")))

(defun desktoping-config-emacs-init ()
  "Open fzl-emacs init.el configuration."
  (interactive)
  (let ((fzl-init (expand-file-name "main/src/lispsite/init.el"
                                    (or (bound-and-true-p fzlemacs-dir--fzlemacs-home)
                                        (let ((lib (locate-library "desktoping-apps")))
                                          (and lib (expand-file-name "../../.." (file-name-directory lib))))
                                        default-directory))))
    (if (file-exists-p fzl-init)
        (find-file fzl-init)
      (find-file user-init-file))))

;;; ============================================================================
;;; Group 4: Bookmarks Management (Buku Integration)
;;; ============================================================================

(defvar desktoping-buku-db-path
  (expand-file-name "bookmarks/bookmarks.db"
                    (or (bound-and-true-p fzlemacs-dir--fzlemacs-home)
                        (let ((lib (locate-library "desktoping-apps")))
                          (and lib (expand-file-name "../../.." (file-name-directory lib))))
                        (expand-file-name "../../.." (file-name-directory (or load-file-name buffer-file-name default-directory)))))
  "Path to the fzl-emacs Buku SQLite database stored in the project repository.")

;; Ensure path points to active repository if fzlemacs-dir--fzlemacs-home is set.
;; Only bookmarks.sql is versioned; bookmarks.db is a local cache that may not exist yet.
(when (and (bound-and-true-p fzlemacs-dir--fzlemacs-home)
           (file-directory-p (expand-file-name "bookmarks" fzlemacs-dir--fzlemacs-home)))
  (setq desktoping-buku-db-path (expand-file-name "bookmarks/bookmarks.db" fzlemacs-dir--fzlemacs-home)))

;; Keep environment variable in sync so external tools/subprocesses also use the project database
(setenv "BUKU_DB_PATH" desktoping-buku-db-path)

;; Keep bookmarks.db <-> bookmarks.sql (versioned text) in sync: rebuilds the DB
;; from the SQL at startup and rewrites the SQL on every DB change.
;; See docs/features/buku-text-persistence.md
(when (require 'fzl-buku-sync nil t)
  (fzl-buku-sync-mode 1))

(defun desktoping--buku-bin ()
  "Find buku executable binary path, checking PATH and pipx standard locations."
  (or (let ((pipx-buku (expand-file-name "~/.local/bin/buku")))
        (when (file-executable-p pipx-buku) pipx-buku))
      (executable-find "buku")
      "buku"))

(defun desktoping--buku-cmd-base ()
  "Build the base buku command line with project database parameter."
  (let ((db (expand-file-name desktoping-buku-db-path)))
    (unless (file-directory-p (file-name-directory db))
      (make-directory (file-name-directory db) t))
    (format "PYTHONWARNINGS=\"ignore\" %s --nostdin --db %s"
            (shell-quote-argument (desktoping--buku-bin))
            (shell-quote-argument db))))

(defun desktoping-buku-open-manager ()
  "Open interactive ebuku manager if available, or launch search."
  (interactive)
  (if (fboundp 'ebuku)
      (progn
        (when (boundp 'ebuku-db-path)
          (setq ebuku-db-path desktoping-buku-db-path))
        (ebuku))
    (if (or (executable-find (desktoping--buku-bin)) (file-executable-p (desktoping--buku-bin)))
        (progn
          (message "Package 'ebuku' not installed (use M-x package-install RET ebuku). Opening search...")
          (desktoping-buku-search-and-open))
      (message "Buku CLI not found. Install with: pipx install buku"))))

(defun desktoping--buku-parse-json (str)
  "Extract and parse JSON array from Buku output STR, ignoring warning noise."
  (let ((start (string-match "\\[" str))
        (end (when (string-match "\\][^]]*$" str)
               (match-end 0))))
    (if (and start end)
        (condition-case nil
            (json-parse-string (substring str start end) :object-type 'alist :array-type 'list)
          (error nil))
      nil)))

(defun desktoping--buku-get-entries ()
  "Fetch and parse all Buku bookmark entries."
  (unless (or (executable-find (desktoping--buku-bin)) (file-executable-p (desktoping--buku-bin)))
    (user-error "Buku executable not found in PATH. Install with: pipx install buku"))
  (let* ((cmd (format "%s -p -j 2>/dev/null" (desktoping--buku-cmd-base)))
         (json-str (shell-command-to-string cmd)))
    (desktoping--buku-parse-json json-str)))

(defun desktoping--buku-get-all-tags (entries)
  "Extract a unique, sorted list of all tags from ENTRIES."
  (let (tag-list)
    (dolist (item entries)
      (let ((raw-tags (cdr (assq 'tags item))))
        (when raw-tags
          (let ((split-tags (if (listp raw-tags)
                                raw-tags
                              (split-string raw-tags "," t "[ \t\n\r]+"))))
            (dolist (tag split-tags)
              (let ((clean (string-trim tag)))
                (unless (or (string-empty-p clean) (member clean tag-list))
                  (push clean tag-list))))))))
    (sort tag-list #'string-lessp)))

(defun desktoping--buku-entry-has-tag-p (item tag)
  "Check if ITEM has TAG."
  (let ((raw-tags (cdr (assq 'tags item))))
    (when raw-tags
      (let ((split-tags (if (listp raw-tags)
                            raw-tags
                          (split-string raw-tags "," t "[ \t\n\r]+"))))
        (seq-some (lambda (tg) (string= (string-trim tg) tag)) split-tags)))))

(defvar desktoping--buku-tags-cache nil
  "Cache for Buku tags and bookmark counts: (MTIME . ((TAG . COUNT) ...)).")

(defun desktoping--buku-get-tag-counts (entries)
  "Calculate bookmark counts per tag from ENTRIES, sorted alphabetically by tag name."
  (let ((counts (make-hash-table :test 'equal)))
    (dolist (item entries)
      (let ((raw-tags (cdr (assq 'tags item))))
        (when raw-tags
          (let ((split-tags (if (listp raw-tags)
                                raw-tags
                              (split-string raw-tags "," t "[ \t\n\r]+"))))
            (dolist (tag split-tags)
              (let ((clean (string-trim tag)))
                (unless (string-empty-p clean)
                  (puthash clean (1+ (gethash clean counts 0)) counts))))))))
    (let (result)
      (maphash (lambda (tag count)
                 (push (cons tag count) result))
               counts)
      (sort result (lambda (a b) (string-lessp (car a) (car b)))))))

(defun desktoping--buku-tag-groups-menu-filter (&optional _menu-items)
  "Dynamic menu filter generating subitems for each Buku tag/group.
Clicking a tag/group subitem opens all bookmarks belonging to that group."
  (condition-case err
      (let* ((db (expand-file-name desktoping-buku-db-path))
             (mtime (and (file-exists-p db)
                         (file-attribute-modification-time (file-attributes db))))
             (cached-data (and mtime desktoping--buku-tags-cache))
             (tag-counts
              (if (and cached-data (equal (car cached-data) mtime))
                  (cdr cached-data)
                (let* ((entries (ignore-errors (desktoping--buku-get-entries)))
                       (counts (and entries (desktoping--buku-get-tag-counts entries))))
                  (when mtime
                    (setq desktoping--buku-tags-cache (cons mtime counts)))
                  counts))))
        (if (not tag-counts)
            (list ["(No tag/groups found)" nil :active nil])
          (mapcar
           (lambda (tc)
             (let* ((tag (car tc))
                    (count (cdr tc))
                    (label (format "%s (%d)" tag count))
                    (help (format "Open all %d bookmarks for group '%s' in browser" count tag)))
               (vector label
                       (list 'desktoping-buku-open-all-in-tag tag t)
                       t
                       :help help)))
           tag-counts)))
    (error
     (list (vector (format "(Error: %s)" (error-message-string err)) nil :active nil)))))

(defun desktoping--completing-read (prompt collection &optional predicate require-match initial-input hist def inherit-input-method)
  "Safe wrapper around `completing-read` supporting Helm, nesting, and recursive minibuffers."
  (let ((enable-recursive-minibuffers t))
    (if (and (bound-and-true-p helm-alive-p) (fboundp 'helm-comp-read))
        (helm-comp-read prompt collection
                        :test predicate
                        :must-match require-match
                        :initial-input initial-input
                        :history hist
                        :default def
                        :allow-nest t
                        :name prompt)
      (completing-read prompt collection predicate require-match initial-input hist def inherit-input-method))))

(defun desktoping-buku-search-and-open ()
  "Search Buku bookmarks interactively and open selected URL in default browser."
  (interactive)
  (let ((entries (desktoping--buku-get-entries)))
    (if (not entries)
        (message "No bookmarks found in Buku database (or database is empty).")
      (let* ((candidates
              (mapcar (lambda (item)
                        (let* ((index (cdr (assq 'index item)))
                               (raw-title (cdr (assq 'title item)))
                               (uri (cdr (assq 'uri item)))
                               (desc (cdr (assq 'description item)))
                               (tags (cdr (assq 'tags item)))
                               (tag-str (if (listp tags) (string-join tags ", ") (or tags "")))
                               (title (cond
                                       ((and (stringp raw-title) (not (string-empty-p raw-title)) (not (string= raw-title "Untitled"))) raw-title)
                                       ((and (stringp desc) (not (string-empty-p desc))) desc)
                                       (t uri)))
                               (display (format "[#%s] %s  (%s)%s"
                                                index
                                                title
                                                uri
                                                (if (string-empty-p tag-str) "" (concat "  🏷️ " tag-str)))))
                          (cons display uri)))
                      entries))
             (choice (desktoping--completing-read "Open Bookmark: " (mapcar #'car candidates) nil t))
             (selected-url (cdr (assoc choice candidates))))
        (when selected-url
          (desktoping--browse-url selected-url)
          (message "Opened: %s" selected-url))))))

(defun desktoping-buku-browse-by-tag ()
  "Filter and browse Bookmarks by a selected Tag/Group."
  (interactive)
  (let* ((entries (desktoping--buku-get-entries))
         (tags (desktoping--buku-get-all-tags entries)))
    (if (not tags)
        (message "No tagged bookmarks found in database.")
      (let* ((tag-candidates
              (mapcar (lambda (tag)
                        (let* ((matching (seq-filter (lambda (item) (desktoping--buku-entry-has-tag-p item tag)) entries))
                               (count (length matching))
                               (display (format "🏷️ %-15s  (%d bookmark%s)" tag count (if (= count 1) "" "s"))))
                          (cons display tag)))
                      tags))
             (choice-tag (desktoping--completing-read "Filter by Tag/Group: " (mapcar #'car tag-candidates) nil t))
             (chosen-tag (cdr (assoc choice-tag tag-candidates))))
        (when chosen-tag
          (let* ((filtered (seq-filter (lambda (item) (desktoping--buku-entry-has-tag-p item chosen-tag)) entries))
                 (candidates
                  (mapcar (lambda (item)
                            (let* ((index (cdr (assq 'index item)))
                                   (raw-title (cdr (assq 'title item)))
                                   (uri (cdr (assq 'uri item)))
                                   (desc (cdr (assq 'description item)))
                                   (tags (cdr (assq 'tags item)))
                                   (tag-str (if (listp tags) (string-join tags ", ") (or tags "")))
                                   (title (cond
                                           ((and (stringp raw-title) (not (string-empty-p raw-title)) (not (string= raw-title "Untitled"))) raw-title)
                                           ((and (stringp desc) (not (string-empty-p desc))) desc)
                                           (t uri)))
                                   (display (format "[#%s] %s  (%s)%s"
                                                    index
                                                    title
                                                    uri
                                                    (if (string-empty-p tag-str) "" (concat "  🏷️ " tag-str)))))
                              (cons display uri)))
                          filtered))
                 (choice (desktoping--completing-read (format "Bookmarks in group [%s]: " chosen-tag)
                                                      (mapcar #'car candidates) nil t))
                 (selected-url (cdr (assoc choice candidates))))
            (when selected-url
              (desktoping--browse-url selected-url)
              (message "Opened: %s" selected-url))))))))

(defun desktoping-buku-open-all-in-tag (&optional tag no-confirm)
  "Open ALL bookmarks belonging to a selected Tag/Group in separate browser tabs.
When TAG is nil, interactively prompts for a Tag/Group to open.
If NO-CONFIRM is non-nil, opens all links without asking for confirmation."
  (interactive)
  (let* ((entries (desktoping--buku-get-entries))
         (tags (desktoping--buku-get-all-tags entries)))
    (if (not tags)
        (message "No tagged bookmarks found in database.")
      (let* ((chosen-tag
              (or tag
                  (let ((tag-candidates
                         (mapcar (lambda (tg)
                                   (let* ((matching (seq-filter (lambda (item) (desktoping--buku-entry-has-tag-p item tg)) entries))
                                          (count (length matching))
                                          (display (format "🏷️ %-15s  (%d bookmark%s)" tg count (if (= count 1) "" "s"))))
                                     (cons display tg)))
                                 tags)))
                    (cdr (assoc (desktoping--completing-read "Open all links for Tag/Group: " (mapcar #'car tag-candidates) nil t)
                                tag-candidates)))))
             (filtered (when chosen-tag
                         (seq-filter (lambda (item) (desktoping--buku-entry-has-tag-p item chosen-tag)) entries)))
             (urls (delq nil (mapcar (lambda (item) (cdr (assq 'uri item))) filtered))))
        (cond
         ((not chosen-tag)
          nil)
         ((not urls)
          (message "No URLs found for tag '%s'." chosen-tag))
         ((and (not no-confirm)
               (not (yes-or-no-p (format "Open all %d bookmarks for group '%s' in Chromium? " (length urls) chosen-tag))))
          (message "Cancelled opening bookmarks for group '%s'." chosen-tag))
         (t
          (dolist (u urls)
            (desktoping--browse-url u))
          (message "Opened %d bookmarks for group '%s'." (length urls) chosen-tag)))))))

(defun desktoping-buku-open-tag-group (tag)
  "Open all bookmarks belonging to TAG directly in browser tabs."
  (interactive
   (let* ((entries (desktoping--buku-get-entries))
          (tags (desktoping--buku-get-all-tags entries)))
     (list (desktoping--completing-read "Open all links for Tag/Group: " tags nil t))))
  (desktoping-buku-open-all-in-tag tag t))

(defun desktoping-buku-add-bookmark (url title tags comment)
  "Add a new bookmark to Buku with URL, optional TITLE, TAGS, and optional COMMENT.
Prompts for TAGS with autocomplete from existing groups, allowing new tags as well.
If the URL already exists in Buku, automatically appends the TAGS to the existing bookmark."
  (interactive
   (let* ((default-url (or (thing-at-point 'url) (current-kill 0 t) ""))
          (entries (ignore-errors (desktoping--buku-get-entries)))
          (existing-tags (and entries (desktoping--buku-get-all-tags entries)))
          (in-url (read-string (format "URL (%s): " (if (string-empty-p default-url) "required" default-url))
                               nil nil (if (string-empty-p default-url) nil default-url)))
          (in-title (read-string "Title (optional, blank to auto-fetch): "))
          (in-tags (desktoping--completing-read
                    "Tags / Group (choose existing or type new, comma-separated): "
                    (or existing-tags '("projetos" "dev" "emacs" "linux"))
                    nil nil))
          (in-comment (read-string "Comment / Description (optional): ")))
     (list in-url in-title in-tags in-comment)))
  (unless (or (executable-find (desktoping--buku-bin)) (file-executable-p (desktoping--buku-bin)))
    (user-error "Buku executable not found. Install with: pipx install buku"))
  (if (string-empty-p url)
      (message "No URL provided.")
    (let* ((clean-tags (if (or (null tags) (string-empty-p (string-trim tags)))
                           ""
                         (mapconcat #'string-trim
                                    (split-string tags "," t "[ \t\r\n]+")
                                    ",")))
           (cmd (format "%s -a %s %s %s %s 2>&1"
                        (desktoping--buku-cmd-base)
                        (shell-quote-argument url)
                        (if (string-empty-p clean-tags) "" (shell-quote-argument clean-tags))
                        (if (or (null comment) (string-empty-p comment)) "" (format "-c %s" (shell-quote-argument comment)))
                        (if (or (null title) (string-empty-p title)) "" (format "--title %s" (shell-quote-argument title)))))
           (output (shell-command-to-string cmd)))
      (cond
       ;; If URL already exists, append the new tags to the existing bookmark
       ((string-match "already exists at index \\([0-9]+\\)" output)
        (let ((index (match-string 1 output)))
          (if (string-empty-p clean-tags)
              (message "Buku: URL already exists at index #%s (no new tags to append)." index)
            (let* ((update-cmd (format "%s -u %s --tag + %s 2>&1"
                                       (desktoping--buku-cmd-base)
                                       index
                                       (shell-quote-argument clean-tags)))
                   (update-out (shell-command-to-string update-cmd)))
              (if (string-match-p "Error\\|Traceback\\|ModuleNotFoundError" update-out)
                  (message "Error appending tag to index #%s: %s" index update-out)
                (setq desktoping--buku-tags-cache nil)
                (message "Buku: URL already exists at index #%s. Added to tag/group(s): %s" index clean-tags))))))
       ((string-match-p "Error\\|Traceback\\|ModuleNotFoundError" output)
        (message "Error adding bookmark: %s" output))
       (t
        (setq desktoping--buku-tags-cache nil)
        (message "Buku: Bookmark added successfully! (Tags: %s)" (if (string-empty-p clean-tags) "none" clean-tags)))))))

(defun desktoping-buku-add-batch (tag urls-input)
  "Add multiple URLs in batch under a TAG/Group in Buku.
URLS-INPUT can contain multiple links separated by spaces or newlines.
If left blank, uses links from clipboard."
  (interactive
   (let* ((entries (ignore-errors (desktoping--buku-get-entries)))
          (existing-tags (and entries (desktoping--buku-get-all-tags entries)))
          (in-tag (desktoping--completing-read
                   "Group/Tag for these URLs: "
                   (or existing-tags '("projetos" "dev" "emacs" "linux"))
                   nil nil))
          (clip (or (current-kill 0 t) ""))
          (default-val (if (string-match-p "https?://" clip) clip nil))
          (in-urls (read-string (format "Paste URLs (space/newline separated%s): "
                                        (if default-val ", default: clipboard" ""))
                                nil nil default-val)))
     (list in-tag in-urls)))
  (unless (or (executable-find (desktoping--buku-bin)) (file-executable-p (desktoping--buku-bin)))
    (user-error "Buku executable not found."))
  (let* ((clean-tag (downcase (string-trim (or tag "general"))))
         (raw-list (split-string (or urls-input "") "[ \t\r\n]+" t))
         (urls (seq-filter (lambda (s) (string-match-p "^https?://" s)) raw-list))
         (count 0))
  (if (not urls)
      (message "No valid HTTP/HTTPS URLs found in input.")
    (dolist (u urls)
      (let* ((cmd (format "%s -a %s %s 2>&1"
                          (desktoping--buku-cmd-base)
                          (shell-quote-argument u)
                          (shell-quote-argument clean-tag)))
             (out (shell-command-to-string cmd)))
        ;; If exists, append tag
        (if (string-match "already exists at index \\([0-9]+\\)" out)
            (let* ((idx (match-string 1 out))
                   (upd (format "%s -u %s --tag + %s 2>&1"
                                (desktoping--buku-cmd-base)
                                idx
                                (shell-quote-argument clean-tag))))
              (shell-command-to-string upd)))
        (setq count (1+ count))))
    (setq desktoping--buku-tags-cache nil)
    (message "Buku: Successfully added/updated %d bookmark(s) in group '%s'!" count clean-tag))))

(defun desktoping-buku-export-html (file)
  "Export Buku bookmarks to Netscape HTML format (importable into any browser)."
  (interactive "FExport bookmarks to HTML file: ")
  (unless (or (executable-find (desktoping--buku-bin)) (file-executable-p (desktoping--buku-bin)))
    (user-error "Buku executable not found in PATH."))
  (let ((cmd (format "%s -e %s" (desktoping--buku-cmd-base) (shell-quote-argument (expand-file-name file)))))
    (shell-command cmd)
    (message "Exported Buku bookmarks to %s" file)))

(defun desktoping-buku-import-html (file)
  "Import bookmarks from an HTML file into Buku."
  (interactive "fImport bookmarks from HTML file: ")
  (unless (or (executable-find (desktoping--buku-bin)) (file-executable-p (desktoping--buku-bin)))
    (user-error "Buku executable not found in PATH."))
  (let ((cmd (format "%s -i %s" (desktoping--buku-cmd-base) (shell-quote-argument (expand-file-name file)))))
    (async-shell-command cmd "*desktoping-buku-import*")
    (message "Importing bookmarks from %s into Buku..." file)))

(defun desktoping-buku-open-tutorial ()
  "Open the Brazilian Portuguese Buku tutorial in Emacs."
  (interactive)
  (let* ((dir (file-name-directory (or load-file-name buffer-file-name (locate-library "desktoping-apps") "")))
         (file (expand-file-name "buku-tutorial-guia.org" dir)))
    (if (file-exists-p file)
        (find-file file)
      (find-file (expand-file-name "buku-tutorial-guia.org" default-directory)))))

(defun desktoping--buku-extension-dir ()
  "Return absolute path to the fzl-emacs-extension directory."
  (let* ((home (or (and (boundp 'fzlemacs-dir--fzlemacs-home) fzlemacs-dir--fzlemacs-home)
                   (let ((lib (locate-library "desktoping-apps")))
                     (and lib (expand-file-name "../../.." (file-name-directory lib))))
                   (expand-file-name "../../.." (file-name-directory (or load-file-name buffer-file-name default-directory)))))
         (candidates
          (delq nil
                (list
                 ;; 1. Peer repository fzl-emacs-extension (active development):
                 (expand-file-name "../fzl-emacs-extension" home)
                 ;; 2. From desktoping-apps library location:
                 (let ((lib (locate-library "desktoping-apps")))
                   (and lib (expand-file-name "../../../gitsubmodules/fzl-emacs-extension" (file-name-directory lib))))
                 ;; 3. Submodule relative to home:
                 (expand-file-name "gitsubmodules/fzl-emacs-extension" home)
                 ;; 4. Submodule relative to default-directory:
                 (expand-file-name "gitsubmodules/fzl-emacs-extension" default-directory)
                 ;; 5. Peer repository fzl-emacs-bookmarks:
                 (expand-file-name "../fzl-emacs-bookmarks" home))))
         (found (seq-find (lambda (dir)
                            (and dir
                                 (file-directory-p dir)
                                 (file-exists-p (expand-file-name "native-host/fzl_buku_native_host.py" dir))))
                          candidates)))
    (or found
        (expand-file-name "../fzl-emacs-extension" home)
        (expand-file-name "gitsubmodules/fzl-emacs-extension" home)
        (car candidates))))

(defcustom desktoping-buku-auto-ensure-host t
  "When non-nil, automatically ensure browser extension host manifests and permissions on Emacs startup."
  :type 'boolean
  :group 'desktoping)

(defcustom desktoping-buku-auto-start-http-server t
  "When non-nil, automatically start the Buku HTTP bridge server on Emacs startup."
  :type 'boolean
  :group 'desktoping)

(defvar desktoping-buku-http-server-process nil
  "Process handle for the fzl-buku HTTP bridge server.")

(defun desktoping-buku-http-server-running-p ()
  "Return non-nil if fzl_buku_server is listening on port 8765 or process is alive."
  (or (and (processp desktoping-buku-http-server-process)
           (process-live-p desktoping-buku-http-server-process))
      (and (executable-find "ss")
           (let ((res (call-process "ss" nil nil nil "-tlpn" "sport = :8765")))
             (and (eq res 0)
                  (with-temp-buffer
                    (call-process "ss" nil t nil "-tlpn" "sport = :8765")
                    (string-match-p "8765" (buffer-string))))))))

(defun desktoping-buku-http-server-start (&optional verbose)
  "Start the fzl_buku_server.py HTTP bridge in the background."
  (interactive '(t))
  (let* ((ext-dir (desktoping--buku-extension-dir))
         (server-script (and ext-dir (expand-file-name "native-host/fzl_buku_server.py" ext-dir))))
    (if (desktoping-buku-http-server-running-p)
        (when verbose
          (message "FZL Buku HTTP Bridge já está ativo em http://127.0.0.1:8765."))
      (if (and server-script (file-exists-p server-script))
          (progn
            (set-file-modes server-script #o755)
            (setq desktoping-buku-http-server-process
                  (start-process "fzl-buku-http-server"
                                 "*fzl-buku-http-server*"
                                 "python3" server-script))
            (set-process-query-on-exit-flag desktoping-buku-http-server-process nil)
            (message "FZL Buku HTTP Bridge iniciado em http://127.0.0.1:8765."))
        (when verbose
          (message "FZL Buku: Script fzl_buku_server.py não encontrado em %s." ext-dir))))))

(defun desktoping-buku-http-server-stop ()
  "Stop the fzl_buku_server.py HTTP bridge process."
  (interactive)
  (let ((stopped nil))
    (when (and (processp desktoping-buku-http-server-process)
               (process-live-p desktoping-buku-http-server-process))
      (delete-process desktoping-buku-http-server-process)
      (setq desktoping-buku-http-server-process nil)
      (setq stopped t))
    (let ((fuser (executable-find "fuser")))
      (when fuser
        (call-process fuser nil nil nil "-k" "8765/tcp")
        (setq stopped t)))
    (if stopped
        (message "FZL Buku HTTP Bridge parado.")
      (message "FZL Buku HTTP Bridge não estava ativo."))))

(defun desktoping-buku-http-server-restart ()
  "Restart the fzl_buku_server.py HTTP bridge process."
  (interactive)
  (desktoping-buku-http-server-stop)
  (sit-for 0.5)
  (desktoping-buku-http-server-start t))

(defun desktoping--buku-write-all-manifests (host-script)
  "Write native messaging manifests directly for Chromium-based browsers and Firefox."
  (let ((chrome-json (format "{\n  \"name\": \"fzl_emacs_buku\",\n  \"description\": \"FZL Emacs Buku Native Messaging Host\",\n  \"path\": \"%s\",\n  \"type\": \"stdio\",\n  \"allowed_origins\": [\n    \"chrome-extension://ckmmhjhihijcbgiibcnmieooofnibjeg/\"\n  ]\n}\n" host-script))
        (firefox-json (format "{\n  \"name\": \"fzl_emacs_buku\",\n  \"description\": \"FZL Emacs Buku Native Messaging Host\",\n  \"path\": \"%s\",\n  \"type\": \"stdio\",\n  \"allowed_extensions\": [\n    \"fzl-emacs-buku@fzl.desktop\"\n  ]\n}\n" host-script))
        (chrome-dirs (list
                      "~/.config/google-chrome/NativeMessagingHosts"
                      "~/.config/chromium/NativeMessagingHosts"
                      "~/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts"
                      "~/.config/microsoft-edge/NativeMessagingHosts"))
        (firefox-dir "~/.mozilla/native-messaging-hosts"))
    (dolist (dir chrome-dirs)
      (let* ((d (expand-file-name dir))
             (browser-root (directory-file-name (file-name-directory (directory-file-name d)))))
        (when (file-directory-p browser-root)
          (make-directory d t)
          (let ((dest (expand-file-name "fzl_emacs_buku.json" d)))
            (with-temp-file dest
              (insert chrome-json))
            (set-file-modes dest #o644)))))
    (let ((fd (expand-file-name firefox-dir)))
      (when (file-directory-p (expand-file-name "~/.mozilla"))
        (make-directory fd t)
        (let ((dest (expand-file-name "fzl_emacs_buku.json" fd)))
          (with-temp-file dest
            (insert firefox-json))
          (set-file-modes dest #o644))))))

(defun desktoping-buku-ensure-native-host (&optional verbose)
  "Ensure the browser extension can execute the native host Python script.
- Verifies that `fzl_buku_native_host.py' and `install-native-host.sh' are executable (chmod +x).
- Ensures that browser manifests point to the correct, existing script path.
- Ensures the Emacs server is running for emacsclient calls.
- Optionally starts the HTTP Bridge background server if enabled."
  (interactive '(t))
  ;; 1. Ensure Emacs server is active
  (require 'server)
  (unless (server-running-p)
    (server-start)
    (when verbose (message "Emacs server started.")))

  ;; 2. Locate native host script
  (let* ((ext-dir (desktoping--buku-extension-dir))
         (host-script (and ext-dir (expand-file-name "native-host/fzl_buku_native_host.py" ext-dir)))
         (installer-script (and ext-dir (expand-file-name "native-host/install-native-host.sh" ext-dir))))
    (if (not (and host-script (file-exists-p host-script)))
        (when verbose
          (message "FZL Buku: Script do host nativo não encontrado em %s." ext-dir))
      ;; Ensure permissions
      (set-file-modes host-script #o755)
      (when (and installer-script (file-exists-p installer-script))
        (set-file-modes installer-script #o755))

      ;; 3. Check if any installed browser manifest needs updating
      (let* ((chrome-manifests (list
                                "~/.config/google-chrome/NativeMessagingHosts/fzl_emacs_buku.json"
                                "~/.config/chromium/NativeMessagingHosts/fzl_emacs_buku.json"
                                "~/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts/fzl_emacs_buku.json"
                                "~/.config/microsoft-edge/NativeMessagingHosts/fzl_emacs_buku.json"))
             (firefox-manifest "~/.mozilla/native-messaging-hosts/fzl_emacs_buku.json")
             (all-manifests (cons firefox-manifest chrome-manifests))
             (needs-install nil))
        (dolist (m-path all-manifests)
          (let ((exp (expand-file-name m-path)))
            (if (not (file-exists-p exp))
                (let* ((m-dir (file-name-directory exp))
                       (browser-dir (directory-file-name (file-name-directory (directory-file-name m-dir)))))
                  (when (file-directory-p browser-dir)
                    (setq needs-install t)))
              ;; Manifest exists, check if path matches host-script
              (condition-case nil
                  (with-temp-buffer
                    (insert-file-contents exp)
                    (let ((txt (buffer-string)))
                      (unless (and (string-match "\"path\":[ \t]*\"\\([^\"]+\\)\"" txt)
                                   (string= (match-string 1 txt) host-script)
                                   (file-executable-p (match-string 1 txt)))
                        (setq needs-install t))))
                (error (setq needs-install t))))))

        ;; Run installer script or write manifests directly
        (when needs-install
          (if (and installer-script (file-exists-p installer-script))
              (let* ((process-environment (append (list "FZL_EMACS_SERVER_ACTIVE=1"
                                                        "FZL_SKIP_EMACSCLIENT_CHECK=1"
                                                        "INSIDE_EMACS=1")
                                                  process-environment))
                     (cmd (format "bash %s >/dev/null 2>&1" (shell-quote-argument installer-script))))
                (call-process-shell-command cmd))
            (desktoping--buku-write-all-manifests host-script)))

        ;; 4. Ensure HTTP Bridge if configured
        (when (and desktoping-buku-auto-start-http-server
                   (not noninteractive))
          (desktoping-buku-http-server-start nil))

        (when verbose
          (message "FZL Buku: Host nativo verificado e pronto para a extensão (%s)." host-script))))))

(defun desktoping-buku-install-browser-extensions ()
  "Install Native Messaging Host and guide installation in local browsers.
Executes the native host installer script to register manifests for Chromium,
Chrome, Brave, Edge, and Firefox, ensures Emacs server is active, copies the
extension path to the kill-ring/clipboard, and provides guided one-click
browser launcher actions."
  (interactive)
  (let* ((ext-dir (desktoping--buku-extension-dir))
         (installer-script (expand-file-name "native-host/install-native-host.sh" ext-dir))
         (manifest-file (expand-file-name "manifest.json" ext-dir)))
    (unless (file-exists-p installer-script)
      (user-error "Extension installer not found at %s. Run: git submodule update --init" installer-script))
    (desktoping-server-start)
    (message "Installing Native Messaging Host for Chromium & Firefox...")
    (let* ((process-environment (append (list "FZL_EMACS_SERVER_ACTIVE=1"
                                              "FZL_SKIP_EMACSCLIENT_CHECK=1"
                                              "INSIDE_EMACS=1")
                                        process-environment))
           (cmd (format "bash %s" (shell-quote-argument installer-script)))
           (output (shell-command-to-string cmd)))
      (kill-new ext-dir)
      (let ((buf (get-buffer-create "*fzl-buku-extension-install*")))
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (erase-buffer)
            (insert "#+TITLE: 🌐 Instalação da Extensão FZL Emacs Buku nos Navegadores\n")
            (insert "#+AUTHOR: fzl-emacs\n")
            (insert "#+STARTUP: showall\n\n")
            (insert "* ✅ Host de Mensagens Nativas Instalado com Sucesso!\n\n")
            (insert "Os manifestos nativos foram registrados no seu sistema:\n")
            (insert "- Chromium / Chrome / Brave / Edge: =~/.config/*/NativeMessagingHosts/fzl_emacs_buku.json=\n")
            (insert "- Mozilla Firefox: =~/.mozilla/native-messaging-hosts/fzl_emacs_buku.json=\n\n")
            (insert "* 📌 Pasta da Extensão (COPIADA para Área de Transferência / Clipboard):\n\n")
            (insert (format "  =%s=\n\n" ext-dir))
            (insert "* 🚀 Como Carregar no Navegador (Passo a Passo):\n\n")
            (insert "** A. No Chromium / Google Chrome / Brave Browser:\n")
            (insert "1. Abra a página de extensões: =chrome://extensions= (pressione =c= neste buffer)\n")
            (insert "2. No canto superior direito, ative o botão *Modo do desenvolvedor* (Developer mode).\n")
            (insert "3. Clique em *Carregar sem compactação* (Load unpacked).\n")
            (insert "4. Pressione =Ctrl+V= para colar o caminho da pasta copiado acima e confirme.\n")
            (insert "5. Pronto! O ícone do FZL Buku aparecerá na barra de ferramentas.\n\n")
            (insert "** B. No Mozilla Firefox:\n")
            (insert "1. Abra a página de depuração: =about:debugging#/runtime/this-firefox= (pressione =f= neste buffer)\n")
            (insert "2. Clique no botão *Carregar extensão temporária...* (Load Temporary Add-on...).\n")
            (insert (format "3. Selecione o arquivo: =%s=\n" manifest-file))
            (insert "4. Pronto! A extensão será carregada com o ID =fzl-emacs-buku@fzl.desktop=.\n\n")
            (insert "* ⌨️ Teclas de Ação Rápida deste Buffer:\n")
            (insert "| Tecla | Ação                                                        |\n")
            (insert "|-------+-------------------------------------------------------------|\n")
            (insert "| =c=   | Abrir página de extensões no Chromium (=chrome://extensions=) |\n")
            (insert "| =f=   | Abrir depuração no Firefox (=about:debugging=)              |\n")
            (insert "| =w=   | Copiar caminho da pasta da extensão para o clipboard        |\n")
            (insert "| =r=   | Reexecutar instalador do Native Messaging Host              |\n")
            (insert "| =q=   | Fechar este buffer                                          |\n\n")
            (insert "* 📋 Saída do Instalador Nativo:\n\n")
            (insert "#+BEGIN_EXAMPLE\n")
            (insert output)
            (insert "\n#+END_EXAMPLE\n"))
          (org-mode)
          (local-set-key (kbd "c")
                         (lambda ()
                           (interactive)
                           (let ((bin (or (executable-find "chromium-browser")
                                          (executable-find "chromium")
                                          (executable-find "google-chrome")
                                          (executable-find "brave-browser"))))
                             (if bin
                                 (progn
                                   (start-process "fzl-ext-chromium" nil bin "chrome://extensions")
                                   (message "Launched Chromium at chrome://extensions."))
                               (desktoping--browse-url "chrome://extensions")))))
          (local-set-key (kbd "f")
                         (lambda ()
                           (interactive)
                           (let ((bin (executable-find "firefox")))
                             (if bin
                                 (progn
                                   (start-process "fzl-ext-firefox" nil bin "about:debugging#/runtime/this-firefox")
                                   (message "Launched Firefox at about:debugging#/runtime/this-firefox."))
                               (desktoping--browse-url "about:debugging#/runtime/this-firefox")))))
          (local-set-key (kbd "w")
                         (lambda ()
                           (interactive)
                           (kill-new ext-dir)
                           (message "Copiado para o clipboard: %s" ext-dir)))
          (local-set-key (kbd "r") #'desktoping-buku-install-browser-extensions)
          (local-set-key (kbd "q") #'quit-window)
          (setq-local buffer-read-only t))
        (pop-to-buffer buf)
        (message "Native host installed! Path copied to clipboard. Press 'c' for Chromium or 'f' for Firefox.")))))

(defun desktoping-bibtex-open-tutorial ()
  "Open the BibTeX/Zotero-like tutorial in Emacs."
  (interactive)
  (let* ((dir (file-name-directory (or load-file-name buffer-file-name (locate-library "desktoping-apps") "")))
         (file (expand-file-name "bibtex-tutorial-guia.org" dir)))
    (if (file-exists-p file)
        (find-file file)
      (find-file (expand-file-name "bibtex-tutorial-guia.org" default-directory)))))

(defun desktoping-change-bibnotes-dir ()
  "Interactively change FZLEMACS_BIBNOTES_HOME and reconfigure BibTeX variables."
  (interactive)
  (let ((new-dir (read-directory-name "New Bibnotes Dir (FZLEMACS_BIBNOTES_HOME): "
                                      (if (boundp 'fzlemacs-dir-bibnotes-home)
                                          fzlemacs-dir-bibnotes-home
                                        (expand-file-name "~/WORKING/Researching-bibtex-manager-data")))))
    ;; Update the global variable
    (setq fzlemacs-dir-bibnotes-home (expand-file-name new-dir))
    
    ;; Re-evaluate variables for helm-bibtex if loaded
    (when (boundp 'bibtex-completion-bibliography)
      (setq bibtex-completion-bibliography (list (expand-file-name "references.bib" fzlemacs-dir-bibnotes-home)))
      (setq bibtex-completion-library-path (list (expand-file-name "pdfs" fzlemacs-dir-bibnotes-home)))
      (setq bibtex-completion-notes-path (expand-file-name "notes" fzlemacs-dir-bibnotes-home)))
      
    ;; Re-evaluate variables for ebib if loaded
    (when (boundp 'ebib-preload-bib-files)
      (setq ebib-preload-bib-files (list (expand-file-name "references.bib" fzlemacs-dir-bibnotes-home)))
      (setq ebib-notes-directory (expand-file-name "notes" fzlemacs-dir-bibnotes-home))
      (setq ebib-file-search-dirs (list (expand-file-name "pdfs" fzlemacs-dir-bibnotes-home))))
      
    ;; Re-evaluate variables for org-ref if loaded
    (when (boundp 'org-ref-default-bibliography)
      (setq org-ref-default-bibliography (list (expand-file-name "references.bib" fzlemacs-dir-bibnotes-home)))
      (setq org-ref-pdf-directory (expand-file-name "pdfs" fzlemacs-dir-bibnotes-home))
      (setq org-ref-notes-directory (expand-file-name "notes" fzlemacs-dir-bibnotes-home)))

    (message "FZLEMACS_BIBNOTES_HOME changed to: %s" fzlemacs-dir-bibnotes-home)))

(defun desktoping-buku-open-start-day-urls-buffer (&optional custom-tag)
  "Open start-day-* routine URLs from Buku in an interactive Org buffer.
If CUSTOM-TAG is provided or prefix argument is used, filter by that tag pattern."
  (interactive
   (list (when current-prefix-arg
           (read-string "Filter Buku by tag pattern (default 'start-day'): " "start-day"))))
  (let* ((pattern (or custom-tag "start-day"))
         (entries (desktoping--buku-get-entries)))
    (if (not entries)
        (message "No bookmarks found in Buku database.")
      (let* ((matching-entries
              (seq-filter
               (lambda (item)
                 (let ((raw-tags (cdr (assq 'tags item))))
                   (when raw-tags
                     (let ((split (if (listp raw-tags) raw-tags (split-string raw-tags "," t "[ \t\n\r]+"))))
                       (seq-some (lambda (tg) (string-match-p pattern (string-trim tg))) split)))))
               entries))
             (buf (get-buffer-create "*buku-start-day-urls*")))
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (erase-buffer)
            (insert "#+TITLE: 🌅 Buku Start-Day Routine URLs\n")
            (insert "#+AUTHOR: fzl-emacs\n")
            (insert "#+STARTUP: showall\n\n")
            (insert "* ⚡ Ações Rápidas do Buffer\n")
            (insert "| Atalho            | Ação                                                           |\n")
            (insert "|-------------------+----------------------------------------------------------------|\n")
            (insert "| =RET= / =C-c C-o= | Abrir link sob o cursor no navegador                            |\n")
            (insert "| =o=               | Abrir todos os links desta categoria em abas do Chromium       |\n")
            (insert "| =g=               | Atualizar buffer recarregando do banco Buku                    |\n")
            (insert "| =C-c d b a=       | Adicionar novo favorito com tag start-day-*                    |\n")
            (insert "| =C-c d b T=       | Editar tags de um favorito existente                            |\n")
            (insert "| =q=               | Fechar / ocultar este buffer                                   |\n\n")
            (if matching-entries
                (progn
                  (insert (format "* 📋 Rotinas Diárias Encontradas (Filtro: '%s')\n\n" pattern))
                  (let ((tags-found nil))
                    (dolist (item matching-entries)
                      (let* ((raw-tags (cdr (assq 'tags item)))
                             (split (if (listp raw-tags) raw-tags (split-string raw-tags "," t "[ \t\n\r]+"))))
                        (dolist (tg split)
                          (let ((ctg (string-trim tg)))
                            (when (and (string-match-p pattern ctg) (not (member ctg tags-found)))
                              (push ctg tags-found))))))
                    (setq tags-found (sort tags-found #'string-lessp))
                    (dolist (tag tags-found)
                      (let ((items-in-tag
                             (seq-filter
                              (lambda (item)
                                (let* ((raw-tags (cdr (assq 'tags item)))
                                       (split (if (listp raw-tags) raw-tags (split-string raw-tags "," t "[ \t\n\r]+"))))
                                  (member tag (mapcar #'string-trim split))))
                              matching-entries)))
                        (insert (format "** 🏷️ %s (%d link%s)\n" tag (length items-in-tag) (if (= (length items-in-tag) 1) "" "s")))
                        (dolist (item items-in-tag)
                          (let* ((idx (cdr (assq 'index item)))
                                 (raw-title (cdr (assq 'title item)))
                                 (uri (cdr (assq 'uri item)))
                                 (desc (cdr (assq 'description item)))
                                 (title (if (and (stringp raw-title) (not (string-empty-p raw-title)) (not (string= raw-title "Untitled")))
                                            raw-title
                                          (if (and (stringp desc) (not (string-empty-p desc))) desc uri))))
                            (insert (format "- [[%s][%s]]" uri title))
                            (when (and desc (not (string-empty-p desc)) (not (string= desc title)))
                              (insert (format " :: %s" desc)))
                            (insert (format "  =[#%s]=\n" idx))))
                        (insert "\n")))))
              (progn
                (insert (format "* ⚠️ Nenhum favorito com tag '%s' encontrado no banco!\n\n" pattern))
                (insert "Para cadastrar links na sua rotina diária matinal:\n")
                (insert "1. Pressione =C-c d b a= (~desktoping-buku-add-bookmark~)\n")
                (insert "2. Digite ou cole a URL (ex: painel, repositório, notícias)\n")
                (insert "3. No campo *Tags / Group*, defina: =start-day-dev=, =start-day-work=, etc.\n")
                (insert "4. Pressione =g= neste buffer para recarregar os links automaticamente!\n\n")
                (insert "* 📌 Amostra de favoritos existentes no banco Buku:\n\n")
                (dolist (item (seq-take entries 10))
                  (let* ((idx (cdr (assq 'index item)))
                         (raw-title (cdr (assq 'title item)))
                         (uri (cdr (assq 'uri item)))
                         (desc (cdr (assq 'description item)))
                         (tags (cdr (assq 'tags item)))
                         (title (if (and (stringp raw-title) (not (string-empty-p raw-title))) raw-title (or desc uri))))
                    (insert (format "- [[%s][%s]]" uri title))
                    (when (and desc (not (string-empty-p desc)))
                      (insert (format " :: %s" desc)))
                    (when tags
                      (insert (format "  (Tags: %s)" tags)))
                    (insert (format "  =[#%s]=\n" idx))))
                (insert "\n")))
            (org-mode)
            (local-set-key (kbd "g") (lambda () (interactive) (desktoping-buku-open-start-day-urls-buffer pattern)))
            (local-set-key (kbd "q") #'quit-window)
            (local-set-key (kbd "o")
                           (lambda ()
                             (interactive)
                             (let ((urls nil))
                               (save-excursion
                                 (org-back-to-heading t)
                                 (let ((end (save-excursion (outline-next-heading) (point))))
                                   (while (re-search-forward org-link-bracket-re end t)
                                     (push (match-string-no-properties 1) urls))))
                               (if (not urls)
                                   (message "Nenhum link encontrado nesta seção.")
                                 (when (yes-or-no-p (format "Abrir %d links desta seção no Chromium? " (length urls)))
                                   (dolist (u (reverse urls))
                                     (desktoping--browse-url u))
                                   (message "Abertos %d links no navegador." (length urls)))))))
            (setq-local buffer-read-only t)))
        (pop-to-buffer buf)))))

(defalias 'fzl-buku-start-day #'desktoping-buku-open-start-day-urls-buffer)

(defun desktoping-buku-delete-tag ()
  "Delete or dissolve a Tag/Group in Buku.
Offers to either:
1) Remove the tag/group from all bookmarks (keeping the bookmarks), or
2) Delete all bookmarks that belong to this tag/group."
  (interactive)
  (let* ((entries (desktoping--buku-get-entries))
         (tags (desktoping--buku-get-all-tags entries)))
    (if (not tags)
        (message "No tags/groups found in Buku database.")
      (let ((chosen-tag (desktoping--completing-read "Tag/Group: " tags nil t)))
        (when (and chosen-tag (not (string-empty-p chosen-tag)))
          (let ((action (desktoping--completing-read
                         (format "Action for group '%s': " chosen-tag)
                         '("1. Remove tag from bookmarks (keep bookmarks)"
                           "2. Delete ALL bookmarks in this group")
                         nil t)))
            (cond
             ((string-prefix-p "1" action)
              (when (yes-or-no-p (format "Remove tag '%s' from all bookmarks? " chosen-tag))
                (let* ((cmd (format "printf \"y\\n\" | %s --replace %s 2>&1"
                                    (desktoping--buku-cmd-base)
                                    (shell-quote-argument (downcase chosen-tag))))
                       (out (shell-command-to-string cmd)))
                  (if (string-match-p "Error\\|Traceback" out)
                      (message "Error removing tag: %s" out)
                    (setq desktoping--buku-tags-cache nil)
                    (message "Buku: Tag '%s' removed from all bookmarks!" chosen-tag)))))
             ((string-prefix-p "2" action)
              (when (yes-or-no-p (format "PERMANENTLY delete ALL bookmarks tagged '%s'? " chosen-tag))
                (let* ((cmd (format "%s --tacit -t %s -d 2>&1"
                                    (desktoping--buku-cmd-base)
                                    (shell-quote-argument (downcase chosen-tag))))
                       (out (shell-command-to-string cmd)))
                  (if (string-match-p "Error\\|Traceback" out)
                      (message "Error deleting bookmarks: %s" out)
                    (setq desktoping--buku-tags-cache nil)
                    (message "Buku: All bookmarks in group '%s' deleted!" chosen-tag))))))))))))

(defun desktoping-buku-delete-bookmark ()
  "Interactively select a bookmark and delete it from Buku."
  (interactive)
  (let ((entries (desktoping--buku-get-entries)))
    (if (not entries)
        (message "No bookmarks found in Buku database.")
      (let* ((candidates
              (mapcar (lambda (item)
                        (let* ((index (cdr (assq 'index item)))
                               (raw-title (cdr (assq 'title item)))
                               (uri (cdr (assq 'uri item)))
                               (desc (cdr (assq 'description item)))
                               (tags (cdr (assq 'tags item)))
                               (tag-str (if (listp tags) (string-join tags ", ") (or tags "")))
                               (title (cond
                                       ((and (stringp raw-title) (not (string-empty-p raw-title)) (not (string= raw-title "Untitled"))) raw-title)
                                       ((and (stringp desc) (not (string-empty-p desc))) desc)
                                       (t uri)))
                               (display (format "[#%s] %s  (%s)%s"
                                                index
                                                title
                                                uri
                                                (if (string-empty-p tag-str) "" (concat "  🏷️ " tag-str)))))
                          (cons display index)))
                      entries))
             (choice (desktoping--completing-read "Delete Bookmark: " (mapcar #'car candidates) nil t))
             (selected-idx (cdr (assoc choice candidates))))
        (when selected-idx
          (if (yes-or-no-p (format "Permanently delete bookmark #%s? " selected-idx))
              (let* ((cmd (format "%s --tacit -d %s 2>&1"
                                  (desktoping--buku-cmd-base)
                                  selected-idx))
                     (out (shell-command-to-string cmd)))
                (if (string-match-p "Error\\|Traceback" out)
                    (message "Error deleting bookmark #%s: %s" selected-idx out)
                  (setq desktoping--buku-tags-cache nil)
                  (message "Buku: Bookmark #%s deleted successfully." selected-idx)))
            (message "Canceled.")))))))

(defun desktoping-buku-edit-tags ()
  "Interactively select a bookmark and edit or update its tags."
  (interactive)
  (let ((entries (desktoping--buku-get-entries)))
    (if (not entries)
        (message "No bookmarks found in Buku database.")
      (let* ((candidates
              (mapcar (lambda (item)
                        (let* ((index (cdr (assq 'index item)))
                               (raw-title (cdr (assq 'title item)))
                               (uri (cdr (assq 'uri item)))
                               (desc (cdr (assq 'description item)))
                               (tags (cdr (assq 'tags item)))
                               (tag-str (if (listp tags) (string-join tags ", ") (or tags "")))
                               (title (cond
                                       ((and (stringp raw-title) (not (string-empty-p raw-title)) (not (string= raw-title "Untitled"))) raw-title)
                                       ((and (stringp desc) (not (string-empty-p desc))) desc)
                                       (t uri)))
                               (display (format "[#%s] %s  (%s)%s"
                                                index
                                                title
                                                uri
                                                (if (string-empty-p tag-str) "" (concat "  🏷️ " tag-str)))))
                          (list display index tag-str uri)))
                      entries))
             (choice (desktoping--completing-read "Edit Tags for Bookmark: " (mapcar #'car candidates) nil t))
             (item (assoc choice candidates)))
        (when item
          (let* ((idx (nth 1 item))
                 (cur-tags (nth 2 item))
                 (new-tags (read-string (format "Edit tags for #%s (comma-separated): " idx) cur-tags))
                 (clean-tags (mapconcat #'string-trim
                                        (split-string new-tags "," t "[ \t\r\n]+")
                                        ","))
                 (cmd (format "%s -u %s --tag %s 2>&1"
                              (desktoping--buku-cmd-base)
                              idx
                              (shell-quote-argument clean-tags)))
                 (out (shell-command-to-string cmd)))
            (if (string-match-p "Error\\|Traceback" out)
                (message "Error updating tags for bookmark #%s: %s" idx out)
              (setq desktoping--buku-tags-cache nil)
              (message "Buku: Bookmark #%s tags updated to: [%s]" idx clean-tags))))))))

;;; ============================================================================
;;; Group 5: Utilities & Documentation
;;; ============================================================================

(defun desktoping-util-org-cheatsheet ()
  "Open the Org-mode reference sheet card in browser."
  (interactive)
  (desktoping--browse-url "https://orgmode.org/orgcard.pdf"))

(defun desktoping-util-org-export-beamer ()
  "Export the current Org buffer to Beamer PDF."
  (interactive)
  (if (fboundp 'org-beamer-export-to-pdf)
      (org-beamer-export-to-pdf)
    (message "org-beamer-export-to-pdf is not available.")))

(defun desktoping-util-wkhtmltopdf ()
  "Convert the current HTML file visiting the buffer to a PDF."
  (interactive)
  (unless (executable-find "wkhtmltopdf")
    (user-error "O binário 'wkhtmltopdf' não foi encontrado no PATH"))
  (if (and (buffer-file-name) (string-match-p "\\.html?$" (buffer-file-name)))
      (let* ((html-file (buffer-file-name))
             (pdf-file (concat (file-name-sans-extension html-file) ".pdf"))
             (cmd (format "wkhtmltopdf %s %s"
                          (shell-quote-argument html-file)
                          (shell-quote-argument pdf-file))))
        (async-shell-command cmd "*desktoping-wkhtmltopdf*")
        (message "Generating PDF: %s" pdf-file))
    (message "Current buffer is not visiting an HTML file.")))

(defun desktoping-util-npm-config-list ()
  "List npm configuration in a dedicated buffer."
  (interactive)
  (unless (executable-find "npm")
    (user-error "O binário 'npm' não foi encontrado no PATH"))
  (async-shell-command "npm config list" "*desktoping-npm-config*"))

(defun desktoping-open-usage-buffer ()
  "Open the fzl-emacs usage and shortcut inventory buffer (README-usage.org)."
  (interactive)
  (let* ((dir (file-name-directory (or load-file-name buffer-file-name (locate-library "desktoping-apps") "")))
         (home (or (and (boundp 'fzlemacs-dir--fzlemacs-home) fzlemacs-dir--fzlemacs-home)
                   (and dir (file-name-directory (directory-file-name dir)))
                   default-directory))
         (file (expand-file-name "README-usage.org" home)))
    (if (file-exists-p file)
        (find-file file)
      (find-file (expand-file-name "README-usage.org" default-directory)))))

(defalias 'fzl-open-usage-buffer #'desktoping-open-usage-buffer)

(defun desktoping-server-start ()
  "Start or check Emacs server status for browser extension and emacsclient communication."
  (interactive)
  (require 'server)
  (if (server-running-p)
      (message "Emacs server is running and ready for browser extension (socket: %s)."
               (expand-file-name server-name (or (and (boundp 'server-socket-dir) server-socket-dir) "/tmp")))
    (server-start)
    (message "Emacs server started successfully for browser extension and emacsclient.")))

;;; ============================================================================
;;; Group 6: TaskToday
;;; ============================================================================

(defun desktoping--tasktoday-files-dir ()
  "Resolve the path to fzl-tasktoday/_0_tasktoday-files dynamically."
  (or (and (bound-and-true-p fzlemacs-dir--fzlemacs-home)
           (let ((cand (expand-file-name "../fzl-tasktoday/_0_tasktoday-files" fzlemacs-dir--fzlemacs-home)))
             (and (file-directory-p cand) (file-truename cand))))
      (and (fboundp 'fzl/find-projects-root)
           (fzl/find-projects-root)
           (let ((cand (expand-file-name "Projects-Srcs-Desktop/fzl-tasktoday/_0_tasktoday-files" (fzl/find-projects-root))))
             (and (file-directory-p cand) (file-truename cand))))
      (expand-file-name "~/WORKING/Projects-Srcs/Projects-Srcs-Desktop/fzl-tasktoday/_0_tasktoday-files")))

(defun desktoping-tasktoday-dir ()
  "Open TaskToday directory in Dired."
  (interactive)
  (let ((dir (desktoping--tasktoday-files-dir)))
    (if (file-directory-p dir)
        (dired dir)
      (user-error "Diretório TaskToday não encontrado: %s" dir))))

(defun desktoping-tasktoday-file ()
  "Open tasktoday.org file."
  (interactive)
  (let ((file (expand-file-name "tasktoday.org" (desktoping--tasktoday-files-dir))))
    (if (file-exists-p file)
        (find-file file)
      (user-error "Arquivo TaskToday não encontrado: %s" file))))

;;; ============================================================================
;;; Group 7: Terminal & Shell Integration (Treemacs & Dired Aware)
;;; ============================================================================

(defcustom desktoping-terminal-external-program nil
  "Preferred external terminal emulator command.
If nil, automatically detect from available emulators (ptyxis, gnome-terminal,
xfce4-terminal, konsole, kitty, alacritty, terminator, tilix, foot, xterm)."
  :type '(choice (const :tag "Auto-detect" nil)
                 (string :tag "Custom executable"))
  :group 'desktoping)

(defun desktoping--treemacs-path-at-point ()
  "Return the filesystem directory path at point in Treemacs, or nil."
  (when (derived-mode-p 'treemacs-mode)
    (let ((path (or (and (fboundp 'treemacs--prop-at-point)
                         (ignore-errors (treemacs--prop-at-point :path)))
                    (and (fboundp 'treemacs-current-button)
                         (let ((btn (ignore-errors (treemacs-current-button))))
                           (and btn
                                (or (and (fboundp 'treemacs--nearest-path)
                                         (ignore-errors (treemacs--nearest-path btn)))
                                    (and (fboundp 'treemacs-button-get)
                                         (ignore-errors (treemacs-button-get btn :path))))))))))
      (when (and path (stringp path) (file-exists-p path))
        (if (file-directory-p path)
            (file-name-as-directory (file-truename path))
          (file-name-as-directory (file-truename (file-name-directory path))))))))

(defun desktoping--dired-path-at-point ()
  "Return target directory in Dired buffer."
  (when (derived-mode-p 'dired-mode)
    (let ((item (and (fboundp 'dired-get-filename)
                     (ignore-errors (dired-get-filename nil t)))))
      (cond
       ((and item (file-directory-p item)
             (not (member (file-name-nondirectory (directory-file-name item)) '("." ".."))))
        (file-name-as-directory (file-truename item)))
       ((and item (file-exists-p item))
        (file-name-as-directory (file-truename (file-name-directory item))))
       (t
        (file-name-as-directory (file-truename (or (ignore-errors (dired-current-directory)) default-directory))))))))

(defun desktoping-target-directory (&optional prompt-prefix)
  "Resolve directory from Treemacs at point, Dired at point, current file, or `default-directory'.
If PROMPT-PREFIX is non-nil (e.g. called with `C-u`), prompt the user to choose."
  (let* ((resolved
          (cond
           ((derived-mode-p 'treemacs-mode)
            (or (desktoping--treemacs-path-at-point) default-directory))
           ((derived-mode-p 'dired-mode)
            (or (desktoping--dired-path-at-point) default-directory))
           ((and (buffer-file-name) (file-name-directory (buffer-file-name)))
            (file-name-as-directory (file-truename (file-name-directory (buffer-file-name)))))
           (t
            (file-name-as-directory (file-truename default-directory))))))
    (if prompt-prefix
        (file-name-as-directory
         (expand-file-name
          (read-directory-name "Abrir terminal no diretório: " resolved nil t)))
      resolved)))

(defun desktoping--detect-external-terminal ()
  "Detect the first available external terminal emulator."
  (or (and desktoping-terminal-external-program
           (executable-find desktoping-terminal-external-program)
           desktoping-terminal-external-program)
      (seq-find #'executable-find
                '("ptyxis" "gnome-terminal" "xfce4-terminal" "konsole"
                  "kitty" "alacritty" "terminator" "tilix" "foot"
                  "x-terminal-emulator" "xterm"))))

(defun desktoping-terminal-open-external (&optional dir)
  "Open external desktop terminal in directory DIR (resolved from Treemacs/Dired).
With prefix argument `C-u', prompt for directory."
  (interactive (list (when current-prefix-arg (desktoping-target-directory t))))
  (let* ((target-dir (file-truename (or dir (desktoping-target-directory))))
         (term (desktoping--detect-external-terminal)))
    (unless (and target-dir (file-directory-p target-dir))
      (user-error "Diretório não encontrado: %s" target-dir))
    (unless term
      (user-error "Nenhum emulador de terminal externo foi encontrado no sistema"))
    (let ((default-directory (file-name-as-directory target-dir)))
      (cond
       ((string-equal term "ptyxis")
        (start-process "desktoping-terminal" nil "ptyxis" "--new-window" "-d" target-dir))
       ((string-equal term "gnome-terminal")
        (start-process "desktoping-terminal" nil "gnome-terminal" "--window" (format "--working-directory=%s" target-dir)))
       ((string-equal term "xfce4-terminal")
        (start-process "desktoping-terminal" nil "xfce4-terminal" "--window" (format "--working-directory=%s" target-dir)))
       ((string-equal term "terminator")
        (start-process "desktoping-terminal" nil "terminator" "-u" (format "--working-directory=%s" target-dir)))
       ((string-equal term "konsole")
        (start-process "desktoping-terminal" nil "konsole" "--separate" "--workdir" target-dir))
       ((string-equal term "kitty")
        (start-process "desktoping-terminal" nil "kitty" "-d" target-dir))
       ((string-equal term "alacritty")
        (start-process "desktoping-terminal" nil "alacritty" "--working-directory" target-dir))
       ((string-equal term "tilix")
        (start-process "desktoping-terminal" nil "tilix" "--action=session-add-window" "-w" target-dir))
       ((string-equal term "foot")
        (start-process "desktoping-terminal" nil "foot" "-D" target-dir))
       (t
        ;; Fallback (xterm, x-terminal-emulator, etc.) runs inside target-dir default-directory
        (start-process "desktoping-terminal" nil term))))
    (message "Terminal externo (%s) aberto em: %s" term target-dir)))

(defalias 'desktoping-terminal-open-bash #'desktoping-terminal-open-external)
(defalias 'desktoping-open-bash #'desktoping-terminal-open-external)

(defun desktoping-terminal-open-ansi-term (&optional dir)
  "Open an Emacs `ansi-term' buffer in directory DIR (resolved from Treemacs/Dired).
With prefix argument `C-u', prompt for directory."
  (interactive (list (when current-prefix-arg (desktoping-target-directory t))))
  (let* ((target-dir (file-truename (or dir (desktoping-target-directory))))
         (folder-name (file-name-nondirectory (directory-file-name target-dir)))
         (buf-name (format "ansi-term:%s" (if (string-empty-p folder-name) "root" folder-name)))
         (default-directory (file-name-as-directory target-dir))
         (shell-prog (or (getenv "SHELL") "/bin/bash")))
    (unless (and target-dir (file-directory-p target-dir))
      (user-error "Diretório não encontrado: %s" target-dir))
    (ansi-term shell-prog buf-name)
    (message "ansi-term aberto em: %s" target-dir)))

(defun desktoping-terminal-open-eshell (&optional dir)
  "Open Eshell buffer in directory DIR (resolved from Treemacs/Dired).
With prefix argument `C-u', prompt for directory."
  (interactive (list (when current-prefix-arg (desktoping-target-directory t))))
  (let* ((target-dir (file-truename (or dir (desktoping-target-directory))))
         (default-directory (file-name-as-directory target-dir)))
    (unless (and target-dir (file-directory-p target-dir))
      (user-error "Diretório não encontrado: %s" target-dir))
    (eshell t)
    (when (derived-mode-p 'eshell-mode)
      (eshell/cd target-dir))
    (message "Eshell aberto em: %s" target-dir)))

(defun desktoping-terminal-open-shell (&optional dir)
  "Open interactive Shell buffer in directory DIR (resolved from Treemacs/Dired).
With prefix argument `C-u', prompt for directory."
  (interactive (list (when current-prefix-arg (desktoping-target-directory t))))
  (let* ((target-dir (file-truename (or dir (desktoping-target-directory))))
         (folder-name (file-name-nondirectory (directory-file-name target-dir)))
         (buf-name (format "*shell: %s*" (if (string-empty-p folder-name) "root" folder-name)))
         (default-directory (file-name-as-directory target-dir)))
    (unless (and target-dir (file-directory-p target-dir))
      (user-error "Diretório não encontrado: %s" target-dir))
    (shell buf-name)
    (message "Shell aberto em: %s" target-dir)))

(defun desktoping-terminal-open-vterm (&optional dir)
  "Open vterm buffer in directory DIR (resolved from Treemacs/Dired).
With prefix argument `C-u', prompt for directory."
  (interactive (list (when current-prefix-arg (desktoping-target-directory t))))
  (let* ((target-dir (file-truename (or dir (desktoping-target-directory))))
         (folder-name (file-name-nondirectory (directory-file-name target-dir)))
         (buf-name (format "*vterm: %s*" (if (string-empty-p folder-name) "root" folder-name)))
         (default-directory (file-name-as-directory target-dir)))
    (unless (and target-dir (file-directory-p target-dir))
      (user-error "Diretório não encontrado: %s" target-dir))
    (if (fboundp 'vterm)
        (progn
          (vterm buf-name)
          (message "vterm aberto em: %s" target-dir))
      (user-error "O pacote vterm não está instalado neste Emacs"))))

;;; ============================================================================
;;; Keymap Setup (Prefix: C-c d)
;;; ============================================================================

(defvar desktoping-apps-map (make-sparse-keymap)
  "Keymap prefix for Desktoping commands.")

;; Define prefix command
(define-prefix-command 'desktoping-apps-map)
(define-key global-map (kbd "C-c d") 'desktoping-apps-map)

;; Productivity & App keybindings
(define-key desktoping-apps-map (kbd "C")   #'desktoping-app-chromium)
(define-key desktoping-apps-map (kbd "B")   #'desktoping-app-chromium)
(define-key desktoping-apps-map (kbd "l")   #'desktoping-app-libreoffice)
(define-key desktoping-apps-map (kbd "T")   #'desktoping-libreoffice-open-mytemplates-dir)
(define-key desktoping-apps-map (kbd "e")   #'desktoping-libreoffice-open-extensions-dir)
(define-key desktoping-apps-map (kbd "w")   #'desktoping-libreoffice-open-templates-web)

;; TaskToday keybindings
(define-key desktoping-apps-map (kbd "t d") #'desktoping-tasktoday-dir)
(define-key desktoping-apps-map (kbd "t f") #'desktoping-tasktoday-file)

;; Terminal keybindings (Treemacs & Dired aware)
(define-key desktoping-apps-map (kbd "t t") #'desktoping-terminal-open-external)
(define-key desktoping-apps-map (kbd "t a") #'desktoping-terminal-open-ansi-term)
(define-key desktoping-apps-map (kbd "t e") #'desktoping-terminal-open-eshell)
(define-key desktoping-apps-map (kbd "t s") #'desktoping-terminal-open-shell)
(define-key desktoping-apps-map (kbd "t v") #'desktoping-terminal-open-vterm)

(with-eval-after-load 'treemacs
  (define-key treemacs-mode-map (kbd "C-c d t t") #'desktoping-terminal-open-external)
  (define-key treemacs-mode-map (kbd "O t")       #'desktoping-terminal-open-external))

(with-eval-after-load 'dired
  (define-key dired-mode-map (kbd "C-c d t t") #'desktoping-terminal-open-external))

;; Bibliography (BibTeX) keybindings
(autoload 'helm-bibtex "helm-bibtex" "Search BibTeX" t)
(autoload 'ebib "ebib" "Manage BibTeX" t)
(autoload 'org-ref-helm-insert-cite-link "org-ref" "Insert citation" t)
(autoload 'biblio-lookup "biblio" "Search Crossref/ArXiv" t)

(define-key desktoping-apps-map (kbd "R") #'helm-bibtex)
(define-key desktoping-apps-map (kbd "E") #'ebib)
(define-key desktoping-apps-map (kbd "r") #'desktoping-change-bibnotes-dir)
(define-key desktoping-apps-map (kbd "f") #'biblio-lookup)

;; Cloud & Sync keybindings
(define-key desktoping-apps-map (kbd "s g") #'desktoping-cloud-rclone-gdrive-to-desktop)
(define-key desktoping-apps-map (kbd "s d") #'desktoping-cloud-rclone-desktop-to-gdrive)
(define-key desktoping-apps-map (kbd "a")   #'desktoping-cloud-azure-login)

;; Ollama keybindings (Prefix: C-c d O)
(defvar desktoping-ollama-map (make-sparse-keymap)
  "Keymap for Ollama commands.")
(define-key desktoping-apps-map (kbd "O") desktoping-ollama-map)
(define-key desktoping-ollama-map (kbd "i") #'desktoping-ollama-install)
(define-key desktoping-ollama-map (kbd "m") #'desktoping-ollama-open-models-page)
(define-key desktoping-ollama-map (kbd "l") #'desktoping-ollama-list-models)
(define-key desktoping-ollama-map (kbd "p") #'desktoping-ollama-list-running-models)
(define-key desktoping-ollama-map (kbd "d") #'desktoping-ollama-pull-model)
(define-key desktoping-ollama-map (kbd "a") #'desktoping-ollama-open-api-guide)

;; Config files keybindings (User & Dev)
(define-key desktoping-apps-map (kbd "c g") #'desktoping-config-git)
(define-key desktoping-apps-map (kbd "c m") #'desktoping-config-maven)
(define-key desktoping-apps-map (kbd "c p") #'desktoping-config-gradle)

;; Config files keybindings (Host & System - sudo)
(define-key desktoping-apps-map (kbd "c H") #'desktoping-config-hosts)
(define-key desktoping-apps-map (kbd "c F") #'desktoping-config-fstab)
(define-key desktoping-apps-map (kbd "c S") #'desktoping-config-sshd)
(define-key desktoping-apps-map (kbd "c u") #'desktoping-config-sudoers)
(define-key desktoping-apps-map (kbd "c x") #'desktoping-config-selinux)
(define-key desktoping-apps-map (kbd "c D") #'desktoping-config-dnf)
(define-key desktoping-apps-map (kbd "c h") #'desktoping-config-ansible-hosts)
(define-key desktoping-apps-map (kbd "c a") #'desktoping-config-ansible)
(define-key desktoping-apps-map (kbd "c r") #'desktoping-config-resolv)
(define-key desktoping-apps-map (kbd "c n") #'desktoping-config-network-ifcfg)
(define-key desktoping-apps-map (kbd "c !") #'desktoping-open-file-sudo)

;; Config files keybindings (AI Harnesses)
(define-key desktoping-apps-map (kbd "c G") #'desktoping-config-gemini-settings)
(define-key desktoping-apps-map (kbd "c C") #'desktoping-config-claude-settings)
(define-key desktoping-apps-map (kbd "c P") #'desktoping-config-copilot-config)
(define-key desktoping-apps-map (kbd "c K") #'desktoping-config-kimi)

;; Config files keybindings (Systemd services)
(define-key desktoping-apps-map (kbd "c d") #'desktoping-config-docker-service)
(define-key desktoping-apps-map (kbd "c s") #'desktoping-config-docker-storage)
(define-key desktoping-apps-map (kbd "c b") #'desktoping-config-mariadb-service)

;; Bookmarks (Buku) keybindings (Prefix: C-c d b)
(define-key desktoping-apps-map (kbd "b b") #'desktoping-buku-open-manager)
(define-key desktoping-apps-map (kbd "b s") #'desktoping-buku-search-and-open)
(define-key desktoping-apps-map (kbd "b g") #'desktoping-buku-browse-by-tag)
(define-key desktoping-apps-map (kbd "b o") #'desktoping-buku-open-all-in-tag)
(define-key desktoping-apps-map (kbd "b O") #'desktoping-buku-open-tag-group)
(define-key desktoping-apps-map (kbd "b S") #'desktoping-buku-open-start-day-urls-buffer)
(define-key desktoping-apps-map (kbd "b a") #'desktoping-buku-add-bookmark)
(define-key desktoping-apps-map (kbd "b B") #'desktoping-buku-add-batch)
(define-key desktoping-apps-map (kbd "b d") #'desktoping-buku-delete-bookmark)
(define-key desktoping-apps-map (kbd "b D") #'desktoping-buku-delete-tag)
(define-key desktoping-apps-map (kbd "b T") #'desktoping-buku-edit-tags)
(define-key desktoping-apps-map (kbd "b e") #'desktoping-buku-export-html)
(define-key desktoping-apps-map (kbd "b i") #'desktoping-buku-import-html)
(define-key desktoping-apps-map (kbd "b t") #'desktoping-buku-open-tutorial)
(define-key desktoping-apps-map (kbd "b I") #'desktoping-buku-install-browser-extensions)
(define-key desktoping-apps-map (kbd "b H") #'desktoping-buku-ensure-native-host)
(define-key desktoping-apps-map (kbd "b h") #'desktoping-buku-http-server-start)
(define-key desktoping-apps-map (kbd "b y") #'fzl-buku-sync-now)
(define-key desktoping-apps-map (kbd "b p") #'fzl-buku-sync-git-commit-and-push)

;; Utilities & Docs keybindings
(define-key desktoping-apps-map (kbd "u")   #'desktoping-open-usage-buffer)
(define-key desktoping-apps-map (kbd "o c") #'desktoping-util-org-cheatsheet)
(define-key desktoping-apps-map (kbd "o b") #'desktoping-util-org-export-beamer)
(define-key desktoping-apps-map (kbd "p")   #'desktoping-util-wkhtmltopdf)
(define-key desktoping-apps-map (kbd "n")   #'desktoping-util-npm-config-list)

;; Org Agenda & Compromissos keybindings (Prefix: C-c d A)
(define-key desktoping-apps-map (kbd "A a") #'fzl-org-agenda-open-today)
(define-key desktoping-apps-map (kbd "A f") #'fzl-org-agenda-open-file)
(define-key desktoping-apps-map (kbd "A s") #'fzl-org-agenda-git-sync)
(define-key desktoping-apps-map (kbd "A d") #'fzl-org-agenda-prompt-for-dir)

;; SQL (.env) Databases keybindings (Prefix: C-c d q)
(define-key desktoping-apps-map (kbd "q c") #'fzl-sql-connect)
(define-key desktoping-apps-map (kbd "q d") #'integra-sql)
(define-key desktoping-apps-map (kbd "q l") #'integra-local-sql)
(define-key desktoping-apps-map (kbd "q E") #'edutec2-homolog-sql)
(define-key desktoping-apps-map (kbd "q m") #'moodle-homolog-sql)
(define-key desktoping-apps-map (kbd "q b") #'fzl-sql-switch-org-babel-profile)
(define-key desktoping-apps-map (kbd "q i") #'fzl-sql-list-sqli-buffers)
(define-key desktoping-apps-map (kbd "q s") #'fzl-sql-show-status)
(define-key desktoping-apps-map (kbd "q o") #'fzl-sql-open-consultas-org)
(define-key desktoping-apps-map (kbd "q e") #'fzl-sql-open-env-file)
(define-key desktoping-apps-map (kbd "q r") #'fzl-load-env-file)

;; VPN (Work / UNESP OpenVPN) keybindings (Prefix: C-c d v)
(define-key desktoping-apps-map (kbd "v c") #'fzl-vpn-connect)
(define-key desktoping-apps-map (kbd "v d") #'fzl-vpn-disconnect)
(define-key desktoping-apps-map (kbd "v s") #'fzl-vpn-status)
(define-key desktoping-apps-map (kbd "v l") #'fzl-vpn-show-logs)
(define-key desktoping-apps-map (kbd "v o") #'fzl-vpn-open-dir)

;; Servidor Remoto UNESP (SSH / TRAMP) keybindings (Prefix: C-c d s)
(define-key desktoping-apps-map (kbd "s d") #'fzl/remote-unesp-dired)
(define-key desktoping-apps-map (kbd "s f") #'fzl/remote-unesp-find-file)
(define-key desktoping-apps-map (kbd "s m") #'fzl/remote-unesp-magit)
(define-key desktoping-apps-map (kbd "s t") #'fzl/remote-unesp-terminal)
(define-key desktoping-apps-map (kbd "s c") #'fzl/remote-unesp-check-connection)

;; Servidores Remotos (registro fzl/remote-servers) keybindings (Prefix: C-c d h)
;; Each command asks for the server (default: last used).
(define-key desktoping-apps-map (kbd "h d") #'fzl/remote-dired)
(define-key desktoping-apps-map (kbd "h D") #'fzl/remote-dired-root)
(define-key desktoping-apps-map (kbd "h f") #'fzl/remote-find-file)
(define-key desktoping-apps-map (kbd "h m") #'fzl/remote-magit)
(define-key desktoping-apps-map (kbd "h t") #'fzl/remote-terminal)
(define-key desktoping-apps-map (kbd "h s") #'fzl/remote-shell)
(define-key desktoping-apps-map (kbd "h a") #'fzl/remote-treemacs-add-project)
(define-key desktoping-apps-map (kbd "h R") #'fzl/remote-treemacs-remove-projects)
(define-key desktoping-apps-map (kbd "h c") #'fzl/remote-check)
(define-key desktoping-apps-map (kbd "h k") #'fzl/remote-copy-ssh-id)
(define-key desktoping-apps-map (kbd "h x") #'fzl/remote-cleanup-connections)

;; Dashboard / Status das Features (Prefix: C-c d F)
(define-key desktoping-apps-map (kbd "F") #'fzl/dashboard-show)

;;; ============================================================================
;;; Menu Definition: "Desktoping"
;;; ============================================================================

(easy-menu-define desktoping-apps-menu global-map "Desktoping Applications Menu"
  '("Desktoping"
    ["Painel de Status das Features" fzl/dashboard-show :keys "C-c d F" :help "Exibe o dashboard consolidado de status do Buku, IAs, VPN e Servidores"]
    "---"
    ("Terminal (Treemacs / Dired)"
     ["Abrir Terminal Bash (Desktop / Nova Janela)" desktoping-terminal-open-external :keys "C-c d t t" :help "Abre o terminal externo com Bash em nova janela no diretório selecionado no Treemacs ou Dired"]
     ["Abrir Terminal Emacs (ansi-term)" desktoping-terminal-open-ansi-term :keys "C-c d t a" :help "Abre o ansi-term no diretório selecionado"]
     ["Abrir Eshell" desktoping-terminal-open-eshell :keys "C-c d t e" :help "Abre o Eshell no diretório selecionado"]
     ["Abrir Shell (M-x shell)" desktoping-terminal-open-shell :keys "C-c d t s" :help "Abre o Shell interativo no diretório selecionado"]
     ["Abrir vterm" desktoping-terminal-open-vterm :keys "C-c d t v" :help "Abre o vterm no diretório selecionado (se instalado)"])
    ("VPN Trabalho (UNESP)"
     ["Conectar VPN (unesp.ovpn)" fzl-vpn-connect :keys "C-c d v c" :help "Iniciar OpenVPN com credenciais do .env"]
     ["Desconectar VPN" fzl-vpn-disconnect :keys "C-c d v d" :help "Encerrar conexão OpenVPN ativa"]
     ["Status da VPN (tun0)" fzl-vpn-status :keys "C-c d v s" :help "Verificar status da VPN e IP tun0"]
     ["Ver Buffer de Logs da VPN" fzl-vpn-show-logs :keys "C-c d v l" :help "Abrir buffer *fzl-vpn-unesp*"]
     ["Abrir Pasta da VPN (Dired)" fzl-vpn-open-dir :keys "C-c d v o" :help "Abrir ~/WORKING/HOME/vpn no Dired"]
     "---"
     ["Editar Arquivo .env" fzl-sql-open-env-file :keys "C-c d q e" :help "Abrir o arquivo .env do projeto para edição"])
    ("Servidor Remoto UNESP (SSH / TRAMP)"
     ["Abrir Dired Remoto (~/)" fzl/remote-unesp-dired :keys "C-c d s d" :help "Abre o Dired na home do servidor UNESP via TRAMP"]
     ["Abrir Arquivo Remoto (find-file)" fzl/remote-unesp-find-file :keys "C-c d s f" :help "Navega e abre arquivos diretamente no servidor UNESP"]
     ["Magit no Repositório Remoto" fzl/remote-unesp-magit :keys "C-c d s m" :help "Abre o status do Magit em repositório Git no servidor"]
     ["Terminal SSH Remoto" fzl/remote-unesp-terminal :keys "C-c d s t" :help "Abre terminal interativo SSH no servidor UNESP"]
     "---"
     ["Verificar Status da VPN / Servidor" fzl/remote-unesp-check-connection :keys "C-c d s c" :help "Testa se a VPN tun0 está ativa e o servidor acessível"])
    ("Servidores Remotos (TRAMP)" :filter fzl/remote--menu-filter)
    ("Databases (.env)"
     ("Conectar SQLi (REPL)" :filter fzl-sql--menu-connect-filter)
     ("Perfil Ativo no Org-Babel" :filter fzl-sql--menu-org-babel-filter)
     "---"
     ["Conectar Interativamente (Prompt)..." fzl-sql-connect :keys "C-c d q c" :help "Escolher conexão SQL (.env) via minibuffer/Helm"]
     ["Conectar: integra-dev (Rápido)" integra-sql :keys "C-c d q d" :help "Abrir REPL SQLi conectado ao integra-dev"]
     ["Conectar: integra-local (Rápido)" integra-local-sql :keys "C-c d q l" :help "Abrir REPL SQLi conectado ao integra-local"]
     ["Conectar: edutec2-homolog (Rápido)" edutec2-homolog-sql :keys "C-c d q E" :help "Abrir REPL SQLi conectado ao edutec2-homolog"]
     ["Conectar: moodle-homolog (Rápido)" moodle-homolog-sql :keys "C-c d q m" :help "Abrir REPL SQLi conectado ao moodle-homolog"]
     ["Alternar para Buffer SQLi Ativo..." fzl-sql-list-sqli-buffers :keys "C-c d q i" :help "Listar e focar em um buffer SQLi aberto"]
     "---"
     ["Painel de Status SQL (.env)" fzl-sql-show-status :keys "C-c d q s" :help "Exibir tabela com todos os bancos carregados do .env"]
     ["Abrir Consultas (consultas.org)" fzl-sql-open-consultas-org :keys "C-c d q o" :help "Abrir arquivo sql-connect/consultas.org"]
     "---"
     ["Editar Arquivo .env" fzl-sql-open-env-file :keys "C-c d q e" :help "Abrir o arquivo .env do projeto para edição"]
     ["Recarregar Credenciais (.env)" fzl-load-env-file :keys "C-c d q r" :help "Reler variáveis do arquivo .env e atualizar conexões"])
    ("Bookmarks (Buku)"
     ["Search & Open Bookmark" desktoping-buku-search-and-open :keys "C-c d b s" :help "Search bookmarks and open in browser"]
     ["Filter by Tag/Group" desktoping-buku-browse-by-tag :keys "C-c d b g" :help "Browse bookmarks in a specific tag group"]
     ["Open All in Tag/Group (Tabs)" desktoping-buku-open-all-in-tag :keys "C-c d b o" :help "Open all links of a tag group in Chromium tabs"]
     ("Open tag/groups" :filter desktoping--buku-tag-groups-menu-filter :help "Open all links for a specific tag/group")
     ["Open Start-Day URLs Buffer" desktoping-buku-open-start-day-urls-buffer :keys "C-c d b S" :help "Open start-day-* routine URLs in an Org buffer"]
     "---"
     ["Install Browsers Extensions" desktoping-buku-install-browser-extensions :keys "C-c d b I" :help "Install Native Messaging Host and setup extension in Chromium / Firefox"]
     ["Garantir Host Nativo (Auto-Setup)" desktoping-buku-ensure-native-host :keys "C-c d b H" :help "Verificar permissões, manifestos e Emacs server para a extensão"]
     ["Iniciar HTTP Bridge (127.0.0.1:8765)" desktoping-buku-http-server-start :keys "C-c d b h" :help "Iniciar servidor HTTP local para a extensão de navegador"]
     ["Parar HTTP Bridge" desktoping-buku-http-server-stop :help "Parar servidor HTTP local da extensão"]
     ["Reiniciar HTTP Bridge" desktoping-buku-http-server-restart :help "Reiniciar servidor HTTP local da extensão"]
     "---"
     ["Add New Bookmark" desktoping-buku-add-bookmark :keys "C-c d b a" :help "Add bookmark with tags and comments"]
     ["Add Batch Bookmarks (Paste URLs)" desktoping-buku-add-batch :keys "C-c d b B" :help "Add multiple URLs to a tag group at once"]
     ["Edit Bookmark Tags" desktoping-buku-edit-tags :keys "C-c d b T" :help "Edit or update tags of a bookmark"]
     ["Delete Bookmark" desktoping-buku-delete-bookmark :keys "C-c d b d" :help "Delete a bookmark from database"]
     ["Delete Tag/Group" desktoping-buku-delete-tag :keys "C-c d b D" :help "Remove a tag/group from all bookmarks or delete its bookmarks"]
     "---"
     ["Open Buku Manager (ebuku)" desktoping-buku-open-manager :keys "C-c d b b" :help "Open interactive ebuku manager"]
     "---"
     ["Export to HTML (Cross-Browser)" desktoping-buku-export-html :keys "C-c d b e" :help "Export bookmarks to Netscape HTML"]
     ["Import from HTML (Browser Export)" desktoping-buku-import-html :keys "C-c d b i" :help "Import bookmarks from HTML file"]
     ["Sync bookmarks.db <-> bookmarks.sql" fzl-buku-sync-now :keys "C-c d b y" :help "Synchronize the Buku DB with the versioned bookmarks.sql text file"]
     ["Git Commit & Push (bookmarks.sql)" fzl-buku-sync-git-commit-and-push :keys "C-c d b p" :help "Sync bookmarks to bookmarks.sql, commit and push to Git without exiting Emacs"]
     "---"
     ["Buku Tutorial & Guia (Org)" desktoping-buku-open-tutorial :keys "C-c d b t" :help "Open Brazilian Portuguese tutorial"])
    ("Bibliography (BibTeX)"
     ["Search Bibliography (Helm)" helm-bibtex :keys "C-c d R" :help "Search BibTeX and open PDFs"]
     ["Open Ebib Manager" ebib :keys "C-c d E" :help "Manage BibTeX databases visually"]
     ["Fetch via DOI/Crossref" biblio-lookup :keys "C-c d f" :help "Search ArXiv/Crossref by DOI/Name and import"]
     ["Change Bibnotes Directory" desktoping-change-bibnotes-dir :keys "C-c d r" :help "Change FZLEMACS_BIBNOTES_HOME"]
     "---"
     ["Insert Citation (Org-ref)" org-ref-helm-insert-cite-link :help "Insert a citation in Org mode"]
     "---"
     ["BibTeX Tutorial & Guia (Org)" desktoping-bibtex-open-tutorial :help "Open BibTeX tutorial"])
    ("Applications & Office"
     ["Start Chromium Browser" desktoping-app-chromium :keys "C-c d C" :help "Launch Chromium Browser"]
     "---"
     ["Start LibreOffice" desktoping-app-libreoffice :keys "C-c d l" :help "Launch LibreOffice"]
     ["Templates Directory" desktoping-libreoffice-open-templates-dir :help "Open LibreOffice templates in Dired"]
     ["Custom MyTemplates Directory" desktoping-libreoffice-open-mytemplates-dir :keys "C-c d T" :help "Open user templates in Dired"]
     ["Extensions Directory" desktoping-libreoffice-open-extensions-dir :keys "C-c d e" :help "Open UNO packages extensions directory"]
     "---"
     ["Templates Online Site" desktoping-libreoffice-open-templates-web :keys "C-c d w" :help "Open templates site in browser"])
    ("TaskToday"
     ["Open TaskToday Directory" desktoping-tasktoday-dir :keys "C-c d t d" :help "Open TaskToday directory in Dired"]
     ["Open TaskToday File" desktoping-tasktoday-file :keys "C-c d t f" :help "Open TaskToday org file"])
    ("Org Agenda & Compromissos"
     ["Abrir Agenda do Dia" fzl-org-agenda-open-today :keys "C-c d A a" :help "Abrir visão diária da agenda no buffer *Org Agenda*"]
     ["Editar Arquivo de Compromissos" fzl-org-agenda-open-file :keys "C-c d A f" :help "Abrir agenda.org da pasta persistida para edição"]
     ["Git Sync & Push da Agenda" fzl-org-agenda-git-sync :keys "C-c d A s" :help "Salvar, commitar e enviar alterações do repositório Git da agenda"]
     "---"
     ["Configurar Diretório da Agenda..." fzl-org-agenda-prompt-for-dir :keys "C-c d A d" :help "Selecionar ou alterar interativamente a pasta de persistência"])
    ("Cloud & Synchronization"
     ["Rclone: GDrive -> Desktop" desktoping-cloud-rclone-gdrive-to-desktop :keys "C-c d s g" :help "Sync GDrive to Desktop"]
     ["Rclone: Desktop -> GDrive" desktoping-cloud-rclone-desktop-to-gdrive :keys "C-c d s d" :help "Sync Desktop to GDrive"]
     "---"
     ["Azure Login (az login)" desktoping-cloud-azure-login :keys "C-c d a" :help "Login to Azure CLI"])
    ("Ollama"
     ["Install Ollama (Official Linux Installer)" desktoping-ollama-install :keys "C-c d O i" :help "Run Ollama's official installer after confirmation"]
     "---"
     ["Available Models (Organization Page)" desktoping-ollama-open-models-page :keys "C-c d O m" :help "Open the organization page with available models"]
     ["Official Model Library" desktoping-ollama-open-library :help "Browse the official Ollama model library"]
     ["Download Model..." desktoping-ollama-pull-model :keys "C-c d O d" :help "Download a model with ollama pull"]
     "---"
     ["List Installed Models" desktoping-ollama-list-models :keys "C-c d O l" :help "Run ollama list"]
     ["List Running Models" desktoping-ollama-list-running-models :keys "C-c d O p" :help "Run ollama ps"]
     "---"
     ["REST API Guide (Org)" desktoping-ollama-open-api-guide :keys "C-c d O a" :help "Open local examples for the Ollama REST API"]
     ["Official REST API Documentation" desktoping-ollama-open-api-docs :help "Open the official Ollama API documentation"])
    ("Config files"
     ("System Configs (Sudo /etc)"
      ["Hosts (/etc/hosts)" desktoping-config-hosts :keys "C-c d c H" :help "Open /etc/hosts with sudo"]
      ["Fstab (/etc/fstab)" desktoping-config-fstab :keys "C-c d c F" :help "Open /etc/fstab with sudo"]
      ["DNS Resolv (/etc/resolv.conf)" desktoping-config-resolv :keys "C-c d c r" :help "Open /etc/resolv.conf with sudo"]
      ["SSH Server (/etc/ssh/sshd_config)" desktoping-config-sshd :keys "C-c d c S" :help "Open /etc/ssh/sshd_config with sudo"]
      ["Sudoers (/etc/sudoers)" desktoping-config-sudoers :keys "C-c d c u" :help "Open /etc/sudoers with sudo"]
      ["SELinux (/etc/selinux/config)" desktoping-config-selinux :keys "C-c d c x" :help "Open /etc/selinux/config with sudo"]
      ["DNF Package Manager (/etc/dnf/dnf.conf)" desktoping-config-dnf :keys "C-c d c D" :help "Open /etc/dnf/dnf.conf with sudo"]
      ["Environment (/etc/environment)" desktoping-config-environment :help "Open /etc/environment with sudo"]
      ["Docker Daemon (/etc/docker/daemon.json)" desktoping-config-docker-daemon :help "Open /etc/docker/daemon.json with sudo"]
      ["Crontab (/etc/crontab)" desktoping-config-crontab :help "Open /etc/crontab with sudo"]
      ["Security Limits (/etc/security/limits.conf)" desktoping-config-limits :help "Open /etc/security/limits.conf with sudo"]
      ["Ansible Hosts (/etc/ansible/hosts)" desktoping-config-ansible-hosts :keys "C-c d c h" :help "Open /etc/ansible/hosts with sudo"]
      ["Ansible Config (ansible.cfg)" desktoping-config-ansible :keys "C-c d c a" :help "Open ansible.cfg with sudo"]
      ["Network ifcfg (ifcfg-enp2s0)" desktoping-config-network-ifcfg :keys "C-c d c n" :help "Open network ifcfg with sudo"])
     ("AI Harnesses & Agents"
      ["Gemini Settings (~/.gemini/settings.json)" desktoping-config-gemini-settings :keys "C-c d c G" :help "Open Gemini MCP settings"]
      ["Gemini CLI Settings (~/.gemini/antigravity-cli/settings.json)" desktoping-config-gemini-cli-settings :help "Open Antigravity CLI settings"]
      ["Gemini Config (~/.gemini/config/config.json)" desktoping-config-gemini-config :help "Open Gemini config.json"]
      ["Claude Settings (~/.claude/settings.json)" desktoping-config-claude-settings :keys "C-c d c C" :help "Open Claude Code settings"]
      ["Claude Desktop Config (claude_desktop_config.json)" desktoping-config-claude-desktop :help "Open Claude Desktop MCP config"]
      ["Copilot Config (~/.copilot/config.json)" desktoping-config-copilot-config :keys "C-c d c P" :help "Open GitHub Copilot config"]
      ["Copilot Settings (~/.copilot/settings.json)" desktoping-config-copilot-settings :help "Open GitHub Copilot settings"]
      ["OpenCode Config (~/.config/opencode/opencode.json)" desktoping-config-opencode :help "Open OpenCode configuration"]
      ["OpenClaude Settings (~/.openclaude/settings.json)" desktoping-config-openclaude :help "Open OpenClaude settings"]
      ["Kimi Code Config (~/.kimi-code/config.toml)" desktoping-config-kimi :keys "C-c d c K" :help "Open Kimi Code config"]
      ["Antigravity Argv (~/.antigravity/argv.json)" desktoping-config-antigravity-argv :help "Open Antigravity IDE argv.json"]
      ["Aider Config (~/.aider.conf.yml)" desktoping-config-aider :help "Open Aider configuration"])
     ("Services (Systemd - Sudo)"
      ["Docker Service (/etc/...)" desktoping-config-docker-service :keys "C-c d c d" :help "Open docker.service with sudo"]
      ["Docker Storage Setup" desktoping-config-docker-storage :keys "C-c d c s" :help "Open docker-storage-setup with sudo"]
      ["MariaDB Service" desktoping-config-mariadb-service :keys "C-c d c b" :help "Open mariadb.service with sudo"])
     ("User & Developer (~/)"
      ["Git Config (~/.gitconfig)" desktoping-config-git :keys "C-c d c g" :help "Open ~/.gitconfig"]
      ["Bashrc (~/.bashrc)" desktoping-config-bashrc :help "Open ~/.bashrc"]
      ["Maven Settings (~/.m2/settings.xml)" desktoping-config-maven :keys "C-c d c m" :help "Open Maven settings"]
      ["Gradle Properties (~/.gradle/gradle.properties)" desktoping-config-gradle :keys "C-c d c p" :help "Open Gradle properties"]
      ["Emacs Config (fzl-emacs init.el)" desktoping-config-emacs-init :help "Open fzl-emacs init.el"])
     "---"
     ["Open Any File with Sudo (Prompt)..." desktoping-open-file-sudo :keys "C-c d c !" :help "Open any file path as root with TRAMP /sudo::"])
    ("Utilities & Docs"
     ["fzl-emacs Usage & Shortcuts" desktoping-open-usage-buffer :keys "C-c d u" :help "Open fzl-emacs usage inventory buffer"]
     "---"
     ["Start / Status Emacs Server" desktoping-server-start :help "Start or check Emacs server for browser extension and emacsclient"]
     "---"
     ["Org-Mode Cheatsheet (Web)" desktoping-util-org-cheatsheet :keys "C-c d o c" :help "Open Org-mode reference sheet"]
     ["Org-Mode Export Beamer" desktoping-util-org-export-beamer :keys "C-c d o b" :help "Export Org to Beamer PDF"]
     "---"
     ["HTML to PDF (wkhtmltopdf)" desktoping-util-wkhtmltopdf :keys "C-c d p" :help "Convert HTML file to PDF"]
     ["NPM Config List" desktoping-util-npm-config-list :keys "C-c d n" :help "List npm configuration"])))

;; Auto-ensure native messaging host and permissions on Emacs startup
(add-hook 'emacs-startup-hook
          (lambda ()
            (when (bound-and-true-p desktoping-buku-auto-ensure-host)
              (desktoping-buku-ensure-native-host nil))))

;; Stop background HTTP bridge process on Emacs exit
(add-hook 'kill-emacs-hook #'desktoping-buku-http-server-stop)

(provide 'desktoping-apps)
;;; desktoping-apps.el ends here
