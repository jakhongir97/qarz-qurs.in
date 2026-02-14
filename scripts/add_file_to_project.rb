#!/usr/bin/env ruby

require 'xcodeproj'

project_path = ARGV[0]
target_name = ARGV[1]
file_path = ARGV[2]

project = Xcodeproj::Project.open(project_path)
target = project.targets.find { |t| t.name == target_name }

group_name = File.dirname(file_path)
group = project.main_group.find_subpath(group_name, true)
file_ref = group.new_reference(File.basename(file_path))

target.add_file_references([file_ref])

project.save
puts "Added #{file_path} to #{target_name}"
