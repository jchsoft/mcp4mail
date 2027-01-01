---
title: Infomaniak
summary: Vygenerujte si heslo ke schránce v Infomaniak Manageru – přihlašovací údaje k Infomaniaku nestačí – a použijte mail.infomaniak.com.
---

Infomaniak drží přihlášení k účtu odděleně od přístupu ke schránce. Poštovní
program, jako je mcp4mail, se přihlašuje **heslem vygenerovaným pro
schránku**, ne heslem, kterým se přihlašujete do Infomaniak Manageru.

## 1. Vygenerujte heslo ke schránce

Přihlaste se do [Infomaniak Manageru](https://manager.infomaniak.com),
otevřete **Mail Service** a vyberte svou adresu. V nastavení schránky
vygenerujte nové heslo pro poštovní program, pojmenujte ho `mcp4mail`
a zkopírujte. Infomaniak ho ukáže jen jednou.

## 2. Co vyplnit

| Nastavení     | Hodnota                                       |
|---------------|-----------------------------------------------|
| IMAP server   | `mail.infomaniak.com`                         |
| Port          | `993`                                         |
| Zabezpečení   | SSL/TLS                                       |
| Uživatel      | **celá** adresa, např. `jana@firma.ch`        |
| Heslo         | heslo vygenerované v kroku 1                  |

## Když se pořád nepřipojí

- **„Authentication failed“** – nejspíš zadáváte přihlašovací heslo
  k Infomaniaku. Vygenerujte si heslo ke schránce podle kroku 1.
- **Vygenerované heslo jste ztratili** – znovu ho zobrazit nejde.
  Vygenerujte nové a použijte to.
