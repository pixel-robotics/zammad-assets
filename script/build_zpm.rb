require 'base64'
require 'fileutils'
require 'json'

root     = File.expand_path('..', __dir__)
manifest = JSON.parse(File.read(File.join(root, 'AssetManagement.szpm')))

locations = Dir.chdir(root) { Dir.glob('{app,config,db}/**/*').select { |path| File.file?(path) }.sort }

manifest['files'] = locations.map do |location|
  {
    'location'   => location,
    'permission' => '644',
    'encode'     => 'base64',
    'content'    => Base64.strict_encode64(File.binread(File.join(root, location))),
  }
end

output = File.join(root, 'dist', "#{manifest['name']}-#{manifest['version']}.zpm")
FileUtils.mkdir_p(File.dirname(output))
File.write(output, JSON.pretty_generate(manifest))

puts "#{output} (#{locations.size} files)"
