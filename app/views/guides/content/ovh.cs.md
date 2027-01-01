---
title: OVHcloud
summary: Schránky MX Plan používají ssl0.ovh.net, celou adresu a heslo ke schránce. Email Pro má očíslovaný server.
---

Schránky OVHcloud fungují přes IMAP bez zapínání čehokoli a bez hesla pro
aplikace. Který server použijete, záleží na tom, jaký poštovní produkt máte.

## 1. Zjistěte, jaký poštovní produkt máte

V OVHcloud Control Panelu otevřete **Web Cloud** a pak **Emails**. U domény
uvidíte název produktu:

- **MX Plan** (schránky, které jsou součástí webhostingu) – server je
  `ssl0.ovh.net`.
- **Email Pro** – server je očíslovaný, třeba `pro1.mail.ovh.net`. Přesný
  název najdete na záložce **General information** daného produktu.

## 2. Připravte si heslo ke schránce

Použijte heslo ke schránce, ne k účtu OVHcloud. Nové heslo schránce nastavíte
v Control Panelu.

## 3. Co vyplnit

| Nastavení     | Hodnota                                                  |
|---------------|----------------------------------------------------------|
| IMAP server   | `ssl0.ovh.net` (MX Plan) nebo váš `pro….mail.ovh.net`    |
| Port          | `993`                                                    |
| Zabezpečení   | SSL/TLS                                                  |
| Uživatel      | **celá** adresa, např. `jana@firma.fr`                   |
| Heslo         | heslo ke schránce                                        |

## Když se pořád nepřipojí

- **„Authentication failed“** – zkontrolujte, že uživatelské jméno je celá
  adresa a heslo je to ke schránce.
- **Máte Email Pro a `ssl0.ovh.net` neodpovídá** – použijte očíslovaný
  server z kroku 1.
