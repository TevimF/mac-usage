# Ideias para o System Monitor

A xícara já indica o tempo restante nos três sistemas. As sessões podem terminar em um horário escolhido, ganhar 15 minutos por clique e respeitar limites de bateria. Também é possível permitir que a tela apague sem suspender o computador. Veja [como usar](../README.md#manter-o-computador-ativo).

## 1. Entender uma lentidão

- **Histórico de 15 minutos.** Ao clicar no gráfico de CPU, abrir uma linha do tempo com CPU, RAM e tráfego. Guardar as amostras em memória, sem registrar nomes de processos por padrão.
- **O que causou o pico.** Com autorização do usuário, guardar os três maiores consumidores quando a CPU entrar em estado crítico. Mostrar horário, consumo e duração do pico. Medir o custo com o painel fechado antes de habilitar.
- **Alertas por recurso.** Permitir limites e duração mínima por métrica, com um aviso por episódio. Incluir um modo silencioso durante apresentações.

## 2. Aproximar as versões

- **Windows e Linux.** Escolher CPU ou RAM na bandeja, ocultar métricas indisponíveis e iniciar com o sistema. Manter acesso pela janela em ambientes sem bandeja.
- **Nos três sistemas.** Criar um modo compacto com as métricas favoritas e um atalho de teclado configurável para abrir o painel. Verificar disponibilidade de atalhos globais no Wayland.

## Avaliação da xícara

**Recomendação** — manter o recurso e testar a descoberta do controle. A pessoa que está apresentando pode conferir se a sessão continua ativa sem abrir uma janela sobre os slides. Durante uma compilação ou download, a opção de permitir que a tela apague evita mantê-la acesa sem necessidade.

**Teste de uso sugerido** — pedir a alguém que mantenha a tela ativa por 15 minutos e depois prorrogue até o fim de uma reunião. Observar se encontra o botão de prorrogação e entende a diferença entre alterar a sessão e salvar o padrão.

**Leitura do ícone** — na barra do Mac, a coluna de café cheia mede 5,1 pontos. O mínimo visível de 2 pontos preserva o sinal de sessão ativa, mas os últimos minutos parecem iguais. Tratar o ícone como indicação aproximada. A hora de término no painel é a referência exata.

### Referências de mercado

- [Stats](https://github.com/exelban/stats) oferece monitoramento detalhado na barra do Mac. A vantagem a testar aqui é resolver duas tarefas frequentes no mesmo painel.
- [Amphetamine](https://apps.apple.com/us/app/amphetamine/id937984704) permite sessões por horário, aplicativo ou download. Priorizar o fim por horário antes de investir em automações.
- [PowerToys Awake](https://learn.microsoft.com/pt-br/windows/powertoys/awake) separa manter o computador ativo de manter a tela ligada. Essa distinção atende melhor quem executa tarefas longas.
- [Caffeine para GNOME](https://extensions.gnome.org/extension/517/caffeine/) tem mais de 3 milhões de downloads. Isso sinaliza interesse na função. Downloads não medem usuários ativos nem a procura pela combinação com um monitor.
