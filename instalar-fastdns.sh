#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════════════
#  FASTDNS • SSH — Instalador e gerenciador premium para VPS
#  Versão 3.0.0
#  Autor: @VEM_BRABO
#
#  Cole o link do Dropbox na VPS, rode um comando e ele faz o resto:
#  confere o sistema, instala só o necessário, baixa o instalador oficial,
#  simula, instala SOMENTE a rota slowdns-ssh, confere e exporta os perfis.
#
#  Manual de propósito (nenhum token dentro de script):
#  - registros DNS A/NS no painel do domínio
#  - portas 53/udp e 53/tcp no firewall do provedor da VPS
# ═══════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

VERSAO="3.0.0"
AUTOR="@VEM_BRABO"
COMANDO_GERENCIADOR="${FASTDNS_COMANDO:-/usr/local/bin/fastdns}"
REPO_URL="https://github.com/Wyr-Hub/HTTP-Tweak-Server-Installer.git"
REPO_DIR="${FASTDNS_REPO_DIR:-/root/HTTP-Tweak-Server-Installer}"
EXPORT_BASE="${FASTDNS_EXPORT_BASE:-/root/http-tweak-client-profiles-fastdns}"
LOG_FILE="${FASTDNS_LOG:-/root/fastdns-instalador.log}"

DOMINIO=""
HOST_SERVIDOR=""
ZONA=""
BIND_IP=""
SIMULAR=0
SIM=0
SEM_COR=0
MODO_STATUS=0
MODO_GERENCIAR=0
EXPORT_DIR=""
TOTAL_ETAPAS=8
ETAPA_ATUAL=0

# ─── Interface premium ──────────────────────────────────────────────────────
# Cores só quando a saída é um terminal de verdade e o usuário não pediu
# para desligar. Sem cor, a interface continua completa em texto limpo.

USAR_COR=0
if [ -t 1 ] && [ "${TERM:-}" != "dumb" ] && [ -z "${NO_COLOR:-}" ]; then
  USAR_COR=1
fi

definir_cores() {
  if [ "$USAR_COR" -eq 1 ] && [ "$SEM_COR" -eq 0 ]; then
    C_RESET=$'\033[0m'
    C_TITULO=$'\033[1;96m'    # ciano brilhante
    C_OURO=$'\033[1;93m'      # dourado
    C_OK=$'\033[1;92m'        # verde
    C_AVISO=$'\033[1;93m'     # amarelo
    C_ERRO=$'\033[1;91m'      # vermelho
    C_TEXTO=$'\033[97m'       # branco
    C_SUAVE=$'\033[2;37m'     # cinza suave
    C_BORDA=$'\033[36m'       # ciano
    C_FUNDO=$'\033[48;5;17m'  # azul-marinho
  else
    C_RESET="" C_TITULO="" C_OURO="" C_OK="" C_AVISO="" C_ERRO=""
    C_TEXTO="" C_SUAVE="" C_BORDA="" C_FUNDO=""
  fi
}
definir_cores

# Largura adaptável: respeita o terminal, entre 56 e 78 colunas.
LARGURA=72
if command -v tput >/dev/null 2>&1; then
  COLS_TERMINAL="$(tput cols 2>/dev/null || echo 72)"
  case "$COLS_TERMINAL" in
    ''|*[!0-9]*) COLS_TERMINAL=72 ;;
  esac
  LARGURA="$COLS_TERMINAL"
  [ "$LARGURA" -gt 78 ] && LARGURA=78
  [ "$LARGURA" -lt 56 ] && LARGURA=56
fi

# Unicode só quando o locale é UTF-8; senão, moldura ASCII equivalente.
if locale charmap 2>/dev/null | grep -qi 'utf'; then
  B_TL="╔" B_TR="╗" B_BL="╚" B_BR="╝" B_H="═" B_V="║"
  B_ML="╠" B_MR="╣" S_OK="✓" S_AVISO="⚠" S_ERRO="✖" S_INFO="◆"
  S_SETA="❯" S_CAIXA="☐" S_BARRA_CHEIA="█" S_BARRA_VAZIA="░"
else
  B_TL="+" B_TR="+" B_BL="+" B_BR="+" B_H="=" B_V="|"
  B_ML="+" B_MR="+" S_OK="OK" S_AVISO="!" S_ERRO="X" S_INFO="*"
  S_SETA=">" S_CAIXA="[ ]" S_BARRA_CHEIA="#" S_BARRA_VAZIA="-"
fi

repetir() { # repetir CARACTERE QUANTIDADE
  local i=0 saida=""
  while [ "$i" -lt "$2" ]; do saida="${saida}$1"; i=$((i + 1)); done
  printf '%s' "$saida"
}

# Comprimento visível aproximado (sem contar códigos de cor).
comprimento() {
  local texto="$1"
  texto="$(printf '%s' "$texto" | sed $'s/\033\\[[0-9;]*m//g')"
  printf '%s' "${#texto}"
}

linha_borda() { # linha_borda ESQUERDA DIREITA
  printf '%s%s%s%s%s\n' "$C_BORDA" "$1" "$(repetir "$B_H" $((LARGURA - 2)))" "$2" "$C_RESET"
}

linha_painel() { # linha_painel TEXTO [COR]
  local texto="$1" cor="${2:-$C_TEXTO}" tam espacos
  tam="$(comprimento "$texto")"
  if [ "$tam" -gt $((LARGURA - 4)) ]; then
    texto="${texto:0:$((LARGURA - 7))}..."
    tam="$(comprimento "$texto")"
  fi
  espacos=$((LARGURA - 4 - tam))
  [ "$espacos" -lt 0 ] && espacos=0
  printf '%s%s%s %s%s%s%s %s%s%s\n' \
    "$C_BORDA" "$B_V" "$C_RESET" "$cor" "$texto" "$C_RESET" \
    "$(repetir ' ' "$espacos")" "$C_BORDA" "$B_V" "$C_RESET"
}

linha_centrada() { # linha_centrada TEXTO [COR]
  local texto="$1" cor="${2:-$C_TEXTO}" tam esquerda direita
  tam="$(comprimento "$texto")"
  esquerda=$(((LARGURA - 2 - tam) / 2))
  direita=$((LARGURA - 2 - tam - esquerda))
  [ "$esquerda" -lt 0 ] && esquerda=0
  [ "$direita" -lt 0 ] && direita=0
  printf '%s%s%s%s%s%s%s%s%s%s%s\n' \
    "$C_BORDA" "$B_V" "$C_RESET" "$(repetir ' ' "$esquerda")" \
    "$cor" "$texto" "$C_RESET" "$(repetir ' ' "$direita")" \
    "$C_BORDA" "$B_V" "$C_RESET"
}

banner() {
  printf '\n'
  linha_borda "$B_TL" "$B_TR"
  linha_centrada "" ""
  if [ "$LARGURA" -ge 72 ] && [ "$B_H" = "═" ]; then
    linha_centrada "███████╗ █████╗ ███████╗████████╗██████╗ ███╗   ██╗███████╗" "$C_TITULO"
    linha_centrada "██╔════╝██╔══██╗██╔════╝╚══██╔══╝██╔══██╗████╗  ██║██╔════╝" "$C_TITULO"
    linha_centrada "█████╗  ███████║███████╗   ██║   ██║  ██║██╔██╗ ██║███████╗" "$C_TITULO"
    linha_centrada "██╔══╝  ██╔══██║╚════██║   ██║   ██║  ██║██║╚██╗██║╚════██║" "$C_TITULO"
    linha_centrada "██║     ██║  ██║███████║   ██║   ██████╔╝██║ ╚████║███████║" "$C_TITULO"
    linha_centrada "╚═╝     ╚═╝  ╚═╝╚══════╝   ╚═╝   ╚═════╝ ╚═╝  ╚═══╝╚══════╝" "$C_TITULO"
  else
    linha_centrada "F A S T D N S" "$C_TITULO"
  fi
  linha_centrada "" ""
  linha_centrada "com SSH  •  HTTP Tweak Server" "$C_OURO"
  linha_centrada "" ""
  linha_centrada "Instalador e gerenciador para VPS  •  v$VERSAO" "$C_SUAVE"
  linha_centrada "Autor: $AUTOR" "$C_OURO"
  linha_centrada "Um comando. O resto ele faz sozinho." "$C_SUAVE"
  linha_centrada "" ""
  linha_borda "$B_ML" "$B_MR"
  linha_painel "  $S_INFO  Rota instalada: slowdns-ssh (somente esta)" "$C_TEXTO"
  linha_painel "  $S_INFO  Porta publica: 53/udp e 53/tcp" "$C_TEXTO"
  linha_painel "  $S_INFO  Rodar de novo e seguro: nao reinstala o que ja roda" "$C_TEXTO"
  linha_borda "$B_BL" "$B_BR"
  printf '\n'
}

painel_titulo() { # painel_titulo TITULO
  linha_borda "$B_TL" "$B_TR"
  linha_painel "  $1" "$C_TITULO"
  linha_borda "$B_ML" "$B_MR"
}
painel_fim() { linha_borda "$B_BL" "$B_BR"; printf '\n'; }

etapa() { # etapa TITULO
  ETAPA_ATUAL=$((ETAPA_ATUAL + 1))
  local pct=$((ETAPA_ATUAL * 100 / TOTAL_ETAPAS))
  local cheias=$((pct * 28 / 100)) vazias
  vazias=$((28 - cheias))
  printf '\n%s%s ETAPA %s/%s %s  %s%s%s%s %s%s%%%s\n' \
    "$C_TITULO" "$S_INFO" "$ETAPA_ATUAL" "$TOTAL_ETAPAS" "$C_RESET" \
    "$C_OK" "$(repetir "$S_BARRA_CHEIA" "$cheias")" \
    "$C_SUAVE" "$(repetir "$S_BARRA_VAZIA" "$vazias")" "$pct" "$C_RESET"
  printf '%s%s%s\n' "$C_TEXTO" "   $1" "$C_RESET"
}

ok()    { printf '   %s%s%s  %s\n' "$C_OK" "$S_OK" "$C_RESET" "$*"; }
aviso() { printf '   %s%s%s  %s\n' "$C_AVISO" "$S_AVISO" "$C_RESET" "$*"; }
erro()  { printf '   %s%s%s  %s\n' "$C_ERRO" "$S_ERRO" "$C_RESET" "$*" >&2; }
info()  { printf '   %s%s%s  %s\n' "$C_TITULO" "$S_INFO" "$C_RESET" "$*"; }
suave() { printf '   %s%s%s\n' "$C_SUAVE" "$*" "$C_RESET"; }

registrar() {
  [ "$SIMULAR" -eq 1 ] && return 0
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE" 2>/dev/null || true
}

# Spinner elegante para comandos longos e silenciosos (apt, git).
# A saída completa vai para o log; se falhar, as últimas linhas aparecem.
executar() { # executar ROTULO COMANDO...
  local rotulo="$1"; shift
  registrar "EXEC: $*"
  if [ "$USAR_COR" -eq 0 ] || [ "$SEM_COR" -eq 1 ] || [ ! -t 1 ]; then
    info "$rotulo"
    "$@" >> "$LOG_FILE" 2>&1
    return $?
  fi
  local frames='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏' i=0 pid status
  "$@" >> "$LOG_FILE" 2>&1 &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    printf '\r   %s%s%s  %s%s%s   ' "$C_TITULO" "${frames:i:1}" "$C_RESET" \
      "$C_TEXTO" "$rotulo" "$C_RESET"
    i=$(((i + 1) % 10))
    sleep 0.12
  done
  if wait "$pid"; then status=0; else status=$?; fi
  printf '\r%*s\r' "$LARGURA" ''
  if [ "$status" -ne 0 ]; then
    erro "$rotulo falhou (codigo $status). Ultimas linhas do log:"
    tail -n 15 "$LOG_FILE" 2>/dev/null | sed 's/^/      /' >&2 || true
    return "$status"
  fi
  ok "$rotulo"
}

# ─── Entrada pelo terminal ──────────────────────────────────────────────────
# Testa a ABERTURA real do /dev/tty (existir não basta: sem terminal de
# controle ele existe mas não abre). Funciona mesmo vindo por pipe/link.

TTY_OK=0
if { exec 3<>/dev/tty; } 2>/dev/null; then
  TTY_OK=1
fi

perguntar() { # perguntar PERGUNTA [PADRAO]
  local pergunta="$1" padrao="${2:-}" resposta=""
  if [ "$TTY_OK" -eq 1 ]; then
    if [ -n "$padrao" ]; then
      printf '   %s%s%s %s %s[%s]%s: ' "$C_OURO" "$S_SETA" "$C_RESET" \
        "$pergunta" "$C_SUAVE" "$padrao" "$C_RESET" >&3
    else
      printf '   %s%s%s %s: ' "$C_OURO" "$S_SETA" "$C_RESET" "$pergunta" >&3
    fi
    IFS= read -r resposta <&3 || resposta=""
  fi
  [ -z "$resposta" ] && resposta="$padrao"
  printf '%s' "$resposta"
}

confirmar() { # confirmar PERGUNTA
  [ "$SIM" -eq 1 ] && return 0
  local resposta
  resposta="$(perguntar "$1 (s/N)" "")"
  case "$resposta" in
    s|S|sim|SIM|Sim) return 0 ;;
    *) return 1 ;;
  esac
}

ajuda() {
  banner
  painel_titulo "COMO USAR"
  linha_painel "  sudo bash instalar-fastdns.sh"
  linha_painel "  sudo bash instalar-fastdns.sh --dominio seudominio.com"
  linha_painel "  sudo bash instalar-fastdns.sh --dominio seudominio.com --simular"
  linha_painel "  sudo bash instalar-fastdns.sh --gerenciar"
  linha_painel "  fastdns                  Abre o gerenciador (apos instalar)"
  linha_painel ""
  linha_painel "  --dominio DOMINIO   Deriva vpn.DOMINIO e fastdns.DOMINIO"
  linha_painel "  --host HOST         Padrao: vpn.DOMINIO"
  linha_painel "  --zona ZONA         Padrao: fastdns.DOMINIO"
  linha_painel "  --bind IP           IP publico, se a porta 53 local estiver ocupada"
  linha_painel "  --simular           Mostra o plano, nao altera nada"
  linha_painel "  --status            Mostra o estado do servidor e sai"
  linha_painel "  --gerenciar         Abre a tela de gerenciamento"
  linha_painel "  --menu              Mesmo que --gerenciar"
  linha_painel "  --sim               Nao pede confirmacao (cuidado)"
  linha_painel "  --sem-cor           Interface sem cores"
  linha_painel "  --ajuda             Esta ajuda"
  linha_painel ""
  linha_painel "  Manual antes: DNS A vpn, DNS A ns, DNS NS fastdns"
  linha_painel "  e portas 53/udp + 53/tcp no firewall do provedor."
  linha_painel ""
  linha_painel "  Autor: $AUTOR" "$C_OURO"
  painel_fim
}


# ─── Gerenciador premium ────────────────────────────────────────────────────
# Depois de instalar, o comando "fastdns" abre esta mesma interface.
# Tambem funciona com: sudo bash instalar-fastdns.sh --gerenciar

servidor_instalado() {
  command -v httptweak-server >/dev/null 2>&1
}

exigir_root_gerenciador() {
  if [ "$(id -u)" -ne 0 ]; then
    erro "Esta acao precisa de root. Rode: sudo fastdns"
    return 1
  fi
}

instalar_comando_fastdns() {
  local origem=""
  origem="$(readlink -f "$0" 2>/dev/null || printf '%s' "$0")"
  if [ ! -f "$origem" ]; then
    aviso "Nao consegui criar o comando fastdns a partir desta execucao."
    suave "Guarde o script e rode com --gerenciar quando precisar."
    return 0
  fi
  if [ "$origem" = "$COMANDO_GERENCIADOR" ]; then
    ok "Comando de gerenciamento: fastdns"
    return 0
  fi
  if install -m 755 "$origem" "$COMANDO_GERENCIADOR" 2>/dev/null; then
    ok "Comando de gerenciamento criado: fastdns"
  else
    aviso "Nao consegui criar $COMANDO_GERENCIADOR."
    suave "Use: sudo bash $origem --gerenciar"
  fi
}

exportar_perfis() {
  EXPORT_DIR="${EXPORT_BASE}-$(date +%Y%m%d-%H%M%S)"
  local sufixo=2
  while [ -e "$EXPORT_DIR" ]; do
    EXPORT_DIR="${EXPORT_BASE}-$(date +%Y%m%d-%H%M%S)-$sufixo"
    sufixo=$((sufixo + 1))
  done
  httptweak-server export "$EXPORT_DIR"
  chmod 700 "$EXPORT_DIR" 2>/dev/null || true
  find "$EXPORT_DIR" -type f -exec chmod 600 {} + 2>/dev/null || true
  ok "Perfis exportados: $EXPORT_DIR"
  aviso "O export contem a senha do tunel. Nao poste em grupo publico."
}

mostrar_estado() {
  painel_titulo "ESTADO DO SERVIDOR"
  if servidor_instalado; then
    linha_painel "  Servidor : instalado" "$C_OK"
  else
    linha_painel "  Servidor : ainda nao instalado" "$C_AVISO"
  fi
  linha_painel "  Rota     : slowdns-ssh"
  linha_painel "  Porta    : 53/udp e 53/tcp"
  linha_painel "  Autor    : $AUTOR" "$C_OURO"
  painel_fim
  if servidor_instalado; then
    httptweak-server status || true
    printf '\n'
    httptweak-server verify || true
    printf '\n'
    if command -v ss >/dev/null 2>&1 \
       && ss -lunpt 2>/dev/null | grep -E '[:.]53[[:space:]]' >/dev/null; then
      ok "Porta 53 escutando (udp/tcp)"
    else
      aviso "Nao vi a porta 53 escutando. Confira o status acima."
    fi
  else
    aviso "Servidor ainda nao instalado nesta VPS."
    suave "Volte ao menu principal e escolha Instalar."
  fi
}

pausar_gerenciador() {
  [ "$TTY_OK" -eq 1 ] || return 0
  perguntar "Aperte Enter para voltar ao gerenciador" "" >/dev/null
}

painel_gerenciador() {
  painel_titulo "GERENCIAR FASTDNS"
  linha_painel "  ${C_OURO}1${C_RESET}  Estado do servidor" "$C_TEXTO"
  linha_painel "  ${C_OURO}2${C_RESET}  Reiniciar a rota FastDNS" "$C_TEXTO"
  linha_painel "  ${C_OURO}3${C_RESET}  Exportar perfis do cliente" "$C_TEXTO"
  linha_painel "  ${C_OURO}4${C_RESET}  Trocar usuario e gerar nova senha" "$C_TEXTO"
  linha_painel "  ${C_OURO}5${C_RESET}  Atualizar o servidor" "$C_TEXTO"
  linha_painel "  ${C_OURO}6${C_RESET}  Ver o registro do instalador" "$C_TEXTO"
  linha_painel "  ${C_OURO}7${C_RESET}  Desativar a rota FastDNS" "$C_TEXTO"
  linha_painel "  ${C_OURO}0${C_RESET}  Sair" "$C_TEXTO"
  linha_borda "$B_ML" "$B_MR"
  linha_painel "  Comando rapido: fastdns" "$C_SUAVE"
  linha_painel "  Autor: $AUTOR" "$C_OURO"
  painel_fim
}

acao_reiniciar() {
  exigir_root_gerenciador || return 1
  servidor_instalado || { aviso "Servidor ainda nao instalado."; return 1; }
  confirmar "Reiniciar a rota slowdns-ssh agora" || { suave "Cancelado."; return 0; }
  httptweak-server restart slowdns-ssh
  ok "Rota reiniciada."
  httptweak-server status || true
}

acao_exportar() {
  exigir_root_gerenciador || return 1
  servidor_instalado || { aviso "Servidor ainda nao instalado."; return 1; }
  exportar_perfis
  suave "Arquivo principal: $EXPORT_DIR/slowdns-ssh.json"
}

acao_trocar_credencial() {
  exigir_root_gerenciador || return 1
  servidor_instalado || { aviso "Servidor ainda nao instalado."; return 1; }
  local novo_usuario
  novo_usuario="$(perguntar "Novo usuario (letras, numeros, ponto, traco ou _)" "")"
  if ! [[ "$novo_usuario" =~ ^[A-Za-z0-9._-]{3,32}$ ]]; then
    erro "Usuario invalido. Use de 3 a 32 caracteres permitidos."
    return 1
  fi
  aviso "A senha antiga para de funcionar e uma nova sera gerada."
  confirmar "Trocar para o usuario $novo_usuario" || { suave "Cancelado."; return 0; }
  httptweak-server configure --username "$novo_usuario" --rotate-password
  ok "Usuario e senha atualizados."
  exportar_perfis
  suave "Atualize o aplicativo com os dados do novo export."
}

acao_atualizar() {
  exigir_root_gerenciador || return 1
  servidor_instalado || { aviso "Servidor ainda nao instalado."; return 1; }
  confirmar "Atualizar o servidor pelo instalador oficial" \
    || { suave "Cancelado."; return 0; }
  if [ -d "$REPO_DIR/.git" ]; then
    executar "Atualizando o instalador oficial" git -C "$REPO_DIR" pull --ff-only
  elif [ -e "$REPO_DIR" ]; then
    erro "$REPO_DIR ja existe e nao e um repositorio git."
    return 1
  else
    executar "Baixando o instalador oficial" \
      git clone --branch main --single-branch "$REPO_URL" "$REPO_DIR"
  fi
  httptweak-server update "$REPO_DIR"
  ok "Servidor atualizado."
  httptweak-server status || true
  httptweak-server verify || true
}

acao_registro() {
  painel_titulo "REGISTRO DO INSTALADOR"
  linha_painel "  Arquivo: $LOG_FILE"
  painel_fim
  if [ -f "$LOG_FILE" ]; then
    tail -n 40 "$LOG_FILE"
  else
    aviso "Ainda nao existe registro nesta VPS."
  fi
}

acao_desativar() {
  exigir_root_gerenciador || return 1
  servidor_instalado || { aviso "Servidor ainda nao instalado."; return 1; }
  aviso "Isso desliga a rota FastDNS. Os clientes param de conectar."
  local confirmacao
  confirmacao="$(perguntar "Digite DESATIVAR para confirmar" "")"
  if [ "$confirmacao" != "DESATIVAR" ]; then
    suave "Cancelado. Nada foi desativado."
    return 0
  fi
  httptweak-server configure --disable slowdns-ssh
  ok "Rota FastDNS desativada."
  httptweak-server status || true
}

menu_gerenciador() {
  if [ "$SIMULAR" -eq 1 ]; then
    painel_gerenciador
    ok "Simulacao do gerenciador. Nada foi alterado."
    return 0
  fi
  if [ "$(id -u)" -eq 0 ]; then
    instalar_comando_fastdns
  fi
  while true; do
    painel_gerenciador
    local escolha
    escolha="$(perguntar "Escolha uma opcao" "1")"
    case "$escolha" in
      1) mostrar_estado || true ;;
      2) acao_reiniciar || aviso "A acao nao foi concluida." ;;
      3) acao_exportar || aviso "A acao nao foi concluida." ;;
      4) acao_trocar_credencial || aviso "A acao nao foi concluida." ;;
      5) acao_atualizar || aviso "A acao nao foi concluida." ;;
      6) acao_registro || true ;;
      7) acao_desativar || aviso "A acao nao foi concluida." ;;
      0) suave "Saindo do gerenciador. Autor: $AUTOR"; return 0 ;;
      *) erro "Opcao invalida: $escolha" ;;
    esac
    pausar_gerenciador
  done
}

menu_principal() {
  painel_titulo "MENU PRINCIPAL"
  linha_painel "  ${C_OURO}1${C_RESET}  Instalar o FastDNS agora" "$C_TEXTO"
  linha_painel "  ${C_OURO}2${C_RESET}  Simular primeiro (nao altera nada)" "$C_TEXTO"
  linha_painel "  ${C_OURO}3${C_RESET}  Gerenciar o FastDNS instalado" "$C_TEXTO"
  linha_painel "  ${C_OURO}4${C_RESET}  Ver o estado do servidor" "$C_TEXTO"
  linha_painel "  ${C_OURO}5${C_RESET}  Ajuda" "$C_TEXTO"
  linha_painel "  ${C_OURO}0${C_RESET}  Sair" "$C_TEXTO"
  painel_fim
  local escolha
  escolha="$(perguntar "Escolha uma opcao" "1")"
  case "$escolha" in
    1) ;;
    2) SIMULAR=1 ;;
    3) MODO_GERENCIAR=1 ;;
    4) MODO_STATUS=1 ;;
    5) ajuda; exit 0 ;;
    0) suave "Saindo. Nada foi alterado."; exit 0 ;;
    *) erro "Opcao invalida: $escolha"; exit 2 ;;
  esac
}

dominio_valido() {
  [[ "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)+$ ]]
}

normalizar() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/\.$//'
}

# ─── Argumentos ─────────────────────────────────────────────────────────────

while [ $# -gt 0 ]; do
  case "$1" in
    --dominio) [ $# -ge 2 ] || { erro "--dominio precisa de um valor"; exit 2; }
      DOMINIO="$2"; shift 2 ;;
    --host) [ $# -ge 2 ] || { erro "--host precisa de um valor"; exit 2; }
      HOST_SERVIDOR="$2"; shift 2 ;;
    --zona) [ $# -ge 2 ] || { erro "--zona precisa de um valor"; exit 2; }
      ZONA="$2"; shift 2 ;;
    --bind) [ $# -ge 2 ] || { erro "--bind precisa de um valor"; exit 2; }
      BIND_IP="$2"; shift 2 ;;
    --simular) SIMULAR=1; shift ;;
    --status) MODO_STATUS=1; shift ;;
    --gerenciar|--menu|--manage) MODO_GERENCIAR=1; shift ;;
    --sim) SIM=1; shift ;;
    --sem-cor) SEM_COR=1; definir_cores; shift ;;
    --ajuda|-h|--help) ajuda; exit 0 ;;
    *) erro "opcao desconhecida: $1"; ajuda >&2; exit 2 ;;
  esac
done

banner

if [ "$MODO_GERENCIAR" -eq 1 ]; then
  menu_gerenciador
  exit 0
fi

if [ "$MODO_STATUS" -eq 1 ]; then
  painel_titulo "ESTADO DO SERVIDOR"
  painel_fim
  if command -v httptweak-server >/dev/null 2>&1; then
    httptweak-server status
    httptweak-server verify
  else
    aviso "Servidor ainda nao instalado nesta VPS."
    suave "Rode o instalador sem --status para instalar."
  fi
  exit 0
fi

# Sem domínio e com terminal: menu premium. Com --dominio (link colado),
# vai direto ao plano, sem atrasar a instalação.
if [ -z "$DOMINIO" ] && { [ -z "$HOST_SERVIDOR" ] || [ -z "$ZONA" ]; } && [ "$TTY_OK" -eq 1 ] && [ "$SIM" -eq 0 ]; then
  menu_principal
  if [ "$MODO_GERENCIAR" -eq 1 ]; then
    menu_gerenciador
    exit 0
  fi
  if [ "$MODO_STATUS" -eq 1 ]; then
    if command -v httptweak-server >/dev/null 2>&1; then
      httptweak-server status
      httptweak-server verify
    else
      aviso "Servidor ainda nao instalado nesta VPS."
    fi
    exit 0
  fi
fi

if [ -z "$DOMINIO" ] && { [ -z "$HOST_SERVIDOR" ] || [ -z "$ZONA" ]; }; then
  DOMINIO="$(perguntar "Dominio principal (exemplo: seudominio.com)" "")"
fi
DOMINIO="$(normalizar "$DOMINIO")"
HOST_SERVIDOR="$(normalizar "$HOST_SERVIDOR")"
ZONA="$(normalizar "$ZONA")"

if [ -n "$DOMINIO" ]; then
  dominio_valido "$DOMINIO" || { erro "dominio invalido: $DOMINIO"; exit 2; }
  [ -n "$HOST_SERVIDOR" ] || HOST_SERVIDOR="vpn.$DOMINIO"
  [ -n "$ZONA" ] || ZONA="fastdns.$DOMINIO"
fi
dominio_valido "$HOST_SERVIDOR" || { erro "host invalido: $HOST_SERVIDOR"; exit 2; }
dominio_valido "$ZONA" || { erro "zona invalida: $ZONA"; exit 2; }
if [ -n "$BIND_IP" ] && ! [[ "$BIND_IP" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
  erro "IP de bind invalido: $BIND_IP"
  exit 2
fi

NS_ESPERADO=""
[ -n "$DOMINIO" ] && NS_ESPERADO="ns.$DOMINIO"

# ─── Plano ──────────────────────────────────────────────────────────────────

painel_titulo "PLANO DE INSTALACAO"
linha_painel "  Servidor (host) : $HOST_SERVIDOR"
linha_painel "  Zona FastDNS    : $ZONA"
linha_painel "  Rota            : slowdns-ssh (somente esta)"
linha_painel "  Porta publica   : 53/udp e 53/tcp"
linha_borda "$B_ML" "$B_MR"
linha_painel "  Confira a parte manual antes de continuar:" "$C_OURO"
linha_painel "  $S_CAIXA DNS A  vpn     -> IP publico da VPS"
linha_painel "  $S_CAIXA DNS A  ns      -> IP publico da VPS"
linha_painel "  $S_CAIXA DNS NS fastdns -> ${NS_ESPERADO:-ns do seu dominio}"
linha_painel "  $S_CAIXA Firewall do provedor: 53/udp e 53/tcp liberadas"
linha_painel "  $S_CAIXA Proxy do painel DNS desligado nesses registros"
painel_fim

if [ "$SIMULAR" -eq 1 ]; then
  painel_titulo "SIMULACAO - NADA SERA ALTERADO"
  if [ -n "$BIND_IP" ]; then
    linha_painel "  ./install.sh --host $HOST_SERVIDOR --bind $BIND_IP"
  else
    linha_painel "  ./install.sh --host $HOST_SERVIDOR"
  fi
  linha_painel "      --tunnels slowdns-ssh --plan"
  linha_painel "      --zone slowdns=$ZONA"
  linha_painel "  Depois: instalar, conferir status/verify/porta 53"
  linha_painel "  e exportar os perfis do cliente."
  painel_fim
  ok "Simulacao concluida. Para instalar, rode sem --simular."
  exit 0
fi

registrar "=== FastDNS instalador v$VERSAO host=$HOST_SERVIDOR zona=$ZONA ==="

# ─── Etapa 1: conferências ──────────────────────────────────────────────────

etapa "Conferindo a VPS"
if [ "$(id -u)" -ne 0 ]; then
  erro "Rode como root: sudo bash instalar-fastdns.sh"
  exit 1
fi
ok "Acesso root confirmado"

if [ -r /etc/os-release ]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  case "${ID:-}" in
    ubuntu|debian) ok "Sistema: ${PRETTY_NAME:-$ID}" ;;
    *) erro "Sistema nao suportado: ${PRETTY_NAME:-desconhecido}. Use Debian ou Ubuntu."
       exit 1 ;;
  esac
else
  erro "Nao consegui identificar o sistema."
  exit 1
fi

ARQ="$(uname -m)"
if [ "$ARQ" != "x86_64" ]; then
  erro "Arquitetura nao suportada: $ARQ. Este instalador e para x86_64."
  exit 1
fi
ok "Arquitetura: x86_64"

command -v systemctl >/dev/null 2>&1 || { erro "systemd nao encontrado."; exit 1; }
ok "systemd presente"

if ! confirmar "DNS e firewall do provedor ja foram feitos? Continuar"; then
  aviso "Cancelado. Faca a parte manual e rode de novo; e seguro."
  exit 0
fi

# ─── Etapa 2: pacotes ───────────────────────────────────────────────────────

etapa "Instalando apenas o necessario"
export DEBIAN_FRONTEND=noninteractive
executar "Atualizando lista de pacotes" apt-get update
executar "Instalando git, curl e ferramentas de rede" \
  apt-get install -y git curl ca-certificates dnsutils iproute2

# ─── Etapa 3: DNS ───────────────────────────────────────────────────────────

etapa "Conferindo o DNS (propagacao pode demorar)"
if command -v dig >/dev/null 2>&1; then
  IP_HOST="$(dig +short A "$HOST_SERVIDOR" | head -n 1 || true)"
  if [ -n "$IP_HOST" ]; then
    ok "$HOST_SERVIDOR resolve para $IP_HOST"
  else
    aviso "$HOST_SERVIDOR ainda nao resolve. Confira o registro A."
  fi
  if [ -n "$NS_ESPERADO" ]; then
    IP_NS="$(dig +short A "$NS_ESPERADO" | head -n 1 || true)"
    if [ -n "$IP_NS" ]; then
      ok "$NS_ESPERADO resolve para $IP_NS"
    else
      aviso "$NS_ESPERADO ainda nao resolve. Confira o registro A ns."
    fi
  fi
  NS_ZONA="$(dig +short NS "$ZONA" | head -n 1 | sed 's/\.$//' || true)"
  if [ -n "$NS_ZONA" ]; then
    ok "NS de $ZONA: $NS_ZONA"
    if [ -n "$NS_ESPERADO" ] && [ "$NS_ZONA" != "$NS_ESPERADO" ]; then
      aviso "NS esperado era $NS_ESPERADO. Confira o registro NS fastdns."
    fi
  else
    aviso "NS de $ZONA ainda nao responde. Aguarde a propagacao."
  fi
fi

# ─── Etapa 4: instalador oficial ────────────────────────────────────────────

etapa "Baixando o instalador oficial"
if [ -d "$REPO_DIR/.git" ]; then
  executar "Atualizando o instalador oficial" git -C "$REPO_DIR" pull --ff-only
elif [ -e "$REPO_DIR" ]; then
  erro "$REPO_DIR ja existe e nao e um repositorio git. Mova a pasta e rode de novo."
  exit 1
else
  executar "Baixando o instalador oficial" \
    git clone --branch main --single-branch "$REPO_URL" "$REPO_DIR"
fi
[ -x "$REPO_DIR/install.sh" ] || chmod +x "$REPO_DIR/install.sh"
ok "Instalador oficial pronto em $REPO_DIR"

# ─── Etapa 5: já instalado? ─────────────────────────────────────────────────

etapa "Verificando se ja esta instalado"
JA_RODANDO=0
if command -v httptweak-server >/dev/null 2>&1; then
  STATUS_ATUAL="$(httptweak-server status 2>/dev/null || true)"
  if printf '%s' "$STATUS_ATUAL" | grep -qi 'slowdns-ssh' \
     && printf '%s' "$STATUS_ATUAL" | grep -qi 'running'; then
    JA_RODANDO=1
  elif printf '%s' "$STATUS_ATUAL" | grep -qi 'slowdns-ssh'; then
    info "Instalado, mas parado. Tentando reiniciar a rota..."
    httptweak-server restart slowdns-ssh || true
    STATUS_ATUAL="$(httptweak-server status 2>/dev/null || true)"
    if printf '%s' "$STATUS_ATUAL" | grep -qi 'slowdns-ssh' \
       && printf '%s' "$STATUS_ATUAL" | grep -qi 'running'; then
      JA_RODANDO=1
    fi
  fi
fi

if [ "$JA_RODANDO" -eq 1 ]; then
  ok "slowdns-ssh ja instalado e rodando. Nada sera reinstalado."
else
  suave "Instalacao nova. Seguindo para o plano oficial."

  # Porta 53 ocupada só em 127.0.0.53 costuma ser o resolvedor interno.
  if [ -z "$BIND_IP" ] && command -v ss >/dev/null 2>&1; then
    OCUPACAO="$(ss -lunpt 2>/dev/null | grep -E '[:.]53[[:space:]]' || true)"
    if [ -n "$OCUPACAO" ] && printf '%s' "$OCUPACAO" | grep -q '127.0.0.53' \
       && ! printf '%s' "$OCUPACAO" | grep -qE '0\.0\.0\.0:53|\*:53'; then
      IP_PUBLICO="$(curl -fsS --max-time 10 https://api.ipify.org 2>/dev/null || true)"
      if [[ "$IP_PUBLICO" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
        BIND_IP="$IP_PUBLICO"
        aviso "Porta 53 local ocupada pelo resolvedor interno."
        info "Usando bind no IP publico $BIND_IP automaticamente."
      fi
    elif [ -n "$OCUPACAO" ]; then
      aviso "Ja existe algo escutando na porta 53:"
      printf '%s\n' "$OCUPACAO" | sed 's/^/      /'
      confirmar "Continuar mesmo assim" || { aviso "Cancelado sem instalar."; exit 0; }
    fi
  fi
fi

# ─── Etapa 6: simulação + instalação ────────────────────────────────────────

etapa "Simulando e instalando somente slowdns-ssh"
if [ "$JA_RODANDO" -eq 1 ]; then
  ok "Etapa pulada: servidor ja funcionando."
else
  painel_titulo "PLANO DO INSTALADOR OFICIAL"
  painel_fim
  if [ -n "$BIND_IP" ]; then
    "$REPO_DIR/install.sh" --host "$HOST_SERVIDOR" --bind "$BIND_IP" \
      --tunnels slowdns-ssh --zone "slowdns=$ZONA" --plan
  else
    "$REPO_DIR/install.sh" --host "$HOST_SERVIDOR" \
      --tunnels slowdns-ssh --zone "slowdns=$ZONA" --plan
  fi

  confirmar "Plano conferido. Instalar agora" \
    || { aviso "Cancelado antes da instalacao."; exit 0; }

  painel_titulo "INSTALANDO - AGUARDE"
  painel_fim
  if [ -n "$BIND_IP" ]; then
    "$REPO_DIR/install.sh" --host "$HOST_SERVIDOR" --bind "$BIND_IP" \
      --tunnels slowdns-ssh --zone "slowdns=$ZONA"
  else
    "$REPO_DIR/install.sh" --host "$HOST_SERVIDOR" \
      --tunnels slowdns-ssh --zone "slowdns=$ZONA"
  fi
  ok "Instalacao concluida pelo instalador oficial"
fi

# ─── Etapa 7: firewall local + conferência ──────────────────────────────────

etapa "Firewall local e conferencia do servidor"
if command -v ufw >/dev/null 2>&1 \
   && ufw status 2>/dev/null | grep -qi '^Status: active'; then
  ufw allow 53/udp >/dev/null
  ufw allow 53/tcp >/dev/null
  ok "UFW liberado para 53/udp e 53/tcp"
else
  aviso "UFW nao esta ativo; nada liberado nele."
  suave "O firewall do provedor continua sendo a parte manual."
fi

httptweak-server status
httptweak-server verify
if ss -lunpt 2>/dev/null | grep -E '[:.]53[[:space:]]' >/dev/null; then
  ok "Porta 53 escutando (udp/tcp)"
else
  aviso "Nao vi a porta 53 no ss. Confira o status acima."
fi

# ─── Etapa 8: exportar perfis ───────────────────────────────────────────────

etapa "Exportando os perfis e criando o gerenciador"
exportar_perfis
instalar_comando_fastdns

# ─── Sucesso ────────────────────────────────────────────────────────────────

printf '\n'
linha_borda "$B_TL" "$B_TR"
linha_centrada "" ""
linha_centrada "$S_OK  FASTDNS INSTALADO E RODANDO" "$C_OK"
linha_centrada "" ""
linha_borda "$B_ML" "$B_MR"
linha_painel "  Zona FastDNS : $ZONA"
linha_painel "  Servidor     : $HOST_SERVIDOR"
linha_painel "  Perfis       : $EXPORT_DIR"
linha_painel "  Arquivo      : slowdns-ssh.json"
linha_painel "  Log          : $LOG_FILE"
linha_painel "  Gerenciar    : fastdns" "$C_OURO"
linha_painel "  Autor        : $AUTOR" "$C_OURO"
linha_borda "$B_ML" "$B_MR"
linha_painel "  No celular (HTTP Tweak):" "$C_OURO"
linha_painel "  Servidor SSH com SlowDNS, usando do slowdns-ssh.json:"
linha_painel "  zone, public_key, username e password."
linha_painel "  Resolver DNS: comece com [local]; se falhar,"
linha_painel "  teste 1.1.1.1:53 e depois 8.8.8.8:53."
linha_borda "$B_ML" "$B_MR"
linha_painel "  O export contem a senha do tunel." "$C_AVISO"
linha_painel "  Nao poste em grupo publico. A senha nao foi"
linha_painel "  mostrada nesta tela de proposito."
linha_borda "$B_BL" "$B_BR"
printf '\n'
suave "Gerenciar depois:  fastdns"
suave "Tambem funciona:   sudo bash instalar-fastdns.sh --gerenciar"
suave "Autor: $AUTOR"
suave "Rodar este instalador de novo e seguro."
printf '\n'
