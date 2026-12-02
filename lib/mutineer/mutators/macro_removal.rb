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
      # `skip_before_action` (any `skip_` of the callback's name) or a
      # `skip_callback` that names a callback symbol. Every test would then
      # fail and the mutant would score killed with no test checking the macro
      # (#397). A raise from another body, such as a subclass that skips a
      # parent's callback, is #659.
      #
      # @param node [Prism::CallNode] macro call.
      # @return [Boolean]
      def needed_at_load?(node)
        needers = ASSOCIATION_CALLS.include?(node.name) ? %i[accepts_nested_attributes_for] : [:"skip_#{node.name}", :skip_callback]
        return false unless needers.any? { |needer| @source.include?(needer.to_s) }

        names = (node.arguments&.arguments || []).grep(Prism::SymbolNode).map(&:value)
        names = names.first(1) if ASSOCIATION_CALLS.include?(node.name)
        return false if names.empty?

        siblings(node).any? do |other|
          next false unless other.is_a?(Prism::CallNode) && other.receiver.nil? && needers.include?(other.name)

          args = other.arguments&.arguments || []
          args = callback_names_of_skip(args) if other.name == :skip_callback
          args.any? { |arg| arg.is_a?(Prism::SymbolNode) && names.include?(arg.value) }
        end
      end

      # The arguments of `skip_callback` after its event and its optional kind:
      # `skip_callback :save, :before, :name` and `skip_callback :save, :name`.
      #
      # @param args [Array<Prism::Node>] the call's arguments.
      # @return [Array<Prism::Node>]
      def callback_names_of_skip(args)
        rest = args.drop(1)
        kind = rest.first
        kind.is_a?(Prism::SymbolNode) && %w[before after around].include?(kind.value) ? rest.drop(1) : rest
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
