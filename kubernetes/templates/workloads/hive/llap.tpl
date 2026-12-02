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

{{- if index .Values.components "hive" }}
{{- $labels := dict "component" "hive" "service" "llap" "tier" "backend" }}
---
{{ include "zookage.baseResource" (list $ "base/hive/llap/service.yaml" $labels) }}
{{- $resource := .Files.Get "base/hive/llap/statefulset.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-hive-llap") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-zookeeper" "wait-for-rollout" "statefulset/zookeeper-server") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
{{- end }}
{{- if include "zookage.feature" (list $ "llap-hive") }}
  {{- $_ := set $resource.spec "replicas" 2 }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
