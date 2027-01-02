#!/usr/bin/env python3
"""Devolve tela e câmera ao Discord no Brasil: só a conexão de controle dele sai por outro país, pelo Tor.
O resto do Discord passa direto, e nenhum outro programa usa esta porta. Se o Tor cair, o Discord segue sem tela."""
import asyncio, base64, os, re, signal, ssl, struct, sys, time
from pathlib import Path

PORTA, TOR = 19060, 19061
CONTROLE = re.compile(r"gateway[a-z0-9-]*\.discord\.gg")
PAISES = "{us},{ca},{nl},{de},{se},{ch},{fi}"
PASTA = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "discord-screen"
CAMINHOS, MEDIDAS, PRAZO, VALE, ESPERA = 16, 3, 18, 1800, 40
pronto, contador, atual = None, 0, None


def diz(*partes):
    print(*partes, flush=True)


async def socks(usuario, host, porta, prazo=12):
    async def abre():
        r, w = await asyncio.open_connection("127.0.0.1", TOR)
        try:
            w.write(b"\x05\x01\x02")
            if await r.readexactly(2) != b"\x05\x02":
                raise OSError("o Tor recusou")
            u = usuario.encode()
            w.write(b"\x01" + bytes([len(u)]) + u + b"\x01x")
            await r.readexactly(2)
            h = host.encode()
            w.write(b"\x05\x01\x00\x03" + bytes([len(h)]) + h + struct.pack(">H", porta))
            cab = await r.readexactly(4)
            if cab[1]:
                raise OSError(f"o Tor não chegou em {host} ({cab[1]})")
            await r.readexactly({1: 4, 4: 16}.get(cab[3]) or (await r.readexactly(1))[0])
            await r.readexactly(2)
            return r, w
        except BaseException:
            w.close()
            raise
    return await asyncio.wait_for(abre(), prazo)


async def pergunta(usuario, host, pedido):
    r, w = await socks(usuario, host, 443)
    try:
        await asyncio.wait_for(w.start_tls(ssl.create_default_context(), server_hostname=host), 12)
        w.write(pedido.encode())
        return (await asyncio.wait_for(r.read(4096), 12)).decode("latin1")
    finally:
        w.close()


async def mede(usuario):
    tempos = []
    for _ in range(MEDIDAS):
        inicio = time.monotonic()
        await pergunta(usuario, "gateway.discord.gg", "GET /cdn-cgi/trace HTTP/1.1\r\nHost: gateway.discord.gg\r\nConnection: close\r\n\r\n")
        tempos.append(time.monotonic() - inicio)
    return sorted(tempos)[MEDIDAS // 2]


async def prova(usuario):
    resposta = await pergunta(usuario, "gateway.discord.gg", "GET /?v=10&encoding=json HTTP/1.1\r\nHost: gateway.discord.gg\r\nUpgrade: websocket\r\n"
                              f"Connection: Upgrade\r\nSec-WebSocket-Key: {base64.b64encode(os.urandom(16)).decode()}\r\nSec-WebSocket-Version: 13\r\n\r\n")
    if " 101 " not in resposta.split("\r\n")[0]:
        raise OSError("o Discord recusou esta saída: " + resposta.split("\r\n")[0])
    onde = re.search(r"^loc=(\w\w)", await pergunta(usuario, "cloudflare.com", "GET /cdn-cgi/trace HTTP/1.1\r\nHost: cloudflare.com\r\nConnection: close\r\n\r\n"), re.M)
    pais = onde[1] if onde else "?"
    if pais in ("BR", "?"):
        raise OSError(f"saída em {pais}")
    return await mede(usuario), pais, usuario


async def escolhe():
    global contador, atual
    while True:
        novos = [f"d{contador + i}" for i in range(CAMINHOS)]
        contador += CAMINHOS
        if atual:
            novos.append(atual[2])
        tarefas = [asyncio.create_task(prova(n)) for n in novos]
        prontas, lentas = await asyncio.wait(tarefas, timeout=PRAZO)
        for t in lentas:
            t.cancel()
        await asyncio.gather(*lentas, return_exceptions=True)
        feitos = [t.exception() or t.result() for t in prontas]
        bons = sorted(f for f in feitos if isinstance(f, tuple))
        if bons:
            atual = bons[0]
            pronto.set()
            diz(f"saída pronta: {atual[1]}, {atual[0]:.2f} s, a pior {bons[-1][0]:.2f} s ({len(bons)} de {len(novos)} serviram)")
            return
        diz("nenhuma saída serviu:", *{str(f) or type(f).__name__ for f in feitos})
        await asyncio.sleep(5)


async def mantem():
    while True:
        await escolhe()
        fim = time.monotonic() + VALE
        while pronto.is_set() and time.monotonic() < fim:
            await asyncio.sleep(1)


async def copia(r, w):
    try:
        while dados := await r.read(65536):
            w.write(dados)
            await w.drain()
    except OSError:
        pass
    finally:
        w.close()


async def sai(host, porta):
    if not CONTROLE.fullmatch(host):
        return await asyncio.open_connection(host, porta)
    for _ in range(2):
        try:
            await asyncio.wait_for(pronto.wait(), ESPERA)
            par = await socks(atual[2], host, porta)
            diz(f"controle do Discord por {atual[1]}")
            return par
        except (OSError, asyncio.TimeoutError, asyncio.IncompleteReadError) as e:
            diz("a saída falhou:", str(e) or type(e).__name__)
            pronto.clear()
    diz("sem saída de fora: o Discord conecta direto, sem tela")
    return await asyncio.open_connection(host, porta)


async def atende(r, w):
    try:
        await r.readexactly((await r.readexactly(2))[1])
        w.write(b"\x05\x00")
        _, comando, _, tipo = await r.readexactly(4)
        if comando != 1 or tipo not in (1, 3):
            w.write(b"\x05\x07\x00\x01" + bytes(6))
            return w.close()
        host = ".".join(map(str, await r.readexactly(4))) if tipo == 1 else (await r.readexactly((await r.readexactly(1))[0])).decode()
        porta = struct.unpack(">H", await r.readexactly(2))[0]
        try:
            r2, w2 = await sai(host, porta)
        except OSError:
            w.write(b"\x05\x04\x00\x01" + bytes(6))
            return w.close()
        w.write(b"\x05\x00\x00\x01" + bytes(6))
        await asyncio.gather(copia(r, w2), copia(r2, w))
    except (OSError, asyncio.IncompleteReadError):
        w.close()


async def main():
    global pronto
    pronto = asyncio.Event()
    PASTA.mkdir(parents=True, exist_ok=True)
    PASTA.chmod(0o700)
    servidor = await asyncio.start_server(atende, "127.0.0.1", PORTA)
    opcoes = {"SocksPort": f"127.0.0.1:{TOR} IsolateSOCKSAuth", "DataDirectory": str(PASTA / "tor"), "ClientOnly": "1", "ExitNodes": PAISES, "StrictNodes": "1",
              "MaxCircuitDirtiness": "86400", "LongLivedPorts": "443", "GeoIPFile": "/usr/share/tor/geoip", "GeoIPv6File": "/usr/share/tor/geoip6", "Log": "warn stdout"}
    tor = await asyncio.create_subprocess_exec("tor", "-f", "/dev/null", "--ignore-missing-torrc", *(x for k, v in opcoes.items() for x in ("--" + k, v)))
    asyncio.get_running_loop().add_signal_handler(signal.SIGTERM, tor.terminate)
    tarefa = asyncio.create_task(mantem())
    await asyncio.wait([tarefa, asyncio.create_task(tor.wait())], return_when=asyncio.FIRST_COMPLETED)
    servidor.close()
    sys.exit(1)


if __name__ == "__main__":
    asyncio.run(main())
