# frozen_string_literal: true

# A def that feeds a skip the file runs while it loads (#543). Reload drops
# that skip on the second load. Full reload builds a new class, so the skip
# runs once with the mutant.
class LoadSkipNote
  include ActiveSupport::Callbacks
  define_callbacks :save

  def self.before_save(*args, &block) = set_callback(:save, :before, *args, &block)

  before_save :stamp

  def self.quieten
    floor = 1 + 1
    skip_callback(:save, :before, :stamp, if: -> { floor > 0 })
  end
  quieten

  def stamp = (log << :stamp)

  def log = (@log ||= [])

  def save = run_callbacks(:save) { log }
end
