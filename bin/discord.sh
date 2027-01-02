#!/usr/bin/env bash
# Abre o Discord com tela e câmera liberadas: liga a saída só dele e, se ela não subir, abre normal.
PORTA=19060
systemctl --user start discord-screen.service 2>/dev/null
for _ in {1..30}; do
    if (exec 3<>"/dev/tcp/127.0.0.1/$PORTA") 2>/dev/null; then
        export ALL_PROXY="socks5h://127.0.0.1:$PORTA"
        break
    fi
    sleep 0.1
done
exec /usr/bin/discord "$@"
