# frozen_string_literal: true

module McpTools
  class TrashMessage < ApplicationTool
    tool_name "trash_message"
    title "Move to Trash"
    write_tool destructive: true, permission: :trash
    annotations(**annotations, idempotent_hint: true)

    description <<~TEXT.squish
      Delete a message the way a mail client does: move it to the Trash folder, where it can
      still be recovered. Nothing is ever permanently deleted or expunged. Give the message id
      from search_messages. The message gets a new id in Trash. A message already in Trash is
      left as it is. On Gmail the message leaves every label, All Mail included.
    TEXT

    input_schema(
      type: "object",
      properties: {
        account_id: { type: "integer", description: "Id from list_mail_accounts" },
        message_id: { type: "integer", description: "The message id from a search_messages row." }
      },
      required: [ "account_id", "message_id" ],
      additionalProperties: false
    )

    output_schema OutputSchemas::TRASH_MESSAGE

    private
      def call
        message = MailMessage.where(mail_account: mail_account).find_by(id: arguments["message_id"])
        return error_result(:message_not_found, NOT_IN_MAILBOX) if message.nil?

        result = Imap::MessageMover.trash(message)
        rows_returned!(1)
        json_result(trashed: true, folder: Net::IMAP.decode_utf7(result.folder), path: result.folder)
      rescue Imap::MessageMover::FolderNotFound => e
        error_result(:folder_not_found, e.message)
      rescue Imap::MessageMover::CannotMoveSafely => e
        error_result(:cannot_move_safely, e.message)
      rescue Imap::MessageMover::MessageGone
        error_result(:message_gone, MESSAGE_GONE)
      rescue Net::IMAP::NoResponseError, Net::IMAP::BadResponseError => e
        error_result(:server_refused, "The mail server refused the move to Trash: #{e.message}")
      rescue Net::IMAP::Error, IOError, Timeout::Error, SocketError, SystemCallError => e
        unreachable(e)
      end
  end
end
