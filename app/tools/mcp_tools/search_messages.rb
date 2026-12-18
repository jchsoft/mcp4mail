# frozen_string_literal: true

module McpTools
  # Headers only, never bodies. One careless search that answered with message texts would eat the
  # model's whole context window and leave the assistant useless for the rest of the conversation,
  # so this tool cannot return a body even if asked. Rows are served from the local Postgres index,
  # never from IMAP SEARCH.
  class SearchMessages < ApplicationTool
    tool_name "search_messages"
    title "Search messages"
    description <<~TEXT.squish
      Search the headers of your own indexed mail, or list it by date or folder alone. This is a local index that mcp4mail refreshes
      about every 15 minutes, not the live mailbox, so mail that arrived in the last few minutes
      may not be there yet. The query matches subject, sender, recipients and attachment file names ("pdf", "invoice.xlsx"), never the
      message body. Leave the query out to list mail by since, until or folder alone, newest first (for example "what came in today"); a call with no query and no since, until or folder is refused. To look inside a message, call get_message. Returns one compact row per message - id,
      account, folder, date, sender, subject, whether it is unread, and the names and sizes of any attachments - and
      never returns message bodies. To read the text of one message, call get_message with the
      id from a row here. The number of rows is capped: when the answer says "truncated": true
      there are more matches, so narrow the query, the date range or the folder rather than
      asking for a bigger limit.
    TEXT

    input_schema(
      type: "object",
      properties: {
        query: {
          type: "string",
          description: "Words to look for in the subject, the sender, the recipients and attachment file names (not the body). May be blank when since, until or folder is given. Case and diacritics are ignored, and Czech endings are tolerated (\"faktura\" also finds \"fakturu\"); every word has to match."
        },
        account_id: {
          type: "integer",
          description: "Id from list_mail_accounts. Omit to search every account you have connected."
        },
        folder: {
          type: "string",
          description: "Folder path, for example INBOX, or a role: Sent, Trash, Drafts, Junk, Archive or Inbox. A role is used when an account has no folder of that exact name, so \"Sent\" finds \"INBOX.Sent Items\". Omit to search every folder."
        },
        since: {
          type: "string",
          format: "date",
          description: "Only messages whose Date header (when sent, not when it arrived) is on or after this date (YYYY-MM-DD)."
        },
        until: {
          type: "string",
          format: "date",
          description: "Only messages whose Date header (when sent, not when it arrived) is on or before this date (YYYY-MM-DD)."
        },
        unread: {
          type: "boolean",
          description: "true: only messages not yet read (no \\Seen flag). false: only messages already read (with \\Seen). Omit to get read and unread mail. Combine with since for \"unread since Monday\"."
        },
        limit: {
          type: "integer",
          description: "How many rows to return. Defaults to #{McpSearchGuard::DEFAULT_PAGE_SIZE}, never more than #{McpSearchGuard::MAX_PAGE_SIZE}."
        }
      },
      required: [],
      additionalProperties: false
    )

    output_schema OutputSchemas::SEARCH_MESSAGES

    FOLDER_ROLES = %w[inbox sent trash drafts junk archive].freeze

    private
      def call
        return error_result(:missing_argument, "Give search_messages something to look for, or a since, until or folder to list by.") if query.blank? && !narrowed?

        search_guard.admit!
        limit = McpSearchGuard.page_size(arguments["limit"])
        # One row past the limit only to tell the model whether narrowing is worth it.
        found = matches.limit(limit + 1).to_a
        truncated = found.size > limit
        rows = found.first(limit)

        rows_returned!(rows.size)
        search_guard.record_rows(rows.size)
        json_result(response(rows, truncated:))
      rescue Date::Error
        error_result(:invalid_argument, "since and until have to be dates written as YYYY-MM-DD.")
      end

      def response(rows, truncated:)
        payload = { messages: rows.map { |message| row(message) }, returned: rows.size, truncated: }
        if truncated
          payload[:note] = "More messages match than were returned. Narrow the query, the date range or the folder."
        end
        payload
      end

      def row(message)
        {
          id: message.id,
          account_id: message.mail_account_id,
          folder: message.mail_folder.name,
          date: message.date&.iso8601,
          from: message.from_display,
          subject: message.subject,
          unread: message.flags.exclude?("Seen"),
          has_attachments: message.has_attachments
        }.tap do |row|
          row[:attachments] = attachments(message) if message.has_attachments
        end
      end

      def attachments(message)
        message.attachments.map { |attachment| attachment.slice("filename", "size") }
      end

      def matches
        relation = MailMessage.for_user(current_user).search(query)
        relation = relation.where(mail_account_id: mail_account.id) if account_scoped?
        relation = relation.joins(:mail_folder).merge(folder_scope) if folder.present?
        relation = relation.where(date: date_range) if date_range
        relation = relation.where.not("? = ANY (mail_messages.flags)", "Seen") if arguments["unread"] == true
        relation = relation.where("? = ANY (mail_messages.flags)", "Seen") if arguments["unread"] == false

        relation.preload(:mail_folder).order(Arel.sql("mail_messages.date DESC NULLS LAST, mail_messages.id DESC"))
      end

      # An exact folder path wins. Only an account with no folder of that name falls back to the
      # folder that carries the special-use role the name stands for (Sent, Trash, ...).
      def folder_scope
        exact = MailFolder.where("lower(mail_folders.name) = lower(?)", folder)
        return exact unless FOLDER_ROLES.include?(folder.downcase)

        unnamed = MailFolder.from("mail_folders AS named").where("named.mail_account_id = mail_folders.mail_account_id AND lower(named.name) = lower(?)", folder)
        exact.or(MailFolder.where(special_use: folder.downcase).where.not(unnamed.arel.exists))
      end

      def date_range
        return @date_range if defined?(@date_range)

        from = date_argument("since")&.beginning_of_day
        to = date_argument("until")&.end_of_day
        @date_range =
          if from && to then from..to
          elsif from then from..
          elsif to then ..to
          end
      end

      def date_argument(name)
        value = arguments[name]
        Date.parse(value.to_s).in_time_zone if value.present?
      end

      def narrowed?
        date_range.present? || folder.present?
      end

      def query
        arguments["query"].to_s.strip
      end

      def folder
        arguments["folder"].to_s.strip
      end

      def account_scoped?
        arguments["account_id"].present?
      end

      # A search that names an account is budgeted against that account, as McpSearchGuard is
      # written for; one that spans every account the caller has is budgeted against the caller.
      def search_guard
        @search_guard ||= McpSearchGuard.new(account_scoped? ? mail_account : current_user)
      end
  end
end
