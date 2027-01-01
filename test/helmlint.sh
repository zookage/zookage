#!/bin/bash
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

set -eu -o pipefail

readonly test_dir=$(cd "$(dirname "$0")"; pwd)
readonly repo_dir=$(cd "${test_dir}/.."; pwd)
readonly helm="${repo_dir}/bin/helm"
# The contents of ConfigMaps and Secrets have long lines, and Helm pads their blank lines with spaces.
readonly yamllint_config='{extends: .yamllint, rules: {line-length: disable, trailing-spaces: disable}}'

for values_file in /dev/null "${test_dir}"/kubernetes/*.yaml
do
  echo "${values_file}"
  "${helm}" lint . --strict --quiet --values - < "${values_file}"
  # Templates are not valid YAML, so yamllint checks the manifest. It reports line numbers of this command's output.
  "${helm}" template zookage . --values - < "${values_file}" \
    | docker run --rm --interactive -v "${repo_dir}:/data" cytopia/yamllint:1 --strict -d "${yamllint_config}" -
done
