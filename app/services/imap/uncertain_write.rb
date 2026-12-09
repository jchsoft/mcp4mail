require "net/imap"

module Imap
  # The connection failed after a write command (UID MOVE, COPY, STORE) went out but before
  # the server confirmed it, so the change may or may not have happened. Gmail in particular
  # applies a label change and only then answers, slowly. The caller must not call it a plain
  # failure ("try again" would invite a duplicate action); the cause is the network error.
  class UncertainWrite < StandardError
    # A broken connection, as opposed to a server that answered NO or BAD (a ResponseError):
    # a refused command did not happen.
    def self.network_error?(error)
      return false if error.is_a?(Net::IMAP::ResponseError)

      [ Net::IMAP::Error, IOError, Timeout::Error, SocketError, SystemCallError ].any? { error.is_a?(it) }
    end

    # Runs the block; once `sent!` has been called on the yielded tracker, a network error
    # becomes an UncertainWrite.
    def self.guard
      tracker = Tracker.new
      yield tracker
    rescue StandardError => e
      raise unless tracker.sent? && network_error?(e)

      raise new("The mail server did not confirm the change in time (#{e.message}).")
    end

    class Tracker
      def sent!
        @sent = true
      end

      def sent?
        @sent == true
      end
    end
  end
end
