# frozen_string_literal: true

require "spec_helper"
require "admin_gate"

RSpec.describe AdminGate::Routes do
  describe ".paths" do
    it "defaults to empty array" do
      expect(described_class.paths).to eq([])
    end

    it "returns a frozen array" do
      described_class.add("sidekiq")

      expect(described_class.paths).to be_frozen
    end
  end

  describe ".add" do
    it "adds path to paths array" do
      described_class.add("sidekiq")

      expect(described_class.paths).to include("sidekiq")
    end

    it "strips leading slash" do
      described_class.add("/pghero")

      expect(described_class.paths).to include("pghero")
      expect(described_class.paths).not_to include("/pghero")
    end

    it "does not add duplicates" do
      described_class.add("sidekiq")
      described_class.add("sidekiq")

      expect(described_class.paths.count("sidekiq")).to eq(1)
    end

    it "handles symbols" do
      described_class.add(:admin)

      expect(described_class.paths).to include("admin")
    end

    it "handles paths with nested segments" do
      described_class.add("mission_control/jobs")

      expect(described_class.paths).to include("mission_control/jobs")
    end

    it "ignores nil paths" do
      expect { described_class.add(nil) }.not_to raise_error
      expect(described_class.paths).to be_empty
    end
  end

  describe ".include?" do
    it "returns true for registered paths" do
      described_class.add("sidekiq")

      expect(described_class.include?("sidekiq")).to be(true)
    end

    it "returns false for unregistered paths" do
      expect(described_class.include?("sidekiq")).to be(false)
    end

    it "normalizes leading slash" do
      described_class.add("sidekiq")

      expect(described_class.include?("/sidekiq")).to be(true)
    end
  end

  describe ".size" do
    it "returns the number of registered paths" do
      described_class.add("sidekiq")
      described_class.add("pghero")

      expect(described_class.size).to eq(2)
    end
  end

  describe ".reset!" do
    it "clears all paths" do
      described_class.add("sidekiq")
      described_class.add("pghero")
      described_class.reset!

      expect(described_class.paths).to be_empty
    end
  end

  describe "thread safety" do
    it "handles concurrent additions without duplicates" do
      threads = 10.times.map do |i|
        Thread.new do
          100.times { described_class.add("shared_path") }
          100.times { described_class.add("path_#{i}") }
        end
      end

      threads.each(&:join)

      # Should have exactly 11 unique paths: shared_path + path_0..path_9
      expect(described_class.size).to eq(11)
      expect(described_class.paths.count("shared_path")).to eq(1)
    end

    it "handles concurrent reads and writes" do
      # Start adding paths in background
      writer = Thread.new do
        1000.times { |i| described_class.add("path_#{i}") }
      end

      # Concurrently read paths
      readers = 5.times.map do
        Thread.new do
          100.times do
            paths = described_class.paths
            # Should always get a consistent snapshot (frozen array)
            expect(paths).to be_frozen
            expect(paths).to be_an(Array)
          end
        end
      end

      writer.join
      readers.each(&:join)

      expect(described_class.size).to eq(1000)
    end

    it "handles concurrent reset and add" do
      # This test verifies no exceptions are raised during concurrent operations
      threads = []

      threads << Thread.new do
        100.times do
          described_class.reset!
          sleep(0.001)
        end
      end

      5.times do |i|
        threads << Thread.new do
          100.times do |j|
            described_class.add("path_#{i}_#{j}")
          end
        end
      end

      expect { threads.each(&:join) }.not_to raise_error
    end
  end
end

RSpec.describe AdminGate::DslExtension do
  let(:mapper_class) do
    Class.new do
      include AdminGate::DslExtension

      attr_reader :mounted_apps, :scoped_blocks

      def initialize
        @mounted_apps = []
        @scoped_blocks = []
      end

      def mount(app, at: nil, **options)
        @mounted_apps << { app: app, at: at, options: options }
      end

      def scope(path, &block)
        @scoped_blocks << path
        instance_eval(&block) if block_given?
      end
    end
  end

  let(:mapper) { mapper_class.new }

  describe "#with_admin_gate" do
    describe "path registration" do
      it "registers the root path" do
        mapper.with_admin_gate(root: "admin") {}

        expect(AdminGate::Routes.paths).to include("admin")
      end

      it "strips leading slashes from root" do
        mapper.with_admin_gate(root: "/admin") {}

        expect(AdminGate::Routes.paths).to include("admin")
        expect(AdminGate::Routes.paths).not_to include("/admin")
      end

      it "can be called multiple times" do
        mapper.with_admin_gate(root: "admin") {}
        mapper.with_admin_gate(root: "internal") {}

        expect(AdminGate::Routes.paths).to include("admin", "internal")
      end
    end

    describe "scope behavior" do
      it "wraps block in scope(root) by default" do
        mapper.with_admin_gate(root: "admin") do
          mount "SomeEngine", at: "/dashboard"
        end

        expect(mapper.scoped_blocks).to eq(["admin"])
      end

      it "does not scope when scope: false" do
        mapper.with_admin_gate(root: "admin", scope: false) do
          mount "SomeEngine", at: "/admin/dashboard"
        end

        expect(mapper.scoped_blocks).to be_empty
      end

      it "uses custom path when scope: { path: ... }" do
        mapper.with_admin_gate(root: "admin", scope: { path: "backend" }) do
          mount "SomeEngine", at: "/dashboard"
        end

        expect(mapper.scoped_blocks).to eq(["backend"])
        expect(AdminGate::Routes.paths).to include("admin")
      end
    end

    describe "mounting engines" do
      it "mounts engines within the scope" do
        mapper.with_admin_gate(root: "mission_control") do
          mount "JobsEngine", at: "/jobs"
          mount "StorageEngine", at: "/storage"
        end

        expect(mapper.mounted_apps).to include(
          { app: "JobsEngine", at: "/jobs", options: {} },
          { app: "StorageEngine", at: "/storage", options: {} }
        )
      end

      it "mounts engines without scope when scope: false" do
        mapper.with_admin_gate(root: "sidekiq", scope: false) do
          mount "SidekiqWeb", at: "/sidekiq"
        end

        expect(mapper.mounted_apps).to include({ app: "SidekiqWeb", at: "/sidekiq", options: {} })
        expect(mapper.scoped_blocks).to be_empty
      end
    end

    describe "without block" do
      it "registers path without executing block" do
        mapper.with_admin_gate(root: "admin")

        expect(AdminGate::Routes.paths).to include("admin")
      end
    end
  end
end
