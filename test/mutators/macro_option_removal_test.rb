# frozen_string_literal: true

require_relative "../test_helper"
require "tempfile"

class MacroOptionRemovalTest < Minitest::Test
  def with_source(source)
    Tempfile.create(["macro-opt", ".rb"]) do |file|
      file.write(source)
      file.flush
      yield file.path, source
    end
  end

  def macro_subjects(path)
    Mutineer::Project.discover([path], macros: true).select(&:macro?)
  end

  def mutations_for(source)
    with_source(source) do |path, text|
      subject = macro_subjects(path).first
      operator = Mutineer::Mutators::MacroOptionRemoval.new
      return [operator.mutations_for(subject, text), operator.declined, text]
    end
  end

  def test_replaces_each_keyword_option
    source = "class Box\n  has_many :parts, dependent: :destroy, inverse_of: :box\nend\n"
    mutations, declined, text = mutations_for(source)
    assert_equal 0, declined
    assert_equal 2, mutations.size
    applied = mutations.map { |mutation| mutation.apply(text) }
    assert_includes applied, source.sub("dependent: :destroy", "**{}")
    assert_includes applied, source.sub("inverse_of: :box", "**{}")
    mutations.each { |mutation| assert mutation.valid?(text) }
  end

  def test_option_removal_starts_on_the_pair_line
    source = <<~RUBY
      class Box
        has_many :parts,
          dependent: :destroy,
          inverse_of: :box
      end
    RUBY
    mutations, = mutations_for(source)
    dependent = mutations.find { |mutation| source.byteslice(mutation.start_offset...mutation.end_offset).include?("dependent") }
    pair_line = source.lines.index { |line| line.include?("dependent:") } + 1
    start_line = source.byteslice(0, dependent.start_offset).count("\n") + 1
    assert_equal pair_line, start_line
    refute_equal 1, start_line

    suppressed = source.sub("dependent: :destroy,", "dependent: :destroy, # mutineer:disable-line macro_option_removal")
    with_source(suppressed) do |path, text|
      config = Mutineer::Config.new(sources: [path], project_root: File.dirname(path), operators: %w[macro_option_removal])
      jobs, ignored, = Mutineer::JobPlan.collect_jobs(config, Mutineer::MutatorRegistry.resolve(%w[macro_option_removal]))
      assert_equal 1, jobs.size
      assert_equal 1, ignored.size
      ignored_text = text.byteslice(ignored.first.mutation.start_offset...ignored.first.mutation.end_offset)
      job_text = text.byteslice(jobs.first[1].start_offset...jobs.first[1].end_offset)
      assert_includes ignored_text, "dependent:"
      assert_includes job_text, "inverse_of:"
    end
  end

  def test_declines_a_validates_with_no_validator_left
    mutations, declined, = mutations_for("class Card\n  validates :name, presence: true\nend\n")
    assert_empty mutations
    assert_equal 1, declined

    mutations, declined, text = mutations_for("class Card\n  validates :name, presence: true, allow_nil: true\nend\n")
    assert_equal 1, mutations.size
    assert_equal 1, declined
    assert_includes mutations.first.apply(text), "presence: true"
    refute_includes mutations.first.apply(text), "allow_nil:"

    mutations, declined, text = mutations_for("class Card\n  validates :name, presence: true, except_on: :create\nend\n")
    assert_equal 1, mutations.size
    assert_equal 1, declined
    assert_includes mutations.first.apply(text), "presence: true"
    assert_includes text.byteslice(mutations.first.start_offset...mutations.first.end_offset), "except_on:"
  end

  # Rails raises at load when an anchored regexp loses multiline: true (#397).
  def test_declines_multiline_beside_an_anchored_regexp
    mutations, declined, = mutations_for("class Card\n  validates_format_of :zip, with: /^\\d+$/, multiline: true\nend\n")
    assert_equal 0, mutations.size
    assert_equal 2, declined
    mutations, declined, = mutations_for("class Card\n  validates_format_of :zip, with: /\\A\\d+\\z/, multiline: true\nend\n")
    assert_equal 1, mutations.size
    assert_equal 1, declined
    # A constant or an interpolation may hold an anchor, so multiline: stays.
    mutations, declined, = mutations_for("class Card\n  validates_format_of :zip, with: ZIP_RE, multiline: true\nend\n")
    assert_equal 0, mutations.size
    assert_equal 2, declined
    # A `^` inside a character class is not a line anchor, so multiline: can go.
    # `with:` still declines: it is the last required key.
    mutations, declined, text = mutations_for("class Card\n  validates_format_of :zip, with: /[^a-z]+/, multiline: true\nend\n")
    assert_equal 1, mutations.size
    assert_equal 1, declined
    assert_includes text.byteslice(mutations.first.start_offset...mutations.first.end_offset), "multiline:"
    # `without:` with an interpolated regexp may hold an anchor.
    mutations, declined, = mutations_for("class Card\n  validates_format_of :zip, without: /\#{ZIP}/, multiline: true\nend\n")
    assert_equal 0, mutations.size
    assert_equal 2, declined
  end

  # A keyword splat can still supply source:, so through: stays (#397).
  def test_declines_through_when_a_keyword_splat_remains
    mutations, declined, text = mutations_for(
      "class Card\n  has_many :a, through: :b, **OPTS, inverse_of: :c\nend\n"
    )
    assert_equal 1, mutations.size
    assert_equal 1, declined
    assert_includes text.byteslice(mutations.first.start_offset...mutations.first.end_offset), "inverse_of:"
  end

  # A keyword splat can still supply an anchored with:, so multiline: stays (#397).
  def test_declines_multiline_when_a_keyword_splat_remains
    mutations, declined, = mutations_for(
      "class Card\n  validates_format_of :zip, multiline: true, **OPTS\nend\n"
    )
    assert_empty mutations
    assert_equal 1, declined
  end

  def test_validates_with_declines_only_attributes
    source = "class Card\n  validates_with FooValidator, if: :x\nend\n"
    mutations, declined, text = mutations_for(source)
    assert_equal 1, mutations.size
    assert_equal 0, declined
    assert_includes mutations.first.apply(text), "validates_with FooValidator, **{}"
    assert mutations.first.valid?(text)

    # An each-validator raises at load without attributes:, so that pair gives no mutant.
    source = "class Card\n  validates_with FooValidator, attributes: [:name], if: :x\nend\n"
    mutations, declined, text = mutations_for(source)
    assert_equal 1, mutations.size
    assert_equal 1, declined
    assert_includes mutations.first.apply(text), "attributes: [:name], **{}"
  end

  def test_declines_count_in_collect_jobs
    with_source("class Card\n  validates :name, presence: true\nend\n") do |path, _|
      config = Mutineer::Config.new(sources: [path], project_root: File.dirname(path), operators: %w[macro_option_removal])
      jobs, _, _, extras = Mutineer::JobPlan.collect_jobs(config, Mutineer::MutatorRegistry.resolve(%w[macro_option_removal]))
      assert_empty jobs
      assert_equal 1, extras[:declined]["macro_option_removal"]
    end
  end

  def test_format_with_allow_nil_declines_with
    mutations, declined, text = mutations_for("class Card\n  validates_format_of :code, with: /x/, allow_nil: true\nend\n")
    assert_equal 1, mutations.size
    assert_equal 1, declined
    assert_includes text.byteslice(mutations.first.start_offset...mutations.first.end_offset), "allow_nil:"
  end

  # One row for each decline rule. The value is [mutants, declines].
  def test_validator_key_table
    rows = Mutineer::Mutators::MacroOptionRemoval::NON_VALIDATOR_KEYS.to_h do |key|
      ["validates :a, presence: true, #{key}: true", [1, 1]]
    end
    rows.merge!(
      # Rails reads `message:` beside `validates` as a validator name, so it is not a condition.
      "validates :a, presence: true, message: 'x'" => [2, 0],
      "validates :a, presence: true, length: { maximum: 3 }" => [2, 0],
      "validates :a, 'presence' => true" => [0, 1],
      "validate :check, on: :create" => [1, 0],
      'validates_presence_of :a, message: "x"' => [1, 0],
      "has_many :a, through: :b" => [1, 0],
      "has_many :a, through: :b, source: :c" => [1, 1],
      "has_many :a, through: :b, source_type: 'C'" => [1, 1],
      "has_many :a, through: :b, disable_joins: true" => [1, 1],
      "has_many :a, as: :b, foreign_type: :t" => [1, 1],
      "belongs_to :a, polymorphic: true, foreign_type: :t" => [1, 1],
      "has_one :a, dependent: :destroy, ensuring_owner_was: :x" => [1, 1]
    )
    Mutineer::Mutators::MacroOptionRemoval::REQUIRED_OPTION_KEYS.each do |name, keys|
      rows["#{name} :a, #{keys.first}: 1"] = [0, 1]
      second = keys[1] || keys.first
      rows["#{name} :a, #{keys.first}: 1, #{second}: 2"] = second == keys.first ? [0, 1] : [2, 0]
    end
    rows.each do |call, (count, declines)|
      mutations, declined, = mutations_for("class Card\n  #{call}\nend\n")
      assert_equal [count, declines], [mutations.size, declined], call
    end
  end

  def test_a_hash_in_braces_gives_no_option_mutant
    mutations, declined, = mutations_for("class Card\n  has_many :parts, { dependent: :destroy }\nend\n")
    assert_empty mutations
    assert_equal 0, declined
  end

  def test_a_heredoc_in_a_macro_is_declined_not_split
    source = "class Card\n  scope :x, sql: <<~SQL, dependent: :y\n    a\n  SQL\nend\n"
    mutations, declined, text = mutations_for(source)
    mutations.each { |mutation| assert mutation.valid?(text) }
    assert_equal 1, declined
    assert_equal 1, mutations.size
  end
end
