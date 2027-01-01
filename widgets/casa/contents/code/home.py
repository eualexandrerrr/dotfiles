#!/usr/bin/env python3
import calendar
import datetime as dt
import fcntl
import json
import os
import re
import socket
import struct
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from pathlib import Path

SERVIDORES = {
    "AY": "https://openapi.tuyacn.com", "AZ": "https://openapi.tuyaus.com", "EU": "https://openapi.tuyaeu.com",
    "IN": "https://openapi.tuyain.com", "UE": "https://openapi-ueaz.tuyaus.com", "WE": "https://openapi-weaz.tuyaeu.com",
    "SG": "https://openapi-sg.iotbing.com",
}
FORMATO = re.compile(r"sk-([A-Z]{2})[!-~]{8,}")
SEM_COMANDO = {"ms", "mk", "bxx", "gyms", "hotelms", "ms_category", "videolock", "photolock", "mal", "sgbj", "sos", "ywbj", "rqbj", "wnykq"}
FECHADURAS = {"ms", "mk", "videolock", "photolock", "ms_category", "gyms", "hotelms"}
PRINCIPAIS = ["switch_led", "led_switch", "switch", "switch_power", "switch_go"]
NUMERADA = re.compile(r"switch_([0-9]+)")
CATEGORIAS_DE_LUZ = {"dj", "dd", "xdd", "fwd", "dc", "tgq"}
FALA_EM_LUZ = re.compile(r"(?<![^\W\d_])(l[âa]mpadas?|luz|luzes|lumin[áa]rias?)(?![^\W\d_])", re.I)
COMECA_COM_AR = re.compile(r"^ar(?![^\W_])", re.I)
SOBRA_NO_COMECO = [re.compile(p, re.I) for p in (
    r"^(l[âa]mpada|luz)\s+(da|do|de)(?![^\W\d_])",
    r"^ar[\s-]+condicionado(?![^\W\d_])(\s+(da|do|de)(?![^\W\d_]))?",
    r"^ar\s+(da|do|de)(?![^\W\d_])",
    r"^tomada\s+(da|do|de)(?![^\W\d_])",
)]
ORDEM = ["luzes", "ares", "outros"]
MESES = ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"]
TARIFA_PADRAO = 1.07
VALE_CASAS = 3600
VALE_LISTA = 1800
LIMITES = ("429", "1110", "1111", "1113", "1199")
FIRMA_COMANDO = 8
LEITURA_BOA = 600

NAO_EXISTE = "Esse aparelho não está mais na conta."
ESTRANHA = "A Tuya respondeu de um jeito que não deu para entender."
SO_ESTADO = "Esse aparelho só mostra o estado."
MUITAS = "Muitas consultas à Tuya. Espere um pouco e tente de novo."


class Falha(Exception):
    def __init__(self, mensagem, situacao="erro", codigo="", pausa=0):
        super().__init__(mensagem)
        self.situacao, self.codigo, self.pausa = situacao, codigo, pausa


class SemRedirecionar(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k):
        return None


ABRIDOR = urllib.request.build_opener(SemRedirecionar, urllib.request.ProxyHandler({}))
ABRIDOR_REDE = urllib.request.build_opener(SemRedirecionar)


def pasta_cache():
    pasta = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "casa"
    pasta.mkdir(parents=True, exist_ok=True, mode=0o700)
    return pasta


def ler_json(nome, padrao=None):
    try:
        return json.loads((pasta_cache() / nome).read_text())
    except (OSError, ValueError):
        return {} if padrao is None else padrao


def gravar_json(nome, dado):
    destino = pasta_cache() / nome
    novo = destino.with_name(f"{destino.name}.{os.getpid()}.{threading.get_ident()}.novo")
    with os.fdopen(os.open(novo, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        json.dump(dado, f, ensure_ascii=False)
    os.replace(novo, destino)


@contextmanager
def trava():
    with os.fdopen(os.open(pasta_cache() / "trava", os.O_WRONLY | os.O_CREAT, 0o600), "w") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        yield


def segredo(nome):
    try:
        return (Path.home() / "Claude/.secrets" / nome).read_text().strip()
    except (OSError, UnicodeError):
        return ""


def endereco_falso(variavel):
    valor = os.environ.get(variavel)
    if not valor:
        return None
    u = urllib.parse.urlsplit(valor)
    if u.scheme not in ("http", "https") or u.hostname != "127.0.0.1" or u.username:
        raise Falha(f"{variavel} só aceita 127.0.0.1.")
    return valor.rstrip("/")


def pausado():
    ate = ler_json("pausa.json").get("ate", 0)
    return max(0, ate - time.time())


def pausar(segundos):
    if segundos > pausado():
        gravar_json("pausa.json", {"ate": time.time() + segundos})


class Tuya:
    def __init__(self):
        chave = segredo("tuya.txt")
        if not chave:
            raise Falha("Não achei a chave da Tuya neste computador.", "nao_conectado")
        falso = endereco_falso("CASA_TUYA_URL")
        achado = FORMATO.fullmatch(chave)
        base = falso or (achado and SERVIDORES.get(achado[1]))
        if not base or not achado:
            raise Falha("A chave guardada não parece uma chave da Tuya. Ela começa com sk-.", "chave_recusada")
        self._chave, self._base = chave, base
        self._abridor = ABRIDOR if falso else ABRIDOR_REDE

    def pedir(self, caminho, corpo=None):
        if corpo is None and pausado():
            raise Falha(MUITAS, "pausa")
        tentativas = 0
        while True:
            pedido = urllib.request.Request(
                f"{self._base}/v1.0/end-user/{caminho}",
                data=None if corpo is None else json.dumps(corpo).encode(),
                headers={"Authorization": "Bearer " + self._chave, **({"Content-Type": "application/json"} if corpo is not None else {})},
            )
            try:
                with self._abridor.open(pedido, timeout=8) as r:
                    status, texto, espera = r.status, r.read(), r.headers.get("Retry-After")
            except urllib.error.HTTPError as e:
                status, texto, espera = e.code, e.read(), e.headers.get("Retry-After")
            except TimeoutError:
                raise Falha("A Tuya demorou a responder. Tente de novo.", "sem_internet") from None
            except (urllib.error.URLError, OSError, ValueError) as e:
                if isinstance(getattr(e, "reason", None), TimeoutError):
                    raise Falha("A Tuya demorou a responder. Tente de novo.", "sem_internet") from None
                raise Falha("Sem internet. Confira a conexão e tente de novo.", "sem_internet") from None
            if corpo is None and status >= 500 and tentativas < 1:
                tentativas += 1
                time.sleep(0.5)
                continue
            try:
                return self._ler(status, texto, espera, caminho)
            except Falha as e:
                if corpo is None or e.codigo not in LIMITES[1:] or tentativas >= 2:
                    raise
                tentativas += 1
                time.sleep(0.7 * tentativas)

    def _ler(self, status, texto, espera, caminho=""):
        if 300 <= status < 400:
            raise Falha("A Tuya mandou para outro endereço e a consulta parou aí.")
        try:
            resposta = json.loads(texto)
            assert isinstance(resposta, dict)
        except (ValueError, AssertionError):
            resposta = {}
        if status < 400 and resposta.get("success") is True:
            return resposta.get("result")
        codigo = re.sub(r"[^0-9]", "", str(resposta.get("code", "")))[:12]
        aviso = str(resposta.get("msg", "")).lower()
        cota = codigo in ("28841004", "28841002") or "quota" in aviso
        if codigo in LIMITES[1:] or not cota and ("frequen" in aviso or "too many" in aviso):
            if caminho.endswith("/detail"):
                pausar(120)
            raise Falha(MUITAS, "pausa", codigo or LIMITES[-1])
        if status == 429 or codigo == "429" or cota:
            try:
                segundos = max(1, int(str(espera).strip()))
            except ValueError:
                segundos = 3600 if cota else 60
            pausar(segundos)
            raise Falha(MUITAS, "pausa", codigo)
        if status in (401, 403) or codigo in ("1010", "10010"):
            raise Falha("Chave recusada ou vencida. Crie outra em tuya.ai.", "chave_recusada", codigo)
        if codigo == "40000901":
            raise Falha(NAO_EXISTE, codigo=codigo)
        if codigo == "40000903":
            raise Falha("A Tuya não descreve esse aparelho.", codigo=codigo)
        if codigo == "10011":
            raise Falha("Falta telefone ou e-mail na sua conta. Cadastre no app Smart Life.", codigo=codigo)
        if status >= 500 or codigo == "500":
            raise Falha("A Tuya está com problema agora. Tente de novo em instantes.", codigo=codigo)
        raise Falha(f"A Tuya recusou o pedido (código {codigo})." if codigo else ESTRANHA, codigo=codigo)

    def lista(self, caminho, campo):
        r = self.pedir(caminho)
        itens = r.get(campo) if isinstance(r, dict) else None
        if not isinstance(itens, list):
            raise Falha(ESTRANHA)
        return [i for i in itens if isinstance(i, dict)]

    def modelo(self, ident):
        r = self.pedir(f"devices/{parte(ident)}/model")
        try:
            servicos = json.loads(r["model"])["services"]
            return [
                {"codigo": str(p.get("code", "")), "tipo": str((p.get("typeSpec") or {}).get("type", "")), "escreve": "w" in str(p.get("accessMode", ""))}
                for s in servicos for p in s.get("properties", [])
            ]
        except (KeyError, TypeError, ValueError, AttributeError):
            raise Falha(ESTRANHA) from None

    def detalhe(self, ident):
        r = self.pedir(f"devices/{parte(ident)}/detail")
        if not isinstance(r, dict):
            raise Falha(NAO_EXISTE, codigo="40000901")
        valores = r.get("properties") if isinstance(r.get("properties"), dict) else {}
        return {"conectado": r.get("online") is True, "valores": {k: v for k, v in valores.items() if isinstance(v, bool)}}

    def comandar(self, ident, categoria, valores):
        if not valores or not all(pode_comandar(categoria, c) for c in valores):
            raise Falha(SO_ESTADO)
        self.pedir(f"devices/{parte(ident)}/shadow/properties/issue", {"properties": json.dumps(valores)})


def parte(ident):
    return urllib.parse.quote(str(ident), safe="")


def tem_comando(categoria):
    return categoria not in SEM_COMANDO and not categoria.startswith("jtms")


def pode_comandar(categoria, codigo):
    return tem_comando(categoria) and (codigo in PRINCIPAIS or NUMERADA.fullmatch(codigo) is not None)


def tomadas_de(categoria, modelo):
    if not tem_comando(categoria):
        return []
    ligaveis = [p["codigo"] for p in modelo if p["tipo"] == "bool" and p["escreve"]]
    numeradas = sorted(((c, int(m[1])) for c in ligaveis if (m := NUMERADA.fullmatch(c))), key=lambda x: x[1])
    if len(numeradas) > 1:
        peca = "tomada" if categoria in ("cz", "pc") else "tecla"
        return [{"codigo": c, "nome": f"{peca} {n}"} for c, n in numeradas]
    unica = next((c for c in PRINCIPAIS if c in ligaveis), numeradas[0][0] if numeradas else None)
    return [{"codigo": unica, "nome": ""}] if unica else []


def grupo(a):
    categoria = a["categoria"]
    if not a.get("tomadas") or categoria == "sd" or not tem_comando(categoria):
        return None
    if categoria in CATEGORIAS_DE_LUZ or categoria == "kg" and FALA_EM_LUZ.search(a["nome"]):
        return "luzes"
    if categoria in ("kt", "qt") or categoria in ("cz", "dlq") and COMECA_COM_AR.search(a["nome"].strip()):
        return "ares"
    return "outros"


def nome_curto(nome, comodo):
    inteiro = nome.strip()
    achado = next((m for r in SOBRA_NO_COMECO if (m := r.search(inteiro))), None)
    if not achado:
        return inteiro
    resto = inteiro[achado.end():].strip()
    if all(c.isdigit() or c.isspace() for c in resto):
        return comodo or inteiro
    return resto[0].upper() + resto[1:]


def visiveis(aparelhos):
    return [a for a in aparelhos if a.get("comodo") or a.get("conectado")]


def botoes(aparelhos):
    todos = []
    for a in visiveis(aparelhos):
        g = grupo(a)
        if not g:
            continue
        for t in a["tomadas"]:
            curto = nome_curto(a["nome"], a.get("comodo", ""))
            ligada = t.get("ligada")
            todos.append({
                "id": a["id"], "codigo": t["codigo"], "grupo": g, "categoria": a["categoria"], "comodo": a.get("comodo", ""),
                "nome": f"{curto}, {t['nome']}" if t["nome"] else curto,
                "estado": "sem_conexao" if not a.get("conectado") else "ligado" if ligada else "desligado" if ligada is False else "sem_dado",
            })
    vezes = {}
    for b in todos:
        chave = (b["grupo"], b["nome"].lower())
        vezes[chave] = vezes.get(chave, 0) + 1
    for b in todos:
        repetido = vezes.get((b["grupo"], b["nome"].lower()), 0) > 1
        if repetido and b["comodo"] and b["comodo"].lower() != b["nome"].lower():
            b["novo_nome"] = f"{b['nome']} · {b['comodo']}"
    for b in todos:
        b["nome"] = b.pop("novo_nome", b["nome"])
    todos.sort(key=lambda b: (ORDEM.index(b["grupo"]), b["grupo"] == "ares" and not b["nome"].lower().startswith("sala")))
    return todos


def situacao_de(a, nome, robo):
    masculino = nome.split(" ")[0].lower() in ("robô", "robo", "aspirador", "portão", "portao")
    texto = f"{nome} {'conectado' if masculino else 'conectada'}" if a["conectado"] else f"{nome} sem conexão"
    return {"id": a["id"], "robo": robo, "nome": nome, "conectado": a["conectado"], "texto": texto}


def situacoes(aparelhos):
    vistos = visiveis(aparelhos)
    portas = [a for a in vistos if a["categoria"] in FECHADURAS or a["categoria"].startswith("jtms")]
    return [situacao_de(a, "Porta" if len(portas) == 1 else a["nome"], False) for a in portas] + [
        situacao_de(a, a["nome"], True) for a in vistos if a["categoria"] == "sd"
    ]


def resumo(cache, situacao="ok", erro=""):
    aparelhos = cache.get("aparelhos", [])
    todos = botoes(aparelhos)
    ligados = [b for b in todos if b["estado"] == "ligado"]
    return {
        "situacao": situacao, "erro": erro, "em": cache.get("lido", 0), "lido": bool(cache.get("lido")),
        "ordem": time.time_ns() // 1000,
        **{g: [b for b in todos if b["grupo"] == g] for g in ORDEM},
        "situacoes": situacoes(aparelhos),
        "ligados": [{"nome": b["nome"], "grupo": b["grupo"]} for b in ligados],
    }


def aplicar_comandos(cache):
    agora = time.time()
    cache["comandos"] = {k: v for k, v in cache.get("comandos", {}).items() if v["ate"] > agora}
    for a in cache.get("aparelhos", []):
        for t in a.get("tomadas") or []:
            ordem = cache["comandos"].get(f"{a['id']}|{t['codigo']}")
            if ordem:
                t["ligada"] = ordem["valor"]


def listar_casa(tuya, cache):
    agora = time.time()
    casas = cache.get("casas")
    if not casas or agora - cache.get("casas_em", 0) >= VALE_CASAS:
        casas = [
            {"id": str(c.get("home_id", "")), "comodos": {str(r.get("room_id")): str(r.get("name", "")) for r in tuya.lista(f"homes/{parte(c.get('home_id', ''))}/rooms", "rooms")}}
            for c in tuya.lista("homes/all", "homes")
        ]
        cache["casas"], cache["casas_em"] = casas, agora
    cache["lista"] = [
        {
            "id": str(a.get("device_id", "")), "nome": str(a.get("name", "")), "categoria": str(a.get("category", "")),
            "conectado": a.get("online") is True, "comodo": casa["comodos"].get(str(a.get("room_id", "")), ""),
        }
        for casa in casas for a in tuya.lista(f"homes/{parte(casa['id'])}/devices", "devices")
    ]


def ler_casa(tuya, cache):
    agora = time.time()
    fresca = False
    if not cache.get("lista") or agora - cache.get("lista_em", 0) >= VALE_LISTA:
        try:
            listar_casa(tuya, cache)
            fresca = True
        except Falha as e:
            if e.codigo not in LIMITES or not cache.get("lista"):
                raise
        cache["lista_em"] = agora
    modelos = ler_json("modelos.json")
    for a in cache["lista"]:
        if a["id"] not in modelos:
            if not tem_comando(a["categoria"]):
                modelos[a["id"]] = []
                continue
            try:
                modelos[a["id"]] = tomadas_de(a["categoria"], tuya.modelo(a["id"]))
            except Falha as e:
                if e.codigo not in ("40000903", "40000901"):
                    gravar_json("modelos.json", modelos)
                    raise
                modelos[a["id"]] = []
    gravar_json("modelos.json", modelos)
    antes = {a["id"]: a for a in cache.get("aparelhos", [])}
    com_detalhe = [a for a in cache["lista"] if not fresca or a["conectado"] and modelos.get(a["id"])]
    with ThreadPoolExecutor(3) as fila:
        def um(a):
            try:
                return a["id"], tuya.detalhe(a["id"])
            except Falha as e:
                if e.codigo != "40000901":
                    raise
                return a["id"], {"conectado": False, "valores": {}}
        detalhes = dict(fila.map(um, com_detalhe))
    aparelhos = []
    for a in cache["lista"]:
        d = detalhes.get(a["id"])
        velhas = {t["codigo"]: t.get("ligada") for t in antes.get(a["id"], {}).get("tomadas", [])}
        aparelhos.append({
            **a, "conectado": d["conectado"] if d else a["conectado"],
            "tomadas": [{**t, "ligada": (d["valores"] if d else {}).get(t["codigo"], velhas.get(t["codigo"]))} for t in modelos.get(a["id"], [])],
        })
    cache["aparelhos"], cache["lido"] = aparelhos, int(agora * 1000)


def resumo_em_pausa(cache):
    if time.time() * 1000 - cache.get("lido", 0) < LEITURA_BOA * 1000:
        return resumo(cache)
    return resumo(cache, "pausa", MUITAS)


def estado():
    with trava():
        cache = ler_json("estado.json")
        try:
            tuya = Tuya()
            resta = pausado()
            if resta:
                aplicar_comandos(cache)
                return resumo_em_pausa(cache)
            if not cache.get("lido") or time.time() * 1000 - cache["lido"] >= 5000:
                ler_casa(tuya, cache)
            aplicar_comandos(cache)
            gravar_json("estado.json", cache)
            return resumo(cache)
        except Falha as e:
            if e.situacao in ("nao_conectado", "chave_recusada"):
                return resumo({}, e.situacao, str(e))
            aplicar_comandos(cache)
            return resumo_em_pausa(cache) if e.situacao == "pausa" else resumo(cache, e.situacao, str(e))


def comandar(ident, codigo, valor):
    with trava():
        cache = ler_json("estado.json")
        try:
            tuya = Tuya()
            if not any(a["id"] == ident for a in cache.get("aparelhos", [])):
                ler_casa(tuya, cache)
            alvo = next((b for b in botoes(cache["aparelhos"]) if b["id"] == ident and b["codigo"] == codigo), None)
            if not alvo:
                raise Falha(SO_ESTADO)
            if alvo["estado"] == "sem_conexao":
                raise Falha(f"{alvo['nome']} está sem conexão.")
            tuya.comandar(ident, alvo["categoria"], {codigo: valor})
            cache.setdefault("comandos", {})[f"{ident}|{codigo}"] = {"valor": valor, "ate": time.time() + FIRMA_COMANDO}
            aplicar_comandos(cache)
            gravar_json("estado.json", cache)
            return {"ok": True, "erro": "", "estado": resumo(cache)}
        except Falha as e:
            return {"ok": False, "erro": str(e), "estado": resumo(cache, e.situacao if e.situacao != "erro" else "ok")}


def buscar_painel(mes):
    falso = endereco_falso("CASA_PAINEL_URL")
    try:
        config = json.loads(segredo("mylauncher-painel.json"))
        base, token = falso or str(config["url"]).rstrip("/"), str(config["tokenLeitura"])
    except (ValueError, KeyError, TypeError):
        raise Falha("Não achei o acesso ao painel neste computador.", "nao_conectado") from None
    if not falso and not base.startswith("https://"):
        raise Falha("O endereço do painel precisa ser https.", "nao_conectado")
    nome = f"gasto-{mes}.json"
    cache = ler_json(nome)
    atual = mes == dt.date.today().strftime("%Y-%m")
    vale = 60 if atual else 3600 if cache.get("dado") else 300
    if cache.get("base") == base and time.time() - cache.get("em", 0) < vale:
        return cache.get("dado"), ""
    try:
        pedido = urllib.request.Request(f"{base}/v1/casa/{mes}", headers={"Authorization": "Bearer " + token, "User-Agent": "casa-widget"})
        with (ABRIDOR if falso else ABRIDOR_REDE).open(pedido, timeout=8) as r:
            dado = json.loads(r.read())
        if not isinstance(dado, dict) or not isinstance(dado.get("aparelhos"), dict):
            raise ValueError
    except urllib.error.HTTPError as e:
        if e.code != 404:
            motivo = "O painel recusou a chave." if e.code in (401, 403) else "O painel está com problema agora."
            return cache.get("dado"), motivo
        dado = None
    except (urllib.error.URLError, OSError):
        return cache.get("dado"), "Sem internet para ler o gasto."
    except ValueError:
        return cache.get("dado"), "O painel respondeu de um jeito que não deu para entender."
    gravar_json(nome, {"base": base, "em": time.time(), "dado": dado})
    return dado, ""


def numero(valor, casas=1):
    return f"{valor:,.{casas}f}".replace(",", "#").replace(".", ",").replace("#", ".")


def reais(valor):
    return "R$ " + numero(valor, 2)


def reais_curto(valor):
    if valor < 0.005:
        return "R$ 0"
    if round(valor * 100) < 1000:
        return reais(valor)
    return "R$ " + numero(int(valor + 0.5), 0)


def energia(kwh):
    return numero(kwh, 2 if kwh < 1 else 1) + " kWh"


def tempo_ligado(ms):
    return f"{ms // 60000} min ligado" if ms < 3600000 else f"{int(ms / 3600000 + 0.5)} h ligado"


def padrao_de(a):
    return {"luzes": 9.0, "ares": 600.0}.get(grupo(a))


def valor_dia(entrada, dia):
    par = (entrada or {}).get("d", {}).get(dia)
    if isinstance(par, list) and par and isinstance(par[0], (int, float)):
        return float(par[0]), par[1] if len(par) > 1 and isinstance(par[1], (int, float)) else None
    return None, None


def somar_dias(dado, dia):
    achados = [k for e in (dado or {}).get("aparelhos", {}).values() if (k := valor_dia(e, dia)[0]) is not None]
    return sum(achados) if achados else None


def tarifa_de(dado):
    t = (dado or {}).get("tarifa")
    return float(t) if isinstance(t, (int, float)) and 0 < t <= 10 else TARIFA_PADRAO


def taxa_do_dia(dado, dia):
    faixas = (dado or {}).get("faixas")
    validas = [f for f in faixas if isinstance(f, list) and len(f) == 2 and isinstance(f[0], str) and isinstance(f[1], (int, float)) and 0 < f[1] <= 10] if isinstance(faixas, list) else []
    if not validas:
        return tarifa_de(dado)
    return float(next((v for desde, v in reversed(sorted(validas)) if desde <= dia), sorted(validas)[0][1]))


def reais_dos_dias(dado, entrada, dias):
    return sum(k * taxa_do_dia(dado, d) for d in dias if (k := valor_dia(entrada, d)[0]) is not None)


def reais_do_mes(dado):
    return sum(reais_dos_dias(dado, e, e.get("d", {})) for e in (dado or {}).get("aparelhos", {}).values())


def previsao(dado, anterior, hoje):
    ultimo = calendar.monthrange(hoje.year, hoje.month)[1]
    if hoje.day == ultimo:
        return None

    def fonte(dia):
        return dado if (dia.year, dia.month) == (hoje.year, hoje.month) else anterior

    def da_casa(dia):
        return somar_dias(fonte(dia), dia.isoformat())

    def taxa(dia):
        return taxa_do_dia(dado, dia.isoformat())

    semana = [k for i in range(1, 8) if (k := da_casa(hoje - dt.timedelta(days=i))) is not None]
    if len(semana) < 3:
        return None
    media = sum(semana) / len(semana)
    ate_ontem = sum((da_casa(hoje.replace(day=d)) or 0) * taxa(hoje.replace(day=d)) for d in range(1, hoje.day))
    adiante = sum(media * taxa(hoje.replace(day=d)) for d in range(hoje.day + 1, ultimo + 1))
    return ate_ontem + max(da_casa(hoje) or 0, media) * taxa(hoje) + adiante


def nome_na_lista(a, todos, nas_situacoes):
    dele = [b for b in todos if b["id"] == a["id"]]
    if len(dele) == 1:
        return dele[0]["nome"]
    return next((s["nome"] for s in nas_situacoes if s["id"] == a["id"]), a["nome"]) if not dele else a["nome"]


def artigo(nome):
    primeira = nome.split(" ")[0].lower()
    return "a" if primeira.endswith("a") or primeira == "suíte" else "o"


def montar_gastos(mes, dado, anterior, aparelhos, hoje, de_agora=None):
    ano, m = int(mes[:4]), int(mes[5:])
    dias = [dt.date(ano, m, d) for d in range(1, calendar.monthrange(ano, m)[1] + 1)]
    atual = (ano, m) == (hoje.year, hoje.month)
    passado = dt.date(ano, m, 1) < hoje.replace(day=1)
    tarifa = tarifa_de(de_agora or dado)
    todos = botoes(aparelhos)
    nas_situacoes = situacoes(aparelhos)
    posicao = {}
    for b in sorted(todos, key=lambda b: ("ares", "luzes", "outros").index(b["grupo"])):
        posicao.setdefault(b["id"], len(posicao))
    contas = (dado or {}).get("aparelhos", {})
    lista = []
    for a in visiveis(aparelhos):
        entrada = contas.get(a["id"])
        padrao = padrao_de(a)
        origem = (entrada or {}).get("o")
        if origem not in ("medido", "potencia", "estimado"):
            origem = "estimado" if padrao else "nenhuma"
        watts = (entrada or {}).get("w")
        watts = watts if isinstance(watts, (int, float)) else padrao
        if origem == "estimado" and not watts:
            origem = "nenhuma"
        pares = [valor_dia(entrada, d.isoformat()) for d in dias]
        kwhs = [p[0] for p in pares if p[0] is not None]
        tempos = [p[1] for p in pares if p[1] is not None]
        kwh = sum(kwhs) if kwhs else None
        ms = int(sum(tempos)) if tempos else None
        try:
            desde = dt.date.fromisoformat((entrada or {}).get("desde", ""))
        except (ValueError, TypeError):
            desde = None
        cobre = desde is not None and desde <= dias[0]
        inteiro = valor_dia(entrada, dias[0].isoformat())[0] is not None if origem == "medido" else cobre
        desde_no_mes = desde if origem in ("potencia", "estimado") and desde and (desde.year, desde.month) == (ano, m) and desde.day > 1 else None
        if origem == "medido" and not cobre:
            ms = None
        reais_ = None if kwh is None else reais_dos_dias(dado, entrada, [d.isoformat() for d in dias])
        gastou = reais_ is not None and reais_ >= 0.005
        destaque = ""
        if origem == "nenhuma":
            detalhe = "Não mede energia"
        else:
            if gastou:
                antes = [energia(kwh)] + ([tempo_ligado(ms)] if ms is not None else [])
            elif kwh is None:
                antes = ["Sem dado" if passado else "Sem dado ainda"]
            else:
                antes = [f"Contando desde {desde_no_mes:%d/%m}" if desde_no_mes else "Sem gasto"]
            if origem == "estimado":
                detalhe = " · ".join(antes) + " · "
                destaque = f"estimado, {numero(watts, 0)} W"
            else:
                detalhe = " · ".join(antes + ["medido" if origem == "medido" else "medido pela potência"])
        g = grupo(a)
        lista.append({
            "id": a["id"], "nome": nome_na_lista(a, todos, nas_situacoes), "grupo": g or "",
            "icone": {"ares": "snowflake", "luzes": "bulb"}.get(g) or ("robot" if a["categoria"] == "sd" else "door" if a["categoria"] in FECHADURAS or a["categoria"].startswith("jtms") else "plug"),
            "origem": origem, "kwh": kwh, "reais": reais_ or 0, "inteiro": inteiro, "detalhe": detalhe, "destaque": destaque,
            "valor": ("≈ " if origem == "estimado" else "") + reais(reais_) if gastou else "" if origem == "nenhuma" or kwh is None else "R$ 0",
            "curto": "" if origem == "nenhuma" or dado is None else reais_curto(reais_ or 0),
        })
    lista.sort(key=lambda g: (
        g["origem"] == "nenhuma", -round((g["kwh"] or 0) * 100), {"ares": 0, "luzes": 1}.get(g["grupo"], 2),
        g["grupo"] == "ares" and not g["nome"].lower().startswith("sala"), posicao.get(g["id"], 10**6), g["nome"].lower(),
    ))
    medem = [g for g in lista if g["origem"] != "nenhuma"]
    estimado = any(g["origem"] == "estimado" and (g["kwh"] or 0) > 0 for g in medem)
    aviso = ""
    com_dado = [g for g in medem if g["kwh"] is not None]
    if com_dado:
        if len(com_dado) < len(medem):
            quais, oque = com_dado, "dado deste mês"
        else:
            quais, oque = [g for g in medem if g["inteiro"]], "o mês inteiro"
        if len(quais) < len(medem):
            if not quais:
                aviso = "Nenhum aparelho tem " + oque
            elif len(quais) == 1:
                aviso = f"Só {artigo(quais[0]['nome'])} {quais[0]['nome']} tem {oque}"
            else:
                aviso = f"{len(quais)} de {len(medem)} aparelhos com {oque}"
    porDia = []
    for d in dias:
        kwh = somar_dias(dado, d.isoformat()) if d <= hoje else None
        nome_dia = f"{d.day} de {MESES[m - 1].lower()}"
        porDia.append({"dia": d.day, "kwh": kwh, "texto": f"{nome_dia} · sem dados" if kwh is None else f"{nome_dia} · {reais(kwh * taxa_do_dia(dado, d.isoformat()))} · {energia(kwh)}"})
    com = [d["dia"] for d in porDia if d["kwh"] is not None]
    de_hoje = somar_dias(dado, hoje.isoformat()) if atual else None
    prev = previsao(dado, anterior, hoje) if atual and dado else None
    mes_antes = 12 if m == 1 else m - 1
    total = sum(g["reais"] for g in medem)
    return {
        "mes": mes, "nomeMes": MESES[m - 1] + ("" if ano == hoje.year else f" de {ano}"), "atual": atual,
        "temDado": dado is not None and bool(contas), "total": ("≈ " if estimado and total >= 0.005 else "") + reais(total), "totalSimples": reais(total),
        "aviso": aviso, "hoje": "" if de_hoje is None else reais(de_hoje * taxa_do_dia(dado, hoje.isoformat())), "previsao": "" if prev is None else reais(prev),
        "nomeAnterior": MESES[mes_antes - 1], "anterior": reais(reais_do_mes(anterior)) if anterior else "",
        "dias": porDia, "ultimoDia": com[-1] if com else 0, "aparelhos": lista, "tarifa": f"Tarifa de hoje: {reais(tarifa)} por kWh. Muda sozinha pela ANEEL.",
    }


def gastos(mes):
    if not re.fullmatch(r"[0-9]{4}-(0[1-9]|1[0-2])", mes):
        return {"situacao": "erro", "erro": "Mês inválido."}
    ano, m = int(mes[:4]), int(mes[5:])
    antes = f"{ano - 1}-12" if m == 1 else f"{ano}-{m - 1:02d}"
    try:
        with trava():
            dado, erro = buscar_painel(mes)
            anterior, _ = buscar_painel(antes)
            agora = dt.date.today().strftime("%Y-%m")
            de_agora = dado if mes == agora else buscar_painel(agora)[0]
            aparelhos = ler_json("estado.json").get("aparelhos", [])
    except Falha as e:
        return {"situacao": e.situacao, "erro": str(e), "mes": mes}
    saida = montar_gastos(mes, dado, anterior, aparelhos, dt.date.today(), de_agora)
    saida["erro"] = erro
    saida["situacao"] = "ok" if saida["temDado"] else "erro" if erro else "sem_dado"
    return saida


def mensagem(sock, objeto, opcode, corpo=b""):
    sock.sendall(struct.pack("=II", objeto, (8 + len(corpo)) << 16 | opcode) + corpo)


def texto_wl(s):
    b = s.encode() + b"\0"
    return struct.pack("=I", len(b)) + b + b"\0" * (-len(b) % 4)


def eventos(sock):
    buffer = b""
    while True:
        while len(buffer) >= 8:
            objeto, palavra = struct.unpack_from("=II", buffer)
            tamanho = palavra >> 16
            if tamanho < 8 or len(buffer) < tamanho:
                break
            yield objeto, palavra & 0xFFFF, buffer[8:tamanho]
            buffer = buffer[tamanho:]
        parte_ = sock.recv(4096)
        if not parte_:
            raise OSError("fim")
        buffer += parte_


def esperar(o_que, segundos):
    nome = os.environ.get("WAYLAND_DISPLAY", "wayland-0")
    caminho = nome if nome.startswith("/") else os.path.join(os.environ["XDG_RUNTIME_DIR"], nome)
    with socket.socket(socket.AF_UNIX) as s:
        s.connect(caminho)
        registro, volta, assento, aviso, notificacao = 2, 3, 4, 5, 6
        mensagem(s, 1, 1, struct.pack("=I", registro))
        mensagem(s, 1, 0, struct.pack("=I", volta))
        achados = {}
        fila = eventos(s)
        for objeto, op, corpo in fila:
            if objeto == registro and op == 0:
                numero_, n = struct.unpack_from("=II", corpo)
                achados.setdefault(corpo[8:8 + n - 1].decode(), numero_)
            elif objeto == volta:
                break
        for interface, novo in (("wl_seat", assento), ("ext_idle_notifier_v1", aviso)):
            mensagem(s, registro, 0, struct.pack("=I", achados[interface]) + texto_wl(interface) + struct.pack("=II", 1, novo))
        espera_ms = int(segundos * 1000) if o_que == "ocioso" else 1000
        mensagem(s, aviso, 1, struct.pack("=III", notificacao, espera_ms, assento))
        for objeto, op, _ in fila:
            if objeto == notificacao and op == 0 and o_que == "ocioso":
                return "ocioso"
            if objeto == notificacao and op == 1 and o_que == "volta":
                return "ativo"
            if objeto == 1 and op == 0:
                raise OSError("protocolo")


def main(args):
    try:
        match args:
            case ["estado"]:
                saida = estado()
            case ["ligar" | "desligar" as acao, ident, codigo]:
                saida = comandar(ident, codigo, acao == "ligar")
            case ["gastos", mes]:
                saida = gastos(mes)
            case ["espera", "ocioso" | "volta" as o_que, *resto]:
                print(esperar(o_que, float(resto[0]) if resto else 300))
                return 0
            case _:
                print("uso: home.py estado | ligar ID CODIGO | desligar ID CODIGO | gastos AAAA-MM", file=sys.stderr)
                return 2
    except Falha as e:
        saida = {"situacao": e.situacao, "erro": str(e), "ok": False}
    except Exception as e:
        if args[:1] == ["espera"]:
            return 1
        saida = {"situacao": "erro", "erro": f"Não deu para consultar a casa ({type(e).__name__}).", "ok": False}
    print(json.dumps(saida, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
