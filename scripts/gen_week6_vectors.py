import hashlib
import subprocess
from pathlib import Path

# Configuracoes criptograficas.
KEY = bytes.fromhex(
    "2b7e151628aed2a6abf7158809cf4f3c"
)

IV = bytes.fromhex(
    "000102030405060708090a0b0c0d0e0f"
)

COUNTER = 0x00000000FFFFFFFF

NUM_BLOCKS = 256
BLOCK_SIZE = 16

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "tb/vectors/week6"


# Executa o AES do OpenSSL.
def aes(data, mode, decrypt=False):

    cmd = [
        "openssl", "enc",
        f"-aes-128-{mode}",
        "-K", KEY.hex(),
        "-nosalt",
        "-nopad"
    ]

    if mode == "cbc":
        cmd += ["-iv", IV.hex()]

    if decrypt:
        cmd += ["-d"]

    result = subprocess.run(
        cmd,
        input=data,
        stdout=subprocess.PIPE,
        check=True
    )

    return result.stdout


# CTR conforme o Block Guide do MiniSoC.
def ctr(data):

    counter_blocks = b""

    iv_int = int.from_bytes(IV, "big")

    for i in range(len(data) // BLOCK_SIZE):

        counter = (COUNTER + i) & ((1 << 64) - 1)

        aes_input = iv_int ^ counter

        counter_blocks += aes_input.to_bytes(16, "big")

    keystream = aes(counter_blocks, "ecb")

    return bytes(
        a ^ b for a, b in zip(data, keystream)
    )


# Salva um bloco de 128 bits por linha.
def save_hex(filename, data):

    path = OUT / filename

    with path.open("w") as file:

        for i in range(0, len(data), BLOCK_SIZE):

            block = data[i:i + BLOCK_SIZE]

            file.write(block.hex() + "\n")

    print(f"Gerado: {filename}")


def main():

    OUT.mkdir(parents=True, exist_ok=True)

    # Gera 256 blocos deterministicos e variados.
    plaintext = b"".join(
        hashlib.sha256(
            f"week6-block-{i}".encode()
        ).digest()[:BLOCK_SIZE]
        for i in range(NUM_BLOCKS)
    )

    # Gera os resultados de referencia.
    ecb_ciphertext = aes(plaintext, "ecb")
    cbc_ciphertext = aes(plaintext, "cbc")
    ctr_ciphertext = ctr(plaintext)

    # Verifica a recuperacao dos dados originais.
    assert aes(ecb_ciphertext, "ecb", True) == plaintext
    assert aes(cbc_ciphertext, "cbc", True) == plaintext
    assert ctr(ctr_ciphertext) == plaintext

    # Salva os vetores para o testbench.
    save_hex("plaintext.hex", plaintext)
    save_hex("ecb.hex", ecb_ciphertext)
    save_hex("cbc.hex", cbc_ciphertext)
    save_hex("ctr.hex", ctr_ciphertext)

    print("=" * 40)
    print("PASS: modelo de referencia ECB")
    print("PASS: modelo de referencia CBC")
    print("PASS: modelo de referencia CTR")
    print(f"Blocos por arquivo: {NUM_BLOCKS}")
    print(f"Bytes por arquivo binario: {len(plaintext)}")
    print("=" * 40)


if __name__ == "__main__":
    main()
