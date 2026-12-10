# Feature: Registro de Servidores Remotos (TRAMP) com Menus, Dired e Treemacs

- **Status**: Completed (aguardando teste interativo do usuário)
- **Date**: 2026-12-05
- **Author/Agent**: Claude Code (Opus 5.5)
- **Target Components**: `main/src/lispsite/fzl-remote-servers.el` (novo), `desktoping-apps.el`, `init.el`, `README-usage.org`
- **Related**: `docs/features/remote-ssh-tramp-menu.md` (módulo UNESP original, mantido)

---

## 1. Goal & Overview

### 1.1 Objective
Generalizar o acesso remoto que existia só para o servidor UNESP em um **registro de servidores**
(`fzl/remote-servers`), incluir a máquina da rede local `wgn@192.168.3.79` e oferecer, para cada
servidor, itens de menu e atalhos para Dired, Dired como root, find-file, Magit, terminal SSH,
shell remoto e **projetos remotos no Treemacs**.

### 1.2 Respostas às perguntas
- **É possível abrir o filesystem remoto no Dired?** Sim: o TRAMP torna caminhos
  `/ssh:wgn@192.168.3.79:/home/wgn/` transparentes; Dired, find-file, grep, Magit e `M-x shell`
  funcionam sobre eles. Para root: multi-hop `/ssh:wgn@192.168.3.79|sudo:root@192.168.3.79:/`.
- **É possível pôr o projeto remoto no workspace do Treemacs?** Sim. O Treemacs instalado
  (20251226) suporta projetos remotos nativamente: ao carregar o workspace ele *não* conecta
  em projetos remotos (estado `remote-disconnected`), evitando pedidos de senha no boot.

### 1.3 Scope & Acceptance Criteria
- [x] Registro configurável `fzl/remote-servers` com UNESP e Servidor LAN (192.168.3.79).
- [x] Comandos genéricos: Dired, Dired root (sudo), find-file, Magit, terminal, shell, check, ssh-copy-id, cleanup.
- [x] Adicionar/remover projetos remotos no workspace do Treemacs.
- [x] Submenu `Desktoping > Servidores Remotos (TRAMP)` gerado dinamicamente (um submenu por servidor).
- [x] Prefixo de teclado `C-c d h` (comandos perguntam o servidor, padrão = último usado).
- [x] Ajustes de TRAMP para desempenho (VC desligado em remotos, sem lock files, PATH remoto do usuário).
- [x] Módulo UNESP antigo (`C-c d s`) preservado sem alterações.

---

## 2. Task Breakdown & Justifications

### Task 1: Criar `fzl-remote-servers.el`
- **Status**: [x] Completed
- **Justification**: O módulo UNESP tinha host fixo; um registro de servidores evita duplicar um módulo por máquina e torna trivial adicionar novos servidores (só uma entrada na lista).
- **What Was Done**: Criado `main/src/lispsite/fzl-remote-servers.el` com `fzl/remote-servers`, helpers de caminho TRAMP (inclusive multi-hop sudo e porta), teste de alcançabilidade TCP/22 com timeout de 2s (falha rápida em vez de travar o Emacs esperando o TRAMP), e os comandos `fzl/remote-dired`, `-dired-root`, `-find-file`, `-magit`, `-terminal`, `-shell`, `-check`, `-copy-ssh-id`, `-cleanup-connections`.

### Task 2: Ajustes de TRAMP
- **Status**: [x] Completed
- **Justification**: Sem ajustes, o VC consulta git a cada arquivo remoto aberto (lento) e o Emacs cria arquivos `.#lock` no servidor; `tramp-own-remote-path` garante que o Magit remoto ache o `git` do usuário.
- **What Was Done**: `tramp-default-method "ssh"`, `remote-file-name-inhibit-locks t`, `tramp-own-remote-path` em `tramp-remote-path`, e `vc-ignore-dir-regexp` estendido para caminhos TRAMP (Magit continua funcionando, pois não usa VC).

### Task 3: Integração com Treemacs
- **Status**: [x] Completed
- **Justification**: O usuário quer navegar o projeto remoto na árvore lateral como os locais. Remoção em lote é necessária para limpar o workspace quando o servidor/VPN estiver fora.
- **What Was Done**: `fzl/remote-treemacs-add-project` (escolhe diretório remoto, nomeia `host:pasta`, usa `treemacs-do-add-project-to-workspace`) e `fzl/remote-treemacs-remove-projects`. Projetos remotos não foram colocados em `fzl/treemacs-workspace-projects`, pois o sync de startup chama `file-directory-p` e forçaria conexão SSH no boot.

### Task 4: Menus e atalhos em `desktoping-apps.el` / `init.el`
- **Status**: [x] Completed
- **Justification**: Seguir o padrão dos menus recentes (Desktoping + prefixo `C-c d`) para descoberta via menu e acesso rápido via teclado.
- **What Was Done**: `(require 'fzl-remote-servers nil t)`; submenu `("Servidores Remotos (TRAMP)" :filter fzl/remote--menu-filter)` logo após o submenu UNESP; teclas `C-c d h {d,D,f,m,t,s,a,R,c,k,x}`; `(require 'fzl-remote-servers)` no `init.el`.

### Task 5: Documentação
- **Status**: [x] Completed
- **Justification**: O inventário de atalhos em `README-usage.org` é a referência do usuário.
- **What Was Done**: Nova seção de atalhos `C-c d h` em `README-usage.org` e este documento.

### Task 6: Verificação
- **Status**: [x] Completed (batch) / [ ] Pendente: teste interativo com senha
- **Justification**: Garantir compilação limpa, teclas/menus corretos e conectividade real.
- **What Was Done**:
  - `emacs --batch -f batch-byte-compile fzl-remote-servers.el` → sem warnings, exit 0.
  - Batch com `(require 'desktoping-apps)`: todas as teclas `C-c d h *` resolvem para os comandos; `C-c d s d` (UNESP antigo) intacto.
  - Menu gerado: `("UNESP (200.145.9.174)" "Servidor LAN (192.168.3.79)" "---" ...)`.
  - Caminhos: `/ssh:wgn@192.168.3.79:/home/wgn/` e `/ssh:wgn@192.168.3.79|sudo:root@192.168.3.79:/`.
  - Alcançabilidade: `lan reachable: t`, `unesp reachable: t`.

---

## 3. Próximos passos recomendados
- O servidor LAN pede senha: execute **`C-c d h k`** (ssh-copy-id) uma vez para que TRAMP, Magit e Treemacs não peçam mais senha.
- Para fixar projetos remotos favoritos, adicione `:projects ("/home/wgn/projeto")` à entrada do servidor em `fzl/remote-servers`.
