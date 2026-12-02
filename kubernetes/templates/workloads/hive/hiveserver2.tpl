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
{{- $labels := dict "component" "hive" "service" "hiveserver2" "tier" "backend" }}
---
{{ include "zookage.baseResource" (list $ "base/hive/hiveserver2/service.yaml" $labels) }}
{{- $resource := .Files.Get "base/hive/hiveserver2/deployment.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- $server := first $pod.containers }}
{{- if include "zookage.feature" (list $ "authn-hive") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
  {{- $heapsize := dict "name" "HADOOP_HEAPSIZE" "value" "1024" }}
  {{- if include "zookage.feature" (list $ "authz-hive") }}
    {{- $_ := set $server "env" (append $server.env $heapsize) }}
  {{- else }}
    {{- $_ := set $server "env" (prepend $server.env $heapsize) }}
  {{- end }}
{{- end }}
{{- if include "zookage.feature" (list $ "authz-hive") }}
  {{- include "zookage.mountRangerPlugin" (list $pod (list $server)) }}
  {{- $_ := set $pod "volumes" (prepend $pod.volumes (dict "name" "mnt" "emptyDir" (dict))) }}
  {{- $_ = set $server "volumeMounts" (prepend $server.volumeMounts (dict "name" "mnt" "mountPath" "/mnt")) }}
  {{- range $server.env }}
    {{- if eq .name "HIVE_CLASSPATH" }}
      {{- $_ = set . "value" (printf "/opt/ranger/ranger-hive-plugin/lib/*:%s" .value) }}
    {{- end }}
  {{- end }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
