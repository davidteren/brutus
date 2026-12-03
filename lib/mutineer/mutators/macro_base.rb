# frozen_string_literal: true

require_relative "base"

module Mutineer
  module Mutators
    # Shared walk for a class-body macro operator (#397).
    #
    # The walk starts at the macro call. `JobPlan.collect_jobs` gives a macro
    # operator only macro subjects. {Base#mutations_for} records candidates,
    # including a declined one, after {#root_for}.
    class MacroBase < Base
      private

      # The macro call is the visit root. An empty method body is not used.
      #
      # @param subject [Mutineer::Subject] macro subject.
      # @return [Prism::Node] the macro call.
      def root_for(subject)
        subject.macro_node
      end
    end
  end
end
