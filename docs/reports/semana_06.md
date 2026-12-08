# Semana 06 — AES Engine e memória compartilhada

**Projeto:** MiniSoC AES-128 com interface SPI e baixo consumo  
**Branch:** `w06-aes-engine-memory`  
**Ambiente:** Synopsys VCS X-2025.06-SP2, Python 3 e OpenSSL 1.1.1k  
**Validação registrada:** 08/12/2026

## 1. Objetivo

Nesta semana, o datapath AES-128 desenvolvido na Semana 4 foi integrado a um controlador capaz de processar múltiplos blocos de dados em uma memória compartilhada. Foram implementados os modos ECB, CBC e CTR, tanto para cifragem quanto para decifragem, e os resultados foram comparados com um modelo de referência em software.

Também foi realizada uma alteração na organização da memória, separando os multiplexadores de seleção de acesso do bloco de armazenamento. A regressão foi incorporada ao Makefile para permitir a reprodução dos testes a partir de um único comando.

As atividades seguem as seções 7 e 8 do Block Guide MiniSoC AES v1.0.0 e o escopo da Semana 6 do cronograma RTL Design Track. A integração completa com SPI e PLL fica para a Semana 7.

## 2. Arquitetura desenvolvida

O sistema passou a trabalhar com três módulos principais: `minisoc_aes_top`, que controla a operação multi-bloco; `minisoc_aes_dp`, que executa o algoritmo AES; e `minisoc_memory`, que armazena dados de entrada e saída. O módulo adicional `minisoc_mem_mux` seleciona a interface que utiliza a memória.

Nesta etapa, as configurações e os clocks são fornecidos pelo testbench; o top-level integrado ainda não foi implementado. O controlador envia bloco, chave e comandos ao datapath e recebe o resultado e os sinais de status. O acesso à memória é selecionado pelo MUX externo.

| Arquivo | Responsabilidade |
|---|---|
| [`minisoc_aes_top.sv`](../../rtl/minisoc_aes/minisoc_aes_top.sv) | Controle de blocos, configuração, modos e status |
| [`minisoc_aes_dp.sv`](../../rtl/minisoc_aes/minisoc_aes_dp.sv) | Execução das rodadas AES de um bloco |
| [`minisoc_memory.sv`](../../rtl/minisoc_mem/minisoc_memory.sv) | Memória síncrona single-port |
| [`minisoc_mem_mux.sv`](../../rtl/minisoc_mem/minisoc_mem_mux.sv) | Seleção do mestre que acessa a memória |
| [`minisoc_memory_tb.sv`](../../tb/minisoc_memory_tb.sv) | Verificação funcional da memória e do MUX |
| [`minisoc_aes_top_tb.sv`](../../tb/minisoc_aes_top_tb.sv) | Testes dirigidos, regressão e configurações inválidas |
| [`gen_week6_vectors.py`](../../scripts/gen_week6_vectors.py) | Modelo de referência e geração dos vetores |

## 3. Memória compartilhada e alteração dos multiplexadores

### 3.1 Organização da memória

A memória possui 1024 posições de 32 bits, totalizando 4096 bytes (4 KiB). Como um bloco AES possui 128 bits, são necessárias quatro posições consecutivas para armazená-lo. Assim, a capacidade máxima é de 256 blocos.

| Palavra | Endereço relativo | Bits do bloco | Exemplo para `00112233445566778899AABBCCDDEEFF` |
|---|---|---|---|
| Word 0 | base + 0 | [127:96] | `00112233` |
| Word 1 | base + 1 | [95:64] | `44556677` |
| Word 2 | base + 2 | [63:32] | `8899AABB` |
| Word 3 | base + 3 | [31:0] | `CCDDEEFF` |

O endereço é obtido a partir do índice do bloco e do índice da palavra:

```systemverilog
mem_addr_o = {blocks_done_o[7:0], word_idx_q};
```

A concatenação equivale a `4 × índice_do_bloco + índice_da_palavra`. Os 10 bits do endereço permitem acessar as 1024 posições; o contador de blocos concluídos possui 9 bits para representar inclusive o valor 256.

O armazenamento é *in-place*: a saída substitui o bloco original nos mesmos quatro endereços. A memória não possui reset funcional, portanto seu conteúdo inicial não pode ser considerado válido antes da escrita.

### 3.2 Separação do MUX

Na primeira versão, a seleção de clock, endereço, dado de escrita e write-enable estava incorporada ao `minisoc_memory`. Após a orientação recebida, essa lógica foi retirada da memória e transferida para `minisoc_mem_mux`, separando armazenamento e seleção de acesso.

Na arquitetura atual, tanto a interface externa quanto o AES se conectam ao MUX, cuja saída alimenta a porta única da memória. A seleção é definida por `MEM_SEL_AES`.

O núcleo da memória ficou restrito à leitura e escrita síncronas:

```systemverilog
logic [31:0] mem [0:1023];

always_ff @(posedge clk_i) begin
    if (wr_en_i) begin
        mem[addr_i] <= wdata_i;
    end else begin
        rdata_o <= mem[addr_i];
    end
end
```

O novo MUX seleciona os sinais provenientes do AES ou da interface externa:

```systemverilog
assign mem_clk_o   = mem_sel_aes_i ? aes_clk_i   : ext_clk_i;
assign mem_addr_o  = mem_sel_aes_i ? aes_addr_i  : ext_addr_i;
assign mem_wdata_o = mem_sel_aes_i ? aes_wdata_i : ext_wdata_i;
assign mem_wr_en_o = mem_sel_aes_i ? aes_wr_en_i : ext_wr_en_i;
assign ext_rdata_o = mem_rdata_i;
assign aes_rdata_o = mem_rdata_i;
```

Com `MEM_SEL_AES = 0`, a interface externa controla a porta; com `MEM_SEL_AES = 1`, o AES controla a porta. O MUX não decide a prioridade nem impede autonomamente uma troca indevida de proprietário. Os dois mestres recebem o dado de leitura da mesma porta, mas somente o selecionado controla a operação.

A mudança favorece a modularidade e a futura substituição do armazenamento por uma macro de memória. Os dois testbenches foram adaptados para instanciar separadamente a memória e o MUX, e os testes foram repetidos após a alteração.

**Atenção:** a seleção combinacional de clock não é necessariamente livre de glitches. A troca de ownership foi feita de forma controlada na simulação, com o AES ocioso e sem transação externa. A implementação de uma comutação segura entre clocks independentes e a análise de CDC permanecem pendentes para a integração.

## 4. Modos de operação

O AES-128 recebe uma chave de 128 bits e processa blocos de 128 bits. Os modos de operação determinam como cada bloco se relaciona com o algoritmo AES, com o IV (vetor de inicialização) e com outros blocos.

No RTL desta semana:

```systemverilog
localparam logic [2:0] MODE_ECB = 3'b000;
localparam logic [2:0] MODE_CBC = 3'b001;
localparam logic [2:0] MODE_CTR = 3'b101;
```

### 4.1 ECB — Electronic Codebook

No ECB, cada bloco é processado independentemente dos demais, utilizando a mesma chave K, sem IV e sem encadeamento.

- Cifragem: Cᵢ = AESₖ(Pᵢ).
- Decifragem: Pᵢ = AESₖ⁻¹(Cᵢ).

![ECB: entradas iguais produzem saídas iguais](week6/figures/ecb.png)

*Figura 1 — Exemplo da principal limitação do ECB: blocos iguais, sob a mesma chave, produzem resultados cifrados iguais.*

A simplicidade do ECB facilitou a primeira integração do Engine com a memória, permitindo verificar o fluxo de leitura, processamento e escrita sem lógica adicional de encadeamento. Entretanto, o modo revela padrões em dados repetidos e não é apropriado para proteger mensagens estruturadas em aplicações reais.

No código, o bloco original é fornecido diretamente ao datapath e o resultado é capturado sem XOR adicional:

```systemverilog
// Seleção da entrada no caso ECB (default do case).
dp_block_in = block_q;

// Captura do resultado em DP_WAIT.
result_q <= dp_block_out;
```

### 4.2 CBC — Cipher Block Chaining

No CBC, o primeiro bloco utiliza o IV e os demais utilizam o bloco cifrado anterior. Na cifragem, o XOR ocorre antes do AES:

- C₁ = AESₖ(P₁ ⊕ IV).
- Cᵢ = AESₖ(Pᵢ ⊕ Cᵢ₋₁), para i > 1.

![CBC na cifragem](week6/figures/cbc_cifragem.png)

*Figura 2 — Cifragem CBC: o resultado cifrado de um bloco é realimentado para o processamento do próximo.*

Na decifragem, o XOR ocorre depois do AES inverso:

- P₁ = AESₖ⁻¹(C₁) ⊕ IV.
- Pᵢ = AESₖ⁻¹(Cᵢ) ⊕ Cᵢ₋₁, para i > 1.

![CBC na decifragem](week6/figures/cbc_decifragem.png)

*Figura 3 — Decifragem CBC: o encadeamento utiliza o ciphertext original, e não o resultado decifrado.*

A diferença principal em relação ao ECB é o encadeamento, implementado pelo registrador `chaining_q`. Ele recebe o IV no START e é atualizado a cada bloco CBC.

```systemverilog
// Entrada do datapath para CBC.
MODE_CBC:
    dp_block_in = decrypt_q ? block_q : (block_q ^ chaining_q);
```

Em `DP_WAIT`, o resultado e o encadeamento são atualizados:

```systemverilog
if (mode_q == MODE_CBC) begin
    if (decrypt_q) begin
        result_q   <= dp_block_out ^ chaining_q;
        chaining_q <= block_q;
    end else begin
        result_q   <= dp_block_out;
        chaining_q <= dp_block_out;
    end
end
```

**Ponto importante:** durante a decifragem, `block_q` ainda contém o ciphertext original. Preservá-lo é necessário porque o processamento é in-place; utilizar o plaintext resultante para alimentar o próximo bloco produziria um resultado incorreto.

O CBC reduz a exposição de padrões em relação ao ECB quando utilizado corretamente, com IV imprevisível para a cifragem. Em contrapartida, a cifragem tem dependência serial entre os blocos. A decifragem pode ser paralelizada em outras arquiteturas, desde que os ciphertexts anteriores estejam disponíveis; o Engine atual é sequencial.

### 4.3 CTR — Counter Mode

O CTR utiliza o AES para gerar um fluxo de chave (keystream). O dado original não entra diretamente no datapath. Conforme a definição específica do Block Guide, a entrada do AES é o IV combinado por XOR com o contador de 64 bits estendido para 128 bits.

- Sᵢ = AESₖ(IV ⊕ zero_extend₁₂₈(counterᵢ)).
- Cᵢ = Pᵢ ⊕ Sᵢ.
- Pᵢ = Cᵢ ⊕ Sᵢ.
- counterᵢ₊₁ = counterᵢ + 1 (módulo 2⁶⁴ no RTL atual).

![CTR no AES Engine](week6/figures/ctr.png)

*Figura 4 — O datapath cifra a combinação IV XOR contador. A saída criptográfica é aplicada ao dado por XOR, e o contador avança após o processamento.*

A operação de XOR é reversível, por isso a cifragem e a decifragem no CTR utilizam o mesmo primitive AES Encrypt. Foi necessário acrescentar a entrada `cfg_counter_i`, o registrador `counter_q` de 64 bits e a seleção da direção do datapath:

```systemverilog
assign dp_decrypt =
    (mode_q == MODE_CTR) ? 1'b0 : decrypt_q;
```

A entrada do AES no CTR é formada por:

```systemverilog
MODE_CTR:
    dp_block_in = chaining_q ^ {64'b0, counter_q};
```

Em `DP_WAIT`, após `dp_done`, ocorre o XOR final e o incremento:

```systemverilog
else if (mode_q == MODE_CTR) begin
    result_q  <= block_q ^ dp_block_out;
    counter_q <= counter_q + 64'd1;
end
```

Nesse modo, `chaining_q` mantém o IV constante durante toda a operação. O contador é capturado no START e incrementado uma vez por bloco processado. A lógica não necessita de novas rodadas AES nem de novos estados na FSM.

O CTR permite geração independente do keystream de cada bloco, favorecendo paralelismo em arquiteturas apropriadas. No entanto, a mesma entrada do AES geradora do keystream nunca deve ser reutilizada sob a mesma chave. Com a combinação XOR adotada no projeto, pares IV/contador diferentes também podem produzir a mesma entrada; a prevenção de colisões e de reutilização deve ser garantida pelo sistema que configura o Engine. O RTL atual não bloqueia o wraparound do contador.

### 4.4 Comparação dos modos

| Característica | ECB | CBC | CTR |
|---|---|---|---|
| Uso de IV | Não | Sim | Sim |
| Uso de contador | Não | Não | Sim |
| Dependência entre blocos | Não | Sim, na cifragem | Não entre os dados |
| Primitive na decifragem | AES inverso | AES inverso | AES Encrypt |
| Vantagem | Simplicidade | Encadeamento reduz padrões | Mesmo caminho de cifragem e decifragem; paralelismo potencial |
| Limitação | Revela blocos iguais | IV adequado e cifragem serial | Keystream não pode ser reutilizado |

As figuras CBC e ECB representam vários blocos para explicar o comportamento matemático. No hardware implementado existe apenas uma instância do datapath, reutilizada sequencialmente. Portanto, não foi implementado processamento paralelo nesta semana. Nenhum dos três modos fornece autenticação ou integridade por si só.

## 5. Máquina de estados do AES Engine

### 5.1 Relação com a FSM da Semana 4

A FSM da Semana 4, localizada em `minisoc_aes_dp`, controla o cálculo interno de um único bloco AES:

Os estados internos são `IDLE`, `INIT`, `ROUND` e `FINAL`. Após o START, o datapath avança pelas rodadas e retorna ao estado ocioso ao concluir o bloco.

A etapa `INIT` realiza o AddRoundKey inicial; `ROUND` executa as nove rodadas intermediárias; e `FINAL` executa a última rodada, sem MixColumns na cifragem ou InvMixColumns na decifragem. Essa FSM foi preservada na Semana 6.

A nova FSM, localizada em `minisoc_aes_top`, é um controlador de nível superior. Ela organiza o acesso à memória, prepara a entrada do datapath conforme o modo selecionado, aguarda a conclusão e armazena o resultado. O datapath continua responsável exclusivamente pelas rodadas AES.

| Semana 4 — `minisoc_aes_dp` | Semana 6 — `minisoc_aes_top` |
|---|---|
| Processa um bloco de 128 bits | Controla de 1 a 256 blocos |
| Controla as rodadas AES | Controla leitura, processamento e escrita |
| Quatro estados internos | Seis estados no controlador externo |
| Recebe bloco e chave | Captura configuração, controla modos e memória |
| `busy_o` e `done_o` do datapath | Status da operação completa e contagem de blocos |

### 5.2 FSM multi-bloco

![FSM multi-bloco do AES Engine](week6/figures/aes_top_fsm.png)

*Figura 5 — Diagrama conceitual da FSM do AES Engine. A figura foi elaborada antes da finalização do RTL; as condições efetivas de transição são descritas a seguir.*

Duas observações em relação à figura: a saída de `DP_START` ocorre somente quando `!dp_busy`, e os modos aceitos na Semana 6 são `000`, `001` e `101` (não todos os valores de `000` a `101`). O reset assíncrono ativo em nível baixo retorna a FSM a `IDLE` a partir de qualquer estado. O sinal `dp_done` é consumido em `DP_WAIT`.

| Estado | Código | Função e transição |
|---|---|---|
| `IDLE` | `000` | Aguarda START, valida e captura a configuração. Se válida, segue para `READ_REQ`; se inválida, sinaliza erro e permanece ocioso. |
| `READ_REQ` | `001` | Apresenta o endereço da palavra à memória síncrona e avança para `READ_CAPTURE`. |
| `READ_CAPTURE` | `010` | Captura a palavra em `block_q`. Volta a `READ_REQ` enquanto houver palavras a ler; após a quarta, segue para `DP_START`. |
| `DP_START` | `011` | Gera `dp_start` e avança para `DP_WAIT` quando `dp_busy = 0`; caso contrário, espera. |
| `DP_WAIT` | `100` | Espera `dp_done`, captura o resultado, aplica a lógica específica do modo e segue para `WRITE_WORD`. |
| `WRITE_WORD` | `101` | Escreve quatro palavras de 32 bits. Após a última, incrementa `blocks_done_o`; retorna a `READ_REQ` ou conclui em `IDLE`. |

A diferença entre `READ_REQ` e `READ_CAPTURE` existe porque a memória é síncrona. O dado é atualizado na borda de clock e capturado pelo Engine no ciclo seguinte. Cada bloco é montado em `block_q` e o resultado é mantido em `result_q` até a conclusão das quatro escritas.

```systemverilog
assign dp_start = (fsm_q == DP_START) && !dp_busy;
assign busy_o   = (fsm_q != IDLE);
```

Considerando o datapath ocioso no início de cada bloco e a memória sem esperas adicionais, o fluxo nominal exige 24 ciclos por bloco: 8 ciclos de leitura/captura, 1 de START do datapath, 11 de processamento/espera e 4 de escrita. Essa é uma estimativa por contagem de estados, não uma medição de frequência máxima. A frequência efetivamente alcançável depende da síntese e da análise de timing.

### 5.3 Configurações e sinais de estado

No START aceito, o Engine captura KEY, IV, COUNTER, MODE, DECRYPT e NUM_BLOCKS em registradores internos, permitindo manter a configuração da operação estável enquanto os blocos são processados.

A validação inicial é realizada por:

```systemverilog
if ((cfg_num_blocks_i == 9'd0) ||
    (cfg_num_blocks_i > 9'd256) ||
    ((cfg_mode_i != MODE_ECB) &&
     (cfg_mode_i != MODE_CBC) &&
     (cfg_mode_i != MODE_CTR))) begin
    error_o <= 1'b1;
    done_o  <= 1'b1;
end
```

| Sinal | Comportamento implementado |
|---|---|
| `busy_o` | Ativo fora de `IDLE` |
| `done_o` | Permanece ativo após a conclusão até novo START em `IDLE` |
| `error_o` | Indica configuração inválida ou estado inesperado |
| `blocks_done_o` | Incrementa após a escrita da quarta palavra de cada bloco |

Uma configuração inválida termina com `DONE = 1`, `ERROR = 1`, `BUSY = 0` e `BLOCKS_DONE = 0`, sem iniciar processamento. Um START durante processamento não é atendido pela FSM atual, pois o comando é avaliado apenas em `IDLE`. Os testes desta semana verificam os status básicos e o DONE sticky; alterações de configuração e START concorrente durante BUSY ainda não foram objeto de testes específicos.

## 6. Modelo de referência em Python

O script `scripts/gen_week6_vectors.py` foi desenvolvido para gerar resultados esperados independentemente do código SystemVerilog. O Python organiza os dados e chama o OpenSSL para executar o AES-128.

O Python gera os plaintexts e os ciphertexts de referência. Os quatro arquivos `.hex` são carregados pelo testbench, que escreve os dados de entrada na memória, aciona o Engine e compara o conteúdo resultante palavra por palavra com a referência.

### 6.1 Geração dos dados

Os 256 plaintexts são produzidos de forma determinística. Para cada índice, o script calcula o SHA-256 de uma string e utiliza os primeiros 16 bytes do resultado:

```python
plaintext = b"".join(
    hashlib.sha256(
        f"week6-block-{i}".encode()
    ).digest()[:BLOCK_SIZE]
    for i in range(NUM_BLOCKS)
)
```

O SHA-256 é utilizado somente para gerar entradas variadas e reproduzíveis; não faz parte da implementação do AES Engine. Para os modos ECB e CBC, o script utiliza diretamente os modos correspondentes do OpenSSL, sem padding e sem salt.

### 6.2 CTR específico do projeto

No CTR, o modo padrão do OpenSSL não é utilizado diretamente, pois a especificação do projeto define explicitamente o XOR entre IV e contador estendido. O script implementa essa combinação e utiliza AES-ECB do OpenSSL para gerar o keystream:

```python
counter = (COUNTER + i) & ((1 << 64) - 1)
aes_input = iv_int ^ counter
counter_blocks += aes_input.to_bytes(16, "big")
```

Após montar todos os blocos de contador:

```python
keystream = aes(counter_blocks, "ecb")
return bytes(a ^ b for a, b in zip(data, keystream))
```

O script também verifica a recuperação dos plaintexts a partir dos ciphertexts. Essa checagem confirma a reversibilidade do modelo; a comparação com o RTL é realizada separadamente no VCS.

### 6.3 Configuração e arquivos gerados

| Parâmetro | Valor |
|---|---|
| KEY | `2b7e151628aed2a6abf7158809cf4f3c` |
| IV | `000102030405060708090a0b0c0d0e0f` |
| COUNTER inicial | `00000000ffffffff` |
| Quantidade de blocos | 256 |
| Tamanho de cada bloco | 16 bytes |

O contador inicial foi escolhido para exercitar o transporte do incremento entre os 32 bits inferiores e superiores: `00000000ffffffff` → `0000000100000000`. O IV possui bits inferiores não nulos, o que permite distinguir a operação XOR da concatenação simples ou da soma.

Os arquivos são armazenados em [`tb/vectors/week6/`](../../tb/vectors/week6/):

| Arquivo | Primeiro bloco de 128 bits |
|---|---|
| `plaintext.hex` | `60154a9af88d72a8fd04d0f28e724ff7` |
| `ecb.hex` | `ac4c004557a9cb32f59f29849806f4ee` |
| `cbc.hex` | `cd346f5ebe4f7be6e45dcadf6c88cc18` |
| `ctr.hex` | `2cff7eba8fe70cac940c187df298cc53` |

Cada arquivo contém 256 linhas com 32 dígitos hexadecimais por linha. O conteúdo representa 4096 bytes de dados binários; o tamanho do arquivo de texto é maior por causa da representação hexadecimal e das quebras de linha.

## 7. Estratégia de verificação

### 7.1 Memória e MUX

O testbench `minisoc_memory_tb.sv` verifica a leitura e a escrita da memória por suas duas interfaces, a seleção do proprietário e o acesso à capacidade da memória. As tarefas de escrita e leitura geram as transações e comparam os dados lidos com os esperados. Após a separação do MUX, os nove testes funcionais da memória foram repetidos com sucesso.

### 7.2 Testes dirigidos do Engine

A tarefa `run_aes` configura a operação, transfere o acesso à memória para o AES, aciona START, aguarda DONE e verifica os sinais de status. A quantidade de escritas é monitorada: uma operação válida de N blocos deve gerar exatamente 4 × N escritas; uma operação inválida não deve gerar nenhuma.

Os testes dirigidos utilizam vetores conhecidos do AES-128 e vetores CTR calculados para a definição do Block Guide. Foram executados quatro cenários válidos por modo: cifragem e decifragem de um e dois blocos. Também foram exercitadas configurações inválidas.

### 7.3 Regressão contra a referência em software

O testbench utiliza `$readmemh` para carregar os arquivos hexadecimais em arrays de 128 bits:

```systemverilog
$readmemh("tb/vectors/week6/plaintext.hex", ref_pt);
$readmemh("tb/vectors/week6/ecb.hex", ref_ecb);
$readmemh("tb/vectors/week6/cbc.hex", ref_cbc);
$readmemh("tb/vectors/week6/ctr.hex", ref_ctr);
```

Antes dos testes, verifica-se se os vetores contêm valores desconhecidos (`$isunknown`). A tarefa `run_reference_test` escreve os plaintexts ou ciphertexts de referência na memória, executa a operação e compara todos os blocos lidos com os valores esperados. Os testes de decifragem carregam ciphertexts produzidos pelo software, em vez de depender exclusivamente do resultado de uma cifragem anterior do RTL.

Para cada modo são executadas operações com 1, 2 e 256 blocos, nos dois sentidos. Como o processamento dos blocos iniciais não depende da quantidade total de blocos nesses modos, é possível reutilizar o início dos arquivos de 256 blocos nos testes menores.

| Modo | Cifragem: 1 | Cifragem: 2 | Cifragem: 256 | Decifragem: 1 | Decifragem: 2 | Decifragem: 256 |
|---|---|---|---|---|---|---|
| ECB | PASS | PASS | PASS | PASS | PASS | PASS |
| CBC | PASS | PASS | PASS | PASS | PASS | PASS |
| CTR | PASS | PASS | PASS | PASS | PASS | PASS |

Os 18 cenários totalizam 1554 blocos processados e comparados, incluindo seis operações que ocupam toda a memória. O timeout global do testbench foi ampliado para 250 µs para acomodar a regressão completa.

### 7.4 Configurações inválidas

| Configuração | Resultado |
|---|---|
| NUM_BLOCKS = 0 | PASS |
| NUM_BLOCKS = 257 | PASS |
| NUM_BLOCKS = 511 | PASS |
| MODE = `010` (PCBC, não implementado) | PASS |
| MODE = `011` (CFB, não implementado) | PASS |
| MODE = `100` (OFB, não implementado) | PASS |
| MODE = `110` (reservado) | PASS |
| MODE = `111` (reservado) | PASS |

Os testes confirmaram a indicação de erro, a ausência de escritas e o contador de blocos concluídos igual a zero. Nos cinco cenários adicionais, todas as 1024 palavras da memória foram comparadas com os plaintexts previamente armazenados, verificando a preservação integral dos dados.

## 8. Como reproduzir os testes da Semana 6

Os comandos a seguir devem ser executados na raiz do repositório, no servidor com as ferramentas Synopsys configuradas. O uso do Makefile é o método recomendado.

### 8.1 Preparar o ambiente

```bash
cd ~/aes-spi
source /Tools/synopsys-scripts/snps.sh
git status -sb
which vcs
python3 --version
openssl version
```

Para reproduzir exatamente o código desta etapa, utilize a branch `w06-aes-engine-memory` ou uma revisão que contenha as implementações da Semana 6. Antes de trocar de branch, confira se não existem alterações locais pendentes.

### 8.2 Regressão completa pelo Makefile

```bash
make -n week6
make -j1 week6
```

O primeiro comando exibe as instruções da regressão sem executá-las. O segundo gera os vetores, realiza o lint do RTL e executa os testbenches da memória e do AES Engine. A execução serial evita disputas entre processos VCS por arquivos de compilação compartilhados.

| Alvo | Função |
|---|---|
| `week6_vectors` | Gera os quatro arquivos de referência |
| `lint_week6` | Executa o lint da memória, MUX e AES Engine |
| `memory_test` | Compila e simula o testbench da memória |
| `aes_engine_test` | Gera vetores, compila e simula o testbench do Engine |
| `week6` | Executa toda a regressão |
| `clean_week6` | Remove os principais binários de simulação da Semana 6 |

O alvo padrão `all: week4` foi preservado. Portanto, para esta regressão, deve-se indicar explicitamente `week6`.

Resultado final esperado:

```text
PASS: regressao RTL da Semana 6 concluida.
```

### 8.3 Execução manual — memória

Para executar apenas a memória e seu MUX:

```bash
vcs -full64 -sverilog \
  rtl/minisoc_mem/*.sv \
  tb/minisoc_memory_tb.sv \
  -top minisoc_memory_tb -o simv_memory

./simv_memory
```

Para inspecionar também os apontamentos do testbench:

```bash
vcs -full64 -sverilog +lint=all \
  rtl/minisoc_mem/*.sv \
  tb/minisoc_memory_tb.sv \
  -top minisoc_memory_tb -o simv_memory_lint \
  -l /tmp/week6_memory_lint.log
```

### 8.4 Execução manual — modelo de referência e Engine

```bash
python3 scripts/gen_week6_vectors.py
wc -l tb/vectors/week6/*.hex
head -n 2 tb/vectors/week6/*.hex
```

O resultado deve indicar 256 linhas por arquivo e 1024 linhas no total.

```bash
vcs -full64 -sverilog +lint=all \
  rtl/minisoc_aes/*.sv \
  rtl/minisoc_mem/*.sv \
  tb/minisoc_aes_top_tb.sv \
  -top minisoc_aes_top_tb -o simv_aes_top \
  -l /tmp/week6_aes_lint.log

./simv_aes_top
```

Para salvar uma nova evidência sem sobrescrever os relatórios versionados, no Bash:

```bash
set -o pipefail
./simv_aes_top 2>&1 | tee /tmp/week6_aes_test.log
```

Confira os resultados específicos:

```bash
grep -c '^PASS REF:' /tmp/week6_aes_test.log
grep -c '^PASS INVALID:' /tmp/week6_aes_test.log
grep -E '^(Lint-|Warning-|Error-)' /tmp/week6_aes_lint.log | sort | uniq -c
```

As duas contagens devem retornar 18 e 5, respectivamente. Os 15 testes dirigidos anteriores também devem passar. Os relatórios históricos ficam preservados no diretório `docs/reports/week6/`.

### 8.5 Inspeção de formas de onda no Verdi (opcional)

```bash
vcs -full64 -sverilog -debug_access+all -kdb \
  rtl/minisoc_aes/*.sv rtl/minisoc_mem/*.sv \
  tb/minisoc_aes_top_tb.sv \
  -top minisoc_aes_top_tb -o simv_aes_top_debug

./simv_aes_top_debug -ucli
```

No prompt UCLI:

```text
dump -file aes_week6.fsdb -type FSDB
dump -add / -depth 0
run
```

Em uma sessão gráfica X2Go, abrir:

```bash
verdi -dbdir simv_aes_top_debug.daidir -ssf aes_week6.fsdb &
```

Sinais recomendados para inspeção: `fsm_q`, `word_idx_q`, `block_q`, `result_q`, `dp_start`, `dp_done`, `dp_block_in`, `dp_block_out`, `chaining_q`, `counter_q`, `dp_decrypt`, `mem_addr_o`, `mem_wr_en_o` e `blocks_done_o`. Para examinar o CTR, observe `dp_decrypt = 0` nos dois sentidos e o incremento do contador após `dp_done`. A geração de ondas de toda a regressão pode produzir um arquivo grande; esta seção é um roteiro de inspeção opcional, não uma nova evidência de teste.

## 9. Resultados obtidos

| Categoria | Aprovados | Total |
|---|---:|---:|
| Memória compartilhada e MUX | 9 | 9 |
| Testes dirigidos válidos (ECB, CBC, CTR) | 12 | 12 |
| Regressão contra Python + OpenSSL | 18 | 18 |
| Configurações inválidas | 8 | 8 |
| **Total de cenários funcionais** | **47** | **47** |

A regressão do AES Engine inclui 38 cenários, dos quais 15 são testes dirigidos iniciais (12 válidos e 3 inválidos), 18 são comparações com a referência e 5 são testes inválidos adicionais. Somando os nove testes da memória, obtêm-se os 47 cenários da Semana 6.

A execução final pelo Makefile terminou em 08/12/2026, com o Engine atingindo o tempo simulado de 107446520 ps (aproximadamente 107,45 µs) e tempo de CPU de 0,820 s. O tempo simulado inclui a preparação dos dados, as operações válidas e inválidas, as leituras de verificação e os atrasos do testbench; não corresponde à latência de uma única operação AES.

### 9.1 Lint e evidências

O lint com `+lint=all` não apresentou apontamentos no RTL nos relatórios analisados. O lint com os testbenches apresentou 14 ocorrências `Lint-[NS] Null statement` na memória/MUX e 15 no Engine. Essas ocorrências correspondem a esperas e atrasos intencionais, como `@(negedge clk);`, `#0.01;` e `wait (done === 1'b1);`. Não foram observados novos avisos de incompatibilidade de largura na regressão final do Engine.

| Evidência | Descrição |
|---|---|
| [`memory_mux_test.log`](week6/memory_mux_test.log) | Testes da memória após a separação do MUX |
| [`memory_mux_lint.log`](week6/memory_mux_lint.log) | Lint da memória e MUX com testbench |
| [`memory_mux_notes.md`](week6/memory_mux_notes.md) | Registro da alteração arquitetural |
| [`aes_mux_test.log`](week6/aes_mux_test.log) | Regressão ECB/CBC após a separação do MUX |
| [`aes_ctr_test.log`](week6/aes_ctr_test.log) | Testes dirigidos incluindo CTR |
| [`aes_ctr_lint.log`](week6/aes_ctr_lint.log) | Lint após a implementação do CTR |
| [`aes_reference_test.log`](week6/aes_reference_test.log) | Regressão completa do Engine |
| [`aes_reference_lint.log`](week6/aes_reference_lint.log) | Lint da regressão completa |

O lint funcional não substitui síntese, verificação formal, análise de CDC nem análise estática de timing.

### 9.2 Histórico de desenvolvimento

| Commit | Alteração |
|---|---|
| `517b7f6` | Implementação e validação da memória compartilhada |
| `2f5e236` | Implementação do Engine e validação ECB |
| `7716e3c` | Implementação e validação CBC |
| `ddc4cfa` | Separação dos multiplexadores da memória |
| `f2dad03` | Implementação e validação CTR |
| `8ff84f6` | Validação com modelo de referência em Python |
| `ac2d13d` | Automação da regressão da Semana 6 |

## 10. Limitações e próximas etapas

- **Modos não implementados:** PCBC (`010`), CFB (`011`) e OFB (`100`) ficam para a Semana 10. Nesta versão são rejeitados pelo Engine. Essa limitação deve ser comunicada ao verificador parceiro; a comunicação ainda precisa ser confirmada.
- **Integração SPI/PLL:** os testes acessam diretamente as entradas do Engine e do MUX. Ainda não foi executado o fluxo completo de programação SPI, PLL lock, START e leitura dos resultados pelo top-level integrado.
- **CDC e comutação de clock:** o MUX de clock atual é combinacional. A exclusão mútua é uma regra de uso, não uma garantia de ausência de glitches ou metastabilidade. É necessário validar a transferência de ownership, a propagação dos comandos e dos sinais de status entre os domínios de clock.
- **Largura de NUM_BLOCKS:** o Engine recebe 9 bits. A validação do campo de 32 bits escrito via SPI precisa ser revisada na integração para evitar que valores maiores sejam truncados para valores aparentemente válidos (por exemplo, 513 para 1).
- **Segurança do CTR e CBC:** não há mecanismo de prevenção de reutilização de keystream no CTR ou de garantia de IV imprevisível na cifragem CBC. Nenhum dos modos fornece autenticação. Essas responsabilidades devem ser consideradas no sistema de uso.
- **Cobertura:** os 47 cenários são evidência de validação funcional, não cobertura exaustiva. A regressão de referência usa uma chave, IV e contador inicial fixos; não foram demonstrados testes específicos de wraparound completo, mudança de configuração durante BUSY, reset durante operação ou START concorrente.
- **Implementação física:** área, potência, frequência máxima, timing e equivalência formal não foram avaliados nesta etapa. A simulação em frequência nominal não comprova fechamento de timing ou baixo consumo.

## 11. Conclusão

A Semana 6 integrou o datapath AES-128 a um controlador multi-bloco e a uma memória compartilhada de 4 KiB. A FSM desenvolvida nesta etapa coordena a leitura de quatro palavras de 32 bits, o processamento criptográfico e a escrita in-place do resultado, reutilizando a FSM de rodadas AES da Semana 4.

Os modos ECB, CBC e CTR foram implementados e validados nos dois sentidos, com operações de 1, 2 e 256 blocos. A separação do MUX da memória tornou explícitas as responsabilidades dos blocos e facilitou a organização da futura integração. A criação do modelo de referência em Python com OpenSSL permitiu comparar os dados produzidos pelo RTL com resultados independentes, e o Makefile passou a automatizar a regressão.

Os 47 cenários funcionais aprovados e o lint analisado atendem aos critérios funcionais definidos para a Semana 6. A continuidade do projeto envolve a integração do top-level, a sequência de reset associada ao PLL e a análise dos cruzamentos entre domínios de clock, sem considerar resolvidas as limitações registradas neste relatório.

## Referências

- DV Block Guide — MiniSoC AES, v1.0.0. Seções 6, 7, 8 e 9.
- Projeto Hands-on — RTL Design Track: Acelerador AES com interface SPI e baixo consumo. Cronograma revisado, Semanas 6 e 7.
- NIST. FIPS 197 — Advanced Encryption Standard (AES).
- NIST. SP 800-38A — Recommendation for Block Cipher Modes of Operation: Methods and Techniques. Referência conceitual para ECB, CBC e CTR; a construção IV XOR contador do CTR segue especificamente o Block Guide do projeto.
- Código RTL, testbenches, modelo Python e logs versionados no repositório `aes-spi`.
