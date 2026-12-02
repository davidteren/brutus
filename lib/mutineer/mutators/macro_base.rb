# frozen_string_literal: true

require_relative "base"

module Mutineer
  module Mutators
    # Shared walk for a class-body macro operator (#397).
    #
    # The walk starts at the macro call. `JobPlan.collect_jobs` gives a macro
    # operator only macro subjects. {Base#decline} and {Base#drop_dangling_heredocs}
    # read the fields this method sets.
    class MacroBase < Base
      # Collects mutations of one macro call.
      #
      # @param subject [Mutineer::Subject] subject to inspect.
      # @param source [String] full source text.
      # @return [Array<Mutineer::Mutation>] collected mutations.
      def mutations_for(subject, source)
        @source = source
        @mutations = []
        @declined = 0
        @body = subject.macro_node
        @body.accept(self)
        drop_dangling_heredocs
        @mutations
      end
    end
  end
end
