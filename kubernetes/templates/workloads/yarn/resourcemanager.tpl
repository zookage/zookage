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

{{- if index .Values.components "yarn" }}
{{- $labels := dict "component" "yarn" "service" "resourcemanager" "tier" "backend" }}
---
{{ include "zookage.baseResource" (list $ "base/yarn/resourcemanager/service.yaml" $labels) }}
{{- $resource := .Files.Get "base/yarn/resourcemanager/statefulset.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-yarn") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
{{- end }}
{{- if include "zookage.feature" (list $ "authz-yarn") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-ranger-setup" "wait-for-job" "ranger-policies") }}
  {{- $container := first $pod.containers }}
  {{- $entry := dict "name" "HADOOP_CLASSPATH" "value" "/opt/ranger/ranger-yarn-plugin/lib/*" }}
  {{- $_ := set $container "env" (prepend (default (list) $container.env) $entry) }}
  {{- include "zookage.mountRangerPlugin" (list $pod (list $container)) }}
{{- end }}
{{- if include "zookage.feature" (list $ "ha-yarn") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-zookeeper" "wait-for-rollout" "statefulset/zookeeper-server") }}
  {{- $_ := set $resource.spec "replicas" 2 }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
