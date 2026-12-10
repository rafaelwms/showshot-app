# Imagens das lojas (Mac App Store e Microsoft Store)

Geradas a partir do próprio app (build de **debug**), sem dados reais:

1. `backdrops.py` desenha as telas de exemplo (painel, notas, folheto com QR; PT/EN). `qr.dart`
   (rodar com `dart run`, saída em `/tmp/store/qr.txt`) gera a matriz do QR com o zxing2.
2. O app de debug abre cada imagem (`openimage`) e o comando `uishot <png> 2 <w> <h>` renderiza a
   interface num tamanho virtual (não depende do tamanho da janela nem de permissão de captura).
   `scenes_mac.sh` / `scenes_win2.sh` fazem isso por SSH (caminhos de usuário e hosts são os do
   laboratório; ajuste).
3. `compose.py mac|ms` monta o fundo, título e a captura (`PLAT=win` usa as capturas do Windows).

Cuidados: o Home mostra as capturas recentes reais — só a coluna dos modos é usada. O app de debug
compartilha as preferências do app real: troque o idioma de volta para `system` ao terminar. No
Windows ARM64 o app de debug cai ao trocar o idioma (`cnativeapi.dll`); o script grava a
preferência direto no arquivo (`setlang.ps1`).
