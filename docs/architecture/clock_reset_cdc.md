# Arquitetura de Clock, Reset e CDC

## 1. Objetivo

Definir a estrategia de distribuicao de clock, reset e
comunicacao entre dominios de clock do MiniSoC AES.

Este documento representa o planejamento da Semana 7.
As solucoes propostas ainda nao foram implementadas
nem validadas integralmente.

## 2. Dominios de clock

| Clock | Frequencia | Periodo | Responsabilidade |
|---|---|---|---|
| clk | 2 GHz | 0,5 ns | Controle always-on e referencia do PLL |
| spi_sclk | Ate 25 MHz | Minimo 40 ns | Comunicacao serial SPI |
| sys_clk | 250 MHz a 2 GHz | 0,5 a 4 ns | Processamento AES |
| mem_clk | Ate 200 MHz | Minimo 5 ns | Acesso externo a memoria |

O dominio de controle deve permanecer operacional
independentemente do estado do PLL.

Os clocks spi_sclk e mem_clk sao fornecidos externamente.

O sys_clk e derivado do clock de referencia e pode ser
interrompido quando o PLL estiver desabilitado.

## 3. PLL Mock

O minisoc_pll_mock representa funcionalmente um PLL
por meio de divisao digital do clock de referencia.

| PLL_DIV_SEL | Divisor | Frequencia | Periodo |
|---|---|---|---|
| 00 | 1 | 2 GHz | 0,5 ns |
| 01 | 2 | 1 GHz | 1 ns |
| 10 | 4 | 500 MHz | 2 ns |
| 11 | 8 | 250 MHz | 4 ns |

O modelo possui:

- Contador de fase de 3 bits.
- LFSR de 4 bits.
- Contador de aquisicao.
- Selecao de frequencia.
- Controle de locked.
- Bloqueio do clock de saida antes do lock.

O contador de aquisicao utiliza valores de 5 a 19
ciclos do clock de referencia.

O PLL Mock nao representa uma implementacao fisica
de um PLL analogico.

## 4. Arquitetura de reset

O reset global rst_n e ativo em nivel baixo.

O SPI e o PLL devem permanecer independentes do
reset interno do dominio de processamento.

O reset interno do AES sera denominado sys_rst_n.

A estrategia proposta utiliza:

- Ativacao assincrona do reset.
- Liberacao sincronizada com sys_clk.
- Dependencia do reset global e do sinal pll_locked.
- Tres estagios de sincronizacao como proposta inicial.

Sequencia de inicializacao:

1. Aplicacao do reset global.
2. Inicializacao da logica de controle.
3. Liberacao do reset global.
4. Configuracao do PLL via SPI.
5. Aquisicao do PLL.
6. Ativacao de pll_locked.
7. Liberacao de sys_clk.
8. Sincronizacao da liberacao do reset interno.
9. Disponibilidade do AES Engine.

A memoria nao possui reset funcional e seu conteudo
nao deve ser apagado pelo reset global.

A desativacao do PLL deve manter o AES em reset.
Os mecanismos de CDC devem ser coordenados para
evitar eventos falsos apos uma nova aquisicao.

## 5. Cruzamentos entre dominios

| Origem | Destino | Informacao | Estrategia |
|---|---|---|---|
| spi_sclk | clk | Frame SPI de 40 bits | Toggle e bundled data |
| clk | spi_sclk | Resposta de leitura de 32 bits | Toggle e bundled data |
| clk | sys_clk | START e configuracoes | Handshake e bundled data |
| sys_clk | clk | Status do AES | Snapshot e handshake |
| clk | Controle da memoria | MEM_SEL_AES | Controle de ownership |
| mem_clk | sys_clk | Transferencia da memoria | Comutacao segura |

Os mecanismos de CDC entre SPI e clk foram
implementados na Semana 5.

Os demais mecanismos serao desenvolvidos e
validados durante a integracao da Semana 7.

Os clocks clk e sys_clk possuem relacao de origem,
mas a divisao configuravel e a interrupcao de sys_clk
exigem tratamento explicito dos comandos e estados.

## 6. CDC de comando e configuracao

O SPI produz um pulso START com duracao de um
ciclo de clk, equivalente a 0,5 ns.

Esse pulso pode ser perdido quando transferido
diretamente para o dominio sys_clk.

A estrategia proposta utiliza handshake com
solicitacao REQ e confirmacao ACK.

As configuracoes atuais do AES totalizam 333 bits:

| Configuracao | Largura |
|---|---|
| KEY | 128 |
| IV | 128 |
| COUNTER | 64 |
| NUM_BLOCKS | 9 |
| MODE | 3 |
| DECRYPT | 1 |

Sequencia proposta:

1. Detectar START no dominio clk.
2. Capturar uma copia estavel das configuracoes.
3. Validar as condicoes de aceitacao do comando.
4. Transferir a solicitacao para sys_clk.
5. Capturar as configuracoes no destino.
6. Gerar um pulso START local.
7. Confirmar o recebimento pelo ACK.

As configuracoes devem permanecer estaveis ate
a confirmacao de recebimento.

Os sinais de controle do handshake devem possuir
sincronizadores adequados.

Os caminhos de dados agrupados devem respeitar
as restricoes temporais necessarias para captura
coerente no dominio de destino.

O ACK representa recebimento do comando e nao
conclusao da operacao criptografica.

## 7. CDC de status

O status produzido pelo AES possui 12 bits:

| Sinal | Largura |
|---|---|
| BUSY | 1 |
| DONE | 1 |
| ERROR | 1 |
| BLOCKS_DONE | 9 |

A estrategia proposta utiliza um snapshot coerente
do status com handshake entre sys_clk e clk.

A sincronizacao independente dos bits de
BLOCKS_DONE nao garante coerencia da contagem.

O mecanismo deve garantir:

- Transferencia coerente do status.
- Atualizacao do progresso do processamento.
- Entrega do estado final da operacao.
- Preservacao da semantica sticky de DONE.
- Ausencia de conclusoes falsas entre operacoes.
- Tratamento consistente da perda de lock.

Contagens intermediarias poderao ser agrupadas,
desde que o estado final seja entregue corretamente.

O controle deve distinguir o status de uma operacao
anterior daquele associado a um novo START.

## 8. Controle de ownership da memoria

A memoria possui uma unica porta fisica.

MEM_SEL_AES define o proprietario solicitado:

- 0: interface externa MEMORY DATA.
- 1: AES Engine.

O multiplexador atual seleciona diretamente o
clock, endereco, dado e write-enable.

A selecao combinacional do clock pode produzir
pulsos indevidos durante a troca de proprietario.

A estrategia proposta utiliza break-before-make:

1. Concluir a operacao do proprietario atual.
2. Bloquear o clock atualmente selecionado.
3. Garantir ausencia de sobreposicao dos clocks.
4. Alterar a selecao de endereco e dados.
5. Liberar o clock do novo proprietario.
6. Confirmar a transferencia de ownership.

O START do AES somente deve ser entregue quando
o AES possuir efetivamente a memoria.

A memoria nao deve receber bordas indevidas de
clock nem escritas durante a transferencia.

A troca de ownership deve ocorrer com o AES
ocioso e sem operacao externa em andamento.

## 9. Validacao de NUM_BLOCKS

O SPI recebe um payload de 32 bits, mas a
implementacao atual armazena somente 9 bits.

Essa reducao pode transformar valores invalidos
em valores validos.

Exemplo: 513 pode ser interpretado como 1.

A estrategia proposta consiste em validar o valor
original antes da conversao para 9 bits.

O intervalo permitido e de 1 a 256 blocos.

Configuracoes invalidas devem produzir ERROR
sem processamento normal ou escrita na memoria.

## 10. Pontos em aberto

- Definir o mecanismo definitivo de ownership.
- Tratar mem_clk parado durante a transferencia.
- Avaliar a necessidade de manter mem_clk em nivel baixo
  durante a troca de proprietario.
- Validar essa eventual restricao com o verificador.
- Coordenar os resets dos mecanismos de handshake.
- Definir o tratamento de START durante BUSY.
- Definir o tratamento de START antes do lock.
- Proteger contra reconfiguracao do PLL durante BUSY.
- Definir o tratamento de comandos durante a troca
  de ownership.
- Verificar os requisitos de timing dos dados agrupados.
- Avaliar as celulas de clock mux disponiveis no PDK.

Esses pontos nao devem ser considerados resolvidos
antes da implementacao e da verificacao.

## 11. Plano de validacao

- Testar os quatro divisores do PLL.
- Testar a inicializacao e o reset interno.
- Testar a transferencia de START.
- Testar a consistencia das configuracoes capturadas.
- Testar operacoes consecutivas.
- Testar o retorno coerente de status.
- Testar a transferencia de ownership.
- Testar a preservacao da memoria durante o reset.
- Testar configuracoes invalidas de NUM_BLOCKS.
- Testar desligamento e reativacao do PLL.
- Executar lint.
- Executar analise de CDC.
- Executar regressao funcional de ponta a ponta.

A simulacao funcional nao substitui a analise
estrutural de CDC nem a verificacao de timing.

## 12. Referencias

- Block Guide MiniSoC AES v1.0.0, secoes 4, 5, 6, 7 e 8.
- Cronograma atualizado do RTL Design Track, Semana 7.
- system_architecture.md.
- spi_register_map.md.
