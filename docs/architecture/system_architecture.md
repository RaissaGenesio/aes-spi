# Arquitetura do MiniSoC AES

## 1. Objetivo

Integrar os subsistemas desenvolvidos nas semanas anteriores
em um unico top-level, conforme o Block Guide MiniSoC AES v1.0.0.

Este documento apresenta o planejamento da integracao da
Semana 7. As solucoes propostas ainda serao implementadas
e validadas.

## 2. Interfaces externas

O modulo minisoc_top deve expor exclusivamente as interfaces
CLK, RESET, SPI e MEMORY DATA.

| Sinal | Direcao | Largura | Funcao |
|---|---|---|---|
| clk | Input | 1 | Clock de referencia de 2 GHz |
| rst_n | Input | 1 | Reset global ativo em nivel baixo |
| spi_sclk | Input | 1 | Clock serial SPI |
| spi_cs_n | Input | 1 | Chip select ativo em nivel baixo |
| spi_mosi | Input | 1 | Entrada serial SPI |
| spi_miso | Output | 1 | Saida serial SPI |
| mem_clk | Input | 1 | Clock externo da memoria |
| mem_i_data | Input | 32 | Dado externo de escrita |
| mem_i_wr_en | Input | 1 | Habilitacao de escrita |
| mem_i_addr | Input | 10 | Endereco externo |
| mem_o_data | Output | 32 | Dado externo de leitura |

## 3. Modulos existentes

| Modulo | Responsabilidade |
|---|---|
| minisoc_spi | Comunicacao SPI e banco de registradores |
| minisoc_pll_mock | Divisao e liberacao do clock do sistema |
| minisoc_aes_top | Controle do processamento AES |
| minisoc_memory | Memoria compartilhada 1024 x 32 bits |
| minisoc_mem_mux | Selecao das interfaces de memoria |

## 4. Modulos auxiliares propostos

| Modulo | Responsabilidade |
|---|---|
| minisoc_top | Integracao dos subsistemas |
| minisoc_cmd_cdc | Transferencia de comandos e configuracoes |
| minisoc_status_cdc | Transferencia coerente do status |
| minisoc_reset_ctrl | Gerenciamento do reset interno |
| minisoc_mem_owner_ctrl | Controle de ownership da memoria |

A organizacao dos modulos auxiliares podera ser revisada
durante a implementacao.

### Diagrama de integracao

![Arquitetura do MiniSoC AES](minisoc_top.png)

*Figura - Arquitetura planejada de integracao da Semana 7,
com destaque para os modulos existentes e a logica auxiliar
ainda a implementar.*

## 5. Conexoes funcionais

| Origem | Destino | Informacoes |
|---|---|---|
| SPI | PLL | ENABLE e DIV_SEL |
| PLL | SPI | LOCKED |
| PLL | AES Engine | sys_clk |
| PLL | Controle de reset | LOCKED |
| SPI | CDC de comando | START e configuracoes |
| CDC de comando | AES Engine | Comando e configuracoes estaveis |
| AES Engine | CDC de status | BUSY, DONE, ERROR e BLOCKS_DONE |
| CDC de status | SPI | Status coerente |
| SPI | Controle de ownership | Solicitacao MEM_SEL_AES |
| Controle de ownership | MUX | Selecao efetiva do proprietario |
| AES Engine | MUX | Clock, endereco, dado e write-enable |
| Interface externa | MUX | Clock, endereco, dado e write-enable |
| MUX | Memoria | Interface single-port |
| Memoria | MUX | Dado de leitura |

## 6. Organizacao da memoria

A memoria possui 1024 palavras de 32 bits, permitindo
armazenar ate 256 blocos AES de 128 bits.

Cada bloco ocupa quatro enderecos consecutivos.

O processamento ocorre in-place, preservando a organizacao
MSB-first definida na especificacao.

A memoria nao possui reset funcional.

Somente um mestre pode possuir a memoria por vez.

## 7. Fluxo de operacao

1. Selecionar MEM_SEL_AES = 0.
2. Escrever os blocos de entrada na memoria.
3. Configurar KEY0 a KEY3.
4. Configurar IV0 a IV3, quando necessario.
5. Configurar COUNTER_HI e COUNTER_LO, quando necessario.
6. Configurar NUM_BLOCKS.
7. Configurar MODE e DECRYPT sem acionar START.
8. Configurar o divisor e habilitar o PLL.
9. Aguardar PLL_LOCKED.
10. Transferir a memoria ao AES.
11. Acionar START.
12. Aguardar DONE e verificar ERROR.
13. Transferir a memoria de volta ao usuario.
14. Ler os resultados.

## 8. Escopo do RTL v1.0

Modos previstos para a entrega da Semana 7:

- ECB: cifragem e decriptacao.
- CBC: cifragem e decriptacao.
- CTR: cifragem e decriptacao.

Os modos PCBC, CFB e OFB permanecem como limitacoes
conhecidas, com implementacao prevista para a Semana 10.

## 9. Pendencias de integracao

- Implementar o top-level.
- Sincronizar comandos, configuracoes e status.
- Implementar a sequencia de reset do AES.
- Garantir a troca segura de ownership.
- Validar NUM_BLOCKS antes do truncamento para 9 bits.
- Definir o tratamento de comandos durante BUSY.
- Coordenar a reconfiguracao do PLL com o estado do AES.
- Validar o fluxo completo em simulacao.
- Executar lint e analise de CDC.

## 10. Referencias

- Block Guide MiniSoC AES v1.0.0, secoes 2 a 10.
- Cronograma atualizado do RTL Design Track, Semana 7.
- aes_microarchitecture.md.
- spi_register_map.md.
