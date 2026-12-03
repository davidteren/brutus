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

        loc = node.location
        mutation = Mutation.new(
          start_offset: loc.start_offset,
          end_offset: loc.end_offset,
          replacement: "nil",
          operator: :macro_removal
        )
        needed_at_load?(node) ? decline(mutation) : @mutations << mutation
      end

      private

      # True when a later statement of the same body names this call, so
      # Rails raises while the file loads without it: an
      # `accepts_nested_attributes_for` that names an association, or a
      # `skip_before_action` (any `skip_` of the callback's name) or a
      # `skip_callback` that names the same event, kind and filter. An
      # explicit `self.` receiver counts the same as an implicit one.
      # Every test would then fail and the mutant would score killed with
      # no test checking the macro (#397). A raise from another body, such
      # as a subclass that skips a parent's callback, is #659. Non-callback
      # macros (`scope`, `validates`, …) are never matched against a skip.
      #
      # @param node [Prism::CallNode] macro call.
      # @return [Boolean]
      def needed_at_load?(node)
        needers = if ASSOCIATION_CALLS.include?(node.name)
                    %i[accepts_nested_attributes_for]
                  elsif callback_macro?(node.name)
                    [:"skip_#{node.name}", :skip_callback]
                  else
                    return false
                  end
        return false unless needers.any? { |needer| @source.include?(needer.to_s) }

        names = (node.arguments&.arguments || []).grep(Prism::SymbolNode).map(&:value)
        names = names.first(1) if ASSOCIATION_CALLS.include?(node.name)
        return false if names.empty?

        siblings(node).any? do |other|
          next false unless other.is_a?(Prism::CallNode) && needers.include?(other.name)
          next false unless other.receiver.nil? || other.receiver.is_a?(Prism::SelfNode)
          next false if raise_false_skip?(other)

          args = other.arguments&.arguments || []
          if other.name == :skip_callback
            skip_callback_matches?(node, args, names)
          else
            args.any? { |arg| arg.is_a?(Prism::SymbolNode) && names.include?(arg.value) }
          end
        end
      end

      # True for a `before_`, `after_` or `around_` callback on the macro list,
      # including the four `after_*_commit` names discovery also accepts.
      #
      # @param name [Symbol] the call's name.
      # @return [Boolean]
      def callback_macro?(name)
        return true if Project::SubjectVisitor::MACRO_CALLS.include?(name) &&
                       name.to_s.end_with?("_commit")

        text = name.to_s
        Project::SubjectVisitor::MACRO_CALLBACK_PREFIXES.any? do |prefix|
          text.start_with?(prefix) &&
            Project::SubjectVisitor::MACRO_CALLBACK_EVENTS.include?(text.delete_prefix(prefix))
        end
      end

      # True when `skip_callback` names this registration's event, kind and
      # filter. An omitted kind defaults to `before`, matching Rails.
      # An `after_*_commit` registration lives on the `commit` chain.
      #
      # @param node [Prism::CallNode] the callback registration.
      # @param args [Array<Prism::Node>] the skip's arguments.
      # @param names [Array<String>] filter names of the registration.
      # @return [Boolean]
      def skip_callback_matches?(node, args, names)
        return false if args.size < 2

        event = args[0]
        return false unless event.is_a?(Prism::SymbolNode)

        text = node.name.to_s
        if text.match?(/\Aafter_(?:create|update|destroy|save)_commit\z/)
          reg_kind = "after"
          reg_event = "commit"
        else
          prefix = Project::SubjectVisitor::MACRO_CALLBACK_PREFIXES.find { |entry| text.start_with?(entry) }
          return false unless prefix

          reg_kind = prefix.chomp("_")
          reg_event = text.delete_prefix(prefix)
        end
        return false unless event.value == reg_event

        rest = args.drop(1)
        kind = rest.first
        if kind.is_a?(Prism::SymbolNode) && %w[before after around].include?(kind.value)
          return false unless kind.value == reg_kind

          filters = rest.drop(1)
        else
          return false unless reg_kind == "before"

          filters = rest
        end
        filters.any? { |arg| arg.is_a?(Prism::SymbolNode) && names.include?(arg.value) }
      end

      # True when the skip passes literal `raise: false`, so Rails accepts a
      # missing callback and the registration is still testable (#397).
      #
      # @param call [Prism::CallNode] a skip call.
      # @return [Boolean]
      def raise_false_skip?(call)
        keywords = (call.arguments&.arguments || []).reverse.find { |argument| argument.is_a?(Prism::KeywordHashNode) }
        return false unless keywords

        keywords.elements.any? do |element|
          next false unless element.is_a?(Prism::AssocNode)
          next false unless element.key.is_a?(Prism::SymbolNode) && element.key.value == "raise"

          element.value.is_a?(Prism::FalseNode)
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
