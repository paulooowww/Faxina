# Instalar o Faxina pelo Windows 11 (iPhone com iOS 17+)

## 1. Gerar o app no GitHub
1. Crie uma conta em github.com e um repositório novo.
2. Extraia o zip. Em "Add file > Upload files", envie os 7 arquivos .swift e o project.yml (soltos, na raiz).
3. Em "Add file > Create new file", no nome digite `.github/workflows/build.yml`, cole o conteúdo do build.yml e salve.
4. Abra a aba Actions, espere "Compilar IPA" ficar verde, abra a execução e baixe "Faxina-ipa".
5. Extraia o download para obter o Faxina.ipa.

## 2. Instalar no iPhone
1. Instale o iTunes (versão do site da Apple, não a da Microsoft Store) e o Sideloadly (sideloadly.io).
2. Conecte o iPhone por cabo e toque em "Confiar".
3. No Sideloadly, arraste o Faxina.ipa, informe seu Apple ID e clique em Start.
4. No iPhone: Ajustes > Privacidade e Segurança > Modo de Desenvolvedor (ligue).
5. Ajustes > Geral > VPN e Gerenciamento de Dispositivo: confie no seu Apple ID.

Com Apple ID gratuito, o app vale por 7 dias: depois, repita o passo 3.
