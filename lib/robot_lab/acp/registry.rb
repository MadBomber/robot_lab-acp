# frozen_string_literal: true

module RobotLab
  module ACP
    # Tracks live robot threads for in-progress interactive runs.
    # Keyed by ACP run_id. Entries are removed when the robot thread finishes.
    class Registry
      Entry = Data.define(:thread, :event_queue, :answer_queue)

      @mutex   = Mutex.new
      @entries = {}

      class << self
        def register(run_id, entry)
          @mutex.synchronize { @entries[run_id] = entry }
        end

        def fetch(run_id)
          @mutex.synchronize { @entries[run_id] }
        end

        def delete(run_id)
          @mutex.synchronize { @entries.delete(run_id) }
        end

        def size
          @mutex.synchronize { @entries.size }
        end

        def clear
          @mutex.synchronize { @entries.clear }
        end
      end
    end
  end
end
