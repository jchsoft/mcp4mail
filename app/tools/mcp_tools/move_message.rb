# frozen_string_literal: true

module McpTools
  class MoveMessage < ApplicationTool
    tool_name "move_message"
    title "Move message"
    write_tool destructive: false, permission: :organize

    description <<~TEXT.squish
      Move one message to another folder of the same mailbox. Give the message id from
      search_messages and the destination as a folder path or name from list_folders, or a
      special-use name such as Archive. The result's id is the message's id from then on,
      usually the one it had; when it is null (Gmail, the destination label already holds the
      message) find it with search_messages before touching it again. On Gmail folders are
      labels: moving a message out of a label removes that label only, and it stays in All Mail
      and in its other labels.
    TEXT

    input_schema(
      type: "object",
      properties: {
        account_id: { type: "integer", description: "Id from list_mail_accounts" },
        message_id: { type: "integer", description: "The message id from a search_messages row." },
        folder: { type: "string", description: "Destination folder path, name, or special-use name (Archive, Trash, Junk, Sent, Drafts)" }
      },
      required: [ "account_id", "message_id", "folder" ],
      additionalProperties: false
    )

    output_schema OutputSchemas::MOVE_MESSAGE

    private
      def call
        return error_result(:missing_argument, "Give move_message a destination folder.") if arguments["folder"].blank?

        message = MailMessage.where(mail_account: mail_account).find_by(id: arguments["message_id"])
        return error_result(:message_not_found, NOT_IN_MAILBOX) if message.nil?

        result = Imap::MessageMover.call(message, to: arguments["folder"])
        rows_returned!(1)
        json_result(moved: result.moved, id: result.id, folder: Net::IMAP.decode_utf7(result.folder), path: result.folder)
      rescue Imap::MessageMover::FolderNotFound => e
        error_result(:folder_not_found, e.message)
      rescue Imap::MessageMover::CannotMoveSafely => e
        error_result(:cannot_move_safely, e.message)
      rescue Imap::MessageMover::MessageGone
        error_result(:message_gone, MESSAGE_GONE)
      rescue Net::IMAP::NoResponseError, Net::IMAP::BadResponseError => e
        error_result(:server_refused, "The mail server refused the move: #{e.message}")
      rescue Net::IMAP::Error, IOError, Timeout::Error, SocketError, SystemCallError => e
        unreachable(e)
      end
  end
end
