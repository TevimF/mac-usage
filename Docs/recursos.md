# Ideias para o System Monitor

A xícara já representa o tempo restante nos três sistemas. As propostas abaixo ainda não foram implementadas.

## 1. Controlar a sessão sem refazer a conta

- **Mais 15 minutos.** Durante uma sessão com prazo, oferecer um botão para estender o término. Uma reunião que se prolonga não deve alterar a duração padrão da próxima sessão.
- **Até um horário.** Permitir escolher “até 18h30”. Mostrar “amanhã” se a hora já passou e exibir o término antes de ativar.
- **Proteção da bateria.** Oferecer a opção de encerrar a sessão ao desconectar da tomada ou ao atingir um limite escolhido. Deixar desativada por padrão e ocultar em máquinas sem bateria.

## 2. Entender uma lentidão

- **Histórico de 15 minutos.** Ao clicar no gráfico de CPU, abrir uma linha do tempo com CPU, RAM e tráfego. Guardar as amostras em memória, sem registrar nomes de processos por padrão.
- **O que causou o pico.** Com autorização do usuário, guardar os três maiores consumidores quando a CPU entrar em estado crítico. Mostrar horário, consumo e duração do pico. Medir o custo com o painel fechado antes de habilitar.
- **Alertas por recurso.** Permitir limites e duração mínima por métrica, com um aviso por episódio. Incluir um modo silencioso durante apresentações.

## 3. Aproximar as versões

- **Windows e Linux.** Escolher CPU ou RAM na bandeja, ocultar métricas indisponíveis e iniciar com o sistema. Manter acesso pela janela em ambientes sem bandeja.
- **Nos três sistemas.** Criar um modo compacto com as métricas favoritas e um atalho de teclado configurável para abrir o painel. Verificar disponibilidade de atalhos globais no Wayland.

## Avaliação da xícara

**Recomendação** — manter o recurso e testar a descoberta do controle. A pessoa que está apresentando pode conferir se a sessão continua ativa sem abrir uma janela sobre os slides. Para compilação ou download, permitir que a tela apague enquanto o computador continua trabalhando seria mais útil.

**Problema mais importante** — no Mac, escolher uma duração com a xícara desligada só altera a preferência. Com a sessão ativa, mudar a duração recalcula o prazo desde o início. No Qt, a escolha inicia uma nova contagem. Um teste de uso simples é pedir a alguém que mantenha a tela ativa por 15 minutos e depois prorrogue até o fim de uma reunião. Observar se precisa de ajuda para iniciar, se percebe quando a tela está protegida e se encerra por engano. Antes de acrescentar novos controles, separar a duração padrão do comando de iniciar.

**Leitura do ícone** — na barra do Mac, a coluna de café cheia mede 5,1 pontos. O mínimo visível de 2 pontos preserva o sinal de sessão ativa, mas os últimos minutos parecem iguais. Tratar o ícone como indicação aproximada. A hora de término no painel é a referência exata.

### Referências de mercado

- [Stats](https://github.com/exelban/stats) oferece monitoramento detalhado na barra do Mac. A vantagem a testar aqui é resolver duas tarefas frequentes no mesmo painel.
- [Amphetamine](https://apps.apple.com/us/app/amphetamine/id937984704) permite sessões por horário, aplicativo ou download. Priorizar o fim por horário antes de investir em automações.
- [PowerToys Awake](https://learn.microsoft.com/pt-br/windows/powertoys/awake) separa manter o computador ativo de manter a tela ligada. Essa distinção atende melhor quem executa tarefas longas.
- [Caffeine para GNOME](https://extensions.gnome.org/extension/517/caffeine/) tem mais de 3 milhões de downloads. Isso sinaliza interesse na função. Downloads não medem usuários ativos nem a procura pela combinação com um monitor.
