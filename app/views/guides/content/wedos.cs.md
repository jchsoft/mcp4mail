---
title: WEDOS
summary: Název IMAP serveru závisí na tom, na kterém serveru váš webhosting běží. Zkopírujte ho z administrace WEDOS a přihlaste se celou adresou.
---

Webhosting WEDOS nemá jeden společný IMAP server. Každý webhosting běží na
očíslovaném serveru a jeho číslo je i v adrese IMAPu, například
`wes1-imap.wedos.net`. Heslo pro aplikace tu není, stačí běžné heslo ke
schránce.

## 1. Najděte svůj IMAP server v administraci WEDOS

Přihlaste se do zákaznické administrace WEDOS, otevřete svůj **webhosting**
a podívejte se do jeho detailu. Najdete tam názvy poštovních serverů ve tvaru
`wesX-imap.wedos.net`, kde `X` je číslo vašeho serveru. Zkopírujte ten pro
IMAP.

## 2. Připravte si heslo ke schránce

Použijte heslo samotné schránky, které jste nastavili při jejím založení, ne
heslo k zákaznickému účtu WEDOS. Pokud ho neznáte, nastavte schránce
v administraci nové.

## 3. Co vyplnit

| Nastavení     | Hodnota                                          |
|---------------|--------------------------------------------------|
| IMAP server   | `wesX-imap.wedos.net` (místo `X` vaše číslo)     |
| Port          | `993`                                            |
| Zabezpečení   | SSL/TLS                                          |
| Uživatel      | **celá** adresa, např. `jana@firma.cz`           |
| Heslo         | heslo ke schránce                                |

## Když se pořád nepřipojí

- **„Server not found“** – číslo serveru nesedí. Zkopírujte název z detailu
  webhostingu znovu, znak po znaku.
- **„Authentication failed“** – nejspíš zadáváte heslo k zákaznickému účtu.
  Použijte heslo ke schránce, případně jí nastavte nové.
