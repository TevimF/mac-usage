# System Monitor

Monitor de CPU, GPU, RAM, swap, disco, rede, bateria e processos para macOS, Windows e Linux. A versão nativa do Mac mantém o nome **Mac usage**.

## Manter o computador ativo

A xícara começa cheia e esvazia conforme o tempo passa. Sem limite de tempo, fica cheia até você desligar. No Mac, a barra mostra o progresso em etapas. O vapor fixo identifica o modo sem limite. A faixa mínima de café indica que a sessão ainda está ativa. Para ver o tempo exato e a hora de término, abra o painel.

![Sessão de quatro horas com a xícara perdendo um quarto do café por hora](Docs/coffee-progress.png)

| O que fazer | Como usar |
| --- | --- |
| Prorrogar uma reunião | Clique em **+15 min** durante uma sessão com prazo. Cada clique acrescenta 15 minutos sem alterar o padrão. |
| Encerrar em um horário | No Mac, abra **Iniciar** ou **Alterar** e escolha **Até um horário…**. No Windows e Linux, clique em **Até…**. Confira se aparece “amanhã” antes de confirmar. |
| Deixar um download rodando com a tela apagada | Ative **Permitir apagar a tela**. O computador continua ativo e a tela pode apagar por inatividade. |
| Economizar bateria | Em **Proteção da bateria**, escolha **Fora da tomada** ou um limite de 10%, 20% ou 30%. A sessão termina ao atingir a condição e não reinicia sozinha. |

No Mac, clique no ícone de controles ao lado do interruptor para ajustar a tela e a bateria. No Windows e Linux, use os controles abaixo da xícara. A proteção vem desligada, aparece apenas quando o sistema informa a carga e só atua fora da tomada. A verificação acompanha as leituras do monitor, normalmente a cada 1 a 5 segundos.

[Ideias de recursos por prioridade](Docs/recursos.md)

## Windows e Linux · em desenvolvimento

A versão em [Desktop](Desktop) usa Qt, psutil e wakepy. O painel abre ao iniciar. O ícone na bandeja mostra o percentual de CPU e fica vermelho acima de 90% por 10 segundos. Clique para abrir ou ocultar o painel. Sem bandeja, fechar a janela encerra o app.

O uso da GPU aparece quando o Windows fornece contadores de GPU ou o Linux expõe a utilização pelo driver (DRM ou NVIDIA). No Windows, a porcentagem corresponde ao mecanismo mais ocupado.

O painel salva o intervalo de atualização e a ordenação por CPU ou RAM. Com a janela oculta, atualiza a cada 5 segundos e suspende a coleta de processos. O idioma segue o sistema (português ou inglês).

A temperatura depende de sensores compatíveis no Linux. No Windows esse campo fica sem leitura. Manter a tela ativa depende do suporte da sessão gráfica. Os estilos da barra, a organização das seções e o início automático pelos ajustes continuam exclusivos do Mac.

### Windows 10 ou 11 (PowerShell)

Com Python 3.12 de 64 bits instalado, execute na raiz do repositório.

```powershell
cd Desktop
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe main.py
```

### Linux (Debian 12 ou Ubuntu 22.04+)

Use uma sessão gráfica e Python 3.10 a 3.12.

```bash
sudo apt install python3-venv libegl1 libgl1 libxkbcommon-x11-0 libxcb-cursor0 libxcb-icccm4 libxcb-keysyms1 libxcb-shape0 libdbus-1-3
cd Desktop
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python main.py
```

### Testes e executáveis

O [GitHub Actions](.github/workflows/desktop.yml) testa e empacota em Windows e Linux x64. Em **Actions → System Monitor**, abra uma execução concluída e baixe o pacote do seu sistema. Extraia tudo e mantenha a pasta `_internal` junto de `SystemMonitor.exe` ou `SystemMonitor`. No Linux, descompacte também o arquivo `.tar.gz`.

Para gerar localmente, execute em `Desktop` com o ambiente virtual ativo. No Debian, instale também `binutils` e `libpython3.11`.

```bash
python -m unittest -v
python -m pip install pyinstaller
python -m PyInstaller --windowed --name SystemMonitor main.py
```

## macOS · Mac usage

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/panel-dark.png">
    <img src="Docs/panel-light.png" width="320" alt="Painel com gráfico de CPU, memória, disco, rede e processos que mais consomem recursos">
  </picture>
  <br>
  <sub>Painel do app com dados de exemplo.</sub>
</p>

### Compilar o app para Mac

Com macOS 14 ou posterior e Swift 5.9 ou posterior, execute na raiz do repositório.

```bash
./Scripts/build_app.sh
open "Mac usage.app"
```

O script compila em modo Release, monta o aplicativo e assina o pacote localmente. Procure as métricas na barra de menus. O app não aparece no Dock.

### Primeiros cliques

| O que você quer fazer | Como fazer |
| --- | --- |
| Descobrir por que o Mac ficou lento | Clique nas métricas e ordene **Maiores consumos** por CPU ou RAM. |
| Manter a tela acesa | Clique na xícara. Clique de novo para encerrar antes do prazo. |
| Escolher a duração | Clique com o botão direito na xícara. Escolha 15 min, 30 min, 1 h, 2 h, 4 h ou **Até desativar**. |
| Acompanhar a sessão | Passe o ponteiro sobre a xícara ou abra o painel para ver o tempo restante. |
| Escolher o que aparece na barra | Abra **Ajustes** e selecione uma ou duas métricas, a ordem, as cores e o estilo do ícone. |

O clique simples na xícara usa a duração definida em **Ajustes → Geral** (inicialmente 30 minutos). Escolher uma duração no painel ou no menu da xícara inicia a contagem imediatamente, a partir daquele momento. Isso vale só para essa sessão. Ao sair do app, o Mac volta a seguir os ajustes de energia do sistema.

## Como ler o painel

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/menu-bar-dark.png">
    <img src="Docs/menu-bar-light.png" width="460" alt="Estilos de exibição na barra de menus, com números, minigráficos e cápsulas">
  </picture>
</p>

- **CPU e aplicativos** — a CPU total e cada aplicativo usam a mesma escala. Em um Mac de dez núcleos, ocupar um núcleo inteiro representa 10%. Os processos do mesmo pacote são somados antes da ordenação. Leituras de pelo menos 90% de CPU por 10 segundos ou mais ativam o alerta de sobrecarga.
- **GPU** — o painel usa a leitura do acelerador quando o driver do Mac a fornece. Nos Ajustes, você também pode colocar a GPU na barra.
- **Memória e swap** — a estimativa soma a memória dos apps, a reservada pelo sistema e a comprimida. O swap mostra o uso e o espaço alocado. O tamanho do swap pode variar.
- **Disco e rede** — o espaço livre considera o contêiner APFS compartilhado. A rede conta o tráfego nas interfaces físicas, sem somar novamente o túnel de VPN.
- **Temperatura e bateria** — o estado térmico indica a pressão térmica informada pelo macOS. Em Macs com sensores HID compatíveis, o painel também mostra a temperatura mais alta da CPU. Em Macs com bateria, confira a carga e a autonomia estimada.

### Consumo em segundo plano

Com o painel aberto, o intervalo entre leituras pode ser de 1, 2 ou 5 segundos. Ao fechar o painel, o app passa a atualizar as métricas a cada 5 segundos e interrompe a coleta por processo. A xícara aproveita as leituras existentes. São no máximo seis mudanças intermediárias de nível em uma sessão de duração fixa, sem animação contínua. O monitor usa APIs do macOS, como Mach, IOKit e libproc.

Manter a tela acesa pode consumir mais bateria. Se estiver longe da tomada, escolha uma duração que termine junto com a apresentação.

### Desenvolvimento

Para executar sem empacotar e rodar os testes, use os comandos abaixo na raiz do repositório.

```bash
swift build && .build/debug/SystemMonitor
# Depois de sair do app
swift test
```

Para gerar novamente as imagens com dados de exemplo, execute `README_ASSETS_DIR=Docs swift test --filter ReadmeAssetTests`. Esse comando grava arquivos em `Docs/`.

O código fica em [Sources/SystemMonitor](Sources/SystemMonitor). Consulte [Metrics](Sources/SystemMonitor/Metrics) para as leituras, [MenuBar](Sources/SystemMonitor/MenuBar) para os ícones e [Panel](Sources/SystemMonitor/Panel) para a interface.

Desenvolvido por **[The Lobby](https://thelobby.com.br)** / **Estevão Fonseca**. Distribuído sob [GPLv3](LICENSE).
