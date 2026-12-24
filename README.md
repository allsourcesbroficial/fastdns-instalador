# FastDNS — Instalador + Gerenciador

**Autor: @VEM_BRABO**

Instalador automático com interface premium no terminal para a rota
**FastDNS com SSH** do HTTP Tweak Server (no instalador oficial a rota se
chama `slowdns-ssh`, motor DNSTT). Instala somente essa rota e, depois de
instalar, cria o comando **`fastdns`** na VPS para gerenciar tudo na mesma
interface bonita.

## Instalação (um comando na VPS)

```bash
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/fastdns-instalador/main/instalar-fastdns.sh" -o /tmp/instalar-fastdns.sh && sudo bash /tmp/instalar-fastdns.sh --dominio seudominio.com
```

Troque `seudominio.com` pelo seu domínio real.

Sem domínio no comando, abre o menu principal:

```bash
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/fastdns-instalador/main/instalar-fastdns.sh" -o /tmp/instalar-fastdns.sh && sudo bash /tmp/instalar-fastdns.sh
```

Simular sem alterar nada:

```bash
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/fastdns-instalador/main/instalar-fastdns.sh" -o /tmp/instalar-fastdns.sh && bash /tmp/instalar-fastdns.sh --dominio seudominio.com --simular
```

## Gerenciar depois de instalar

```bash
fastdns
```

Abre a tela **GERENCIAR FASTDNS**: estado do servidor, reiniciar a rota,
exportar perfis do cliente, trocar usuário/senha, atualizar, ver o registro
e desativar a rota (com confirmação).

## O que continua manual (de propósito)

- Registros DNS no painel do domínio: A `vpn`, A `ns`, NS `fastdns -> ns.seudominio.com` (proxy desligado).
- Liberar **53/udp** e **53/tcp** no firewall do provedor da VPS.

Nenhum token de DNS/provedor vai dentro do script.

## Requisitos

- VPS Debian/Ubuntu x86-64 com systemd e acesso root/sudo.
- Domínio próprio para os registros A e NS.
- Porta 53 UDP/TCP livre.

## Arquivos

- `instalar-fastdns.sh` — instalador + gerenciador (v3.0.0), arquivo único.
- `tutorial-fastdns-github.txt` — tutorial completo em texto puro (Telegram).
- `previa-gerenciador-fastdns.png` — prévia da interface do gerenciador.

Autor: **@VEM_BRABO**
