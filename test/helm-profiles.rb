#!/usr/bin/env ruby
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

require 'base64'
require 'json'
require 'open3'
require 'rexml/document'
require 'yaml'

CHART = File.expand_path('../kubernetes', __dir__)

def render(command, profile)
  output, errors, status = Open3.capture3(*command)
  abort "#{profile}: #{command.first} failed (exit #{status.exitstatus})\n#{errors}" unless status.success?
  YAML.load_stream(output).compact
end

def reference_names(resources)
  names = { 'ConfigMap' => {}, 'Secret' => {} }
  { 'config' => 'ConfigMap', 'env' => 'ConfigMap', 'secret' => 'Secret' }.each do |directory, kind|
    spec = YAML.load_file(File.join(CHART, 'base/common', directory, 'kustomization.yaml'))
    key = kind == 'ConfigMap' ? 'configMapGenerator' : 'secretGenerator'
    generated = spec.fetch(key).map { |group| group.fetch('name') }
    resources.select { |r| r['kind'] == kind }.each do |resource|
      name = resource.fetch('metadata').fetch('name')
      base = name.sub(/-[a-z0-9]{10}\z/, '')
      names[kind][name] = base if base != name && generated.include?(base)
    end
  end
  names
end

def normalize_references(node, names)
  case node
  when Hash
    node.each do |key, value|
      kind, field = case key
      when 'configMap', 'configMapRef', 'configMapKeyRef'
        ['ConfigMap', 'name']
      when 'secretRef', 'secretKeyRef'
        ['Secret', 'name']
      when 'secret'
        ['Secret', (value.is_a?(Hash) && value.key?('secretName') ? 'secretName' : 'name')]
      end
      if kind && value.is_a?(Hash) && value.key?(field)
        value[field] = names.fetch(kind).fetch(value[field], value[field])
      end
      normalize_references(value, names)
    end
  when Array
    node.each { |item| normalize_references(item, names) }
  end
end

def index_resources(resources, profile, names = {})
  resources.each_with_object({}) do |resource, result|
    kind = resource.fetch('kind')
    meta = resource.fetch('metadata')
    meta['name'] = names.fetch(kind, {}).fetch(meta.fetch('name'), meta['name'])
    id = [resource.fetch('apiVersion'), kind, meta['namespace'], meta['name']].compact.join('/')
    abort "#{profile}: duplicate #{id}" if result.key?(id)
    normalize_references(resource['spec'], names) unless names.empty?

    field = kind == 'Secret' ? 'data' : 'binaryData'
    encoded = resource.fetch(field, {})
    abort "#{profile}: #{id}/#{field} must be a mapping" unless encoded.is_a?(Hash)
    encoded.each do |key, value|
      abort "#{profile}: #{id}/#{field}/#{key} must be a string" unless value.is_a?(String)
      encoded[key] = Base64.strict_decode64(value.delete("\r\n"))
    rescue ArgumentError
      abort "#{profile}: invalid Base64 at #{id}/#{field}/#{key}"
    end
    result[id] = resource
  end
end

def validate_config_files(resources, profile)
  resources.each do |id, resource|
    next unless resource['kind'] == 'ConfigMap'
    resource.fetch('data', {}).each do |name, text|
      case File.extname(name)
      when '.xml'
        abort "#{profile}: #{id}/data/#{name} has no XML root" unless REXML::Document.new(text).root
      when '.json'
        JSON.parse(text)
      end
    rescue REXML::ParseException, JSON::ParserError
      abort "#{profile}: #{id}/data/#{name} has invalid #{File.extname(name)} content"
    end
  end
end

def difference(expected, actual, path)
  return path unless expected.class == actual.class
  case expected
  when Hash
    key = (expected.keys | actual.keys).find do |k|
      !expected.key?(k) || !actual.key?(k) || expected[k] != actual[k]
    end
    return difference(expected[key], actual[key], "#{path}/#{key}") if key
  when Array
    return "#{path}/length" unless expected.length == actual.length
    i = expected.each_index.find { |index| expected[index] != actual[index] }
    return difference(expected[i], actual[i], "#{path}/#{i}") if i
  end
  path
end

kustomization = YAML.load_file(File.join(CHART, 'kustomization.yaml'))
image = ENV.fetch('ZOOKAGE_UTIL_IMAGE') do
  util = kustomization.fetch('images').find { |item| item['name'] == 'zookage-util' }
  "#{util.fetch('newName')}:#{util.fetch('newTag')}"
end
profiles = Dir.glob(File.join(__dir__, 'kubernetes/*.yaml')).sort
[nil, *profiles].each do |file|
  profile = file ? File.basename(file, '.yaml') : 'default'
  docker = ['docker', 'run', '--rm', '--network=none', '--read-only', '--tmpfs', '/tmp',
            '--mount', "type=bind,source=#{CHART},target=/workspace,readonly", '--workdir', '/workspace']
  helm = ['helm', 'template', 'zookage', CHART, '--namespace', 'zookage']
  if file
    docker.concat(['--mount', "type=bind,source=#{file},target=/workspace/kustomization.yaml,readonly"])
    helm.concat(['--values', File.join(CHART, 'profiles', File.basename(file))])
  end
  baseline = render(docker + [image, 'kubectl', 'kustomize', '.', '--enable-alpha-plugins'], profile)
  expected = index_resources(baseline, profile, reference_names(baseline))
  actual = index_resources(render(helm, profile), profile)
  abort "#{profile}: mismatch at #{difference(expected, actual, 'resources')}" unless expected == actual
  validate_config_files(actual, profile)
  puts "#{profile}: #{actual.size} resources match"
end
