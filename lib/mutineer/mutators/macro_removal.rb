# frozen_string_literal: true

require_relative "macro_base"

module Mutineer
  module Mutators
    # Replaces one class-body macro call, including its block, with `nil`.
    class MacroRemoval < MacroBase
      # Association macros that `accepts_nested_attributes_for` can name.
      ASSOCIATION_CALLS = %i[has_many has_one belongs_to has_and_belongs_to_many].freeze

      # Replaces the subject call. Nested calls are not separate subjects.
      #
      # @param node [Prism::CallNode] call to inspect.
      # @return [void]
      def visit_call_node(node)
        return unless node.equal?(@body)
        return decline if nested_attributes_need?(node)

        loc = node.location
        @mutations << Mutation.new(
          start_offset: loc.start_offset,
          end_offset: loc.end_offset,
          replacement: "nil",
          operator: :macro_removal
        )
      end

      private

      # True when the call is an association that an
      # `accepts_nested_attributes_for` of the same body names. Rails raises
      # while the file loads without it, so every test would fail and the
      # mutant would score killed with no test checking the association
      # (#397). Other removals that raise at load are #659.
      #
      # @param node [Prism::CallNode] macro call.
      # @return [Boolean]
      def nested_attributes_need?(node)
        return false unless ASSOCIATION_CALLS.include?(node.name)

        name = node.arguments&.arguments&.first
        return false unless name.is_a?(Prism::SymbolNode)

        siblings(node).any? do |other|
          other.is_a?(Prism::CallNode) && other.receiver.nil? && other.name == :accepts_nested_attributes_for &&
            other.arguments&.arguments&.any? { |arg| arg.is_a?(Prism::SymbolNode) && arg.value == name.value }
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
