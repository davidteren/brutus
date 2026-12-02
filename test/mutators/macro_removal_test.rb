# frozen_string_literal: true

require_relative "../test_helper"
require "tempfile"

class MacroRemovalTest < Minitest::Test
  def with_source(source)
    Tempfile.create(["macro", ".rb"]) do |file|
      file.write(source)
      file.flush
      yield file.path, source
    end
  end

  def macro_subjects(path)
    Mutineer::Project.discover([path], macros: true).select(&:macro?)
  end

  # Rails raises at load when accepts_nested_attributes_for names an
  # association that is gone, so that removal is declined (#397).
  def test_declines_an_association_that_nested_attributes_names
    source = <<~RUBY
      class Order
        has_many :line_items
        has_many :notes
        accepts_nested_attributes_for :line_items
      end
    RUBY
    with_source(source) do |path, text|
      found = macro_subjects(path).to_h do |subject|
        operator = Mutineer::Mutators::MacroRemoval.new
        [subject.name, [operator.mutations_for(subject, text).size, operator.declined]]
      end
      assert_equal({ "has_many(:line_items)" => [0, 1], "has_many(:notes)" => [1, 0] }, found)
    end

    # An explicit self. receiver is the same class body (#397).
    self_source = <<~RUBY
      class Order
        has_many :line_items
        has_many :notes
        self.accepts_nested_attributes_for :line_items
      end
    RUBY
    with_source(self_source) do |path, text|
      found = macro_subjects(path).to_h do |subject|
        operator = Mutineer::Mutators::MacroRemoval.new
        [subject.name, [operator.mutations_for(subject, text).size, operator.declined]]
      end
      assert_equal({ "has_many(:line_items)" => [0, 1], "has_many(:notes)" => [1, 0] }, found)
    end
  end

  # A skip_ of a callback in the same body raises at load once the callback
  # is gone, so that removal is declined too (#397).
  def test_declines_a_callback_that_a_skip_names
    source = <<~RUBY
      class CardsController
        before_action :authenticate, :load_card
        before_action :audit
        skip_before_action :load_card, only: :index
      end
    RUBY
    # skip_callback names the event and the kind before the callback.
    model = <<~RUBY
      class Card
        before_save :normalize
        after_save :save
        before_save :trim
        skip_callback :save, :before, :normalize, if: :imported?
        skip_callback :save, :trim
      end
    RUBY
    with_source(model) do |path, text|
      found = macro_subjects(path).to_h do |subject|
        operator = Mutineer::Mutators::MacroRemoval.new
        [subject.name, [operator.mutations_for(subject, text).size, operator.declined]]
      end
      assert_equal({ "before_save(:normalize)" => [0, 1], "after_save(:save)" => [1, 0],
                     "before_save(:trim)" => [0, 1] }, found)
    end
    with_source(source) do |path, text|
      found = macro_subjects(path).to_h do |subject|
        operator = Mutineer::Mutators::MacroRemoval.new
        [subject.name, [operator.mutations_for(subject, text).size, operator.declined]]
      end
      assert_equal({ "before_action(:authenticate)" => [0, 1], "before_action(:audit)" => [1, 0] }, found)
    end

    # A skip on another kind or with raise: false leaves the registration
    # testable, so removal is kept (#397).
    other_kind = <<~RUBY
      class Card
        before_save :audit
        after_save :audit
        skip_callback :save, :after, :audit
      end
    RUBY
    with_source(other_kind) do |path, text|
      found = macro_subjects(path).to_h do |subject|
        operator = Mutineer::Mutators::MacroRemoval.new
        [subject.name, [operator.mutations_for(subject, text).size, operator.declined]]
      end
      assert_equal({ "before_save(:audit)" => [1, 0], "after_save(:audit)" => [0, 1] }, found)
    end

    optional = <<~RUBY
      class CardsController
        before_action :audit
        skip_before_action :audit, only: :index, raise: false
      end
    RUBY
    with_source(optional) do |path, text|
      found = macro_subjects(path).to_h do |subject|
        operator = Mutineer::Mutators::MacroRemoval.new
        [subject.name, [operator.mutations_for(subject, text).size, operator.declined]]
      end
      assert_equal({ "before_action(:audit)" => [1, 0] }, found)
    end

    # A scope that shares a symbol with a skip is not a callback (#397).
    scope_source = <<~RUBY
      class Card
        scope :active, -> { where(active: true) }
        skip_callback :save, :before, :active
      end
    RUBY
    with_source(scope_source) do |path, text|
      subject = macro_subjects(path).find { |entry| entry.name.start_with?("scope") }
      operator = Mutineer::Mutators::MacroRemoval.new
      assert_equal [1, 0], [operator.mutations_for(subject, text).size, operator.declined]
    end

    # after_*_commit is a callback macro discovery accepts; Rails stores it
    # on the commit chain (#397).
    commit = <<~RUBY
      class Card
        after_create_commit :publish
        skip_callback :commit, :after, :publish
      end
    RUBY
    with_source(commit) do |path, text|
      found = macro_subjects(path).to_h do |subject|
        operator = Mutineer::Mutators::MacroRemoval.new
        [subject.name, [operator.mutations_for(subject, text).size, operator.declined]]
      end
      assert_equal({ "after_create_commit(:publish)" => [0, 1] }, found)
    end
  end

  def test_removes_each_listed_macro
    source = <<~RUBY
      class Card
        validates :title, presence: true
        has_many :entropies, dependent: :destroy
        before_save { x }
        scope :active, -> { where(active: true) }
      end
    RUBY
    with_source(source) do |path, text|
      subjects = macro_subjects(path)
      assert_equal 4, subjects.size
      subjects.each do |subject|
        mutations = Mutineer::Mutators::MacroRemoval.new.mutations_for(subject, text)
        assert_equal 1, mutations.size, subject.qualified_name
        mutation = mutations.first
        assert_equal :macro_removal, mutation.operator
        assert_equal "nil", mutation.replacement
        assert_equal subject.macro_node.location.slice, text.byteslice(mutation.start_offset...mutation.end_offset)
        assert mutation.valid?(text), subject.qualified_name
      end
    end
  end

  def test_a_call_inside_a_scope_lambda_is_not_a_second_mutant
    source = "class Card\n  scope :active, -> { validates(:x) && where(active: true) }\nend\n"
    with_source(source) do |path, text|
      subjects = macro_subjects(path)
      assert_equal ["Card.scope(:active)"], subjects.map(&:qualified_name)
      assert_equal 1, Mutineer::Mutators::MacroRemoval.new.mutations_for(subjects.first, text).size
    end
  end

  def test_declines_a_heredoc_split
    source = <<~RUBY
      class Card
        validates :name, format: { with: <<~RE }
          hi
        RE
      end
    RUBY
    with_source(source) do |path, text|
      subject = macro_subjects(path).first
      operator = Mutineer::Mutators::MacroRemoval.new
      assert_empty operator.mutations_for(subject, text)
      assert_equal 1, operator.declined
    end
  end
end
