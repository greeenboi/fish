# frozen_string_literal: true

require "fileutils"
require "rbconfig"
require "rubygems"

spec = Gem::Specification.find_by_name("gosu")
extension_name = "gosu-ffi.#{RbConfig::MAKEFILE_CONFIG.fetch("DLEXT")}"
extension = File.join(spec.extension_dir, extension_name)

abort "Gosu native extension not found at #{extension}; install the bundle first" unless File.file?(extension)

destination = File.join(spec.full_gem_path, "lib", extension_name)
FileUtils.cp(extension, destination)
puts "Staged Gosu native extension at #{destination}"
