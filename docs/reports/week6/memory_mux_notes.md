# Correcao arquitetural da memoria compartilhada

Os multiplexadores de ownership foram retirados do modulo
minisoc_memory e transferidos para minisoc_mem_mux.

## Validacao funcional

- Memoria compartilhada: 9/9 testes aprovados.
- AES Engine ECB e CBC: 11/11 testes aprovados.
- Total: 20/20 testes aprovados.

## Lint

- Nenhum apontamento identificado no RTL.
- 22 apontamentos de width mismatch corrigidos no testbench.
- 14 apontamentos NS no testbench da memoria.
- 15 apontamentos NS no testbench do AES Engine.

Os apontamentos NS correspondem a atrasos temporais,
esperas e sincronizacoes intencionais dos testbenches.

## Limitacoes

A seguranca da comutacao de clock e a analise estrutural
de CDC serao verificadas durante a integracao da Semana 7.
