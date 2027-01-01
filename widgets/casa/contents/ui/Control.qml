import QtQuick
import "common"

Item {
    id: root

    property bool open: false
    property var house: null
    property var spending: null
    property var monthData: null
    property string month: currentMonth()
    property string latestMonth: currentMonth()
    property var pending: ({})
    property string failure
    property bool idle: false
    property bool locked: false
    property bool reading: false
    property bool ready: false
    readonly property bool away: idle || locked
    readonly property string helper: "python3 -I -B " + quote(decodeURIComponent(String(Qt.resolvedUrl("../code/home.py")).replace(/^file:\/\//, "")))

    readonly property var lights: listOf("luzes")
    readonly property var cooling: listOf("ares")
    readonly property var others: listOf("outros")
    readonly property var situations: house ? house.situacoes ?? [] : []
    readonly property var lit: lights.concat(cooling, others).filter(b => b.estado === "ligado")
    readonly property string summary: {
        const count = lit.length;
        if (!count) {
            return "";
        }
        if (lit.every(b => b.grupo === "ares")) {
            return count + (count === 1 ? " ar" : " ares");
        }
        if (lit.every(b => b.grupo === "luzes")) {
            return count + (count === 1 ? " luz" : " luzes");
        }
        return count + (count === 1 ? " ligado" : " ligados");
    }

    function quote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'";
    }
    function currentMonth() {
        return Qt.formatDate(new Date(), "yyyy-MM");
    }
    function listOf(group) {
        const list = house ? house[group] ?? [] : [];
        return list.map(b => {
            const wanted = pending[b.id + "|" + b.codigo];
            return wanted === undefined ? b : Object.assign({}, b, { estado: wanted ? "ligado" : "desligado" });
        });
    }
    function parse(text) {
        try {
            return JSON.parse(text);
        } catch (error) {
            return { situacao: "erro", erro: "O ajudante da casa não respondeu. Confira se o Python está instalado.", ok: false };
        }
    }
    function valueOf(id) {
        const found = spending && spending.aparelhos ? spending.aparelhos.find(a => a.id === id) : null;
        return found ? found.curto : "";
    }

    function receive(state) {
        if (!house || !house.ordem || !state.ordem || state.ordem >= house.ordem) {
            house = state;
        }
    }
    function refresh() {
        if (reading) {
            return;
        }
        reading = true;
        shell.run(helper + " estado", out => {
            reading = false;
            receive(parse(out));
            refreshSpending();
        });
    }
    function refreshSpending() {
        const current = currentMonth();
        if (month === latestMonth) {
            month = current;
        }
        latestMonth = current;
        shell.run(helper + " gastos " + current, out => {
            spending = parse(out);
            if (month === current) {
                monthData = spending;
            }
        });
    }
    function showMonth(wanted) {
        month = wanted;
        monthData = wanted === currentMonth() ? spending : null;
        shell.run(helper + " gastos " + quote(wanted), out => {
            const result = parse(out);
            if (month === wanted) {
                monthData = result;
            }
        });
    }
    function stepMonth(step) {
        const parts = month.split("-");
        showMonth(Qt.formatDate(new Date(Number(parts[0]), Number(parts[1]) - 1 + step, 1), "yyyy-MM"));
    }

    function change(button, on) {
        const key = button.id + "|" + button.codigo;
        const busy = pending[key] !== undefined;
        failure = "";
        pending = Object.assign({}, pending, { [key]: on });
        if (!busy) {
            send(button, key, on);
        }
    }
    function send(button, key, on) {
        shell.run(helper + (on ? " ligar " : " desligar ") + quote(button.id) + " " + quote(button.codigo), out => {
            const result = parse(out);
            if (result.estado) {
                receive(result.estado);
            }
            if (result.ok && pending[key] !== on) {
                send(button, key, pending[key]);
                return;
            }
            const left = Object.assign({}, pending);
            delete left[key];
            pending = left;
            if (!result.ok) {
                failure = button.nome + ": " + (result.erro || "não deu para mudar.");
                forget.restart();
            }
        });
    }

    function watchIdle() {
        shell.run(helper + " espera ocioso", out => {
            if (out.trim() === "ocioso") {
                idle = true;
                waitBack();
            } else {
                retryIdle.restart();
            }
        });
    }
    function waitBack() {
        shell.run(helper + " espera volta", out => {
            if (out.trim() !== "ativo") {
                idle = false;
                locked = false;
                retryIdle.restart();
                return;
            }
            checkLock(still => {
                if (still) {
                    waitBack();
                    return;
                }
                const wasIdle = idle;
                idle = false;
                locked = false;
                refresh();
                if (wasIdle) {
                    watchIdle();
                }
            });
        });
    }
    function checkLock(done) {
        shell.run("qdbus6 org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver.GetActive 2>/dev/null", out => done(out.trim() === "true"));
    }
    function tick() {
        if (open) {
            refresh();
            return;
        }
        checkLock(active => {
            if (active && !locked) {
                locked = true;
                waitBack();
                return;
            }
            refresh();
        });
    }

    onOpenChanged: {
        if (open) {
            if (ready) {
                refresh();
            }
        } else {
            failure = "";
        }
    }
    Component.onCompleted: {
        ready = true;
        refresh();
        watchIdle();
    }

    Shell { id: shell }
    Timer {
        id: poll
        interval: root.open ? 15000 : root.away ? 600000 : 60000
        repeat: true
        running: true
        onTriggered: root.tick()
    }
    Timer {
        id: forget
        interval: 9000
        onTriggered: root.failure = ""
    }
    Timer {
        id: retryIdle
        interval: 600000
        onTriggered: root.watchIdle()
    }
}
