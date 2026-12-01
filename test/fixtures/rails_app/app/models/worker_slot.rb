# frozen_string_literal: true

# Six methods whose every mutant is equivalent, so no test can kill one.
# A kill in test/models/worker_slot_test.rb then proves that two parallel
# workers shared a database (#337).
class WorkerSlot
  def self.pad(n) = n + 0
  def self.trim(n) = n - 0
  def self.keep(n) = n * 1
  def self.split(n) = n / 1
  def self.lift(n) = n + 0
  def self.drop(n) = n - 0
end
