# Mac usage

Confira o que está consumindo CPU e memória e mantenha a tela acesa durante uma apresentação. Tudo na barra de menus do Mac.

**macOS 14 ou posterior** · Swift, AppKit e SwiftUI · Português e inglês · [GPLv3](LICENSE)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/panel-dark.png">
    <img src="Docs/panel-light.png" width="320" alt="Painel com gráfico de CPU, memória, disco, rede e processos que mais consomem recursos">
  </picture>
  <br>
  <sub>Painel do app com dados de exemplo.</sub>
</p>

## Instalação

Com Git e Swift 5.9 ou posterior, execute no Terminal.

```bash
git clone https://github.com/TevimF/mac-usage.git
cd mac-usage
./Scripts/build_app.sh
open "Mac usage.app"
```

O script compila em modo Release, monta o aplicativo e assina o pacote localmente. Procure as métricas na barra de menus. O app não aparece no Dock.

## Primeiros cliques

| O que você quer fazer | Como fazer |
| --- | --- |
| Descobrir por que o Mac ficou lento | Clique nas métricas e ordene **Maiores consumos** por CPU ou RAM. |
| Manter a tela acesa | Clique na xícara. Clique de novo para encerrar antes do prazo. |
| Escolher a duração | Clique com o botão direito na xícara. Escolha 15 min, 30 min, 1 h, 2 h, 4 h ou **Até desativar**. |
| Acompanhar a sessão | Passe o ponteiro sobre a xícara ou abra o painel para ver o tempo restante. |
| Escolher o que aparece na barra | Abra **Ajustes** e selecione uma ou duas métricas, a ordem, as cores e o estilo do ícone. |

A duração inicial é de 30 minutos. Se você mudar a duração durante uma sessão, o app conta a partir do momento em que a sessão começou. Por exemplo, trocar de 30 minutos para 1 hora após 20 minutos deixa 40 minutos restantes. Se o novo prazo já passou, a sessão termina. Ao sair do app, a tela volta a seguir os ajustes de energia do macOS.

## Como ler o painel

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/menu-bar-dark.png">
    <img src="Docs/menu-bar-light.png" width="460" alt="Estilos de exibição na barra de menus, com números, minigráficos e cápsulas">
  </picture>
</p>

- **CPU e processos** — veja o histórico de uso e os maiores consumidores. Leituras de pelo menos 90% de CPU por 10 segundos ou mais ativam o alerta de sobrecarga.
- **Memória e swap** — acompanhe a RAM em uso e o espaço de swap alocado pelo sistema. O tamanho do swap pode variar.
- **Disco e rede** — confira o espaço livre, as taxas de leitura e gravação e o tráfego de entrada e saída.
- **Temperatura e bateria** — o estado térmico indica a pressão térmica informada pelo macOS. Não é uma medição em graus. Em Macs com bateria, confira a carga e a autonomia estimada.

## Consumo em segundo plano

Com o painel aberto, o intervalo entre leituras pode ser de 1, 2 ou 5 segundos. Ao fechar o painel, o app passa a atualizar as métricas a cada 5 segundos e interrompe a coleta por processo. O monitor usa APIs do macOS, como Mach, IOKit e libproc.

Manter a tela acesa pode consumir mais bateria. Se estiver longe da tomada, escolha uma duração que termine junto com a apresentação.

## Desenvolvimento

Para executar sem empacotar e rodar os testes, use os comandos abaixo na raiz do repositório.

```bash
swift build && .build/debug/SystemMonitor
# Depois de sair do app
swift test
```

Para gerar novamente as imagens com dados de exemplo, execute `README_ASSETS_DIR=Docs swift test --filter ReadmeAssetTests`. Esse comando grava arquivos em `Docs/`.

O código fica em [Sources/SystemMonitor](Sources/SystemMonitor). Consulte [Metrics](Sources/SystemMonitor/Metrics) para as leituras, [MenuBar](Sources/SystemMonitor/MenuBar) para os ícones e [Panel](Sources/SystemMonitor/Panel) para a interface.

Desenvolvido por **[The Lobby](https://thelobby.com.br)** / **Estevão Fonseca**. Distribuído sob [GPLv3](LICENSE).
