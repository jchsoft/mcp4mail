# Self-hosting mcp4mail

Run mcp4mail on your own machine or server and your IMAP credentials never leave it: they sit, encrypted,
in your own PostgreSQL and are used only to talk to your own mail provider.

## Quick start with Docker Compose

```bash
git clone https://github.com/jchsoft/mcp4mail.git
cd mcp4mail
cp .env.example .env     # fill in the values below
docker compose up -d
```

This builds the production image and starts two containers: `app` (Rails behind Thruster, with Solid Queue
running inside Puma) and `db` (PostgreSQL 17). On boot the app creates and migrates its four databases
(primary, cache, queue, cable). Data lives in the `postgres` and `storage` volumes.

The app is published on `localhost:${MCP4MAIL_PORT}` (8080 by default) over plain HTTP. **Put a reverse
proxy that terminates TLS in front of it** (Caddy, nginx, Traefik, a Cloudflare tunnel): OAuth 2.1 and every
MCP client require https. The app assumes it runs behind such a proxy and marks its cookies secure.

Then open your public URL, create an account, connect a mailbox and follow the **Connect AI** page.

## Environment variables

| Variable | Required | What it is |
| --- | --- | --- |
| `HITCH_RESOURCE_URI` | yes | The public URL of the MCP endpoint, e.g. `https://mail.example.org/mcp`. See below. |
| `SECRET_KEY_BASE` | yes | Signs sessions and cookies. `openssl rand -hex 64`. |
| `MCP4MAIL_DATABASE_PASSWORD` | yes | Password of the `mcp4mail` PostgreSQL user. `openssl rand -hex 32`. |
| `ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY` | recommended | Encrypts stored mailbox passwords. Unset, derived from `SECRET_KEY_BASE`. |
| `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY` | recommended | Generated together with the primary key. |
| `ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT` | recommended | Generated together with the primary key. |
| `MCP4MAIL_DATABASE_HOST` | outside Compose | PostgreSQL host; Compose sets it to `db`. Empty means the local socket. |
| `MCP4MAIL_PORT` | no | Host port the app is published on (Compose only). Default `8080`. |
| `SOLID_QUEUE_IN_PUMA` | no | Run background jobs as threads inside the web process. Compose sets it. `JOB_CONCURRENCY` then has no effect. |
| `RAILS_LOG_LEVEL` | no | Default `info`. |
| `EXCEPTION_NOTIFICATION_RECIPIENTS` | no | Where error emails go. Default `chmel@jchsoft.cz`. See [Email](#email). |
| `MCP4MAIL_ALLOW_PRIVATE_MAIL_HOSTS` | no | `true` lets a mailbox use a mail server on loopback or a private network (a Dovecot next to mcp4mail). Default off. See [Security notes](#security-notes). |

Generate the three encryption values once, with any Ruby checkout of the app:

```bash
bin/rails db:encryption:init
```

or, without Ruby on the host, from the built image:

```bash
docker compose run --rm --no-deps app bin/rails db:encryption:init
```

Without them the app derives the three keys from `SECRET_KEY_BASE`, so it still works, but then rotating
`SECRET_KEY_BASE` (or setting the three variables later) makes every stored mailbox password unreadable and
each mailbox has to be connected again. Set them before the first mailbox is connected.

**Back them up.** If they are lost, every stored mailbox password becomes unreadable and each mailbox has to be
connected again. If they leak together with a database dump, the mailbox passwords can be decrypted.

### `HITCH_RESOURCE_URI` must match your public URL exactly

This is the one setting that breaks everything when it is wrong. mcp4mail issues OAuth tokens whose audience
(RFC 8707) is this URI, and MCP clients (Claude, ChatGPT, Grok, Cursor) compare it with the URL they were
given. It is matched **exactly**: scheme, host, port and path.

- It is the URL users paste into their AI client, including the `/mcp` path: `https://mail.example.org/mcp`.
- `https`, not `http`. Plain http is only accepted for `localhost` in development.
- No trailing slash, no extra port unless clients really use one, the same host name your proxy serves.
- If you move the app to a new domain, change it and have every client reconnect.

If it does not match, the app starts normally and the web UI works, but **no MCP client will connect**: the
client either rejects the server's metadata or gets its tokens refused. When a client fails during or right
after the OAuth flow, check this variable first.

Without the variable the app falls back to `https://mcp4mail.online/mcp`, the hosted instance, which is never
right for a self-hosted one.

How to add the URL in Claude, Claude Code, ChatGPT, Cursor and VS Code: [Connecting an MCP client](mcp-clients.md).

## Running without Docker

Any host with Ruby (see `.ruby-version`) and PostgreSQL works:

```bash
bundle install
RAILS_ENV=production bin/rails assets:precompile
RAILS_ENV=production bin/rails db:prepare
RAILS_ENV=production SOLID_QUEUE_IN_PUMA=true bin/rails server
```

with the variables above in the environment. The PostgreSQL user is `mcp4mail` and needs permission to create
the `mcp4mail_production*` databases, or you create them yourself.

## Email

The app sends password-reset emails. No SMTP server is configured out of the box; set
`config.action_mailer.smtp_settings` and `default_url_options` in `config/environments/production.rb` for
your provider if you need them. Those settings are also how the approval emails for `send_message` reach
mailbox owners, so set them before you let an AI send mail.

### Error emails

Every unhandled error and 500 is emailed to the operators, since nothing else watches a self-hosted
instance's logs. `EXCEPTION_NOTIFICATION_RECIPIENTS` takes one or more comma-separated addresses; empty
switches the emails off; unset sends them to `chmel@jchsoft.cz`, the hosted instance's operator — set your
own address unless you are that instance. The emails go out through the ActionMailer settings above, so an
instance with no SMTP configured sends none of them (the failure is logged instead of turning one error
into two), and nothing is sent in development or test.

### Sending mail needs the owner's approval

The `send_message` tool never sends anything by itself. It stores the message, emails the mailbox owner a
preview with a single-use link that is valid for 24 hours, and only the owner pressing Send (on that page or
under the mailbox on the Mailboxes page) sends it over the mailbox's own SMTP server and files a copy in its
Sent folder. The outgoing server is detected on the first send from the same sources as the IMAP settings.
Limits are fixed: at most 10 messages waiting per mailbox and 20 recipients per message.

On the hosted instance this approval is mandatory and will stay that way. A self-hoster who is the only user
of their instance could later add an environment flag that approves messages automatically (for example by
calling `OutgoingMessage#approve!` right after `send_message` stores one); no such flag exists today.

## IMAP server compatibility

mcp4mail speaks plain IMAP4rev1 with a few optional extensions and falls back when a server lacks them, so
any standards-following server works. Dovecot, the server behind most self-hosted mailboxes, is covered by
the fake IMAP server in `test/support/fake_imap_server.rb`; how it behaves with each extension:

- **Namespace prefix.** Dovecot's default `Maildir` layout often uses `INBOX.` as the prefix and `.` as
  the separator (`INBOX.Archive`), while other setups use an empty prefix and `/`. The server's NAMESPACE
  answer is honoured when creating folders, so a new folder lands under the prefix. Test: `namespace_prefix:
  "INBOX."`.
- **SPECIAL-USE.** Dovecot advertises it, but only folders mapped with `special_use = \Trash` (and so on)
  in its config carry a role. Unmapped Drafts/Sent/Trash folders are found by their usual names instead.
- **MOVE and UIDPLUS.** Both are supported by Dovecot 2.2+; without MOVE the app copies and deletes.
- **No Gmail extensions.** Dovecot has no X-GM-EXT-1, so mail is synced folder by folder. Its virtual `\All`
  folder (if enabled) is just another folder and shows messages that also live elsewhere.

This list comes from Dovecot's documented behaviour and the fake server's tests. It has not been checked
against a live Dovecot instance, so report anything that differs.

Seznam (`imap.seznam.cz`), the largest Czech consumer provider, has a setup guide but has not been tested against a live
mailbox either: status **untested**. Its folders may carry Czech names without SPECIAL-USE; Trash is then found by name
(`Koš`, sent in modified UTF-7; test: "trash finds a Czech Koš folder" in `test/services/imap/message_mover_test.rb`) and
Drafts by `Koncepty`. Sync, search, get_message, get_attachment, set_flags, move_message and trash_message still need a
run against a real Seznam mailbox.

iCloud (`imap.mail.me.com`) has a setup guide but has not been tested against a live mailbox either: status **untested**.
Its Trash folder is called `Deleted Messages`; without SPECIAL-USE it is found by name (test: "trash finds an iCloud Deleted Messages
folder" in `test/services/imap/message_mover_test.rb`). Sync, search, get_message, get_attachment, set_flags, move_message and
trash_message still need a run against a real iCloud mailbox with an app-specific password.

Fastmail (`imap.fastmail.com`, Cyrus) has a setup guide but has not been tested against a live mailbox either: status
**untested**. It only accepts an app password with IMAP access. Per Fastmail's documentation it advertises SPECIAL-USE
and MOVE, and its Trash, Drafts, Sent, Archive and `Junk Mail` folders carry their special-use flags, so no name
fallback is needed (test: "trash uses the special-use Trash folder on a Fastmail-style layout" in
`test/services/imap/message_mover_test.rb`). Sync, search, get_message, get_attachment, set_flags, move_message and
trash_message still need a run against a real Fastmail mailbox.

Zoho Mail (`imap.zoho.eu`, `imap.zoho.com`, `imappro.zoho.eu`, `imappro.zoho.com`, depending on region and plan) has a setup
guide but has not been tested against a live mailbox either: status **untested**. IMAP access must be switched on per mailbox,
and a two-factor account needs an app password. Its system folders use plain English names (`Inbox`, `Drafts`, `Sent`, `Spam`,
`Trash`); if a server sends them without SPECIAL-USE, Trash is found by name (test: "trash finds a Zoho Trash folder without
special-use" in `test/services/imap/message_mover_test.rb`). Whether Zoho advertises IDLE, MOVE and UIDPLUS has not been
verified here; the app does not depend on them (it falls back to COPY + STORE + EXPUNGE without MOVE). Sync, search,
get_message, get_attachment, set_flags, move_message and trash_message still need a run against a real Zoho mailbox.

Cyrus IMAP, the other common self-hosted server (and what Fastmail runs), behaves like this:

- **Namespace prefix and separator.** By default Cyrus uses `INBOX.` as the prefix and `.` as the separator
  (`INBOX.Archive`); with `unixhierarchysep: yes` it uses an empty prefix and `/` instead. The delimiter is read
  from LIST and the prefix from NAMESPACE, so a new folder lands under the prefix and nests with the server's
  own separator. Test: "creates a nested folder with the dot separator on a Cyrus-style INBOX. namespace" in
  `test/services/imap/folder_creator_test.rb`.
- **SPECIAL-USE.** Cyrus advertises it, but only folders given a `/vendor/cmu/cyrus-imapd/...` or `specialuse`
  annotation carry a role. Unmarked Drafts/Sent/Trash folders are found by their usual names instead.
- **MOVE and UIDPLUS.** Both are supported by Cyrus 2.4+ and 3.x; without MOVE the app copies and deletes.

This list comes from Cyrus's documented behaviour and the fake server's tests. It has not been checked against
a live Cyrus server (status **untested**), so report anything that differs.

Courier-IMAP, an older self-hosted server, behaves like this:

- **Namespace prefix and separator.** Courier always puts folders under `INBOX.` and separates them with `.`
  (`INBOX.Archive`, `INBOX.Sent`). The prefix comes from NAMESPACE and the delimiter from LIST, so a new folder
  lands under `INBOX.`.
- **No SPECIAL-USE.** Older Courier versions do not advertise it, so no folder carries a role. Trash, Drafts and
  Sent are found by their usual names, including under the `INBOX.` parent (`INBOX.Trash`). Test: "trash finds
  an INBOX.Trash folder on a Courier-style server without special-use or MOVE" in
  `test/services/imap/message_mover_test.rb`.
- **No MOVE.** Courier has no MOVE, so move_message and trash_message copy the message, flag the original
  `\Deleted` and expunge just that UID. This needs UIDPLUS; a server with neither refuses the move and changes
  nothing. Same test.

This list comes from Courier's documented behaviour and the fake server's tests. It has not been checked
against a live Courier server (status **untested**), so report anything that differs.

## Security notes

- **How credentials are stored.** A mailbox password is encrypted with Active Record Encryption (AES-256-GCM)
  before it is written to PostgreSQL, using the keys above. It is decrypted only in memory, to open the IMAP
  connection, and is never shown in the UI, returned by an MCP tool, written to the audit log or logged.
- **Use an app-specific password.** Gmail, iCloud, Fastmail, Outlook.com, Yahoo and others offer them. It can
  be revoked on its own, without changing your main password, and it does not unlock the rest of your account.
  Gmail is supported this way: it needs two-step verification and an app password, and on a Google Workspace
  account the administrator can switch off IMAP or app passwords for everyone.
- **Read-only by default.** Until its owner switches on "Allow the AI to make changes to this mailbox", the
  MCP endpoint can only list, search and read a mailbox; any tool that would change it is refused. Switched on,
  the owner ticks what the AI may do (mark and flag, move and create folders, write drafts, send and reply,
  delete to trash; all ticked by default). Sending always waits for the owner's approval (see above). See the
  README.
- **Mail servers inside your network are refused.** Before any IMAP, SMTP or autoconfig connection the host is
  resolved, and if any address it resolves to is loopback, private (10/8, 172.16/12, 192.168/16, 100.64/10,
  fc00::/7), link-local (169.254/16, fe80::/10), unspecified, multicast or reserved, nothing is opened: the person
  sees "This address points inside our network" and the refusal is reported through the error emails, with the
  user, host, address, port and request. The connection then goes to the address that was checked, so a second
  DNS answer cannot redirect it. Without this, anyone with an account could use the "add mailbox" form to probe
  your server's own ports. If your mail server runs on the same host or a private network, set
  `MCP4MAIL_ALLOW_PRIVATE_MAIL_HOSTS=true`; it allows loopback and private addresses only, never link-local or
  reserved ones. Only do that on an instance where you trust everyone who can sign up.
- **Keep secrets out of git.** `.env` is git-ignored. Never commit it, `config/master.key`, a real mailbox host
  or a database dump.
- **Backups.** A database backup contains the encrypted passwords; keep the encryption keys in a separate place.
