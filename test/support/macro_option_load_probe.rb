# frozen_string_literal: true

# Runs inside the Rails fixture bundle (#397, R3). Each row is a real macro
# call. The probe loads the row as written, then each macro_option_removal
# mutant that the operator did not decline, and prints one JSON object with
# every load that raised.
require "json"
require "tmpdir"
ENV["RAILS_ENV"] ||= "test"
require_relative "../fixtures/rails_app/config/environment"
# `dependent: :destroy_async` needs Active Job, which the fixture app omits.
require "active_job"
require "mutineer"

# Validation rows load in a subclass of this class.
class MacroProbeModel
  include ActiveModel::Validations
end

# An each-validator for the `validates_with` rows: it needs `attributes:`.
class MacroProbeEachValidator < ActiveModel::EachValidator
  def validate_each(_record, _attribute, _value); end
end

# A plain validator for the `validates_with` rows: it takes no `attributes:`.
class MacroProbePlainValidator < ActiveModel::Validator
  def validate(_record); end
end

# Association rows load in a subclass of this abstract class.
class MacroProbeRecord < ActiveRecord::Base
  self.abstract_class = true
end

VALIDATION_ROWS = [
  "validates_absence_of :name, allow_nil: true",
  "validates_acceptance_of :terms, accept: \"yes\"",
  "validates_comparison_of :age, greater_than: 1, allow_nil: true",
  "validates_confirmation_of :email, case_sensitive: false",
  "validates_exclusion_of :name, in: %w[a], allow_nil: true",
  "validates_format_of :name, with: /a/, allow_nil: true",
  "validates_format_of :name, with: /^a$/, multiline: true, allow_nil: true",
  "validates_inclusion_of :name, in: %w[a], allow_nil: true",
  "validates_length_of :name, maximum: 5, allow_nil: true",
  "validates_size_of :name, maximum: 5, allow_nil: true",
  "validates_numericality_of :age, only_integer: true",
  "validates_presence_of :name, message: \"x\"",
  "validates :name, presence: true, length: { maximum: 5 }",
  "validates :name, presence: true, allow_nil: true",
  "validates :name, format: { with: /a/ }, if: :x?",
  "validates_with MacroProbeEachValidator, attributes: [:name], allow_nil: true",
  "validates_with MacroProbePlainValidator, if: :x?"
].freeze

ASSOCIATION_ROWS = [
  "has_many :a, through: :b",
  "has_many :a, through: :b, source: :c",
  "has_one :a, through: :b, source: :c, source_type: \"D\"",
  "belongs_to :a, polymorphic: true, optional: true",
  "has_many :a, as: :b, dependent: :destroy",
  "has_many :a, through: :b, disable_joins: true",
  "has_many :a, as: :b, foreign_type: :c_type",
  "belongs_to :a, polymorphic: true, foreign_type: :c_type",
  "has_many :a, dependent: :destroy_async, ensuring_owner_was: :x"
].freeze

# Loads `source` from a file and returns the error text, or nil.
#
# @param dir [String] folder for the file.
# @param source [String] Ruby source of one class.
# @return [String, nil]
def load_error(dir, source)
  path = File.join(dir, "probe_#{$probe_count = ($probe_count || 0) + 1}.rb")
  File.write(path, source)
  load path
  nil
rescue StandardError => e
  "#{e.class}: #{e.message}"
end

failures = []
counts = Hash.new(0)
Dir.mktmpdir("macro-probe") do |dir|
  [[VALIDATION_ROWS, "MacroProbeModel"], [ASSOCIATION_ROWS, "MacroProbeRecord"]].each do |rows, base|
    rows.each do |row|
      path = File.join(dir, "row.rb")
      source = "class ProbeRow < #{base}\n  #{row}\nend\n"
      File.write(path, source)
      error = load_error(dir, source.sub("ProbeRow", "ProbeOriginal#{counts.size}"))
      failures << { "row" => row, "mutant" => nil, "error" => error } if error
      subject = Mutineer::Project.discover([path], macros: true).find(&:macro?)
      Mutineer::Mutators::MacroOptionRemoval.new.mutations_for(subject, source).each do |mutation|
        counts[row] += 1
        mutant = mutation.apply(source).sub("ProbeRow", "ProbeMutant#{counts.values.sum}")
        error = load_error(dir, mutant)
        token = source.byteslice(mutation.start_offset...mutation.end_offset)
        failures << { "row" => row, "mutant" => token, "error" => error } if error
      end
    end
  end
end
puts JSON.generate("failures" => failures, "mutants" => counts,
                  "rows" => VALIDATION_ROWS.size + ASSOCIATION_ROWS.size)
