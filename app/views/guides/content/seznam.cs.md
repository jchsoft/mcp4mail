---
title: Seznam.cz (Email.cz)
summary: IMAP je ve výchozím stavu vypnutý. Zapněte ho v nastavení Seznamu a přihlaste se celou adresou.
---

Seznam Email má IMAP **vypnutý**, dokud ho sami nezapnete. Do té doby odmítne
přihlášení každému poštovnímu programu, mcp4mail nevyjímaje, a to i se
správným heslem. Zapnutí zabere minutu.

## 1. Zapněte IMAP v Seznamu

1. Přihlaste se na [email.seznam.cz](https://email.seznam.cz).
2. Otevřete **Nastavení** (ozubené kolečko vpravo nahoře).
3. Přejděte do části **Poštovní klienti** (někde uvedená jako POP3/IMAP).
4. Zapněte **přístup přes IMAP** a uložte.

## 2. Zjistěte, jestli potřebujete heslo pro aplikace

Pokud máte u účtu Seznam zapnuté **dvoufázové ověření**, běžné heslo přes IMAP
neprojde. V nastavení zabezpečení účtu si vytvořte **heslo pro aplikace**
(*Hesla pro aplikace*) a použijte to. Bez dvoufázového ověření stačí vaše
běžné heslo k Seznamu.

## 3. Co vyplnit

| Nastavení     | Hodnota                                       |
|---------------|-----------------------------------------------|
| IMAP server   | `imap.seznam.cz`                              |
| Port          | `993`                                         |
| Zabezpečení   | SSL/TLS                                       |
| Uživatel      | **celá** adresa, např. `jana@seznam.cz`       |
| Heslo         | heslo k Seznamu, nebo heslo pro aplikace      |

Uživatelské jméno je celá adresa i s `@seznam.cz` (případně `@email.cz`,
`@post.cz`, `@spoluzaci.cz`). Samotnou část před `@` Seznam odmítne.

## Když se pořád nepřipojí

- **„Authentication failed“ hned po zapnutí IMAPu** – Seznamu může pár minut
  trvat, než změnu provede. Chvíli počkejte a zkuste to znovu.
- **Fungovalo to a přestalo** – nejspíš jste mezitím zapnuli dvoufázové
  ověření. Vytvořte si heslo pro aplikace podle kroku 2.
- **Máte na Seznamu vlastní doménu** – server zůstává `imap.seznam.cz`
  a uživatelem je pořád celá adresa na vaší doméně.

## Jak je to otestované

**Proti skutečné schránce na Seznamu jsme to zatím nezkoušeli.** Seznam běží
na standardním IMAPu, takže čtení, hledání i přílohy by měly fungovat jako
u kteréhokoli jiného serveru. Tam, kde se Seznam může lišit, mcp4mail dělá
tohle:

- **Složky s českými názvy.** Pokud Seznam neoznačí koš a koncepty, mcp4mail
  je najde podle názvu, i českého (*Koš*, *Koncepty*).
- **Bez podpory MOVE.** Když ji server nemá, přesunutá nebo smazaná zpráva se
  nejdřív zkopíruje a pak smaže z původní složky.

Pokud vám něco se schránkou na Seznamu nefunguje, napište nám na
[GitHub](https://github.com/jchsoft/mcp4mail/issues).
