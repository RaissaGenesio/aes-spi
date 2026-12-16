# Relatório Técnico - Semana 7
## Integração do MiniSoC AES

**Branch:** w07-integration  
**Commit da implementação:** 7289751

## 1. Objetivo

Realizar a integração dos subsistemas desenvolvidos nas
semanas anteriores, incluindo comunicação SPI, PLL,
controlador de reset, AES Engine e mecanismos de
Clock Domain Crossing (CDC).

## 2. Implementações realizadas

### 2.1 CDC de comandos

Implementado o módulo minisoc_cdc_cmd, responsável pela
transferência de START e das configurações do AES entre
os domínios de clock SPI e AES.

Foi utilizado handshake por REQ/ACK com sincronização
por toggle, mantendo estável o barramento de configuração
durante a transferência.

### 2.2 CDC de status

Implementado o módulo minisoc_cdc_status para transferência
dos sinais BUSY, DONE, ERROR e BLOCKS_DONE do domínio AES
para o domínio SPI.

O contador BLOCKS_DONE utiliza codificação Gray para
reduzir os riscos de inconsistência durante a travessia
entre domínios de clock.

### 2.3 Integração SPI

O front-end SPI foi atualizado para utilizar CDC_READY
como condição de aceitação do comando START.

Também foi implementado o indicador START_REJECTED,
permitindo identificar tentativas de inicialização
rejeitadas pelo CDC.

### 2.4 PLL e controlador de reset

O MiniSoC foi integrado ao PLL Mock e ao controlador
de reset interno.

A liberação do reset do AES depende da aquisição
de lock do PLL e da sincronização do reset no domínio
de clock do sistema.

## 3. Verificação funcional

Foram executados os seguintes testes:

| Teste | Resultado |
|---|---|
| SPI Front-End | PASS |
| SPI + PLL | PASS |
| CDC de comandos | PASS |
| CDC de status | PASS |
| Controlador de reset | PASS |
| Integração MiniSoC / Reset | PASS |
| Regressão Makefile | PASS |

Os testes específicos dos CDCs verificaram:
- Transferência de configurações e comandos.
- Descarte de comandos durante BUSY.
- Recuperação após reset.
- Sincronização dos sinais de status.
- Contagem Gray de 0 a 511 e retorno de 511 para 0.

O teste de integração verificou:
- Reset global.
- Aquisição e perda de lock do PLL.
- Liberação sincronizada do reset.
- Reaquisição do PLL.
- Ativação assíncrona do reset global.

## 4. Integração da memória

O multiplexador de memória permanece implementado,
porém a seleção efetiva de ownership continua fixada
em zero:

mem_sel_aes_eff = 1'b0;

Dessa forma, a transferência efetiva da memória
para o AES Engine ainda não foi validada no MiniSoC
integrado.

Foi mantida a estratégia de acionamento manual
do clock externo nos testes específicos de memória,
sem implementar nesta etapa um controlador
de comutação segura entre clocks.

## 5. Limitações e pendências

Permanecem pendentes:
- Implementação do controlador de ownership.
- Comutação segura entre os clocks da memória.
- Validação integrada do acesso do AES à memória.
- Avaliação dos requisitos de clock com o instrutor.

## 6. Conclusão

A Semana 7 concluiu a integração dos mecanismos de
CDC, comunicação SPI, PLL e controle de reset.

A regressão definida no Makefile foi executada com
sucesso, incluindo os testes funcionais e a compilação
dos módulos de integração.

A transferência segura de ownership da memória
permanece como pendência para a próxima etapa,
dependendo da avaliação dos requisitos arquiteturais
com o instrutor.
