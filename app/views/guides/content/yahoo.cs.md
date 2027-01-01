---
title: Yahoo Mail
summary: Yahoo přes IMAP nepřijme běžné heslo. Vytvořte si heslo pro aplikace v Account Security a použijte to.
---

Yahoo Mail nedovolí poštovním programům přihlásit se běžným heslem.
Potřebujete **heslo pro aplikace**. Yahoo česky neumí, proto uvádíme anglické
názvy položek.

## 1. Vytvořte heslo pro aplikace

1. Přihlaste se do Yahoo a otevřete stránku
   [Account Security](https://login.yahoo.com/account/security).
2. V části **External connections** zvolte **Create app password**.
3. Pojmenujte ho `mcp4mail` a zvolte **Generate password**.
4. Zkopírujte heslo, které se zobrazí. Yahoo ho ukáže jen jednou.

## 2. Co vyplnit

| Nastavení     | Hodnota                                       |
|---------------|-----------------------------------------------|
| IMAP server   | `imap.mail.yahoo.com`                         |
| Port          | `993`                                         |
| Zabezpečení   | SSL/TLS                                       |
| Uživatel      | **celá** adresa, např. `jana@yahoo.com`       |
| Heslo         | heslo pro aplikace z kroku 1                  |

## Když se pořád nepřipojí

- **„Authentication failed“** – nejspíš zadáváte běžné heslo k Yahoo.
  Vytvořte si heslo pro aplikace podle kroku 1.
- **Fungovalo to a přestalo** – heslo pro aplikace mohlo být v Account
  Security zrušené. Vytvořte si nové.
