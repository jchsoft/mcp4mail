---
title: Gmail
summary: Gmail přes IMAP nepřijme heslo k účtu Google. Zapněte dvoufázové ověření, vytvořte heslo aplikace a použijte to.
---

Gmail od poštovního programu, jako je mcp4mail, heslo k účtu Google nikdy
nepřijme. Potřebujete **heslo aplikace** a to Google dovolí vytvořit, až když
máte zapnuté **dvoufázové ověření**.

## 1. Zapněte dvoufázové ověření

Otevřete
[myaccount.google.com/signinoptions/twosv](https://myaccount.google.com/signinoptions/twosv),
případně se přihlaste, a podle pokynů dvoufázové ověření zapněte.

Pokud ho už zapnuté máte, tenhle krok přeskočte.

## 2. Vytvořte heslo aplikace

1. Otevřete
   [myaccount.google.com/apppasswords](https://myaccount.google.com/apppasswords).
2. Pojmenujte ho `mcp4mail` a zvolte **Vytvořit**.
3. Zkopírujte šestnáctipísmenné heslo, které se zobrazí. Google ho ukáže jen
   jednou; na mezerách nezáleží.

Jděte raději přes tyhle dva odkazy než přes menu: Google stránky účtu často
přejmenovává a položku „Hesla aplikací“ už na stránce Zabezpečení nenajdete.

## 3. Co vyplnit

| Nastavení     | Hodnota                                          |
|---------------|--------------------------------------------------|
| IMAP server   | `imap.gmail.com`                                 |
| Port          | `993`                                            |
| Zabezpečení   | SSL/TLS                                          |
| Uživatel      | celá adresa Gmailu, např. `jana@gmail.com`       |
| Heslo         | heslo aplikace z kroku 2                         |

## Když se pořád nepřipojí

- **„Invalid credentials“** – nejspíš zadáváte heslo k účtu Google. Vytvořte
  si heslo aplikace podle kroku 2.
- **Fungovalo to a přestalo** – změnou hesla k účtu Google přestanou platit
  všechna hesla aplikací. Vytvořte si nové.

### „Nastavení, které hledáte, pro váš účet není k dispozici.“

V angličtině: *„The setting you are looking for is not available for your
account.“*

Tuhle hlášku Google ukáže na
[myaccount.google.com/apppasswords](https://myaccount.google.com/apppasswords),
když váš účet hesla aplikací zatím mít nemůže.

1. Nejčastěji je vypnuté dvoufázové ověření. Otevřete
   [myaccount.google.com/signinoptions/twosv](https://myaccount.google.com/signinoptions/twosv),
   zapněte ho a vraťte se na stránku s hesly aplikací.
2. Pokud dvoufázové ověření zapnuté máte, nejspíš se přihlašujete jen
   přístupovými klíči nebo bezpečnostními klíči, případně je váš účet
   v Programu pokročilé ochrany. Takový účet hesla aplikací mít nemůže, dokud
   na stejné stránce dvoufázového ověření nepřidáte další druhý krok, třeba
   aplikaci Google Authenticator.

Pokud už samotná stránka dvoufázového ověření hlásí, že není povolené,
pokračujte další částí.

### „Dvoufázové ověření pro tento účet není povoleno“

Celá hláška zní: *„Dvoufázové ověření pro tento účet není povoleno – Dokud
administrátor nepovolí dvoufázové ověření, nebude možné ho zapnout.“*
V angličtině: *„2-Step Verification is not allowed for this account.“*

Váš účet patří organizaci na Google Workspace a její administrátor
dvoufázové ověření nepovolil. Sami ho zapnout nemůžete; pošlete
administrátorovi postup níže.

**Je to účet Workspace?** Ano, pokud máte adresu na vlastní doméně (třeba
`jana@vasefirma.cz`, ne `@gmail.com`) a poštu vám hostuje Google.

<h3 id="for-the-google-workspace-administrator">Pro správce Google Workspace</h3>

V závorce jsou názvy položek v anglické verzi konzole.

Povolte dvoufázové ověření:

1. Otevřete
   [admin.google.com/ac/security/2sv](https://admin.google.com/ac/security/2sv)
   (**Zabezpečení** → **Ověření** → **Dvoufázové ověření**; *Security →
   Authentication → 2-Step Verification*).
2. Vyberte celou organizaci, nebo jen organizační jednotku daného uživatele.
3. Zaškrtněte **Povolit uživatelům zapnout dvoufázové ověření** (*Allow users
   to turn on 2-Step Verification*). **Vynucení** může zůstat **Vypnuto**
   a **Metody** na **Libovolná**.
4. Zvolte **Uložit**. Změna se k uživateli dostane za pár minut, někdy
   i později.

Povolte přístup přes IMAP:

1. V [admin.google.com](https://admin.google.com) otevřete **Aplikace** →
   **Google Workspace** → **Gmail** → **Přístup koncových uživatelů**
   (*Apps → Google Workspace → Gmail → End User Access*).
2. Vyberte organizační jednotku uživatele.
3. V části **Přístup přes POP a IMAP** (*POP and IMAP access*) zaškrtněte
   **Povolit přístup IMAP pro všechny uživatele** a povolte libovolného
   klienta IMAP. Když přístup omezíte jen na poštovní klienty s OAuth,
   mcp4mail, který se přihlašuje heslem aplikace, se nepřipojí.
4. Uložte.

Pak už si uživatel zapne dvoufázové ověření, vytvoří heslo aplikace
a připojí se s nastavením výše.
