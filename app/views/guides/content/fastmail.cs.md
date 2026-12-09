---
title: Fastmail
summary: Fastmail přes IMAP přijímá jen hesla pro aplikace. Vytvořte si ho v části Privacy & Security a přihlaste se celou adresou.
---

Fastmail poštovní program s běžným heslem nikdy nepustí. Potřebujete **heslo
pro aplikace** s přístupem k IMAPu. Fastmail česky neumí, proto uvádíme
anglické názvy položek.

## 1. Vytvořte heslo pro aplikace

1. Přihlaste se do [Fastmailu](https://app.fastmail.com) a otevřete
   **Settings**.
2. Přejděte do **Privacy & Security** a pak **Connected apps & API tokens**.
3. Zvolte **Manage app passwords and access** a pak **New app password**.
4. Pojmenujte ho `mcp4mail` a dejte mu přístup **Mail (IMAP/POP/SMTP)**.
5. Zkopírujte heslo, které se zobrazí. Fastmail ho ukáže jen jednou.

## 2. Co vyplnit

| Nastavení     | Hodnota                                       |
|---------------|-----------------------------------------------|
| IMAP server   | `imap.fastmail.com`                           |
| Port          | `993`                                         |
| Zabezpečení   | SSL/TLS                                       |
| Uživatel      | **celá** adresa, např. `jana@fastmail.com`    |
| Heslo         | heslo pro aplikace z kroku 1                  |

## Když se pořád nepřipojí

- **„Authentication failed“** – zkontrolujte, že má heslo pro aplikace
  přístup k IMAPu a že jste nevložili běžné heslo k Fastmailu.
- **Máte na Fastmailu vlastní doménu** – server zůstává `imap.fastmail.com`;
  uživatelem je adresa, kterou se do Fastmailu přihlašujete.
