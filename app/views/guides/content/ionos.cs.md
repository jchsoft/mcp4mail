---
title: IONOS
summary: Použijte IMAP server pro zemi, kde máte IONOS, celou adresu a heslo ke schránce – ne heslo k účtu IONOS.
---

IONOS má pro každou zemi, kde působí, vlastní poštovní server. Heslo pro
aplikace tu není, ale potřebujete heslo **ke schránce**, ne k zákaznickému
účtu IONOS.

## 1. Vyberte server pro svou zemi

| Kde jste se registrovali | IMAP server        |
|--------------------------|--------------------|
| `ionos.com` (USA)        | `imap.ionos.com`   |
| `ionos.de`               | `imap.ionos.de`    |
| `ionos.co.uk`            | `imap.ionos.co.uk` |
| jinde                    | `imap.ionos.` a koncovka daného webu, např. `imap.ionos.es` |

## 2. Připravte si heslo ke schránce

Použijte heslo, které jste schránce nastavili. Pokud ho neznáte, otevřete ve
svém účtu IONOS **Email**, vyberte schránku a nastavte jí nové heslo.

## 3. Co vyplnit

| Nastavení     | Hodnota                                       |
|---------------|-----------------------------------------------|
| IMAP server   | podle kroku 1                                 |
| Port          | `993`                                         |
| Zabezpečení   | SSL/TLS                                       |
| Uživatel      | **celá** adresa, např. `jana@firma.de`        |
| Heslo         | heslo ke schránce                             |

## Když se pořád nepřipojí

- **„Authentication failed“** – nejspíš zadáváte heslo k účtu IONOS.
  Použijte heslo ke schránce z kroku 2.
- **Server vůbec neodpovídá** – zkontrolujte, že koncovka serveru odpovídá
  webu IONOS, kde jste schránku koupili.
