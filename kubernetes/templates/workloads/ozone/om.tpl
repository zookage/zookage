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

{{- if index .Values.components "ozone" }}
{{- $labels := dict "component" "ozone" "service" "om" "tier" "backend" }}
---
{{ include "zookage.baseResource" (list $ "base/ozone/om/service.yaml" $labels) }}
{{- $resource := .Files.Get "base/ozone/om/statefulset.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-ozone") }}
  {{- $check := dict "name" "wait-for-dns" "image" "zookage-util" "args" (list "wait-for-dns") }}
  {{- $init := $pod.initContainers }}
  {{- $_ := set $pod "initContainers" (concat (list (first $init) $check) (rest $init)) }}
{{- end }}
{{- if include "zookage.feature" (list $ "authz-ozone") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-ranger-setup" "wait-for-job" "ranger-policies") }}
  {{- $container := first $pod.containers }}
  {{- $entry := dict "name" "OZONE_MANAGER_CLASSPATH" "value" "/opt/ranger/ranger-ozone-plugin/lib/libext/*" }}
  {{- $_ := set $container "env" (prepend (default (list) $container.env) $entry) }}
  {{- include "zookage.mountRangerPlugin" (list $pod (list $container)) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
