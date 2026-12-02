# frozen_string_literal: true

require_relative "test_helper"
require "json"
require "open3"

# Rails proof for class-body macro mutants on --test-command (#397).
# The fixture app has its own bundle. ExternalBackend does not set a working
# directory, so the test enters the app before the run.
class RailsMacroTestCommandTest < Minitest::Test
  APP = File.expand_path("fixtures/rails_app", __dir__)

  def run_crate(test_file)
    config = Mutineer::Config.new(
      sources: ["app/models/crate.rb"],
      tests: [test_file],
      operators: %w[macro_removal macro_option_removal],
      test_command: "bin/rails test %{files}",
      jobs: 1,
      project_root: APP,
      cache_dir: File.join(APP, "tmp", "mutineer-macro")
    )
    # The command runs in the app's own bundle, not in the root bundle of rake.
    # Macro proof is adapter-agnostic: clear DB so daemon CI jobs that set
    # DB=postgres/mysql keep the fixture on SQLite for this subprocess.
    aggregate, = Bundler.with_unbundled_env do
      prior_db = ENV.delete("DB")
      begin
        Mutineer::Runner.execute(config)
      ensure
        ENV["DB"] = prior_db unless prior_db.nil?
      end
    end
    aggregate
  end

  def test_crate_macro_mutants_on_rails
    strong = nil
    weak = nil
    Dir.chdir(APP) do
      strong = run_crate("test/models/crate_strong_test.rb")
      weak = run_crate("test/models/crate_weak_test.rb")
    end

    assert_equal 3, strong.total, statuses(strong)
    assert_equal 3, strong.killed_count, statuses(strong)
    assert_equal 0, strong.survived_count, statuses(strong)

    assert_equal 3, weak.total, statuses(weak)
    assert_equal 0, weak.killed_count, statuses(weak)
    assert_equal 3, weak.survived_count, statuses(weak)
    assert_in_delta 0.0, weak.mutation_score, 0.001
    subjects = weak.surviving_mutants.map { |result| [result.subject.qualified_name, result.mutation.operator.to_s] }
    assert_equal [
      ["Crate.has_many(:crate_items)", "macro_option_removal"],
      ["Crate.has_many(:crate_items)", "macro_removal"],
      ["Crate.validates(:label)", "macro_removal"]
    ], subjects.sort
    option = weak.surviving_mutants.find { |result| result.mutation.operator == :macro_option_removal }
    source = File.read(File.join(APP, "app/models/crate.rb"))
    token = source.byteslice(option.mutation.start_offset...option.mutation.end_offset)
    assert_equal "dependent: :destroy", token
    assert_equal strong.total, weak.surviving_mutants.map(&:id).uniq.size

    daemon = Mutineer::Config.new(
      sources: ["app/models/crate.rb"],
      operators: ["macro_removal"],
      daemon: true,
      project_root: APP
    )
    error = assert_raises(Mutineer::ConfigError) { Mutineer::Runner.execute(daemon) }
    assert_includes error.message, "--test-command"
  end

  PROBE = File.expand_path("support/macro_option_load_probe.rb", __dir__)

  # R3: no macro_option_removal mutant that the operator keeps raises when
  # the class loads, on real ActiveModel validations and ActiveRecord
  # associations. The probe runs in the fixture app's bundle, as
  # test/rails_callback_restore_test.rb runs its script.
  def test_no_option_mutant_raises_at_load
    # Match test/rails_callback_restore_test.rb: drop tool Bundler keys from
    # the hash. Keep BUNDLE_WITH in the hash so optional adapter groups stay
    # active under the daemon CI jobs even when spawn is later given
    # unsetenv_others.
    env = ENV.to_h
    bundle_with = env["BUNDLE_WITH"]
    env.keys.each do |key|
      env.delete(key) if key.start_with?("BUNDLE_", "BUNDLER_") || key.start_with?("GEM_")
    end
    %w[RUBYOPT RUBYLIB].each { |key| env.delete(key) }
    env["BUNDLE_GEMFILE"] = File.join(APP, "Gemfile")
    env["BUNDLE_WITH"] = bundle_with if bundle_with && !bundle_with.empty?
    out, err, status = Open3.capture3(env, "bundle", "exec", "ruby", PROBE, chdir: APP)
    assert status.success?, "#{err}\n#{out}"

    result = JSON.parse(out)
    assert_empty result.fetch("failures")
    assert_equal result.fetch("rows"), result.fetch("mutants").size, "each row keeps at least one option mutant"
  end

  def statuses(aggregate)
    aggregate.results.map { |result| "#{result.subject&.qualified_name} #{result.mutation&.operator} #{result.status}" }.join(", ")
  end
end
