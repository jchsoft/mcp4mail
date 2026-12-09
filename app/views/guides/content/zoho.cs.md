---
title: Zoho Mail
summary: Zapněte přístup přes IMAP v nastavení Zoho Mail, vytvořte heslo pro aplikace v Zoho Accounts a vyberte server pro svůj region.
---

Než se k Zoho Mail připojí poštovní program, potřebuje dvě věci: zapnutý
přístup přes IMAP u vaší schránky a **heslo pro aplikace**, pokud máte u účtu
Zoho dvoufázové ověřování. Název serveru navíc závisí na tom, kde je váš účet
hostovaný. Názvy položek uvádíme anglicky, jak je Zoho ukazuje.

## 1. Zapněte přístup přes IMAP

1. Přihlaste se do [Zoho Mail](https://mail.zoho.eu) a otevřete **Settings**.
2. Přejděte do **Mail Accounts** a klikněte na svou adresu.
3. V části **IMAP** zaškrtněte **IMAP Access** a uložte.

## 2. Vytvořte heslo pro aplikace

Hesla pro aplikace se nevytvářejí v nastavení pošty, ale v Zoho Accounts.
Otevřete [accounts.zoho.eu](https://accounts.zoho.eu) (nebo
`accounts.zoho.com`), přejděte do **Security**, pak **App Passwords**
a zvolte **Generate New Password**. Pojmenujte ho `mcp4mail` a zkopírujte
heslo, které se zobrazí.

## 3. Vyberte server pro svůj účet

| Váš účet                                        | IMAP server        |
|-------------------------------------------------|--------------------|
| Bezplatný, EU (přihlašujete se na `zoho.eu`)    | `imap.zoho.eu`     |
| Bezplatný, jinde (`zoho.com`)                   | `imap.zoho.com`    |
| Placený na vlastní doméně, EU                   | `imappro.zoho.eu`  |
| Placený na vlastní doméně, jinde                | `imappro.zoho.com` |

Přesný server pro váš účet ukazuje i část **IMAP** z kroku 1. Pokud se od
tabulky liší, použijte ten.

## 4. Co vyplnit

| Nastavení     | Hodnota                                       |
|---------------|-----------------------------------------------|
| IMAP server   | podle kroku 3                                 |
| Port          | `993`                                         |
| Zabezpečení   | SSL/TLS                                       |
| Uživatel      | **celá** adresa, např. `jana@zoho.eu`         |
| Heslo         | heslo pro aplikace z kroku 2                  |

## Když se pořád nepřipojí

- **„IMAP is disabled“** – přístup přes IMAP je pořád vypnutý; zopakujte
  krok 1.
- **„Authentication failed“** – použijte heslo pro aplikace a zkontrolujte,
  že server odpovídá vašemu regionu a tarifu z kroku 3.
