# Acelerador AES com Interface SPI e Baixo Consumo

Projeto desenvolvido na trilha **RTL Design** da Residência em Microeletrônica — Polo UFCG.

## Objetivo

Desenvolver um IP digital sintetizável baseado no **MiniSoC AES**, integrando um AES Engine de 128 bits, uma interface SPI para configuração e monitoramento, memória compartilhada, geração e controle de clock, reset e suporte a técnicas de baixo consumo.

A especificação funcional segue o **Block Guide MiniSoC AES v1.0.0**.

## Arquitetura geral

- **SPI Front-End:** configuração, comandos e leitura de status.
- **AES Engine:** cifragem e decifragem AES-128, com controle multi-bloco.
- **Memória compartilhada:** 1024 palavras de 32 bits, totalizando 4 KiB (256 blocos AES).
- **MUX de memória:** seleção entre as interfaces externa e do AES, implementada fora da memória.
- **PLL Mock:** modelo comportamental de geração e controle do clock do sistema.

A interface `MEMORY DATA` permite o acesso externo à memória quando esta não está sob controle do AES. Os blocos foram desenvolvidos e verificados em etapas; a integração completa em `minisoc_top.sv` é uma atividade da Semana 7.

## Estrutura do repositório

Estrutura resumida, destacando os principais arquivos desenvolvidos até a Semana 6:

```text
.
├── docs/
│   ├── architecture/
│   ├── reports/
│   │   ├── semana_01.md
│   │   ├── semana_02.md
│   │   ├── semana_03.md
│   │   ├── semana_04.md
│   │   ├── semana_05.md
│   │   ├── semana_06.md
│   │   └── week6/
│   │       └── figures/
│   └── spec/
├── formal/
├── models/
├── rtl/
│   ├── minisoc_aes/
│   │   ├── minisoc_aes_sbox.sv
│   │   ├── minisoc_aes_sub_bytes.sv
│   │   ├── minisoc_aes_shift_rows.sv
│   │   ├── minisoc_aes_mix_columns.sv
│   │   ├── minisoc_aes_add_round_key.sv
│   │   ├── minisoc_aes_inv_sbox.sv
│   │   ├── minisoc_aes_inv_sub_bytes.sv
│   │   ├── minisoc_aes_inv_shift_rows.sv
│   │   ├── minisoc_aes_inv_mix_columns.sv
│   │   ├── minisoc_aes_key_exp.sv
│   │   ├── minisoc_aes_dp.sv
│   │   └── minisoc_aes_top.sv
│   ├── minisoc_mem/
│   │   ├── minisoc_memory.sv
│   │   └── minisoc_mem_mux.sv
│   ├── minisoc_pll/
│   │   └── minisoc_pll_mock.sv
│   ├── minisoc_spi/
│   │   └── minisoc_spi.sv
│   └── minisoc_top.sv
├── scripts/
│   └── gen_week6_vectors.py
├── syn/
├── tb/
│   ├── minisoc_memory_tb.sv
│   ├── minisoc_aes_top_tb.sv
│   ├── minisoc_spi_tb.sv
│   ├── minisoc_pll_mock_tb.sv
│   ├── minisoc_spi_pll_tb.sv
│   └── vectors/week6/
│       ├── plaintext.hex
│       ├── ecb.hex
│       ├── cbc.hex
│       └── ctr.hex
├── upf/
├── Makefile
└── README.md
```

`docs/` reúne especificações, arquitetura, relatórios e evidências de validação. `rtl/` contém os módulos SystemVerilog; `tb/`, os testbenches e vetores; `scripts/` e `Makefile`, a automação. Os diretórios `formal/`, `syn/` e `upf/` destinam-se às etapas de equivalência formal, síntese e intenção de potência, respectivamente.

# Evolução do projeto

## Semana 1 — Ambiente e estudos

Configuração do repositório e do ambiente Synopsys VCS, estudo do AES e do protocolo SPI e criação de um fluxo inicial de compilação e simulação.

[Relatório da Semana 1](docs/reports/semana_01.md)

## Semana 2 — SubBytes e ShiftRows

Implementação dos módulos `minisoc_aes_sbox`, `minisoc_aes_sub_bytes` e `minisoc_aes_shift_rows`. A S-box foi verificada para as 256 entradas possíveis; SubBytes e ShiftRows foram comparados com valores intermediários da FIPS-197.

[Relatório da Semana 2](docs/reports/semana_02.md)

## Semana 3 — Microarquitetura e transformações de rodada

Implementação de MixColumns, AddRoundKey e das transformações inversas (InvSBox, InvSubBytes, InvShiftRows e InvMixColumns), verificadas com valores intermediários de referência.

Definição da microarquitetura iterativa, com registrador de estado de 128 bits, contador de rodadas, compartilhamento de AddRoundKey e tratamento específico das etapas inicial e final.

[Relatório da Semana 3](docs/reports/semana_03.md) · [Microarquitetura AES](docs/architecture/aes_microarchitecture.md)

## Semana 4 — Expansão de chave e datapath AES-128

Implementação de `minisoc_aes_key_exp` e `minisoc_aes_dp`. A expansão disponibiliza as 11 round keys a partir da chave original, permitindo seu uso em ordem direta na cifragem e inversa na decifragem.

O datapath iterativo processa um bloco de 128 bits e utiliza os estados `IDLE`, `INIT`, `ROUND` e `FINAL`. Na cifragem, a etapa inicial realiza AddRoundKey, as nove rodadas intermediárias executam SubBytes, ShiftRows, MixColumns e AddRoundKey, e a rodada final omite MixColumns. Na decifragem são utilizadas as transformações inversas.

Exemplo de vetor validado (FIPS-197):

```text
Key:        000102030405060708090a0b0c0d0e0f
Plaintext:  00112233445566778899aabbccddeeff
Ciphertext: 69c4e0d86a7b0430d8cdb78070b4c55a
```

Outro vetor validado:

```text
Key:        2b7e151628aed2a6abf7158809cf4f3c
Plaintext:  3243f6a8885a308d313198a2e0370734
Ciphertext: 3925841d02dc09fbdc118597196a0b32
```

[Relatório da Semana 4](docs/reports/semana_04.md)

## Semana 5 — SPI Front-End e PLL Mock

Implementação de `minisoc_spi` e `minisoc_pll_mock`.

O SPI opera em modo 0, com frames de 40 bits, permitindo acesso ao mapa de registradores, configuração do AES, emissão de comandos e leitura de status. A transferência entre o domínio SPI e o domínio de referência utiliza mecanismos de sincronização baseados em toggle.

O PLL Mock modela o controle de clock, os divisores 1, 2, 4 e 8 e a indicação de lock. Trata-se de um modelo digital, não de um PLL físico caracterizado.

Foram realizados testes individuais do SPI e do PLL, além de testes de integração entre ambos. A regressão da Semana 5 totalizou 26 cenários aprovados.

[Relatório da Semana 5](docs/reports/semana_05.md)

## Semana 6 — Memória compartilhada e AES Engine multi-bloco

Implementação de `minisoc_memory`, `minisoc_mem_mux` e `minisoc_aes_top`.

### Memória compartilhada

A memória é síncrona, single-port, com 1024 palavras de 32 bits. Cada bloco AES ocupa quatro endereços consecutivos, começando pela palavra mais significativa. O resultado é escrito nos mesmos endereços dos dados de entrada (processamento in-place).

Após revisão da arquitetura, a seleção de clock, endereço, dados e habilitação de escrita foi retirada da memória e transferida para o módulo `minisoc_mem_mux`. Essa separação distingue armazenamento e seleção de acesso. A segurança da comutação de clock permanece pendente de análise na integração.

### Controle do AES Engine

A FSM de `minisoc_aes_top` complementa a FSM interna do datapath da Semana 4:

| Estado | Função |
|---|---|
| `IDLE` | Aguardar START, validar e capturar a configuração. |
| `READ_REQ` | Solicitar leitura síncrona. |
| `READ_CAPTURE` | Capturar as quatro palavras e montar o bloco. |
| `DP_START` | Acionar o datapath quando disponível. |
| `DP_WAIT` | Aguardar o resultado e aplicar a lógica do modo. |
| `WRITE_WORD` | Escrever quatro palavras, atualizar o progresso e avançar ou concluir. |

O Engine aceita de 1 a 256 blocos e disponibiliza os sinais `BUSY`, `DONE`, `ERROR` e `BLOCKS_DONE`.

### Modos de operação

| Modo | Código | Funcionamento |
|---|---|---|
| ECB | `000` | Processamento independente de cada bloco. Simples, mas revela padrões de dados repetidos. |
| CBC | `001` | Encadeamento por XOR com o IV ou ciphertext anterior. A cifragem depende do bloco anterior. |
| CTR | `101` | Geração de keystream por AES Encrypt e XOR com os dados, nos dois sentidos. Não exige encadeamento entre dados. |

No CTR deste projeto, a entrada do AES é `IV XOR {64'b0, counter}`. O contador de 64 bits é incrementado por bloco. A reutilização de entradas do AES para geração de keystream sob a mesma chave deve ser evitada; nenhum dos três modos fornece autenticação dos dados. PCBC, CFB e OFB ainda não estão implementados.

### Modelo de referência e validação

O script `scripts/gen_week6_vectors.py` utiliza Python e OpenSSL para gerar 256 blocos determinísticos e seus ciphertexts esperados. Os arquivos `.hex` são carregados pelo testbench com `$readmemh`. Na decifragem, os ciphertexts de referência são escritos na memória e comparados, após processamento, com os plaintexts originais.

| Categoria | Testes aprovados |
|---|---:|
| Memória compartilhada | 9/9 |
| Testes dirigidos de ECB, CBC e CTR | 12/12 |
| Modelo de referência: 1, 2 e 256 blocos, três modos e duas direções | 18/18 |
| Configurações inválidas | 8/8 |
| **Total da Semana 6** | **47/47** |

O lint com VCS não apresentou apontamentos no RTL da Semana 6 nos testes realizados. As ocorrências `NS` nos testbenches correspondem a esperas e atrasos intencionais. A regressão foi automatizada pelo Makefile.

[Relatório da Semana 6 — arquitetura, figuras, códigos e evidências](docs/reports/semana_06.md)

# Execução dos testes

## Preparação do ambiente

No servidor da Residência, a partir da raiz do repositório:

```bash
source /Tools/synopsys-scripts/snps.sh
```

Ferramentas utilizadas: Synopsys VCS X-2025.06-SP2, Python 3, OpenSSL e GNU Make. Python e OpenSSL são necessários para a geração dos vetores da Semana 6.

## Regressões semanais

| Comando | Função |
|---|---|
| `make -j1 week1` | Teste inicial do ambiente. |
| `make -j1 week2` | S-box, SubBytes e ShiftRows. |
| `make -j1 week3` | Transformações diretas e inversas. |
| `make -j1 week4` | Expansão de chave e datapath AES. |
| `make -j1 week5` | SPI, PLL Mock e integração SPI/PLL. |
| `make -j1 week6` | Lint, memória, geração de vetores e AES Engine. |

Para reproduzir toda a regressão da Semana 6:

```bash
make -j1 week6
```

Ou executar as etapas separadamente:

```bash
make -j1 lint_week6
make -j1 memory_test
make -j1 week6_vectors
make -j1 aes_engine_test
```

O alvo `aes_engine_test` já depende de `week6_vectors` e regenera os vetores automaticamente. A execução sequencial evita concorrência entre compilações VCS que compartilham arquivos de trabalho.

Uma execução bem-sucedida da regressão termina com:

```text
PASS: regressao RTL da Semana 6 concluida.
```

O alvo padrão `make` continua associado à Semana 4; para as etapas mais recentes, utilize os alvos explícitos acima.

# Situação do projeto

Ao final da Semana 6, o núcleo AES-128, o Engine multi-bloco, a memória compartilhada, o SPI Front-End e o PLL Mock estão implementados e verificados nos respectivos testbenches. O processamento ECB, CBC e CTR foi validado em simulação para até 256 blocos, com referência independente em software.

## Concluído

- [x] Ambiente, estudos e fluxo de compilação.
- [x] Transformações diretas e inversas do AES e expansão de chave.
- [x] Datapath iterativo de cifragem e decifragem.
- [x] SPI Front-End e PLL Mock.
- [x] Memória compartilhada e MUX externo.
- [x] AES Engine multi-bloco, ECB, CBC e CTR.
- [x] Modelo de referência Python + OpenSSL.
- [x] 47 testes funcionais aprovados na Semana 6, lint e regressão automatizada.

