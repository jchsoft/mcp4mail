---
title: Active24
summary: Pošta Active24 dnes běží na platformě Websupport. Použijte imap.websupport.cz, celou adresu a heslo ke schránce.
---

Active24 v Česku převedlo poštu na platformu Websupport, takže IMAP server
nese jméno Websupport, i když se pořád přihlašujete do Active24. Heslo pro
aplikace tu není, stačí heslo ke schránce.

## 1. Připravte si heslo ke schránce

Použijte heslo ke schránce, ne přihlašovací heslo do zákaznického centra
Active24. Pokud ho neznáte, otevřete v zákaznickém centru u své domény sekci
**E-mail** a schránce nastavte nové heslo.

## 2. Ověřte si název serveru v administraci

V detailu schránky v zákaznickém centru najdete nastavení pro poštovní
programy. U většiny účtů je IMAP server `imap.websupport.cz`. Některé starší
účty ještě ukazují `email.active24.com` – pokud je to i váš případ, použijte
ten.

## 3. Co vyplnit

| Nastavení     | Hodnota                                       |
|---------------|-----------------------------------------------|
| IMAP server   | `imap.websupport.cz`                          |
| Port          | `993`                                         |
| Zabezpečení   | SSL/TLS                                       |
| Uživatel      | **celá** adresa, např. `jana@firma.cz`        |
| Heslo         | heslo ke schránce                             |

## Když se pořád nepřipojí

- **„Authentication failed“** – zkontrolujte, že uživatelské jméno je celá
  adresa a heslo je to ke schránce, ne do zákaznického centra.
- **Server vůbec neodpovídá** – zkuste místo názvu výše ten, který vidíte
  v detailu své schránky.
