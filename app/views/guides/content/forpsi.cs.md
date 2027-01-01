---
title: Forpsi
summary: Žádné heslo pro aplikace, nic se nezapíná. Stačí imap.forpsi.com, celá adresa a heslo ke schránce.
---

Schránky na Forpsi jsou na IMAP připravené od začátku. Potřebujete jen heslo
ke schránce, ne heslo pro aplikace ani heslo k zákaznickému účtu Forpsi.

## 1. Připravte si heslo ke schránce

Použijte heslo, které jste nastavili samotné schránce. Pokud ho neznáte,
přihlaste se do administrace Forpsi, u své domény otevřete **E-maily**
a schránce nastavte nové heslo.

## 2. Co vyplnit

| Nastavení     | Hodnota                                       |
|---------------|-----------------------------------------------|
| IMAP server   | `imap.forpsi.com`                             |
| Port          | `993`                                         |
| Zabezpečení   | SSL/TLS                                       |
| Uživatel      | **celá** adresa, např. `jana@firma.cz`        |
| Heslo         | heslo ke schránce                             |

Server je `imap.forpsi.com` bez ohledu na to, jakou máte doménu.

## Když se pořád nepřipojí

- **„Authentication failed“** – zkontrolujte, že uživatelské jméno je celá
  adresa i s doménou a že zadáváte heslo ke schránce.
- **Schránku jste právě založili** – dejte Forpsi pár minut na její
  zprovoznění a zkuste to znovu.
