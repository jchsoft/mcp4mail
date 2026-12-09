---
title: iCloud Mail
summary: iCloud přes IMAP nepřijme heslo k Apple účtu. Vytvořte si heslo pro aplikace a použijte to.
---

iCloud Mail od poštovního programu, jako je mcp4mail, heslo k Apple účtu nikdy
nepřijme. Potřebujete **heslo pro aplikace** a k jeho vytvoření musí mít váš
Apple účet zapnuté dvoufázové ověřování (většina účtů ho už má).

## 1. Vytvořte heslo pro aplikace

1. Přihlaste se na [account.apple.com](https://account.apple.com).
2. Otevřete **Přihlášení a zabezpečení** a pak **Hesla pro aplikace**.
3. Zvolte vytvoření nového hesla, pojmenujte ho `mcp4mail` a potvrďte.
4. Zkopírujte heslo, které se zobrazí. Apple ho ukáže jen jednou.

## 2. Co vyplnit

| Nastavení     | Hodnota                                       |
|---------------|-----------------------------------------------|
| IMAP server   | `imap.mail.me.com`                            |
| Port          | `993`                                         |
| Zabezpečení   | SSL/TLS                                       |
| Uživatel      | adresa iCloud, např. `jana@icloud.com`        |
| Heslo         | heslo pro aplikace z kroku 1                  |

Když iCloud celou adresu odmítne, zkuste jen část před `@` (`jana`). Většina
účtů u Applu projde s obojím.

## Když se pořád nepřipojí

- **„Authentication failed“** – nejspíš zadáváte heslo k Apple účtu.
  Vytvořte si heslo pro aplikace podle kroku 1.
- **Fungovalo to a přestalo** – změnou hesla k Apple účtu přestanou platit
  všechna hesla pro aplikace. Vytvořte si nové.
- **Máte na iCloud+ vlastní doménu** – server zůstává `imap.mail.me.com`;
  přihlaste se adresou `@icloud.com`.

## Jak je to otestované

**Proti skutečné schránce na iCloudu jsme to zatím nezkoušeli.** iCloud běží
na standardním IMAPu, takže čtení, hledání i přílohy by měly fungovat jako
u kteréhokoli jiného serveru. Tam, kde se iCloud může lišit, mcp4mail dělá
tohle:

- **Koš se jmenuje „Deleted Messages“.** Pokud ho iCloud neoznačí jako koš,
  mcp4mail ho najde podle tohoto názvu.
- **Bez podpory MOVE.** Když ji server nemá, přesunutá nebo smazaná zpráva se
  nejdřív zkopíruje a pak smaže z původní složky.

Pokud vám něco se schránkou na iCloudu nefunguje, napište nám na
[GitHub](https://github.com/jchsoft/mcp4mail/issues).
