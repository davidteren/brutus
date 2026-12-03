# frozen_string_literal: true

require_relative "macro_base"

module Mutineer
  module Mutators
    # Replaces one keyword pair on a class-body macro call with `**{}`.
    #
    # The replacement starts at the pair, so the mutant stays on the pair's
    # line. The preceding comma stays. An empty double splat passes no keyword.
    class MacroOptionRemoval < MacroBase
      # Keys Rails treats as conditions, not validators.
      #
      # Removing the last validator from `validates` raises when the file
      # loads. `except_on` is included for the Rails 8 list as well as the
      # Rails 7 list. `validates_with` takes a positional validator, so it
      # never uses this list. Its `attributes:` key is declined on its own
      # (see {#raises_at_load?}).
      NON_VALIDATOR_KEYS = %i[if unless on allow_blank allow_nil strict except_on].freeze

      # `validates_*_of` calls that raise at load without one of these keys
      # (activemodel 7.2). A pair of the list is declined when no other pair
      # of the list stays. `test/rails_macro_test_command_test.rb` checks it.
      REQUIRED_OPTION_KEYS = {
        validates_format_of: %i[with without],
        validates_inclusion_of: %i[in within],
        validates_exclusion_of: %i[in within],
        validates_length_of: %i[in within maximum minimum is],
        validates_size_of: %i[in within maximum minimum is],
        validates_comparison_of: %i[greater_than greater_than_or_equal_to equal_to
                                    less_than less_than_or_equal_to other_than]
      }.freeze

      # Association keys that Rails accepts only beside another key
      # (activerecord 7.2). The key on the left is declined while a key on its
      # right stays: Rails raises `ArgumentError: Unknown key` at load.
      DEPENDENT_OPTION_KEYS = {
        through: %i[source source_type disable_joins],
        as: %i[foreign_type],
        polymorphic: %i[foreign_type],
        dependent: %i[ensuring_owner_was]
      }.freeze

      # Replaces each keyword pair on the subject call.
      #
      # @param node [Prism::CallNode] call to inspect.
      # @return [void]
      def visit_call_node(node)
        return unless node.equal?(@body)

        keywords = keyword_hash(node)
        return unless keywords

        pairs = keywords.elements.select { |element| element.is_a?(Prism::AssocNode) }
        pairs.each do |pair|
          loc = pair.location
          mutation = Mutation.new(
            start_offset: loc.start_offset,
            end_offset: loc.end_offset,
            replacement: "**{}",
            operator: :macro_option_removal
          )
          raises_at_load?(node, pairs, pair) ? decline(mutation) : @mutations << mutation
        end
      end

      private

      # The last keyword-argument list on the call, if it has one.
      #
      # @param node [Prism::CallNode] macro call.
      # @return [Prism::KeywordHashNode, nil]
      def keyword_hash(node)
        arguments = node.arguments&.arguments || []
        arguments.reverse.find { |argument| argument.is_a?(Prism::KeywordHashNode) }
      end

      # True when the call without this pair raises while the file loads:
      # `validates` with no validator key left, the `attributes:` pair of
      # `validates_with`, a `validates_*_of` call with no required key left,
      # or a key left that needs this pair (#397).
      #
      # @param node [Prism::CallNode] macro call.
      # @param pairs [Array<Prism::AssocNode>] keyword pairs on the call.
      # @param pair [Prism::AssocNode] pair being removed.
      # @return [Boolean]
      def raises_at_load?(node, pairs, pair)
        rest = pairs - [pair]
        return rest.none? { |other| validator_key?(other) } if node.name == :validates
        # An `ActiveModel::EachValidator` raises at load without `attributes:`,
        # and the source does not say which kind the validator is (#397).
        return symbol_key(pair) == :attributes if node.name == :validates_with
        # A `with:` or `without:` regexp that may hold `^` or `$` raises at load without `multiline: true`.
        # A keyword splat can still supply such a regexp, so decline `multiline:` then too.
        if symbol_key(pair) == :multiline && node.name == :validates_format_of
          return true if anchored_regexp?(rest)

          keywords = keyword_hash(node)
          return keywords&.elements&.any? { |element| element.is_a?(Prism::AssocSplatNode) } || false
        end

        required = REQUIRED_OPTION_KEYS[node.name]
        if required && required.include?(symbol_key(pair))
          return rest.none? { |other| symbol_key(other).nil? || required.include?(symbol_key(other)) }
        end

        needers = DEPENDENT_OPTION_KEYS.fetch(symbol_key(pair), [])
        return true if rest.any? { |other| needers.include?(symbol_key(other)) }
        # A keyword splat can still supply a key that needs this pair, and
        # Rails then raises at load (#397). Decline while any splat remains.
        return false if needers.empty?

        keywords = keyword_hash(node)
        keywords&.elements&.any? { |element| element.is_a?(Prism::AssocSplatNode) } || false
      end

      # True unless every `with:` or `without:` value is a plain regexp
      # literal with no line anchor, `^` or `$`. Rails needs `multiline: true`
      # beside an anchored regexp, and a constant, an interpolation or a
      # lambda may hold one, so those count as anchored. A `^` inside a
      # character class (`/[^a-z]/`) is not a line anchor.
      #
      # @param pairs [Array<Prism::AssocNode>] the other keyword pairs.
      # @return [Boolean]
      def anchored_regexp?(pairs)
        pairs.any? do |other|
          next false unless %i[with without].include?(symbol_key(other))

          !other.value.is_a?(Prism::RegularExpressionNode) || line_anchor?(other.value.unescaped)
        end
      end

      # True when `text` holds a `^` or `$` outside a character class.
      #
      # @param text [String] a regexp's unescaped body.
      # @return [Boolean]
      def line_anchor?(text)
        text.gsub(/\[(?:\\.|[^\]])*\]/, "").match?(/[\^$]/)
      end

      # The pair's key as a Symbol, or nil when it is not a symbol literal.
      #
      # @param pair [Prism::AssocNode] keyword pair.
      # @return [Symbol, nil]
      def symbol_key(pair)
        key = pair.key
        key.is_a?(Prism::SymbolNode) ? key.value.to_sym : nil
      end

      # True when the pair's key is a validator, or is not a literal symbol.
      #
      # @param pair [Prism::AssocNode] keyword pair.
      # @return [Boolean]
      def validator_key?(pair)
        key = symbol_key(pair)
        key.nil? || !NON_VALIDATOR_KEYS.include?(key)
      end
    end
  end
end
