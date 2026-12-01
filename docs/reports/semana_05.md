# Semana 5 - SPI Front-End e PLL Mock

## 1. Objetivo

Implementar e verificar a interface SPI, o banco de
registradores, a comunicacao entre dominios de clock
e o modelo RTL do PLL, conforme o Block Guide
MiniSoC AES v1.0.0.

## 2. Atividades realizadas

### 2.1 Interface SPI

- Implementacao do SPI Mode 0 (CPOL=0 e CPHA=0).
- Comunicacao MSB-first.
- Recepcao de frames de 40 bits.
- Escrita de registradores em uma transacao.
- Leitura de registradores em duas transacoes.
- Retorno de dados pelo endereco NOP (0x3F).
- Protecao contra frames incompletos e RSV invalido.

### 2.2 Banco de registradores

Implementacao dos registradores:

- KEY0 a KEY3.
- IV0 a IV3.
- COUNTER_HI e COUNTER_LO.
- NUM_BLOCKS.
- AES_CONTROL.
- AES_STATUS.
- VERSION.
- SYSTEM_CONTROL.
- SYSTEM_STATUS.

O comando START foi implementado como write-one-pulse.

Os registradores somente leitura foram protegidos
contra operacoes de escrita.

### 2.3 Clock Domain Crossing (CDC)

A recepcao serial opera no dominio spi_sclk,
enquanto o banco de registradores opera no dominio
always-on clk.

A transferencia de eventos foi implementada por
sincronizacao de toggle com dois flip-flops e
deteccao de transicao.

Os barramentos de dados sao mantidos estaveis
durante a transferencia entre os dominios.

### 2.4 PLL Mock

Implementacao do modelo RTL do PLL com:

- Clock de referencia de 2 GHz.
- Controle de habilitacao.
- Selecao de quatro divisores.
- Aquisicao pseudoaleatoria de lock.
- Bloqueio do clock enquanto nao travado.
- Desabilitacao do clock de saida.
- Nova aquisicao na troca do divisor.

O atraso de aquisicao utiliza um LFSR de 4 bits,
com intervalo de 5 a 19 ciclos de referencia.

## 3. Arquivos desenvolvidos

- rtl/minisoc_spi/minisoc_spi.sv
- rtl/minisoc_pll/minisoc_pll_mock.sv
- tb/minisoc_spi_tb.sv
- tb/minisoc_pll_mock_tb.sv
- tb/minisoc_spi_pll_tb.sv
- docs/architecture/spi_register_map.md
- Makefile

## 4. Verificacao funcional

### 4.1 SPI

Foram aprovados 15 cenarios de teste:

1. Escrita de KEY0.
2. Configuracao de NUM_BLOCKS.
3. Configuracao de AES_CONTROL.
4. Configuracao de SYSTEM_CONTROL.
5. Leitura de KEY0.
6. Leitura de AES_STATUS.
7. Leitura de SYSTEM_STATUS.
8. Escrita dos demais registradores.
9. Leitura dos registradores R/W.
10. Protecao dos registradores somente leitura.
11. Transacao SPI interrompida.
12. RSV invalido.
13. Duracao do pulso START.
14. NOP sem resposta pendente.
15. NOP com R/W invalido.

Resultado: PASS (15/15).

### 4.2 PLL Mock

Foram verificados o reset, os quatro divisores,
a aquisicao de lock, o duty cycle, a desabilitacao
e a reconfiguracao.

| Divisor | Frequencia | Periodo | Duty cycle | Resultado |
|---------|------------|---------|------------|-----------|
| /1 | 2 GHz | 500 ps | 50% | PASS |
| /2 | 1 GHz | 1000 ps | 50% | PASS |
| /4 | 500 MHz | 2000 ps | 50% | PASS |
| /8 | 250 MHz | 4000 ps | 50% | PASS |

Resultado: PASS (6/6).

### 4.3 Integracao SPI e PLL

O PLL foi configurado, habilitado, monitorado
e desabilitado por meio da interface SPI.

| Divisor | SYSTEM_CONTROL | Periodo | Resultado |
|---------|----------------|---------|-----------|
| /1 | 0x00000002 | 500 ps | PASS |
| /2 | 0x00000006 | 1000 ps | PASS |
| /4 | 0x0000000A | 2000 ps | PASS |
| /8 | 0x0000000E | 4000 ps | PASS |

Tambem foi verificado o estado desabilitado
apos o reset.

Resultado: PASS (5/5).

## 5. Ferramentas e automatizacao

Ferramenta: Synopsys VCS X-2025.06-SP2.

O lint foi executado utilizando a opcao +lint=all.

O Makefile foi atualizado com os seguintes alvos:

- make lint_week5
- make spi_test
- make pll_test
- make spi_pll_test
- make week5

A regressao automatizada foi concluida com sucesso
em 01/12/2026, com 26 cenarios de teste aprovados.

## 6. Problemas encontrados e correcoes

Foi identificada uma falha no tratamento do
endereco NOP quando R/W=1.

A logica foi corrigida para impedir a geracao de
uma nova resposta, a transmissao indevida de dados
e o descarte da resposta pendente.

O teste de regressao correspondente foi aprovado,
sem falhas nos testes anteriores.

## 7. Decisoes e limitacoes

- NOP de retorno utiliza R/W=0.
- O cabecalho MISO possui oito bits iguais a zero.
- VERSION possui valor provisorio.
- O intervalo de aquisicao do PLL foi definido
  como escolha de microarquitetura.
- O PLL e um modelo RTL, nao um circuito analogico.
- A desabilitacao do PLL aguarda uma fase adequada
  do clock para evitar truncamento em simulacao.
- A analise estrutural de CDC permanece pendente.
- A transferencia de START e dos sinais de status
  entre clk e sys_clk sera tratada na integracao.
- A validacao de configuracoes invalidas de
  NUM_BLOCKS deve considerar o truncamento para
  nove bits.
- Sintese e verificacao formal de equivalencia
  ainda nao foram realizadas.

## 8. Proximos passos

- Implementacao da memoria compartilhada.
- Implementacao do AES engine.
- Suporte inicial aos modos ECB, CBC e CTR.
- Verificacao de operacoes com multiplos blocos.
- Integracao completa do MiniSoC AES.

## 9. Conclusao

A interface SPI e o PLL mock foram implementados
e verificados funcionalmente, tanto de forma
isolada quanto integrada.

Os 26 cenarios de teste foram aprovados e a
regressao automatizada foi concluida com sucesso.

A integracao com o AES engine e a memoria
compartilhada sera realizada nas proximas etapas.
