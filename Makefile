VCS = vcs -full64 -sverilog

# ==============================
# RTL - Semana 2
# ==============================

SBOX       = rtl/minisoc_aes/minisoc_aes_sbox.sv
SUBBYTES   = rtl/minisoc_aes/minisoc_aes_sub_bytes.sv
SHIFTROWS  = rtl/minisoc_aes/minisoc_aes_shift_rows.sv

# ==============================
# RTL - Semana 3
# ==============================

MIXCOLUMNS     = rtl/minisoc_aes/minisoc_aes_mix_columns.sv
ADDROUNDKEY    = rtl/minisoc_aes/minisoc_aes_add_round_key.sv
INV_SBOX       = rtl/minisoc_aes/minisoc_aes_inv_sbox.sv
INVSUBBYTES    = rtl/minisoc_aes/minisoc_aes_inv_sub_bytes.sv
INVSHIFTROWS   = rtl/minisoc_aes/minisoc_aes_inv_shift_rows.sv
INVMIXCOLUMNS  = rtl/minisoc_aes/minisoc_aes_inv_mix_columns.sv

# ==============================
# RTL - Semana 4
# ==============================

KEYEXP = rtl/minisoc_aes/minisoc_aes_key_exp.sv
AES_DP = rtl/minisoc_aes/minisoc_aes_dp.sv

# ==============================
# Testbenches - Semana 2
# ==============================

SBOX_TB      = tb/minisoc_aes_sbox_tb.sv
SUBBYTES_TB  = tb/minisoc_aes_sub_bytes_tb.sv
SHIFTROWS_TB = tb/minisoc_aes_shift_rows_tb.sv

# ==============================
# Testbenches - Semana 3
# ==============================

MIXCOLUMNS_TB    = tb/minisoc_aes_mix_columns_tb.sv
ADDROUNDKEY_TB   = tb/minisoc_aes_add_round_key_tb.sv
INVSUBBYTES_TB   = tb/minisoc_aes_inv_sub_bytes_tb.sv
INVSHIFTROWS_TB  = tb/minisoc_aes_inv_shift_rows_tb.sv
INVMIXCOLUMNS_TB = tb/minisoc_aes_inv_mix_columns_tb.sv

# ==============================
# Testbenches - Semana 4
# ==============================

KEYEXP_TB      = tb/minisoc_aes_key_exp_tb.sv
AES_ENCRYPT_TB = tb/minisoc_aes_dp_encrypt_tb.sv
AES_DECRYPT_TB = tb/minisoc_aes_dp_decrypt_tb.sv


.PHONY: all week1 week2 week3 week4 \
        lint_week2 lint_week3 lint_week4 \
        sbox_test subbytes_test shiftrows_test \
        mixcolumns_test addroundkey_test \
        invsubbytes_test invshiftrows_test invmixcolumns_test \
        keyexp_test aes_encrypt_test aes_decrypt_test \
        clean


all: week4


# ==============================
# Semana 2
# ==============================

week2: lint_week2 sbox_test subbytes_test shiftrows_test
	@echo "===================================="
	@echo "PASS: Semana 2 concluida com sucesso."
	@echo "===================================="


lint_week2:
	$(VCS) +lint=all $(SBOX) $(SUBBYTES) $(SHIFTROWS) -o simv_week2_lint


sbox_test:
	$(VCS) $(SBOX) $(SBOX_TB) -o simv_sbox_tb
	./simv_sbox_tb


subbytes_test:
	$(VCS) $(SBOX) $(SUBBYTES) $(SUBBYTES_TB) -o simv_subbytes_tb
	./simv_subbytes_tb


shiftrows_test:
	$(VCS) $(SHIFTROWS) $(SHIFTROWS_TB) -o simv_shiftrows_tb
	./simv_shiftrows_tb


# ==============================
# Semana 3
# ==============================

week3: lint_week3 \
       sbox_test subbytes_test shiftrows_test \
       mixcolumns_test addroundkey_test \
       invsubbytes_test invshiftrows_test invmixcolumns_test
	@echo "===================================="
	@echo "PASS: regressao RTL da Semana 3 concluida com sucesso."
	@echo "===================================="


lint_week3:
	$(VCS) +lint=all \
	$(SBOX) \
	$(SUBBYTES) \
	$(SHIFTROWS) \
	$(MIXCOLUMNS) \
	$(ADDROUNDKEY) \
	$(INV_SBOX) \
	$(INVSUBBYTES) \
	$(INVSHIFTROWS) \
	$(INVMIXCOLUMNS) \
	-o simv_week3_lint


mixcolumns_test:
	$(VCS) $(MIXCOLUMNS) $(MIXCOLUMNS_TB) -o simv_mixcolumns_tb
	./simv_mixcolumns_tb


addroundkey_test:
	$(VCS) $(ADDROUNDKEY) $(ADDROUNDKEY_TB) -o simv_addroundkey_tb
	./simv_addroundkey_tb


invsubbytes_test:
	$(VCS) $(INV_SBOX) $(INVSUBBYTES) $(INVSUBBYTES_TB) -o simv_invsubbytes_tb
	./simv_invsubbytes_tb


invshiftrows_test:
	$(VCS) $(INVSHIFTROWS) $(INVSHIFTROWS_TB) -o simv_invshiftrows_tb
	./simv_invshiftrows_tb


invmixcolumns_test:
	$(VCS) $(INVMIXCOLUMNS) $(INVMIXCOLUMNS_TB) -o simv_invmixcolumns_tb
	./simv_invmixcolumns_tb


# ==============================
# Semana 4
# ==============================

week4: lint_week4 \
       keyexp_test \
       aes_encrypt_test \
       aes_decrypt_test
	@echo "=============================================="
	@echo "PASS: regressao RTL da Semana 4 concluida."
	@echo "=============================================="


lint_week4:
	$(VCS) +lint=all \
	$(SBOX) \
	$(INV_SBOX) \
	$(SUBBYTES) \
	$(SHIFTROWS) \
	$(MIXCOLUMNS) \
	$(INVSUBBYTES) \
	$(INVSHIFTROWS) \
	$(INVMIXCOLUMNS) \
	$(ADDROUNDKEY) \
	$(KEYEXP) \
	$(AES_DP) \
	-o simv_week4_lint


keyexp_test:
	$(VCS) \
	$(SBOX) \
	$(KEYEXP) \
	$(KEYEXP_TB) \
	-o simv_keyexp_tb
	./simv_keyexp_tb


aes_encrypt_test:
	$(VCS) \
	$(SBOX) \
	$(INV_SBOX) \
	$(SUBBYTES) \
	$(SHIFTROWS) \
	$(MIXCOLUMNS) \
	$(INVSUBBYTES) \
	$(INVSHIFTROWS) \
	$(INVMIXCOLUMNS) \
	$(ADDROUNDKEY) \
	$(KEYEXP) \
	$(AES_DP) \
	$(AES_ENCRYPT_TB) \
	-o simv_dp_encrypt
	./simv_dp_encrypt


aes_decrypt_test:
	$(VCS) \
	$(SBOX) \
	$(INV_SBOX) \
	$(SUBBYTES) \
	$(SHIFTROWS) \
	$(MIXCOLUMNS) \
	$(INVSUBBYTES) \
	$(INVSHIFTROWS) \
	$(INVMIXCOLUMNS) \
	$(ADDROUNDKEY) \
	$(KEYEXP) \
	$(AES_DP) \
	$(AES_DECRYPT_TB) \
	-o simv_dp_decrypt
	./simv_dp_decrypt


# ==============================
# Semana 1
# ==============================

week1:
	$(VCS) rtl/porta_and.sv tb/porta_and_tb.sv -o simv
	./simv


# ==============================
# Limpeza
# ==============================

clean: clean_week5 clean_week6 clean_week7
	rm -rf simv simv.daidir \
	       simv_sbox_tb simv_sbox_tb.daidir \
	       simv_subbytes_tb simv_subbytes_tb.daidir \
	       simv_shiftrows_tb simv_shiftrows_tb.daidir \
	       simv_mixcolumns_tb simv_mixcolumns_tb.daidir \
	       simv_addroundkey_tb simv_addroundkey_tb.daidir \
	       simv_invsubbytes_tb simv_invsubbytes_tb.daidir \
	       simv_invshiftrows_tb simv_invshiftrows_tb.daidir \
	       simv_invmixcolumns_tb simv_invmixcolumns_tb.daidir \
	       simv_keyexp_tb simv_keyexp_tb.daidir \
	       simv_dp_encrypt simv_dp_encrypt.daidir \
	       simv_dp_decrypt simv_dp_decrypt.daidir \
	       simv_week2_lint simv_week2_lint.daidir \
	       simv_week3_lint simv_week3_lint.daidir \
	       simv_week4_lint simv_week4_lint.daidir \
	       simv_dp_lint simv_dp_lint.daidir \
	       simv_keyexp_lint simv_keyexp_lint.daidir \
	       csrc ucli.key spyglass.out *.log


# ==============================
# RTL - Semana 5
# ==============================

SPI = rtl/minisoc_spi/minisoc_spi.sv
PLL = rtl/minisoc_pll/minisoc_pll_mock.sv

# ==============================
# Testbenches - Semana 5
# ==============================

SPI_TB     = tb/minisoc_spi_tb.sv
PLL_TB     = tb/minisoc_pll_mock_tb.sv
SPI_PLL_TB = tb/minisoc_spi_pll_tb.sv

.PHONY: week5 lint_week5 spi_test pll_test spi_pll_test clean_week5

# ==============================
# Semana 5
# ==============================

week5: lint_week5 spi_test pll_test spi_pll_test
	@echo "=============================================="
	@echo "PASS: regressao RTL da Semana 5 concluida."
	@echo "=============================================="

lint_week5:
	$(VCS) +lint=all $(SPI) -o simv_week5_spi_lint
	$(VCS) +lint=all $(PLL) -o simv_week5_pll_lint

spi_test:
	$(VCS) $(SPI) $(SPI_TB) -o simv_spi_tb
	./simv_spi_tb

pll_test:
	$(VCS) $(PLL) $(PLL_TB) -o simv_pll_tb
	./simv_pll_tb

spi_pll_test:
	$(VCS) $(SPI) $(PLL) $(SPI_PLL_TB) -o simv_spi_pll_tb
	./simv_spi_pll_tb

clean_week5:
	rm -rf simv_week5_spi_lint simv_week5_spi_lint.daidir
	rm -rf simv_week5_pll_lint simv_week5_pll_lint.daidir
	rm -rf simv_spi_lint simv_spi_lint.daidir
	rm -rf simv_pll_lint simv_pll_lint.daidir
	rm -rf simv_spi_tb simv_spi_tb.daidir
	rm -rf simv_pll_tb simv_pll_tb.daidir
	rm -rf simv_spi_pll_tb simv_spi_pll_tb.daidir


# ==============================
# RTL - Semana 6
# ==============================

MEMORY = rtl/minisoc_mem/minisoc_memory.sv
MEM_MUX = rtl/minisoc_mem/minisoc_mem_mux.sv
AES_TOP = rtl/minisoc_aes/minisoc_aes_top.sv

AES_RTL = $(SBOX) $(SUBBYTES) $(SHIFTROWS) \
          $(MIXCOLUMNS) $(ADDROUNDKEY) \
          $(INV_SBOX) $(INVSUBBYTES) \
          $(INVSHIFTROWS) $(INVMIXCOLUMNS) \
          $(KEYEXP) $(AES_DP) $(AES_TOP)

MEM_RTL = $(MEMORY) $(MEM_MUX)

# ==============================
# Testbenches - Semana 6
# ==============================

MEMORY_TB = tb/minisoc_memory_tb.sv
AES_TOP_TB = tb/minisoc_aes_top_tb.sv

.PHONY: week6 week6_vectors lint_week6 \
        memory_test aes_engine_test clean_week6

.NOTPARALLEL: week6

# ==============================
# Semana 6
# ==============================

week6: lint_week6 memory_test aes_engine_test
	@echo "=============================================="
	@echo "PASS: regressao RTL da Semana 6 concluida."
	@echo "=============================================="

week6_vectors:
	python3 scripts/gen_week6_vectors.py

lint_week6:
	$(VCS) +lint=all $(MEM_RTL) -top minisoc_memory -o simv_week6_mem_lint
	$(VCS) +lint=all $(MEM_RTL) -top minisoc_mem_mux -o simv_week6_mux_lint
	$(VCS) +lint=all $(AES_RTL) -top minisoc_aes_top -o simv_week6_aes_lint

memory_test:
	$(VCS) $(MEM_RTL) $(MEMORY_TB) -top minisoc_memory_tb -o simv_memory
	./simv_memory

aes_engine_test: week6_vectors
	$(VCS) $(AES_RTL) $(MEM_RTL) $(AES_TOP_TB) -top minisoc_aes_top_tb -o simv_aes_top
	./simv_aes_top

clean_week6:
	rm -rf simv_week6_mem_lint simv_week6_mem_lint.daidir
	rm -rf simv_week6_mux_lint simv_week6_mux_lint.daidir
	rm -rf simv_week6_aes_lint simv_week6_aes_lint.daidir
	rm -rf simv_memory simv_memory.daidir
	rm -rf simv_aes_top simv_aes_top.daidir
	rm -rf simv_aes_top_lint simv_aes_top_lint.daidir

# ==============================
# RTL - Semana 7
# ==============================

CDC_CMD = rtl/minisoc_cdc/minisoc_cdc_cmd.sv
CDC_STATUS = rtl/minisoc_cdc/minisoc_cdc_status.sv
RESET_CTRL = rtl/minisoc_reset/minisoc_reset_ctrl.sv
TOP = rtl/minisoc_top.sv

WEEK7_RTL = $(SPI) $(PLL) $(MEMORY) $(MEM_MUX) \
            $(AES_RTL) $(CDC_CMD) $(CDC_STATUS) \
            $(RESET_CTRL) $(TOP)

# Testbenches - Semana 7

CDC_CMD_TB = tb/minisoc_cdc_cmd_tb.sv
CDC_STATUS_TB = tb/minisoc_cdc_status_tb.sv
RESET_CTRL_TB = tb/minisoc_reset_ctrl_tb.sv
TOP_RESET_TB = tb/minisoc_top_reset_tb.sv

.PHONY: week7 lint_week7 spi_cdc_test \
        cdc_cmd_test cdc_status_test \
        reset_ctrl_test top_reset_test clean_week7

.NOTPARALLEL: week7

# ==============================
# Regressao Semana 7
# ==============================

week7: lint_week7 spi_cdc_test spi_pll_test \
       cdc_cmd_test cdc_status_test \
       reset_ctrl_test top_reset_test
	@echo "=============================================="
	@echo "PASS: Semana 7 concluida com sucesso."
	@echo "=============================================="

# ==============================
# Lint
# ==============================

lint_week7:
	$(VCS) +lint=all $(SPI) -top minisoc_spi -o simv_week7_spi_lint
	$(VCS) +lint=all $(CDC_CMD) -top minisoc_cdc_cmd -o simv_week7_cmd_lint
	$(VCS) +lint=all $(CDC_STATUS) -top minisoc_cdc_status -o simv_week7_status_lint
	$(VCS) +lint=all $(RESET_CTRL) -top minisoc_reset_ctrl -o simv_week7_reset_lint
	$(VCS) +lint=all $(WEEK7_RTL) -top minisoc_top -o simv_week7_top_lint

# ==============================
# Testes
# ==============================

spi_cdc_test:
	$(VCS) $(SPI) $(SPI_TB) -top minisoc_spi_tb -o simv_week7_spi_tb
	./simv_week7_spi_tb

cdc_cmd_test:
	$(VCS) $(CDC_CMD) $(CDC_CMD_TB) -top minisoc_cdc_cmd_tb -o simv_week7_cdc_cmd_tb
	./simv_week7_cdc_cmd_tb

cdc_status_test:
	$(VCS) $(CDC_STATUS) $(CDC_STATUS_TB) -top minisoc_cdc_status_tb -o simv_week7_cdc_status_tb
	./simv_week7_cdc_status_tb

reset_ctrl_test:
	$(VCS) $(RESET_CTRL) $(RESET_CTRL_TB) -top minisoc_reset_ctrl_tb -o simv_week7_reset_tb
	./simv_week7_reset_tb

top_reset_test:
	$(VCS) $(WEEK7_RTL) $(TOP_RESET_TB) -top minisoc_top_reset_tb -o simv_week7_top_reset
	./simv_week7_top_reset

# ==============================
# Limpeza
# ==============================

clean_week7:
	rm -rf simv_week7_* simv_week7_*.daidir

