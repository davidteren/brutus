# frozen_string_literal: true

require_relative "macro_base"

module Mutineer
  module Mutators
    # Replaces one class-body macro call, including its block, with `nil`.
    class MacroRemoval < MacroBase
      # Association macros that `accepts_nested_attributes_for` can name.
      # Any other listed macro is checked against a `skip_` of its own name.
      ASSOCIATION_CALLS = %i[has_many has_one belongs_to has_and_belongs_to_many].freeze

      # Replaces the subject call. Nested calls are not separate subjects.
      #
      # @param node [Prism::CallNode] call to inspect.
      # @return [void]
      def visit_call_node(node)
        return unless node.equal?(@body)
        return decline if needed_at_load?(node)

        loc = node.location
        @mutations << Mutation.new(
          start_offset: loc.start_offset,
          end_offset: loc.end_offset,
          replacement: "nil",
          operator: :macro_removal
        )
      end

      private

      # True when a later statement of the same body names this call, so
      # Rails raises while the file loads without it: an
      # `accepts_nested_attributes_for` that names an association, or a
      # `skip_before_action` (any `skip_` of the callback's name) that names a
      # callback symbol. Every test would then fail and the mutant would score
      # killed with no test checking the macro (#397). A raise in another
      # file, such as a subclass that skips a parent's callback, is #659.
      #
      # @param node [Prism::CallNode] macro call.
      # @return [Boolean]
      def needed_at_load?(node)
        needer = ASSOCIATION_CALLS.include?(node.name) ? :accepts_nested_attributes_for : :"skip_#{node.name}"
        return false unless @source.include?(needer.to_s)

        names = (node.arguments&.arguments || []).grep(Prism::SymbolNode).map(&:value)
        names = names.first(1) if needer == :accepts_nested_attributes_for
        return false if names.empty?

        siblings(node).any? do |other|
          other.is_a?(Prism::CallNode) && other.receiver.nil? && other.name == needer &&
            other.arguments&.arguments&.any? { |arg| arg.is_a?(Prism::SymbolNode) && names.include?(arg.value) }
        end
      end

      # The statements of the body that holds the call, the call included.
      #
      # @param node [Prism::CallNode] macro call.
      # @return [Array<Prism::Node>] statements; [] when none is found.
      def siblings(node)
        offset = node.location.start_offset
        stack = [Prism.parse(@source).value]
        until stack.empty?
          current = stack.pop
          if current.is_a?(Prism::StatementsNode) &&
             current.body.any? { |statement| statement.is_a?(Prism::CallNode) && statement.location.start_offset == offset }
            return current.body
          end

          stack.concat(current.compact_child_nodes)
        end
        []
      end
    end
  end
end
